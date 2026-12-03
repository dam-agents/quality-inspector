// knowledge.mjs (lib) — the product knowledge register, work/KNOWLEDGE.md (docs/knowledge.md): its format, and
// what its rows say together — the warnings. Pure but for `load`/`save`; scripts/knowledge.mjs writes the file,
// scripts/catalog.mjs and scripts/maintenance.mjs read it.
//
// A rule K-<n> is one statement of what the product does for its user, in a topic, on whose word (`source`)
// and why. A newer requirement does not edit a rule: it adds a rule that `supersedes` the old one, which
// becomes `superseded` — the chain is the rule's history. `reality` is what the product did the last time
// someone looked (a test's result, or the agent's own look), never what a text claims.
//
// The warnings (`status`):
// - conflict      a current rule the product does not keep (reality `differs`): the product does not do what was
//                 last asked. A defect — its test fails, or it needs one.
// - outdated      a test that checks a superseded rule and no current one: it holds an old version of the
//                 requirement.
// - still_old     a superseded rule the product still keeps, seen after its successor was asked, while the
//                 successor is not seen kept: the newer requirement may not be in the product.
// - unasked       a behaviour the product shows that no requirement asked for (state `unspecified`).
// - untested      a current rule no test checks and nobody looked at (reality `unknown`).

import { join } from 'node:path';
import { writeAtomic } from './mutex.mjs';
import { WORK, read, tableRows } from './util.mjs';

export const FILE = join(WORK, 'KNOWLEDGE.md');
export const TITLE = '# Product knowledge — what the product should do, why, on whose word, and how that changed (docs/knowledge.md)';
export const COLS = ['id', 'topic', 'statement', 'why', 'source', 'quote', 'state', 'supersedes', 'reality', 'reality_build', 'reality_ref', 'reality_utc', 'tests', 'added_utc'];
export const HEADER = `| ${COLS.join(' | ')} |`;
export const STATES = ['current', 'superseded', 'unspecified', 'retired'];
export const REALITY = ['matches', 'differs', 'unknown'];
export const ID_RE = /^K-\d{1,6}$/;
// Whose word a rule is: an issue, a pull request's text (the Change radar's sanitized text — never quoted),
// a scenario, a profile scenario, the operator, or nobody's (`observed`: the product shows it, nobody asked).
export const SOURCE_RE = /^(#\d{1,7}|PR #\d{1,7}|S-\d{1,6}|P-[a-z0-9][a-z0-9-]{0,40}|operator|observed)$/;
// A test criterion that checks a rule.
export const TEST_RE = /^(#\d{1,7} (?:AC|IN)-\d{1,3}|S-\d{1,6} AC-\d{1,3}|P-[a-z0-9][a-z0-9-]{0,40} AC-\d{1,3})$/;
// What a reality was seen through: a test criterion, a run, or the agent's own look at the product.
export const SEEN_RE = /^(#\d{1,7} (?:AC|IN|EX)-\d{1,3}|S-\d{1,6} AC-\d{1,3}|P-[a-z0-9][a-z0-9-]{0,40} AC-\d{1,3}|R-\d{1,6}|look)$/;
export const BUILD_RE = /^[A-Za-z0-9._+-]{1,80}$/;
export const UTC_RE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/;
export const MAX_TESTS = 12;
const MAX = { topic: 60, statement: 300, why: 300, quote: 300 };

// One cell: no table bar, back quote, control character or line break; white space folded; cut to its limit.
export const cell = (raw, max = 300) => String(raw ?? '').replace(/[|\r\n\u0000-\u001f`]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max);
export const topicId = (name) => String(name ?? '').normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40);
export const limits = MAX;
const list = (s) => (s && s !== '-' ? String(s).split(';').map((x) => x.trim()).filter(Boolean) : []);
const dash = (v) => (v == null || v === '' ? '-' : v);

// The rows of the register; `null` text (no file yet) is an empty register. Throws on a changed header.
export function parse(text) {
  if (text != null && !text.split('\n').includes(HEADER)) throw new Error('work/KNOWLEDGE.md: header changed — fix it to the format of docs/knowledge.md');
  return tableRows(text).map((r) => {
    const o = Object.fromEntries(COLS.map((k, j) => [k, r[j] ?? '-']));
    return { ...o, supersedes: list(o.supersedes), tests: list(o.tests) };
  });
}
export const load = (file = FILE) => parse(read(file));
export function render(rules) {
  const body = rules.map((r) => `| ${COLS.map((k) => dash(Array.isArray(r[k]) ? r[k].join('; ') : r[k])).join(' | ')} |`);
  return `${TITLE}\n\n${HEADER}\n| ${COLS.map(() => '---').join(' | ')} |\n${body.join('\n')}${body.length ? '\n' : ''}`;
}
export const save = (rules, file = FILE) => writeAtomic(file, render(rules));
export const nextId = (rules) => `K-${Math.max(0, ...rules.map((r) => +(/^K-(\d+)$/.exec(r.id)?.[1] ?? 0))) + 1}`;

// Who replaced a rule: the rules that name it in `supersedes`.
export const successors = (rules, id) => rules.filter((r) => r.supersedes.includes(id));
// A rule's history, oldest first: every rule it supersedes, back to the first, then it, then what replaced it.
export function chain(rules, id) {
  const by = new Map(rules.map((r) => [r.id, r]));
  const seen = new Set(); const out = [];
  const back = (x) => { if (!x || seen.has(x.id)) return; seen.add(x.id); x.supersedes.forEach((p) => back(by.get(p))); out.push(x); };
  back(by.get(id));
  const fwd = (x) => { for (const s of successors(rules, x.id)) { if (seen.has(s.id)) continue; seen.add(s.id); out.push(s); fwd(s); } };
  if (by.get(id)) fwd(by.get(id));
  return out.sort((a, b) => a.added_utc.localeCompare(b.added_utc) || +a.id.slice(2) - +b.id.slice(2));
}
// The newest rules a superseded one led to (the current or unspecified ends of its chain).
export function heirs(rules, id, seen = new Set()) {
  if (seen.has(id)) return []; seen.add(id);
  const next = successors(rules, id);
  return next.flatMap((s) => (s.state === 'superseded' ? heirs(rules, s.id, seen) : s.state === 'retired' ? [] : [s]));
}

const brief = (r) => ({ id: r.id, topic: r.topic, statement: r.statement, source: r.source });
// The warnings the register holds, each with what a reader needs to act on it.
export function status(rules) {
  const live = rules.filter((r) => r.state === 'current' || r.state === 'unspecified');
  const checked = new Set(live.flatMap((r) => r.tests));
  const conflicts = rules.filter((r) => r.state === 'current' && r.reality === 'differs')
    .map((r) => ({ ...brief(r), reality_build: r.reality_build, reality_ref: r.reality_ref, reality_utc: r.reality_utc, tests: r.tests }));
  const outdated = []; const still = [];
  for (const old of rules.filter((r) => r.state === 'superseded')) {
    const by = heirs(rules, old.id);
    for (const t of old.tests) if (!checked.has(t) && !outdated.some((o) => o.test === t)) outdated.push({ test: t, rule: old.id, by: by.map((b) => b.id), source: by.map((b) => b.source) });
    const firstAsked = by.map((b) => b.added_utc).sort()[0];
    if (old.reality === 'matches' && firstAsked && old.reality_utc > firstAsked && by.length && by.every((b) => b.reality !== 'matches')) {
      still.push({ ...brief(old), by: by.map((b) => b.id), reality_build: old.reality_build, reality_ref: old.reality_ref });
    }
  }
  return {
    conflicts,
    outdated,
    still_old: still,
    unasked: rules.filter((r) => r.state === 'unspecified').map((r) => ({ ...brief(r), reality_build: r.reality_build, reality_ref: r.reality_ref })),
    untested: rules.filter((r) => r.state === 'current' && !r.tests.length && r.reality === 'unknown').map(brief),
  };
}

// The format problems of the rows (the audit's `knowledge` check).
export function problems(rules) {
  const out = []; const ids = new Set(rules.map((r) => r.id)); const seen = new Set();
  for (const r of rules) {
    const at = r.id;
    if (!ID_RE.test(r.id) || seen.has(r.id)) out.push(`${at}: id malformed or twice`);
    seen.add(r.id);
    if (!STATES.includes(r.state)) out.push(`${at}: state "${r.state}"`);
    if (!SOURCE_RE.test(r.source)) out.push(`${at}: source "${r.source}"`);
    if (!REALITY.includes(r.reality)) out.push(`${at}: reality "${r.reality}"`);
    if (!UTC_RE.test(r.added_utc)) out.push(`${at}: added_utc "${r.added_utc}"`);
    if (r.reality !== 'unknown' && (!BUILD_RE.test(r.reality_build) || !SEEN_RE.test(r.reality_ref) || !UTC_RE.test(r.reality_utc))) out.push(`${at}: reality without its build, ref or time`);
    if (!topicId(r.topic) || r.statement.length < 10 || r.statement === '-') out.push(`${at}: topic or statement missing`);
    if (r.source.startsWith('PR ') && r.quote !== '-') out.push(`${at}: a pull request's text is never quoted`);
    if (r.source.startsWith('S-') && r.quote !== '-') out.push(`${at}: a scenario request is never quoted`);
    if (r.state === 'unspecified' && r.source !== 'observed') out.push(`${at}: unspecified, yet its source is "${r.source}"`);
    if (r.source === 'observed' && !['unspecified', 'superseded', 'retired'].includes(r.state)) out.push(`${at}: observed, yet state "${r.state}"`);
    for (const t of r.tests) if (!TEST_RE.test(t)) out.push(`${at}: test "${t}"`);
    for (const p of r.supersedes) if (!ids.has(p) || p === r.id) out.push(`${at}: supersedes "${p}", which is no other rule`);
    if (r.state === 'superseded' && !successors(rules, r.id).length) out.push(`${at}: superseded, yet no rule supersedes it`);
  }
  return out;
}

// What a ref of a test file is: #42 AC-1 -> tests/issue-42.e2e.ts.
export function fileOf(ref) {
  const m = /^(#(\d+)|S-(\d+)|P-([a-z0-9-]+))/.exec(String(ref ?? ''));
  if (!m) return null;
  return m[2] ? `tests/issue-${m[2]}.e2e.ts` : m[3] ? `tests/scenario-${m[3]}.e2e.ts` : `tests/profile-${m[4]}.e2e.ts`;
}
