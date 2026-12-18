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
//
// Repaired (`repaired`, docs/autonomy.md → A repaired cause): an open problem whose cause was repaired after the
// newest result that shows it — the agent's `repaired` act in its history (scripts/problems.mjs: what was
// repaired and on what evidence), or a blocker resolved since (work/BLOCKERS.md, `resolved`: an `env` row for
// a start failure, a `tests` row that names a test of it; never for a product cause). It is no longer to do: it
// waits for a result that reaches its check. A newer result that shows it opens it again; one that passes ends it
// (gone); one that decides nothing keeps it repaired, with that try (`retest.tried`). `retest.state`: `due` (no
// result of its checks since the repair: the issues run runs them, scripts/preflight.sh → problems_due), `waits`
// (an open proposal M-<k> stops its test before the check: a person decides it first), `tried`, `next-run` (no
// check: the next run of its kind decides). `news`: the agent's `noted` acts since the newest result that shows
// it — what it found out about the problem before a new run, shown on its page.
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
// decide: the same, with the deciding result's time and build ({state, utc, build}).
export function decide(i, pc, since = null) {
  for (const h of histOf(i).slice().reverse()) {
    const at = h?.utc ? String(h.utc) : null, build = h?.build ?? null;
    if (since && at && at < since) return { state: 'passes', utc: at, build };
    const c = causeOfResult(h);
    if (PASS.has(h?.value)) return { state: 'passes', utc: at, build };
    if (FAIL.has(h?.value)) return { state: !pc || c === pc || (!c && pc !== 'environment') ? 'shows' : 'passes', utc: at, build };
    if (STOPPED.has(h?.value) && c && c === pc) return { state: 'shows', utc: at, build };
  }
  return { state: 'unknown', utc: null, build: null };
}
export const showing = (i, pc, since = null) => decide(i, pc, since).state;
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
// {state: open | repaired | gone | replaced, checks: [{key, state: shows | passes | unknown | gone}], repair, retest, news}
// of one problem. A problem about a scenario's text: open while the judge's word stands (its status `rejected`), so
// the next night that skips the scenario never closes it; once a changed text was accepted, by its checks as any
// problem. `ctx`: {history (problemHistory), blockers (blockers.mjs list), maintenance (the open proposals)}.
export function problemState(p, items, runs, ctx = {}) {
  const base = baseState(p, items, runs), live = checksOf(p, items).filter(liveCheck);
  // When it was last looked at: the newest result that shows it (and its build), the newest result of any check
  // of it, the agent's newest revision (a `repaired` or `noted` act) — what the issues run's revisits go by.
  const keys = p.keys ?? [p.key];
  const revised = (Array.isArray(ctx.history) ? ctx.history : []).filter((h) => REVISE.has(h?.event) && keys.includes(h.key) && UTC_RE.test(h.utc ?? ''))
    .map((h) => h.utc).sort().at(-1) ?? null;
  const results = [p.last ?? '', ...live.flatMap(histOf).map((h) => String(h?.utc ?? ''))].sort().at(-1) || null;
  const look = { shown: base.shown, shown_build: base.shown_build ?? null, result: results, revised };
  const { shown_build: _b, ...rest } = base;
  if (base.state !== 'open') return { ...rest, repair: null, retest: null, stopped: null, news: newsOf(p, ctx, base.shown), look };
  const tests = new Set([...(p.about || []).map(testOf), ...live.map((i) => testOf(refOf(i).trim()))]);
  const gate = (Array.isArray(ctx.maintenance) ? ctx.maintenance : []).find((m) => WAITS.has(m?.kind) && tests.has(testOf(m?.test)))?.id ?? null;
  const rep = repairsOf(p, ctx).filter((r) => r.utc > (base.shown ?? '')).at(-1) ?? null;
  if (!rep) return { ...rest, repair: null, retest: null, stopped: p.cause === 'environment' || p.cause === 'test' ? null : stoppedOf(base, live, gate), news: newsOf(p, ctx, base.shown), look };
  const after = live.flatMap((i) => histOf(i).map((h) => ({ i, h }))).filter(({ h }) => h?.utc && String(h.utc) > rep.utc)
    .sort((a, b) => String(a.h.utc).localeCompare(String(b.h.utc)));
  const last = after.at(-1) ?? null;
  const tried = last ? { utc: String(last.h.utc), value: last.h.value ?? null, run: last.h.run ?? null, check: refOf(last.i).trim() } : null;
  const waits = rep.waits ?? gate;
  const refs = live.filter((i) => base.checks.find((c) => c.key === i.key)?.state !== 'passes').map((i) => refOf(i).trim());
  const state = !live.length ? 'next-run' : waits ? 'waits' : tried ? 'tried' : 'due';
  return { state: 'repaired', checks: base.checks, shown: base.shown, repair: rep, retest: { state, refs, waits, tried }, stopped: null, news: newsOf(p, ctx, rep.utc), look };
}
// An open problem of the product (or of no known cause) whose checks no longer reach their check (`stopped`;
// a test or environment problem that stops is itself, shown again): every live check that does not pass
// stopped before its check (blocked, environment) on each of its results since the problem was last shown,
// and at least one did. Nobody knows now whether the problem is still there: a run again stops at the same
// place. {since, utc, build, run, refs, waits}: the first and the newest such result, the checks, and the open
// proposal M-<k> that changes the test (rework, needs-review, intervention) — a person decides it first.
function stoppedOf(base, live, gate) {
  const shown = String(base.shown ?? '');
  const open = live.filter((i) => base.checks.find((c) => c.key === i.key)?.state !== 'passes');
  if (!open.length) return null;
  const since = open.map((i) => histOf(i).filter((h) => h?.utc && String(h.utc) > shown));
  if (since.some((hs) => hs.some((h) => !STOPPED.has(h?.value))) || !since.some((hs) => hs.length)) return null;
  const all = since.flat().sort((a, b) => String(a.utc).localeCompare(String(b.utc))), last = all.at(-1);
  return { since: String(all[0].utc), utc: String(last.utc), build: last.build ?? null, run: last.run ?? null, tries: all.length,
    refs: open.map((i) => refOf(i).trim()), waits: gate };
}
function baseState(p, items, runs) {
  if ((p.about || []).length) {
    const cs = checksOf(p, items), live = cs.filter(liveCheck);
    if (!cs.length && specOf(p, items)) return { state: 'open', checks: [], shown: p.last ?? null, shown_build: p.runs?.at(-1)?.build ?? null };
    const ran = (h) => h?.utc && (PASS.has(h.value) || (FAIL.has(h.value) && causeOfResult(h) !== 'environment'));
    const since = p.cause === 'environment' ? live.flatMap(histOf).filter(ran).map((h) => String(h.utc)).sort().at(-1) ?? null : null;
    const ds = cs.map((i) => ({ key: i.key, d: liveCheck(i) ? decide(i, p.cause, since) : { state: 'gone', utc: null } }));
    const checks = ds.map(({ key, d }) => ({ key, state: d.state }));
    const showed = ds.filter(({ d }) => d.state === 'shows' && d.utc).sort((a, b) => a.d.utc.localeCompare(b.d.utc)).at(-1)?.d ?? null;
    const lastRun = p.runs?.at(-1) ?? null;
    const [shown, shown_build] = showed && showed.utc > String(p.last ?? '') ? [showed.utc, showed.build] : [p.last ?? null, lastRun?.build ?? null];
    if (!live.length) return { state: 'replaced', checks, shown, shown_build };
    return { state: checks.some((c) => c.state === 'shows' || c.state === 'unknown') ? 'open' : 'gone', checks, shown, shown_build };
  }
  const last = p.runs.at(-1), all = ordered(runs).reverse();
  const newest = all.find((r) => r.type === last.type && (r.type === 'regression' || r.ref === last.ref) && (p.env || !(r.failure || r.verdict === 'environment')));
  return { state: newest && runProblems(newest).some((x) => x.key === p.key) ? 'open' : 'gone', checks: [], shown: p.last ?? null, shown_build: last?.build ?? null };
}

// ------------------------------------------------------------------ repaired
// An open proposal of these kinds stops its test before the check (docs/maintenance.md): a retest waits for it.
const WAITS = new Set(['rework', 'needs-review', 'intervention']);
// The agent's acts that revise a problem (docs/autonomy.md → Revisit the problems).
const REVISE = new Set(['repaired', 'noted']);
const UTC_RE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/;
const testOf = (ref) => String(ref ?? '').trim().split(' ')[0];
// [{utc, source: agent | blocker, by, note, blocker, waits}] — the repairs of a problem's cause, oldest first.
export function repairsOf(p, { history = [], blockers = [] } = {}) {
  const keys = p.keys ?? [p.key];
  const own = (Array.isArray(history) ? history : []).filter((h) => h?.event === 'repaired' && keys.includes(h.key) && UTC_RE.test(h.utc ?? ''))
    .map((h) => ({ utc: h.utc, source: 'agent', by: h.by ?? null, note: h.note ?? null, blocker: h.blocker ?? null, waits: h.waits ?? null }));
  const tests = new Set((p.about || []).map(testOf));
  const fromBlockers = p.cause === 'product' ? [] : (Array.isArray(blockers) ? blockers : [])
    .filter((b) => b?.state === 'resolved' && /^B-\d{1,6}$/.test(b.id ?? '') && UTC_RE.test(b.last_utc ?? '')
      && (b.scope === 'env' ? !!p.env : b.scope === 'tests' && (b.tests || []).some((t) => tests.has(t))))
    .map((b) => ({ utc: b.last_utc, source: 'blocker', by: null, note: `${b.id} is resolved${b.signature ? `: ${String(b.signature).slice(0, NOTE_MAX)}` : ''}`, blocker: b.id, waits: null }));
  return [...own, ...fromBlockers].sort((a, b) => a.utc.localeCompare(b.utc));
}
// The agent's `noted` acts of a problem after `since`, newest first, at most 5.
function newsOf(p, { history = [] } = {}, since = null) {
  const keys = p.keys ?? [p.key];
  return (Array.isArray(history) ? history : []).filter((h) => h?.event === 'noted' && keys.includes(h.key) && UTC_RE.test(h.utc ?? '') && h.utc > (since ?? ''))
    .map((h) => ({ utc: h.utc, by: h.by ?? null, note: h.note ?? null })).sort((a, b) => b.utc.localeCompare(a.utc)).slice(0, 5);
}
// The data's problems: each problem of the runs with its number, its words, its runs (R-<n>, oldest first),
// its state now and its checks. `ids`: the build's numbers ({key: "F-<k>"}).
// `ctx`: problemState's (the repairs and the news).
export function problemsOf(runs, items, ids, ctx = {}) {
  return problemIds(runs, ids).map((p) => {
    const { state, checks, repair, retest, stopped, news, look } = problemState(p, items, runs, ctx);
    const out = { id: p.id, key: p.key, keys: p.keys, title: p.title, cause: p.cause, severity: p.severity ?? null, certainty: p.certainty ?? null,
      about: p.about, what: p.what ?? null, where: p.where ?? null, why: p.why ?? null, fix: p.fix ?? null, next: p.next ?? null, owner: ownerOf(p),
      pre_existing: p.pre_existing === true, suspects: p.suspects ?? [], first_seen: p.first_seen ?? null, env: p.env, stage: p.stage,
      ...(p.env ? { tried: p.tried ?? null, evidence: p.evidence ?? [] } : {}),
      runs: p.runs.map((r) => r.id), first: p.first, last: p.last, kind: p.kind, state, checks,
      changes: (p.changes ?? []).slice(-20), scenario: specOf(p, items), repair, retest, stopped: stopped ?? null, news, look };
    return out;
  });
}

// A problem's history (docs/dashboard-page.md → A problem's history): what people did to it, one JSON line an
// act, append only, beside work/PROBLEMS.md — a reopen takes the dismissal's row out of PROBLEMS.md, the line
// stays. {utc, key, id, event: dismissed | reopened, reason, by, note}; `by` a role, `note` a person's words (data).
// The agent's revisions (docs/autonomy.md → Revisit the problems) are lines of the same file: {utc, key, id, event:
// repaired | noted, by: agent | admin, note: its own words, blocker: B-<k>, waits: M-<k>} — `repaired`: the cause
// was repaired, on the evidence its note names; `noted`: what it found out, shown on the page until a newer result.
export const historyFile = (file) => join(dirname(file), 'PROBLEMS-history.jsonl');
const ACTS = new Set(['dismissed', 'reopened', 'repaired', 'noted']);
const HIST_BY = [...new Set([...BY, 'agent'])];
export function problemHistory(file) {
  return (read(historyFile(file)) ?? '').split('\n').filter(Boolean).map((l) => { try { return JSON.parse(l); } catch { return null; } })
    .filter((r) => r && typeof r.utc === 'string' && /^[0-9a-f]{16}$|\|/.test(String(r.key ?? '')) && ACTS.has(r.event))
    .map((r) => ({ utc: r.utc, key: String(r.key), event: r.event, reason: REASONS.includes(r.reason) ? r.reason : null,
      by: HIST_BY.includes(r.by) ? r.by : null, note: typeof r.note === 'string' && r.note ? r.note.slice(0, NOTE_MAX) : null,
      ...(/^B-\d{1,6}$/.test(r.blocker ?? '') ? { blocker: r.blocker } : {}), ...(/^M-\d{1,6}$/.test(r.waits ?? '') ? { waits: r.waits } : {}) }));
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
  // The agent closes alone only a problem it proved was never true, with its evidence; a defect of the product
  // is dismissed by a person only (docs/autonomy.md → Revisit the problems). A person's Open it again undoes it.
  if (by === 'agent' && cmd === 'dismiss') {
    if (reason !== 'false-positive') throw new Error('the agent dismisses only as false-positive');
    if (!noteOf(note)) throw new Error('the agent dismisses only with a note: the evidence that it was never true');
    if (p.cause === 'product') throw new Error(`${id} is a defect of the product: only a person dismisses it`);
  }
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

// repaired|noted F-<k>: the agent's revision of a problem (docs/autonomy.md → Revisit the problems), by the runs
// of the catalog data and its numbers. `note` is required: what was repaired and on what evidence, or what it
// found out — its own words, one line. `blocker` the resolved B-<k> it rests on, `waits` the proposal M-<k> a
// retest waits for. `by`: agent (a run, a Slack or page turn) or admin (the operator's word in the direct session).
export function reviseProblem(file, runs, cmd, id, now, { note = null, blocker = null, waits = null, by = 'agent', ids = null } = {}) {
  if (!['repaired', 'noted'].includes(cmd)) throw new Error('repaired or noted');
  const words = noteOf(note);
  if (!words) throw new Error(`${cmd} needs a note: ${cmd === 'repaired' ? 'what was repaired, and the evidence' : 'what you found out'}`);
  if (blocker != null && !/^B-\d{1,6}$/.test(blocker)) throw new Error(`"${blocker}" is not a blocker B-<k>`);
  if (waits != null && !/^M-\d{1,6}$/.test(waits)) throw new Error(`"${waits}" is not a proposal M-<k>`);
  if (!['agent', 'admin'].includes(by)) throw new Error('by: agent or admin');
  const p = problemIds(runs, ids).find((x) => x.id === id);
  if (!p) throw new Error(`${id} is not a problem the page shows`);
  const row = { utc: now, key: p.key, id, event: cmd, reason: null, by, note: words, ...(blocker ? { blocker } : {}), ...(waits ? { waits } : {}) };
  if (!logAct(file, row)) throw new Error(`${historyFile(file)} cannot be written`);
  return { id, title: p.title, [cmd]: true, utc: now, ...(blocker ? { blocker } : {}), ...(waits ? { waits } : {}) };
}

// ------------------------------------------------------------------ revisits
// The problems the issues run revisits (docs/autonomy.md → Revisit the problems), most urgent first, at most
// `max`: of the catalog data's `problems`, not dismissed, open or repaired. `why`:
//   repaired     its cause was repaired and no result of its checks came since (retest.state due);
//   acted        a person's or Quality Inspector's work about it ended after the last look (a dashboard job
//                about the problem or its checks: a repair, a run, "I did it, check it", a bug issue): its
//                result may change the problem, so its page says so at once, not a day later;
//   unconfirmed  one run found it and nobody looked at it since: a false problem is worse than a missed one;
//   not-product  its cause is the test or the environment, and nobody looked at it since it was shown;
//   new-build    the candidate is not the build it was last shown on, and it was published after the last look;
//   stopped      its checks stop before the check since it was shown (`stopped`), no proposal changes the test
//                yet, and nobody looked since: a run again stops at the same place, so the revisit repairs the
//                test ("repair <ref>"), whose proposal a person then decides;
//   stale        no result and no revision of it for `staleHours` (24; 6 for a test or environment cause,
//                which nothing else retests).
// A problem whose checks stop before the check while a proposal M-<k> changes the test (`stopped.waits`) is never
// due but `acted`: only the person's decision moves it, and the accepted proposal's run decides it.
// `history`: problemHistory's (read now, so a revision of this hour counts). `built`: the candidate's publish time.
const WHY_ORDER = ['repaired', 'acted', 'stopped', 'unconfirmed', 'not-product', 'new-build', 'stale'];
const REF_IN = /(#\d+|S-\d+|P-[a-z0-9][a-z0-9-]*)(?: ((?:AC|IN|EX)-\d+))?|F-\d+/g;
const SEV_ORDER = ['critical', 'high', 'medium', 'low'];
export function dueProblems(problems, { dismissed = [], history = [], jobs = [], candidate = null, built = null, now = new Date().toISOString(), max = 3, staleHours = 24 } = {}) {
  const off = new Set((Array.isArray(dismissed) ? dismissed : []).map((d) => d.key));
  const ago = (h) => new Date(Date.parse(now) - h * 3600e3).toISOString().slice(0, 19) + 'Z';
  const ended = (Array.isArray(jobs) ? jobs : []).filter((j) => j?.finished && ['done', 'failed'].includes(j.state)).map((j) => ({ utc: String(j.finished), refs: String(j.command ?? '').match(REF_IN) ?? [] }));
  // Does a ref of the job name this problem: its number, one of its checks, or a whole test of one?
  const about = (p, r) => r === p.id || (p.about ?? []).some((a) => a === r || a.split(' ')[0] === r || r.split(' ')[0] === a);
  const out = [];
  for (const p of Array.isArray(problems) ? problems : []) {
    if (!p || !F_RE.test(p.id ?? '') || !['open', 'repaired'].includes(p.state) || (p.keys ?? [p.key]).some((k) => off.has(k))) continue;
    const keys = p.keys ?? [p.key];
    const revised = [p.look?.revised ?? '', ...(Array.isArray(history) ? history : []).filter((h) => REVISE.has(h?.event) && keys.includes(h.key)).map((h) => String(h.utc ?? ''))].sort().at(-1) || null;
    const shown = p.look?.shown ?? p.last ?? null;
    const looked = [revised ?? '', shown ?? '', p.look?.result ?? ''].sort().at(-1) || null;
    const since = revised && shown ? revised > shown : !!revised && !shown;
    // A repaired problem the agent revised after its repair (a retest it could not run, said in a note) waits for
    // a new build or a day, as any problem it looked at.
    const fresh = p.state === 'repaired' && p.retest?.state === 'due' && !(revised && p.repair?.utc && revised > p.repair.utc);
    const stale = ago(p.cause === 'test' || p.cause === 'environment' ? Math.min(6, staleHours) : staleHours);
    const acted = ended.some((j) => (!looked || j.utc > looked) && j.refs.some((r) => about(p, r)));
    const why = fresh ? 'repaired' : acted ? 'acted'
      : p.stopped?.waits ? null
      : p.stopped && !(revised && revised > String(p.stopped.utc)) ? 'stopped'
      : p.state === 'repaired' ? (candidate && p.look?.shown_build && candidate !== p.look.shown_build && built && (!looked || looked < built) ? 'new-build' : looked && looked < stale ? 'stale' : null)
      : !since && (p.runs ?? []).length <= 1 ? 'unconfirmed'
      : !since && p.cause !== 'product' ? 'not-product'
      : candidate && p.look?.shown_build && candidate !== p.look.shown_build && built && (!looked || looked < built) ? 'new-build'
      : looked && looked < stale ? 'stale' : null;
    if (!why) continue;
    const refs = (p.retest?.refs?.length ? p.retest.refs : p.stopped?.refs?.length ? p.stopped.refs : (p.about ?? [])).filter((r) => /^(#\d+|S-\d+|P-[a-z0-9][a-z0-9-]*)( (AC|IN|EX)-\d+)?$/.test(r));
    out.push({ id: p.id, why, cause: p.cause ?? null, severity: p.severity ?? null, title: String(p.title ?? '').slice(0, 120), refs,
      state: p.state, ...(p.retest?.waits ? { waits: p.retest.waits } : {}), shown, shown_build: p.look?.shown_build ?? null, revised });
  }
  const rank = (x) => [WHY_ORDER.indexOf(x.why), x.severity ? SEV_ORDER.indexOf(x.severity) : 9];
  out.sort((a, b) => { const [a1, a2] = rank(a), [b1, b2] = rank(b); return a1 - b1 || a2 - b2 || String(b.shown).localeCompare(String(a.shown)); });
  return { due: out.slice(0, Math.max(0, max)), more: Math.max(0, out.length - max) };
}
export { ordered as orderedRuns };
