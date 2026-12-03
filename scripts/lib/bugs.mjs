// bugs.mjs (lib) — what became of a bug issue (a found issue, work/FOUND.md) between two builds of the
// catalog: its stage, and one event when it moves (docs/catalog.md → Bug issues that move). The catalog build
// (catalog.mjs) writes work/catalog/bugs.json from the found issues listing; the dashboard server reads its
// events into the notifications of every person (server.mjs → notifications). Local only; never a write to GitHub.
//
// bugs.json: {"stages": {"<n>": {"stage", "seq"}}, "events": [{"issue", "seq", "from", "to", "pr", "item", "utc", "closed_utc"}]}
// The first stage seen of an issue is no event (no flood on the upgrade); a stage the listing did not answer
// for is not changed. EVENTS_MAX newest events are kept. An event's `utc` is the build that saw the move, so
// it is newer than what a person saw before (the server's unread mark); `closed_utc` is GitHub's close time
// of a close (null for other moves), for display only.
import { mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { readJson } from './util.mjs';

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
// The words of an event (ASD-STE100): a short title and one sentence with what to do.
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
    if (had?.stage === to) continue;
    const seq = Number.isInteger(had?.seq) ? had.seq : 0;
    if (tells(had?.stage ?? null, to)) {
      const e = { issue: n, seq: seq + 1, from: had.stage, to, pr: prOf(m, to), item: itemOf(n) ?? null,
        utc: now, closed_utc: closed(to) && typeof m.closed_utc === 'string' ? m.closed_utc : null };
      added.push(e); events.push(e);
      stages[n] = { stage: to, seq: seq + 1 };
    } else stages[n] = { stage: to, seq };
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
