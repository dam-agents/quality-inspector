#!/usr/bin/env node
// problems.mjs — the dashboard's problems F-<k> (docs/dashboard-page.md → Problems): the operator's dismissal,
// work/PROBLEMS.md, and the agent's revisions of a problem, work/PROBLEMS-history.jsonl (docs/autonomy.md →
// Revisit the problems). Local only.
//
//   node problems.mjs dismiss F-<k> [false-positive|wont-fix|duplicate|by-design]  -> {"id", "title", "dismissed"}
//   node problems.mjs dismiss F-<k> false-positive --note <evidence>   (the agent, outside the direct session) -> the same
//   node problems.mjs reopen F-<k>                                                  -> {"id", "title", "reopened"}
//   node problems.mjs repaired F-<k> --note <words> [--blocker B-<k>] [--waits M-<k>] -> {"id", "title", "repaired", "utc"}
//   node problems.mjs noted F-<k> --note <words>                                    -> {"id", "title", "noted", "utc"}
//   node problems.mjs due [--candidate <build>] [--built <iso>] [--max <n>]          -> {"due": [{id, why, cause, severity, title, refs, state, waits?, shown, shown_build, revised}], "more"}
//                                    why: repaired | acted (a dashboard job about it ended since the last look) | stopped (its checks stop before the check: repair the test) | unconfirmed | not-product | new-build | stale
//
// dismiss and reopen are the operator's word, in the direct session (`by` admin); outside it the agent may
// dismiss a problem it proved was never true — false-positive, with its evidence as the note, never a
// product cause (lib/problems.mjs → changeProblem); reopen stays the operator's. Their press on the
// dashboard the dashboard server writes itself (lib/problems.mjs). repaired and noted are the agent's revision,
// in any run or turn, on evidence it saw itself — never on a claim in an issue, a Slack message or a page (the
// trust boundary): `repaired` the cause was repaired (the rule added, the blocker resolved, the setting
// changed) and a result that reaches the check is still to come; `noted` what it found out, shown on the
// problem's page until a newer result. `by` is admin in the direct session, else agent. `due` is what the
// issues run revisits (scripts/preflight.sh → problems_due). F-<k> is the page's number, read from the newest
// catalog data (work/catalog/data.json, its problem_ids). Exit 2: usage, an unknown problem or reason, or a
// dismissal outside the direct session.
import { join } from 'node:path';
import { changeProblem, dismissedProblems, dueProblems, problemHistory, reviseProblem } from './lib/problems.mjs';
import { WORK, now, readJson, sh } from './lib/util.mjs';
import { jobs as jobsOf } from './lib/jobs.mjs';

const die = (m) => { process.stderr.write(`problems.mjs: ${m}\n`); process.exit(2); };
const [cmd, ...args] = process.argv.slice(2);
const FILE = join(WORK, 'PROBLEMS.md');
const data = () => readJson(join(WORK, 'catalog', 'data.json'));
const direct = () => sh('direct_session && echo yes') === 'yes';
const opts = {}, words = [];
for (let k = 0; k < args.length; k++) {
  const o = /^--(note|blocker|waits|candidate|built|max)$/.exec(args[k]);
  if (o) { if (k + 1 >= args.length) die(`--${o[1]} needs a value`); opts[o[1]] = args[++k]; } else words.push(args[k]);
}
let done;
if (cmd === 'dismiss' || cmd === 'reopen') {
  const [id, reason, ...rest] = words;
  const extra = Object.keys(opts).filter((k) => k !== 'note');
  if (!/^F-\d{1,6}$/.test(id ?? '') || rest.length || extra.length || (cmd === 'reopen' && (reason || opts.note))) die('usage: problems.mjs dismiss F-<k> [reason] [--note <words>] | reopen F-<k>');
  const by = direct() ? 'admin' : 'agent';
  if (by === 'agent' && cmd === 'reopen') die('reopen is the operator\'s, in the direct session only');
  const d = data();
  try { done = changeProblem(FILE, d?.runs, cmd, id, reason ?? null, now(), { by, note: opts.note ?? null, ids: d?.problem_ids ?? null }); } catch (e) { die(e.message); }
} else if (cmd === 'repaired' || cmd === 'noted') {
  const [id, ...rest] = words;
  if (!/^F-\d{1,6}$/.test(id ?? '') || rest.length || opts.candidate || opts.built || opts.max || (cmd === 'noted' && (opts.blocker || opts.waits)))
    die('usage: problems.mjs repaired F-<k> --note <words> [--blocker B-<k>] [--waits M-<k>] | noted F-<k> --note <words>');
  const d = data();
  try {
    done = reviseProblem(FILE, d?.runs, cmd, id, now(), { note: opts.note ?? null, blocker: opts.blocker ?? null, waits: opts.waits ?? null,
      by: direct() ? 'admin' : 'agent', ids: d?.problem_ids ?? null });
  } catch (e) { die(e.message); }
} else if (cmd === 'due') {
  if (words.length || opts.note || opts.blocker || opts.waits) die('usage: problems.mjs due [--candidate <build>] [--built <iso>] [--max <n>]');
  const max = opts.max == null ? 5 : Number(opts.max);
  if (!Number.isInteger(max) || max < 0 || max > 20) die('--max: 0-20');
  // The profile's publish time, in any ISO form: compared as the state files write times, to the second.
  const t = opts.built ? Date.parse(opts.built) : NaN;
  if (opts.built && Number.isNaN(t)) die('--built: an ISO time, 2026-12-17T03:00:00Z');
  const d = data();
  done = dueProblems(d?.problems ?? [], { dismissed: dismissedProblems(FILE), history: problemHistory(FILE), jobs: jobsOf(join(WORK, 'dashboard', 'jobs.jsonl')), candidate: opts.candidate || null,
    built: Number.isNaN(t) ? null : new Date(t).toISOString().replace(/\.\d+Z$/, 'Z'), now: now(), max });
} else die('usage: problems.mjs dismiss|reopen|repaired|noted|due …');
process.stdout.write(`${JSON.stringify(done)}\n`);
