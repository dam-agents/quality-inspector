#!/usr/bin/env node
// alignment.mjs — pull requests against the issues they close (docs/pr-alignment.md): which pairs are
// due, the agent's alignment file of a pair (`work/issues/<n>/alignment-<ac_hash>.md`) read and checked,
// and the ledger of what was compared and alerted, work/ALIGNMENT.md. It reads a pull request's
// sanitized text alone — what `github.sh prs` prints (lib/pr-text.mjs) — and writes nothing to GitHub.
// A conflict never changes a criterion or a verdict: the issue stays the oracle.
//
//   node alignment.mjs since <created_at>             -> {"since"}  the later of the issue's creation and 30 days ago
//   node alignment.mjs closing <prs.json> <issue>     -> {"prs": [{pr, state, draft, pr_hash, labels, title, body, criteria,
//                                                         injection_suspect, row}], "truncated", "logs"}   the issues run
//   node alignment.mjs wanted <prs.json> --labelled <list.json>
//                                                     -> {"issues": [n…], "logs"}   the radar pre-flight: the issues to read
//   node alignment.mjs due <prs.json> <issues.json>   -> {"due": [{issue, pr, pr_state, draft, ac_hash, pr_hash, labels, title,
//                                                         body, criteria, injection_suspect, criteria_file}], "logs"}
//   node alignment.mjs parse <alignment.md>           -> {issue, ac_hash, checked_utc, prs, conflicts, problems}
//   node alignment.mjs record <alignment.md>          -> {issue, ac_hash, prs: [{pr, pr_hash, conflicts, alert_due}]}
//   node alignment.mjs alerted <issue> <pr>           -> {issue, pr, alerted_utc}
//   node alignment.mjs list [--issue <n>]             -> {"rows": [...]}
//   node alignment.mjs check                          -> {"ok", "problems": []}
//
// <prs.json>: `github.sh prs` output. A pull request closed unmerged is never compared: its change does
//   not reach a build. A draft is compared like any open one.
// wanted: the issues the listing's open and merged pull requests close, newest update first, the pairs
//   the ledger does not hold at their pr_hash first; at most QI_ALIGN_MAX (5) a run. <list.json> is
//   `github.sh list` (the issues carrying QI_QA_LABEL): a pair whose issue is not in it and whose pull
//   request does not carry the label can never be due, so it is left out before the cap — it never
//   holds a place that a pair which can be due needs.
// due: <issues.json> is a JSON array of `github.sh issue` objects. A pair is due when the issue carries
//   QI_QA_LABEL (qa:ready) or the pull request does, and the ledger holds no row of it at the same
//   ac_hash (as the issues pre-flight computes it, with QI_OPERATOR_FILE) and pr_hash.
// record: one ledger row per `## PR #<p>` section, under the mutex. `alert_due` is true when the pair has
//   a conflict and was not alerted at the same ac_hash and pr_hash; `alerted` records the send.
// Exit 2: usage or a malformed file, the ledger left as it was. Exit 1: locked or a failed read.

import { existsSync, readFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { withMutex, writeAtomic } from './lib/mutex.mjs';
import { hashOf } from './lib/prscan.mjs';
import { acHash, injectionLint } from './lib/scan-issues.mjs';
import { now, read, tableRows } from './lib/util.mjs';

const work = process.env.WORK_DIR ?? join(process.env.HOME ?? '/home/agent', 'work');
export const FILE = join(work, 'ALIGNMENT.md');
export const HEADER = '| issue | pr | ac_hash | pr_hash | conflicts | checked_utc | alerted_utc |';
const TITLE = '# Pull requests against the issues they close (docs/pr-alignment.md)';
const COLS = ['issue', 'pr', 'ac_hash', 'pr_hash', 'conflicts', 'checked_utc', 'alerted_utc'];
const HASH_RE = /^[0-9a-f]{12}$/;
const UTC_RE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/;
const NUM_RE = /^[1-9]\d{0,6}$/;
const C_RE = /^C-\d{1,3}$/;
const LOOKBACK_DAYS = 30;
// The caps of an alignment file's fields (docs/pr-alignment.md → The file).
const MAX = { name: 80, conflict: 300, issue_quote: 400, pr_quote: 200 };

class Usage extends Error {}
const die = (m) => { throw new Usage(m); };
const out = (o) => console.log(JSON.stringify(o));
const [cmd, ...args] = process.argv.slice(2);
const flag = (name) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : null; };

// ------------------------------------------------------------------ the ledger
export function load() {
  const t = read(FILE);
  if (t != null && !t.split('\n').includes(HEADER)) throw new Error('work/ALIGNMENT.md: header changed — fix it to the format of docs/pr-alignment.md');
  return tableRows(t).map((r) => {
    const o = Object.fromEntries(COLS.map((k, j) => [k, r[j] ?? '-']));
    return { ...o, conflicts: o.conflicts === '-' ? [] : o.conflicts.split(',').map((x) => x.trim()).filter(Boolean) };
  });
}
function save(list) {
  const body = list.slice().sort((a, b) => +a.issue - +b.issue || +a.pr - +b.pr)
    .map((r) => `| ${COLS.map((k) => (k === 'conflicts' ? r.conflicts.join(', ') : r[k]) || '-').join(' | ')} |`);
  writeAtomic(FILE, `${TITLE}\n\n${HEADER}\n| ${COLS.map(() => '---').join(' | ')} |\n${body.join('\n')}${body.length ? '\n' : ''}`);
}
const rowOf = (list, issue, pr) => list.find((r) => r.issue === String(issue) && r.pr === String(pr));

// ------------------------------------------------------------------ the listing
function listing(path) {
  let l;
  try { l = JSON.parse(readFileSync(path, 'utf8')); } catch { die(`${path}: not the JSON of github.sh prs`); }
  if (typeof l?.truncated !== 'boolean' || !Array.isArray(l?.prs) || l.prs.some((p) => !Number.isInteger(p?.number))) die(`${path}: not the JSON of github.sh prs`);
  return l;
}
// The pull requests that can reach a build: open (a draft too) or merged, newest update first.
const live = (prs) => prs.filter((p) => p.state === 'open' || p.state === 'merged')
  .sort((a, b) => String(b.updated_at ?? '').localeCompare(String(a.updated_at ?? '')) || b.number - a.number);
const textOf = (p) => ({ title: p.title ?? '', body: p.body ?? '', criteria: p.criteria ?? null,
  injection_suspect: injectionLint(`${p.title ?? ''}\n${p.body ?? ''}\n${p.criteria ?? ''}`).injection_suspect });

function since() {
  const c = args[0];
  if (!UTC_RE.test(c ?? '')) die('usage: alignment.mjs since <the issue\'s created_at, YYYY-MM-DDTHH:MM:SSZ>');
  const floor = new Date(Date.now() - LOOKBACK_DAYS * 86400000).toISOString().replace(/\.\d+Z$/, 'Z');
  return { since: c > floor ? c : floor };
}

function closing() {
  const [path, n] = args;
  if (!path || !NUM_RE.test(n ?? '')) die('usage: alignment.mjs closing <prs.json> <issue>');
  const l = listing(path); const ledger = load(); const logs = [];
  const all = l.prs.filter((p) => (p.closes ?? []).includes(+n));
  const closed = all.filter((p) => p.state === 'closed').length;
  if (closed) logs.push(`issue #${n}: ${closed} pull request(s) closed unmerged — not compared`);
  const prs = live(all).map((p) => {
    const r = rowOf(ledger, n, p.number);
    return { pr: p.number, state: p.state, draft: p.draft === true, pr_hash: hashOf(p), labels: p.labels ?? [], ...textOf(p),
      row: r ? { ac_hash: r.ac_hash, pr_hash: r.pr_hash, conflicts: r.conflicts, alerted_utc: r.alerted_utc } : null };
  });
  logs.push(`issue #${n}: ${prs.length} pull request(s) close it${prs.length ? ` (${prs.map((p) => `#${p.pr}`).join(', ')})` : ''}`);
  if (l.truncated) logs.push('listing cut at its page limit — a pull request updated before its oldest item is not read');
  return { prs, truncated: l.truncated, logs };
}

const cap = () => { const m = Number.parseInt(process.env.QI_ALIGN_MAX ?? '5', 10); return m > 0 ? m : 5; };
function wanted() {
  const path = args[0]; const lpath = flag('--labelled');
  if (!path || !lpath) die('usage: alignment.mjs wanted <prs.json> --labelled <list.json>');
  const l = listing(path); const ledger = load(); const logs = [];
  let qa;
  try { qa = JSON.parse(readFileSync(lpath, 'utf8')); } catch { die(`${lpath}: not the JSON of github.sh list`); }
  if (!Array.isArray(qa) || qa.some((i) => !Number.isInteger(i?.number))) die(`${lpath}: not the JSON of github.sh list`);
  const labelledIssues = new Set(qa.map((i) => i.number));
  const label = process.env.QI_QA_LABEL || 'qa:ready';
  const changed = []; const rest = []; let unlabelled = 0;
  for (const p of live(l.prs)) {
    for (const n of p.closes ?? []) {
      if (!labelledIssues.has(n) && !(p.labels ?? []).includes(label)) { unlabelled++; continue; }
      const r = rowOf(ledger, n, p.number);
      (!r || r.pr_hash !== hashOf(p) ? changed : rest).push(n);
    }
  }
  const order = [...new Set([...changed, ...rest])];
  const issues = order.slice(0, cap());
  if (unlabelled) logs.push(`alignment: ${unlabelled} pair(s) of a pull request and an issue it closes, neither carrying ${label} — not compared`);
  if (order.length) logs.push(`alignment: ${order.length} issue(s) closed by the listed pull requests, ${new Set(changed).size} with a new or changed pull request text — reading ${issues.length}`);
  if (order.length > issues.length) logs.push(`alignment: ${order.length - issues.length} issue(s) over the cap (${cap()} a run) — a later run reads them while they stay inside the window`);
  return { issues, logs };
}

function due() {
  const [path, ipath] = args;
  if (!path || !ipath) die('usage: alignment.mjs due <prs.json> <issues.json>');
  const l = listing(path);
  let issues;
  try { issues = JSON.parse(readFileSync(ipath, 'utf8')); } catch { die(`${ipath}: not a JSON array of github.sh issue objects`); }
  if (!Array.isArray(issues) || issues.some((i) => !Number.isInteger(i?.number))) die(`${ipath}: not a JSON array of github.sh issue objects`);
  const label = process.env.QI_QA_LABEL || 'qa:ready';
  const op = process.env.QI_OPERATOR_FILE && existsSync(process.env.QI_OPERATOR_FILE) ? readFileSync(process.env.QI_OPERATOR_FILE, 'utf8') : '';
  const ledger = load(); const logs = []; const list = [];
  for (const it of issues) {
    const n = it.number; const h = acHash(n, it.title ?? '', it.body ?? '', op);
    const labelled = (it.labels ?? []).map((x) => (typeof x === 'string' ? x : x?.name)).includes(label);
    for (const p of live(l.prs).filter((x) => (x.closes ?? []).includes(n))) {
      if (!labelled && !(p.labels ?? []).includes(label)) { logs.push(`issue #${n} ↔ PR #${p.number}: neither carries ${label} — not compared`); continue; }
      const ph = hashOf(p); const r = rowOf(ledger, n, p.number);
      if (r && r.ac_hash === h && r.pr_hash === ph) { logs.push(`issue #${n} ↔ PR #${p.number}: unchanged since ${r.checked_utc} — skip`); continue; }
      const cf = join(work, 'issues', String(n), `criteria-${h}.md`);
      list.push({ issue: n, pr: p.number, pr_state: p.state, draft: p.draft === true, ac_hash: h, pr_hash: ph, labels: p.labels ?? [],
        ...textOf(p), criteria_file: existsSync(cf) ? `issues/${n}/criteria-${h}.md` : null });
      logs.push(`issue #${n} ↔ PR #${p.number}: ${r ? 'changed' : 'new'} — due`);
    }
  }
  return { due: list, logs };
}

// ------------------------------------------------------------------ the file
// `key: value` fields; a header line may hold several, two spaces or more apart.
// A conflict's line holds one field, so a quote keeps its spaces.
const FIELD = /^([a-z_]+(?: says)?):\s*(.*)$/;
const pairs = (parts) => Object.fromEntries(parts.map((x) => FIELD.exec(x.trim())).filter(Boolean).map((m) => [m[1], m[2].trim()]));
const fields = (line, one) => pairs(one ? [line] : line.split(/ {2,}|\t+/));
export function parse(text, path = '') {
  const problems = []; const prs = []; const conflicts = [];
  const lines = String(text ?? '').replace(/\r/g, '').split('\n');
  const h = /^# #(\d{1,7})\b/.exec(lines.find((x) => x.startsWith('# ')) ?? '');
  const issue = h ? +h[1] : null;
  if (!issue) problems.push('no "# #<issue> — …" title');
  let head = {}; let cur = null;
  for (const l of lines) {
    const pr = /^## PR #(\d{1,7})\s*$/.exec(l); const c = /^## (C-\d{1,3}) — (.+)$/.exec(l);
    if (pr) { cur = { kind: 'pr', pr: +pr[1], f: {} }; prs.push(cur); continue; }
    if (c) { cur = { kind: 'c', id: c[1], name: c[2].trim(), f: {} }; conflicts.push(cur); continue; }
    if (/^## /.test(l)) { problems.push(`section "${l.slice(0, 60)}": not "## PR #<n>" or "## C-<k> — <name>"`); cur = null; continue; }
    Object.assign(cur ? cur.f : head, fields(l, cur?.kind === 'c'));
  }
  const ac = head.ac_hash ?? null;
  if (!HASH_RE.test(ac ?? '')) problems.push('ac_hash: not 12 hex');
  if (head.checked_utc != null && !UTC_RE.test(head.checked_utc)) problems.push('checked_utc: not a UTC time');
  const m = /^alignment-([0-9a-f]{12})\.md$/.exec(basename(path));
  if (m && ac && m[1] !== ac) problems.push(`ac_hash ${ac} is not the file name's ${m[1]}`);
  const pm = /\/issues\/(\d+)\/[^/]+$/.exec(path);
  if (pm && issue && +pm[1] !== issue) problems.push(`issue #${issue} is not the directory's #${pm[1]}`);
  const P = prs.map((p) => ({ pr: p.pr, pr_hash: p.f.pr_hash ?? null, state: p.f.state ?? null, against: p.f.against ?? null, result: p.f.result ?? null }));
  const seen = new Set();
  for (const p of P) {
    if (seen.has(p.pr)) problems.push(`PR #${p.pr}: twice`); seen.add(p.pr);
    if (!HASH_RE.test(p.pr_hash ?? '')) problems.push(`PR #${p.pr}: pr_hash not 12 hex`);
    if (!['open', 'merged'].includes(p.state)) problems.push(`PR #${p.pr}: state "${p.state}" — open or merged`);
    if (!['criteria', 'issue'].includes(p.against)) problems.push(`PR #${p.pr}: against "${p.against}" — criteria or issue`);
    if (!['aligned', 'conflicts'].includes(p.result)) problems.push(`PR #${p.pr}: result "${p.result}" — aligned or conflicts`);
  }
  const C = conflicts.map((c, i) => {
    const is = /^(.+?) — "(.*)"$/.exec(c.f['issue says'] ?? ''); const ps = /^"(.*)"$/.exec(c.f['pr says'] ?? '');
    const o = { id: c.id, name: c.name, pr: NUM_RE.test(c.f.pr ?? '') ? +c.f.pr : null, ac: c.f.about && c.f.about !== '-' ? c.f.about : null,
      conflict: c.f.conflict ?? '', issue_says: is ? { source: is[1], quote: is[2] } : null, pr_says: ps ? ps[1] : null };
    if (c.id !== `C-${i + 1}`) problems.push(`${c.id}: not numbered C-${i + 1}`);
    if (o.pr == null || !seen.has(o.pr)) problems.push(`${c.id}: pr "${c.f.pr ?? ''}" is no "## PR #<n>" section`);
    if (!(c.f.about === '-' || /^(?:AC|IN)-\d{1,3}$/.test(c.f.about ?? ''))) problems.push(`${c.id}: about "${c.f.about ?? ''}" — AC-<k> or -`);
    if (!o.conflict) problems.push(`${c.id}: no conflict sentence`);
    if (!o.issue_says) problems.push(`${c.id}: issue says is not <where> — "<quote>"`);
    if (!o.pr_says) problems.push(`${c.id}: pr says is not "<quote>"`);
    for (const [k, v] of [['name', o.name], ['conflict', o.conflict], ['issue_quote', o.issue_says?.quote], ['pr_quote', o.pr_says]]) {
      if (v && v.length > MAX[k]) problems.push(`${c.id}: ${k} over ${MAX[k]} characters`);
    }
    return o;
  });
  for (const p of P) {
    const n = C.filter((c) => c.pr === p.pr).length;
    if (p.result === 'conflicts' && !n) problems.push(`PR #${p.pr}: result conflicts, but no C-<k> names it`);
    if (p.result === 'aligned' && n) problems.push(`PR #${p.pr}: result aligned, but ${n} C-<k> name it`);
  }
  if (!P.length) problems.push('no "## PR #<n>" section');
  return { issue, ac_hash: ac, checked_utc: head.checked_utc ?? null, prs: P, conflicts: C, problems };
}
function readFile(path) {
  const t = read(path ?? '') ?? die(`usage: alignment.mjs ${cmd} <alignment.md> — ${path ?? 'no file'} cannot be read`);
  return parse(t, path);
}

function record() {
  const a = readFile(args[0]);
  if (a.problems.length) die(`${args[0]}: ${a.problems.join('; ')}`);
  return withMutex(`${FILE}.lock`, () => {
    const list = load(); const at = now(); const res = [];
    for (const p of a.prs) {
      const ids = a.conflicts.filter((c) => c.pr === p.pr).map((c) => c.id);
      const r = rowOf(list, a.issue, p.pr);
      const same = r && r.ac_hash === a.ac_hash && r.pr_hash === p.pr_hash;
      const alerted = same && UTC_RE.test(r.alerted_utc) ? r.alerted_utc : '-';
      const next = { issue: String(a.issue), pr: String(p.pr), ac_hash: a.ac_hash, pr_hash: p.pr_hash, conflicts: ids, checked_utc: at, alerted_utc: alerted };
      if (r) Object.assign(r, next); else list.push(next);
      res.push({ pr: p.pr, pr_hash: p.pr_hash, conflicts: ids, alert_due: ids.length > 0 && alerted === '-' });
    }
    save(list);
    return { issue: a.issue, ac_hash: a.ac_hash, prs: res };
  });
}

function alerted() {
  const [n, pr] = args;
  if (!NUM_RE.test(n ?? '') || !NUM_RE.test(pr ?? '')) die('usage: alignment.mjs alerted <issue> <pr>');
  return withMutex(`${FILE}.lock`, () => {
    const list = load(); const r = rowOf(list, n, pr);
    if (!r) die(`#${n} ↔ PR #${pr}: no ledger row — record the alignment file first`);
    if (!r.conflicts.length) die(`#${n} ↔ PR #${pr}: no conflict to alert`);
    r.alerted_utc = now(); save(list);
    return { issue: +n, pr: +pr, alerted_utc: r.alerted_utc };
  });
}

function check() {
  const t = read(FILE); const problems = [];
  if (t == null) return { ok: true, problems, notes: ['work/ALIGNMENT.md not created yet'] };
  if (!t.split('\n').includes(HEADER)) problems.push('header changed');
  const seen = new Set();
  for (const r of tableRows(t)) {
    if (r.length !== COLS.length) { problems.push(`row "${r.join(' | ').slice(0, 80)}": ${r.length} cells, not ${COLS.length}`); continue; }
    const [issue, pr, ac, ph, cs, checked, al] = r; const k = `#${issue} ↔ PR #${pr}`;
    if (!NUM_RE.test(issue) || !NUM_RE.test(pr) || seen.has(`${issue}/${pr}`)) problems.push(`${k}: not two numbers, or twice`); seen.add(`${issue}/${pr}`);
    if (!HASH_RE.test(ac) || !HASH_RE.test(ph)) problems.push(`${k}: a hash is not 12 hex`);
    const ids = cs === '-' ? [] : cs.split(',').map((x) => x.trim());
    if (ids.some((x) => !C_RE.test(x))) problems.push(`${k}: conflicts "${cs}"`);
    if (!UTC_RE.test(checked)) problems.push(`${k}: checked_utc "${checked}"`);
    if (al !== '-' && !(UTC_RE.test(al) && ids.length)) problems.push(`${k}: alerted_utc "${al}" without a conflict or a UTC time`);
  }
  return { ok: problems.length === 0, problems };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  try {
    switch (cmd) {
      case 'since': out(since()); break;
      case 'closing': out(closing()); break;
      case 'wanted': out(wanted()); break;
      case 'due': out(due()); break;
      case 'parse': out(readFile(args[0])); break;
      case 'record': out(record()); break;
      case 'alerted': out(alerted()); break;
      case 'list': { const n = flag('--issue'); out({ rows: load().filter((r) => !n || r.issue === n) }); break; }
      case 'check': out(check()); break;
      default: die('usage: alignment.mjs since|closing|wanted|due|parse|record|alerted|list|check — see its header');
    }
  } catch (e) {
    console.error(`alignment: ${e.message}`);
    process.exit(e instanceof Usage ? 2 : 1);
  }
}
