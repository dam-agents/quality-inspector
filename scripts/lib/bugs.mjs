// bugs.mjs (lib) — what became of a bug issue (a found issue, work/FOUND.md) between two builds of the
// catalog: its stage, and one event when it moves (docs/catalog.md → Bug issues that move). The catalog build
// (catalog.mjs) writes work/catalog/bugs.json from the found issues listing; the dashboard server reads its
// events into the notifications of every person (server.mjs → notifications). Local only; never a write to GitHub.
//
// bugs.json: {"stages": {"<n>": {"stage", "seq", "utc"}}, "events": [{"issue", "seq", "from", "to", "pr", "item", "utc", "closed_utc"}]}
// The first stage seen of an issue is no event (no flood on the upgrade); a stage the listing did not answer
// for is not changed. A stage's `utc` is the build that first saw it (a stage kept from before it was recorded
// gets the build that sees it next) — at or after the change: the recheck of a fix waits for a candidate
// published after it. EVENTS_MAX newest events are kept. An event's `utc` is the build that saw the move, so
// it is newer than what a person saw before (the server's unread mark); `closed_utc` is GitHub's close time
// of a close (null for other moves), for display only.
//
// The recheck of a fix (docs/issue-qa.md → A found issue's fix), the issues pre-flight and the run:
//   node lib/bugs.mjs due --candidate <c> --built <iso> [--max <k>]   -> [{"ref","issue","stage","since","command"}]:
//      each work/FOUND.md ref whose issue is fix-merged or closed-completed since `since`, on a candidate
//      published at or after it, not rechecked for that move yet (work/found/rechecks.json); at most <k> (2)
//   node lib/bugs.mjs rechecked <ref> --build <c> --result <passed|failed|blocked>   -> its rechecks.json entry
// rechecks.json: {"<ref>": {"issue", "stage", "since", "build", "result", "utc"}}. Exit 2: usage.
import { mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { WORK, now, read, readJson, tableRows } from './util.mjs';

export const STAGES = ['open', 'assigned', 'fix-open', 'fix-merged', 'closed-completed', 'closed-not-planned', 'closed-duplicate'];
const EVENTS_MAX = 300;
const closed = (s) => String(s).startsWith('closed-');

// The stage of a found issue's GitHub fields (catalog.mjs → found): null when the listing did not answer, or
// when the pull requests that close an open issue are not known (no `closers`): its stage stays as it was.
export function stageOf(m) {
  if (!m || (m.state !== 'open' && m.state !== 'closed')) return null;
  if (m.state === 'closed') return m.state_reason === 'not_planned' ? 'closed-not-planned' : m.state_reason === 'duplicate' ? 'closed-duplicate' : 'closed-completed';
  if (!Array.isArray(m.closers)) return null;
  const prs = m.closers;
  if (prs.some((p) => p?.merged)) return 'fix-merged';
  if (prs.some((p) => p?.state === 'open')) return 'fix-open';
  return Array.isArray(m.assignees) && m.assignees.length ? 'assigned' : 'open';
}
// The pull request a stage names: the merged one for fix-merged, the open one for fix-open.
const prOf = (m, stage) => {
  const prs = Array.isArray(m?.closers) ? m.closers : [];
  const p = stage === 'fix-merged' ? prs.find((x) => x?.merged) : stage === 'fix-open' ? prs.find((x) => x?.state === 'open') : null;
  return Number.isInteger(p?.number) ? p.number : null;
};
// Does a move from one stage to the next tell people? Opened → assigned, a fix opened or merged, closed, reopened.
function tells(from, to) {
  if (!from || from === to) return false;
  if (closed(to)) return true;
  if (closed(from)) return true; // reopened
  return to === 'fix-merged' || to === 'fix-open' || (to === 'assigned' && from === 'open');
}
// The words of an event (simple and explaining): a short title and one sentence with what to do.
export function words(e) {
  const n = `#${e.issue}`, pr = e.pr ? ` #${e.pr}` : '';
  if (closed(e.from) && !closed(e.to)) return { title: `Bug issue ${n} is open again`, text: `Bug issue ${n} is open again. Its problem is not solved.` };
  switch (e.to) {
    case 'assigned': return { title: `Bug issue ${n} has an assignee`, text: `A person works on bug issue ${n} now.` };
    case 'fix-open': return { title: `A fix for bug issue ${n} is open`, text: `The pull request${pr} that fixes bug issue ${n} is open.` };
    case 'fix-merged': return { title: `The fix for bug issue ${n} is merged`, text: `The pull request${pr} that fixes bug issue ${n} is merged. Run its tests again on a build with the fix.` };
    case 'closed-completed': return { title: `Bug issue ${n} is closed`, text: `Bug issue ${n} is closed as completed. Run its tests again on a build with the fix.` };
    case 'closed-not-planned': return { title: `Bug issue ${n} is closed as not planned`, text: `Bug issue ${n} is closed as not planned. Nobody will fix it.` };
    case 'closed-duplicate': return { title: `Bug issue ${n} is closed as a duplicate`, text: `Bug issue ${n} is closed as a duplicate of another issue.` };
    default: return { title: `Bug issue ${n} changed`, text: `Bug issue ${n} changed.` };
  }
}
// The catalog build: the stages now of each found issue the listing answered for (`found` rows, one issue may
// have several, `itemOf(issue)` the problem's F-<k> or a test key), written to `file`; the new events back.
export function track(file, found, itemOf, now) {
  const kept = readJson(file);
  const stages = kept?.stages && typeof kept.stages === 'object' && !Array.isArray(kept.stages) ? { ...kept.stages } : {};
  const events = Array.isArray(kept?.events) ? kept.events.filter((e) => e && Number.isInteger(e.issue)) : [];
  const byIssue = new Map();
  for (const f of Array.isArray(found) ? found : []) if (Number.isInteger(f?.issue) && !byIssue.has(f.issue)) byIssue.set(f.issue, f);
  const added = []; let changed = !kept;
  for (const [n, m] of byIssue) {
    const to = stageOf(m);
    if (!to) continue;
    const had = stages[n] && typeof stages[n] === 'object' ? stages[n] : null;
    if (had?.stage === to) { if (typeof had.utc !== 'string') { stages[n] = { ...had, utc: now }; changed = true; } continue; }
    const seq = Number.isInteger(had?.seq) ? had.seq : 0;
    if (tells(had?.stage ?? null, to)) {
      const e = { issue: n, seq: seq + 1, from: had.stage, to, pr: prOf(m, to), item: itemOf(n) ?? null,
        utc: now, closed_utc: closed(to) && typeof m.closed_utc === 'string' ? m.closed_utc : null };
      added.push(e); events.push(e);
      stages[n] = { stage: to, seq: seq + 1, utc: now };
    } else stages[n] = { stage: to, seq, utc: now };
    changed = true;
  }
  if (changed) {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(`${file}.tmp`, JSON.stringify({ stages, events: events.slice(-EVENTS_MAX) })); renameSync(`${file}.tmp`, file);
  }
  return added;
}
// The server: the events since a time, each as a notification for every person (`mine`: it is everyone's).
export function bugNotes(file, since) {
  const kept = readJson(file);
  return (Array.isArray(kept?.events) ? kept.events : [])
    .filter((e) => e && Number.isInteger(e.issue) && Number.isInteger(e.seq) && STAGES.includes(e.to) && typeof e.utc === 'string' && e.utc >= since)
    .map((e) => ({ id: `bug:${e.issue}-${e.seq}`, utc: e.utc, kind: 'bug', mine: true, ...words(e), who: null,
      item: typeof e.item === 'string' ? e.item : null, issue: e.issue, stage: e.to, pr: Number.isInteger(e.pr) ? e.pr : null, ref: `#${e.issue}`,
      closed_utc: typeof e.closed_utc === 'string' ? e.closed_utc : null }));
}

// The recheck of a fix. FIXED: the stages after which the problem should be gone.
export const FIXED = ['fix-merged', 'closed-completed'];
// The words that run a ref again (docs/on-demand.md): a test, a design finding, a validation case, a property.
export function recheckCommand(ref) {
  if (/^(#\d{1,7}( (AC|IN|EX)-\d{1,3})?|S-\d{1,6}( AC-\d{1,3})?|P-[a-z0-9][a-z0-9-]{0,40}( AC-\d{1,3})?)$/.test(ref)) return `run ${ref}`;
  if (/^(D|VAL)-\d{1,6}$/.test(ref)) return `recheck ${ref}`;
  if (/^PROP-\d{1,4}$/.test(ref)) return `replay ${ref}`;
  return null;
}
// Each found ref with its issue and the move it waits on: [{ref, issue, stage, since}] (stage null: not fixed).
function fixedRefs(work) {
  const kept = readJson(join(work, 'catalog', 'bugs.json'));
  const stages = kept?.stages && typeof kept.stages === 'object' ? kept.stages : {};
  const events = Array.isArray(kept?.events) ? kept.events : [];
  const seen = new Set(); const out = [];
  for (const r of tableRows(read(join(work, 'FOUND.md')))) {
    const ref = r[0]; const n = Number(/^#(\d+)$/.exec(r[1] ?? '')?.[1]);
    if (!ref || !Number.isInteger(n) || seen.has(ref)) continue;
    seen.add(ref);
    const st = stages[n]; const stage = FIXED.includes(st?.stage) ? st.stage : null;
    const ev = events.filter((e) => e?.issue === n && e.to === stage).pop();
    const since = stage ? (typeof st.utc === 'string' ? st.utc : ev?.closed_utc ?? ev?.utc ?? null) : null;
    out.push({ ref, issue: n, stage, since });
  }
  return out;
}
export function dueRechecks(work, built, max = 2) {
  const done = readJson(join(work, 'found', 'rechecks.json')) ?? {};
  const t = Date.parse(built);
  if (!Number.isFinite(t)) return [];
  return fixedRefs(work).filter((f) => f.stage && Number.isFinite(Date.parse(f.since)) && Date.parse(f.since) <= t
    && done[f.ref]?.since !== f.since && recheckCommand(f.ref)).slice(0, max).map((f) => ({ ...f, command: recheckCommand(f.ref) }));
}
export function recordRecheck(work, ref, build, result, utc) {
  const f = fixedRefs(work).find((x) => x.ref === ref);
  if (!f?.stage) throw new Error(`${ref}: no found issue of it is fixed (work/FOUND.md, work/catalog/bugs.json)`);
  const file = join(work, 'found', 'rechecks.json');
  const all = readJson(file) ?? {};
  all[ref] = { issue: f.issue, stage: f.stage, since: f.since, build, result, utc };
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(`${file}.tmp`, JSON.stringify(all)); renameSync(`${file}.tmp`, file);
  return { ref, ...all[ref] };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const [cmd, ...rest] = process.argv.slice(2);
  const opt = (k) => { const i = rest.indexOf(`--${k}`); return i >= 0 ? rest[i + 1] : undefined; };
  const die = (m) => { process.stderr.write(`bugs.mjs: ${m}\n`); process.exit(2); };
  const build = opt('build') ?? opt('candidate');
  if (build !== undefined && !/^[A-Za-z0-9._+-]{1,80}$/.test(build)) die('the build is not a build id');
  if (cmd === 'due') {
    const max = Number(opt('max') ?? 2);
    if (!Number.isInteger(max) || max < 0) die('--max is a number');
    process.stdout.write(`${JSON.stringify(dueRechecks(WORK, opt('built') ?? '', max))}\n`);
  } else if (cmd === 'rechecked' && rest[0] && build && ['passed', 'failed', 'blocked'].includes(opt('result'))) {
    try { process.stdout.write(`${JSON.stringify(recordRecheck(WORK, rest[0], build, opt('result'), now()))}\n`); } catch (e) { die(e.message); }
  } else die('usage: bugs.mjs due --candidate <c> --built <iso> [--max <k>] | rechecked <ref> --build <c> --result <passed|failed|blocked>');
}
