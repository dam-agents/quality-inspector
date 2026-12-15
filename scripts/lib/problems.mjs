// problems.mjs (lib) — the dashboard's problems F-<k>: what one problem is, its number, whether it is still
// there, and the one writer of their dismissals, work/PROBLEMS.md `| problem | dismissed_utc | reason | by | note |`
// (docs/dashboard-page.md → Problems; the rows' shape: lib/dismissals.mjs). The catalog build writes the list
// into the data (`problems`), so the new page and the old page show the same model; scripts/problems.mjs calls
// it in the operator's direct session, the dashboard server for a press on the page (docs/modules.md → Control).
//
// A problem is one by its fingerprint (its key, 16 hex characters): its cause and its sorted `about` refs — a
// reworded title is the same problem; a problem with no `about` by its cause and its title; a run whose product
// did not start by its stage. Its key of an earlier version, `<title>|<where>`, stays one of its `keys`: a number
// or a dismissal kept by it holds. The catalog build numbers the problems (numberProblems): a key keeps the
// number it got first, work/catalog/problem-ids.json; a key the file lacks takes the number of an old key of
// the same problem (the upgrade), else the highest number given + 1, in the order the runs found them. The
// data carries the numbers (`problem_ids`); the server and the page read them from there, so F-<k> in a
// command names the problem the page showed.
//
// Still there (`state`, problemState): `open` while a check it names still shows it on its newest decisive
// result — a pass, or a failure (of its cause, or of no known cause); a result that decides nothing (not run,
// changed since promoted, blocked for no known cause or another one) is passed over, so a test that did not run
// never closes it. An `environment` problem — the product as a whole did not work — is the exception twice:
// a failure of no known cause does not show it (the walk reached its check, so the product ran), and a result
// of any check it names that reached its check — a pass, or a failure not of the environment — shows the
// product works again, so no result older than that one keeps it open. Its limit: a raw failure of a test of
// one check whose file takes no still (lib/walk.mjs) may have stopped before its check, and counts as reached. `gone` when every check passes or fails for another cause. `replaced` when no check it
// names still runs: retired, replaced by a newer issue, or no longer a test. A problem with no check: open
// while the newest run of its kind (for the same issue or scenario; a night whose product did not start
// skipped, unless it is that problem) still names it.
import { createHash } from 'node:crypto';
import { appendFileSync, existsSync, mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { BY, NOTE_MAX, REASONS, byOf, changeDismissal, dismissals, noteOf } from './dismissals.mjs';
import { read, readJson } from './util.mjs';

export { REASONS };
const SHAPE = { key: 'problem', title: '# Dismissed problems' };

// The runs as the page orders them: R-<n> by when they ran (a number the data gives wins), oldest first.
function ordered(runs) {
  const all = (Array.isArray(runs) ? runs : []).map((r) => ({ ...r }));
  all.slice().sort((a, b) => String(a.utc).localeCompare(String(b.utc)) || `${a.type}${a.ref}`.localeCompare(`${b.type}${b.ref}`))
    .forEach((r, n) => { if (!/^R-\d+$/.test(r.id || '')) r.id = `R-${n + 1}`; });
  return all.sort((a, b) => String(a.utc).localeCompare(String(b.utc)) || +a.id.slice(2) - +b.id.slice(2));
}
const F_RE = /^F-[1-9]\d{0,5}$/;
const known = (ids) => (ids && typeof ids === 'object' && !Array.isArray(ids) ? ids : null);
const hash = (parts) => createHash('sha256').update(parts.map((x) => String(x ?? '')).join('\u0000')).digest('hex').slice(0, 16);
const norm = (t) => String(t ?? '').toLowerCase().replace(/\s+/g, ' ').trim();
const CAUSES = ['product', 'test', 'environment'];
export const START_TITLE = 'The product could not start';

// Whose task the fix is (docs/reporting.md → The agent's analysis): the problem's own `owner`, else by its cause.
export const OWNERS = ['product', 'operator', 'profile', 'agent'];
export const ownerOf = (p) => (OWNERS.includes(p?.owner) ? p.owner : p?.cause === 'product' ? 'product' : 'operator');
// A problem's fingerprint, and its key before 3.84.0.
export function keyOf(p) {
  if (p.env) return hash(['start', p.stage ?? '', 'environment']);
  const about = [...new Set(Array.isArray(p.about) ? p.about : [])].sort();
  return hash(['problem', CAUSES.includes(p.cause) ? p.cause : 'unknown', ...(about.length ? about : ['title', norm(p.title)])]);
}
export const legacyKeyOf = (p) => (p.env ? `${START_TITLE}|` : `${p.title}|${p.where || ''}`);
// A run's problems: its analysis's, and a night whose product did not start (its `failure`, docs/regression.md step 2).
export function runProblems(r) {
  const out = (r?.analysis?.problems || []).filter((p) => p && typeof p.title === 'string' && p.title).map((p) => ({ ...p }));
  if (r?.failure || (r?.type === 'regression' && r?.verdict === 'environment')) {
    const f = r.failure || {};
    out.push({ title: START_TITLE, env: true, stage: f.stage ?? null, cause: 'environment', what: f.cause ?? null, why: null, fix: f.next ?? null,
      tried: f.repair ?? null, evidence: Array.isArray(f.evidence) ? f.evidence : [], where: f.stage ? `environment stage: ${f.stage}` : null, severity: 'high', about: [], owner: 'operator' });
  }
  return out.map((p) => ({ ...p, key: keyOf(p), legacy: legacyKeyOf(p) }));
}
const WORDS = ['title', 'what', 'where', 'why', 'fix', 'severity', 'certainty', 'owner', 'pre_existing', 'suspects', 'first_seen', 'tried', 'evidence'];
// The words whose change a problem's history shows (docs/dashboard-page.md → A problem's history).
const TOLD = ['title', 'severity', 'owner', 'certainty'];
// [{key, legacy: [old keys], title, cause, …, about, runs: [run], first, last, kind, changes}] — the problems
// of the runs, each one time, oldest first. The newest run's words stand: what it saw last. `changes`: each
// later run that said a TOLD word in another way, [{utc, run, field, from, to}]. `next`: the problem's own,
// else its run's when the run has this one problem only — a run's first action is never another problem's.
export function collect(runs) {
  const by = new Map();
  for (const r of ordered(runs)) {
    const list = runProblems(r);
    for (const p of list) {
      const had = by.get(p.key) ?? by.set(p.key, { key: p.key, legacy: new Set(), cause: p.cause ?? null, env: !!p.env, stage: p.stage ?? null, about: new Set(), runs: [], first: r.utc, changes: [] }).get(p.key);
      had.legacy.add(p.legacy);
      if (!had.runs.includes(r)) had.runs.push(r);
      had.last = r.utc; had.kind = r.type;
      for (const f of TOLD) if (had[f] != null && p[f] != null && p[f] !== '' && had[f] !== p[f]) had.changes.push({ utc: r.utc, run: r.id, field: f, from: had[f], to: p[f] });
      for (const f of WORDS) if (p[f] != null && p[f] !== '' && !(Array.isArray(p[f]) && !p[f].length)) had[f] = p[f];
      had.next = p.next ?? (list.length === 1 ? r.analysis?.next : null) ?? null;
      for (const a of Array.isArray(p.about) ? p.about : []) had.about.add(a);
    }
  }
  return [...by.values()].map((p) => ({ ...p, legacy: [...p.legacy], about: [...p.about] }));
}
// [{id: "F-<k>", key, keys, title, about, …}] — the problems of the runs, oldest first. `ids` ({key: "F-<k>"},
// the data's problem_ids or problem-ids.json's) gives a known key its number, else an old key's (the upgrade);
// a problem with neither gets the highest + 1. Without `ids`: first-seen order. A number is never given twice.
export function problemIds(runs, ids = null) {
  const list = collect(runs);
  const map = known(ids);
  if (!map) return list.map((p, n) => ({ ...p, id: `F-${n + 1}`, keys: [p.key, ...p.legacy] }));
  const ok = (k) => Object.hasOwn(map, k) && F_RE.test(String(map[k]));
  const taken = new Set(), num = (f) => +String(f).slice(2);
  for (const p of list) if (ok(p.key) && !taken.has(map[p.key])) { p.id = map[p.key]; taken.add(p.id); }
  for (const p of list.filter((x) => !x.id)) {
    const old = p.legacy.filter((k) => ok(k) && !taken.has(map[k])).map((k) => map[k]).sort((a, b) => num(a) - num(b))[0];
    if (old) { p.id = old; taken.add(old); }
  }
  let next = Math.max(0, ...Object.values(map).filter((v) => F_RE.test(String(v))).map(num)) + 1;
  for (const p of list.filter((x) => !x.id)) p.id = `F-${next++}`;
  return list.map((p) => ({ ...p, keys: [p.key, ...p.legacy] }));
}
// The catalog build's numbering: the numbers of work/catalog/problem-ids.json ({"ids": {key: "F-<k>"}}), a
// new key added with its number; the file written again when a key was added. → {key: "F-<k>"} of the runs.
export function numberProblems(runs, file) {
  const kept = readJson(file);
  const ids = known(kept?.ids) ? { ...kept.ids } : {};
  const list = problemIds(runs, ids);
  let added = false;
  for (const p of list) if (ids[p.key] !== p.id) { ids[p.key] = p.id; added = true; }
  if (added || !existsSync(file)) {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(`${file}.tmp`, JSON.stringify({ ids })); renameSync(`${file}.tmp`, file);
  }
  return Object.fromEntries(list.map((p) => [p.key, p.id]));
}

// ------------------------------------------------------------------ still there
const PASS = new Set(['verified', 'passed', 'unchanged', 'healed', 'relearned']);
const FAIL = new Set(['failed', 'regression', 'partial', 'flaky', 'needs-review']);
const STOPPED = new Set(['blocked', 'environment']);
// A judged result with no cause of its own says one by its verdict; a raw result (a run by hand, a feature
// run) never does: its cause is its own or the one catalog.mjs took from the check's last judged failure.
const RAW = new Set(['rerun', 'feature']);
const CAUSE_BY_VERDICT = { failed: 'product', regression: 'product', partial: 'product', 'needs-review': 'test', flaky: 'test' };
export const causeOfResult = (h) => (CAUSES.includes(h?.cause) ? h.cause : RAW.has(h?.run) ? null : CAUSE_BY_VERDICT[h?.value] ?? null);
const refOf = (i) => `${i?.origin?.ref ?? ''} ${i?.id ?? ''}`;
// The checks a problem names: one check (#42 AC-1), or every check of a test (#42, S-7, P-x) but its explorations.
export function checksOf(p, items) {
  const all = Array.isArray(items) ? items : [];
  return [...new Set((p.about || []).flatMap((ref) => (/^(#\d+|S-\d+|P-[a-z0-9-]+)$/.test(ref)
    ? all.filter((i) => i.file && i.origin?.ref === ref && i.kind !== 'exploration') : all.filter((i) => refOf(i) === ref))))];
}
// A check that still runs: a test, not retired, not replaced by a newer issue.
export const liveCheck = (i) => !!i?.file && i.tier !== 'retired' && i.verdict?.value !== 'superseded';
// Does the check still show a problem of cause `pc`? Its newest decisive result: `shows`, `passes` (a pass, or
// a failure of another known cause), or `unknown` (no result decides it).
// `since` (an `environment` problem's newest result that reached its check, of any check it names): an
// older result decides nothing more.
const histOf = (i) => (Array.isArray(i?.history) && i.history.length ? i.history : i?.verdict ? [i.verdict] : []);
export function showing(i, pc, since = null) {
  for (const h of histOf(i).slice().reverse()) {
    if (since && h?.utc && String(h.utc) < since) return 'passes';
    const c = causeOfResult(h);
    if (PASS.has(h?.value)) return 'passes';
    if (FAIL.has(h?.value)) return !pc || c === pc || (!c && pc !== 'environment') ? 'shows' : 'passes';
    if (STOPPED.has(h?.value) && c && c === pc) return 'shows';
  }
  return 'unknown';
}
// The scenario whose text a problem is about (docs/reporting.md → problems[]): a scenario (S-<k>, P-<slug>) it
// names that has no test — no criterion of it has a file — and whose text the judge turned down (its status
// `rejected`). Its ref, or null. Such a problem has no check and no picture: its evidence is the judge's word.
const SCEN_RE = /^(S-\d+|P-[a-z0-9][a-z0-9-]*)(?: AC-\d+)?$/;
const scenItems = (p, items) => {
  const refs = new Set((p.about || []).map((a) => (SCEN_RE.exec(a) ?? [])[1]).filter(Boolean));
  return (Array.isArray(items) ? items : []).filter((i) => refs.has(i?.origin?.ref) && i.origin?.kind === 'scenario');
};
export function specOf(p, items) {
  const its = scenItems(p, items);
  if (!its.length || its.some((i) => i.file)) return null;
  return its.find((i) => i.origin?.status === 'rejected')?.origin?.ref ?? null;
}
// {state: open | gone | replaced, checks: [{key, state: shows | passes | unknown | gone}]} of one problem.
// A problem about a scenario's text: open while the judge's word stands (its status `rejected`), so the next
// night that skips the scenario never closes it; once a changed text was accepted, by its checks as any problem.
export function problemState(p, items, runs) {
  if ((p.about || []).length) {
    const cs = checksOf(p, items), live = cs.filter(liveCheck);
    if (!cs.length && specOf(p, items)) return { state: 'open', checks: [] };
    const ran = (h) => h?.utc && (PASS.has(h.value) || (FAIL.has(h.value) && causeOfResult(h) !== 'environment'));
    const since = p.cause === 'environment' ? live.flatMap(histOf).filter(ran).map((h) => String(h.utc)).sort().at(-1) ?? null : null;
    const checks = cs.map((i) => ({ key: i.key, state: liveCheck(i) ? showing(i, p.cause, since) : 'gone' }));
    if (!live.length) return { state: 'replaced', checks };
    return { state: checks.some((c) => c.state === 'shows' || c.state === 'unknown') ? 'open' : 'gone', checks };
  }
  const last = p.runs.at(-1), all = ordered(runs).reverse();
  const newest = all.find((r) => r.type === last.type && (r.type === 'regression' || r.ref === last.ref) && (p.env || !(r.failure || r.verdict === 'environment')));
  return { state: newest && runProblems(newest).some((x) => x.key === p.key) ? 'open' : 'gone', checks: [] };
}
// The data's problems: each problem of the runs with its number, its words, its runs (R-<n>, oldest first),
// its state now and its checks. `ids`: the build's numbers ({key: "F-<k>"}).
export function problemsOf(runs, items, ids) {
  return problemIds(runs, ids).map((p) => {
    const { state, checks } = problemState(p, items, runs);
    const out = { id: p.id, key: p.key, keys: p.keys, title: p.title, cause: p.cause, severity: p.severity ?? null, certainty: p.certainty ?? null,
      about: p.about, what: p.what ?? null, where: p.where ?? null, why: p.why ?? null, fix: p.fix ?? null, next: p.next ?? null, owner: ownerOf(p),
      pre_existing: p.pre_existing === true, suspects: p.suspects ?? [], first_seen: p.first_seen ?? null, env: p.env, stage: p.stage,
      ...(p.env ? { tried: p.tried ?? null, evidence: p.evidence ?? [] } : {}),
      runs: p.runs.map((r) => r.id), first: p.first, last: p.last, kind: p.kind, state, checks,
      changes: (p.changes ?? []).slice(-20), scenario: specOf(p, items) };
    return out;
  });
}

// A problem's history (docs/dashboard-page.md → A problem's history): what people did to it, one JSON line an
// act, append only, beside work/PROBLEMS.md — a reopen takes the dismissal's row out of PROBLEMS.md, the line
// stays. {utc, key, id, event: dismissed | reopened, reason, by, note}; `by` a role, `note` a person's words (data).
export const historyFile = (file) => join(dirname(file), 'PROBLEMS-history.jsonl');
const ACTS = new Set(['dismissed', 'reopened']);
export function problemHistory(file) {
  return (read(historyFile(file)) ?? '').split('\n').filter(Boolean).map((l) => { try { return JSON.parse(l); } catch { return null; } })
    .filter((r) => r && typeof r.utc === 'string' && /^[0-9a-f]{16}$|\|/.test(String(r.key ?? '')) && ACTS.has(r.event))
    .map((r) => ({ utc: r.utc, key: String(r.key), event: r.event, reason: REASONS.includes(r.reason) ? r.reason : null,
      by: BY.includes(r.by) ? r.by : null, note: typeof r.note === 'string' && r.note ? r.note.slice(0, NOTE_MAX) : null }));
}
// The act stands without its line: a failed write is `history: false` in the act's result, for its caller to say.
const logAct = (file, row) => {
  try { mkdirSync(dirname(file), { recursive: true }); appendFileSync(historyFile(file), `${JSON.stringify(row)}\n`, { mode: 0o600 }); return true; } catch { return false; }
};
const kept = (ok) => (ok ? {} : { history: false });

// [{key, utc, reason, by, note}] — the dismissed problems.
export function dismissedProblems(file) {
  return dismissals(file).map(({ id, utc, reason, by, note }) => ({ key: id, utc, reason, by, note }));
}
// The row that dismisses a problem: one of its keys, the old one too.
export const dismissalOf = (p, rows) => (rows ?? []).find((x) => (p.keys ?? [p.key]).includes(x.key)) ?? null;
// dismiss|reopen F-<k> [reason]: by the runs of the catalog data and its numbers (`ids`: the data's
// problem_ids). `by` the presser's role, `note` their words (lib/dismissals.mjs). A dismissal is written by
// the problem's key; a reopen takes out the rows of every key of it. Returns what it did.
export function changeProblem(file, runs, cmd, id, reason, now, { by = null, note = null, ids = null } = {}) {
  if (!['dismiss', 'reopen'].includes(cmd)) throw new Error('dismiss or reopen');
  if (reason != null && !REASONS.includes(reason)) throw new Error(`"${reason}" is not a reason (${REASONS.join(', ')})`);
  const p = problemIds(runs, ids).find((x) => x.id === id);
  if (!p) throw new Error(`${id} is not a problem the page shows`);
  const rows = dismissedProblems(file).filter((x) => p.keys.includes(x.key));
  if (cmd === 'dismiss') {
    if (rows.length) return { id, title: p.title, dismissed: false, reason: 'already dismissed' };
    const { id: _key, ...rest } = changeDismissal(file, SHAPE, cmd, p.key, { reason, by, note, now });
    const ok = !rest.dismissed || logAct(file, { utc: now, key: p.key, id, event: 'dismissed', reason, by: byOf(by), note: noteOf(note) });
    return { id, title: p.title, ...rest, ...kept(ok) };
  }
  if (!rows.length) return { id, title: p.title, reopened: false, reason: 'not dismissed' };
  for (const k of new Set(rows.map((x) => x.key))) changeDismissal(file, SHAPE, cmd, k, { now });
  const ok = logAct(file, { utc: now, key: p.key, id, event: 'reopened', reason: null, by: byOf(by), note: null });
  return { id, title: p.title, reopened: true, ...kept(ok) };
}
export { ordered as orderedRuns };
