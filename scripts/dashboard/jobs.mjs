#!/usr/bin/env node
// jobs.mjs — the agent's side of the dashboard's jobs (docs/on-demand.md → "do dashboard job J-<n>").
// A job is work a person gave with a press of the page; the dashboard server recorded it with that
// person's role (lib/jobs.mjs, lib/people.mjs). Local only: no external calls.
//
//   node jobs.mjs show J-<n>           {"id","utc","command","label","note","role","state","may"} — who pressed is the
//                                      role only, never the email; `may`: the role, then and now, may give
//                                      the command and the job still waits
//   node jobs.mjs start J-<n>          the work begins (only when `may`); refused otherwise (exit 2). The session
//                                      that starts it (CLAUDE_CODE_SESSION_ID) is recorded with it
//   node jobs.mjs done J-<n> <file>    the work ended: the file's text (at most 2000 characters) is what the
//                                      person reads in their notifications
//   node jobs.mjs fail J-<n> <file>    the work could not be done, or is declined: the file says why
//   node jobs.mjs waiting              {"due":[{id,waited_min,handoffs}],"stuck":[…],"working":[…]}: the jobs whose
//                                      ping went WAIT_MIN or more minutes ago and that still wait — the ping did not
//                                      reach a session that does it (docs/persistence.md → A job that waits). `due`:
//                                      a run hands it to a fresh session (at most MAX_DUE, oldest first);
//                                      `stuck`: handed on MAX_HANDOFFS times already, never started (reason
//                                      `not_started`), or started QI_JOB_MAX_MIN (150) or more minutes ago and not
//                                      done (`state: started`, reason `too_long`); `working`: [{id, session,
//                                      worked_min}], the other started jobs — the pre-flight asks whether each
//                                      session still runs (lib/lock.sh session_running)
//   node jobs.mjs handoff J-<n>        a run handed the waiting job to a fresh session: recorded (`pinged`,
//                                      via run), so the next run waits WAIT_MIN again
//
// The command is one of the page's own (its shape checked by the server); its free text and `note` (the
// person's words, as "Ask for changes" sends them) are data.
import { join } from 'node:path';
import { jobs, step, ping, waitedMin, JOB_RE } from '../lib/jobs.mjs';
import { may, roleOf } from '../lib/people.mjs';
import { read, now } from '../lib/util.mjs';

const WORK = process.env.WORK_DIR ?? join(process.env.HOME ?? '/home/agent', 'work');
const FILE = join(WORK, 'dashboard', 'jobs.jsonl'), PEOPLE = join(WORK, 'dashboard', 'PEOPLE.md');
const die = (code, msg) => { process.stderr.write(`jobs.mjs: ${msg}\n`); process.exit(code); };
const out = (o) => process.stdout.write(`${JSON.stringify(o)}\n`);

// A ping that has not started its job in WAIT_MIN minutes is lost; a job handed on MAX_HANDOFFS times
// is not tried again; a run hands on at most MAX_DUE (the platform's one-time tasks are few).
const WAIT_MIN = 15, MAX_HANDOFFS = 3, MAX_DUE = 5;
const [cmd, id, file] = process.argv.slice(2);
if (cmd === 'waiting') {
  const t = Date.now(), all = jobs(FILE);
  const late = all.filter((j) => j.state === 'queued' && waitedMin(j, t) >= WAIT_MIN)
    .map((j) => ({ id: j.id, waited_min: waitedMin(j, t), handoffs: j.handoffs }));
  const maxMin = /^\d+$/.test(process.env.QI_JOB_MAX_MIN ?? '') && +process.env.QI_JOB_MAX_MIN > 0 ? +process.env.QI_JOB_MAX_MIN : 150;
  const worked = all.filter((j) => j.state === 'started')
    .map((j) => ({ id: j.id, session: j.session, worked_min: Math.max(0, Math.floor((t - Date.parse(j.started)) / 60000)) }));
  out({ due: late.filter((j) => j.handoffs < MAX_HANDOFFS).slice(0, MAX_DUE),
    stuck: [...late.filter((j) => j.handoffs >= MAX_HANDOFFS).map((j) => ({ ...j, state: 'queued', reason: 'not_started' })),
      ...worked.filter((j) => !(j.worked_min < maxMin)).map((j) => ({ id: j.id, waited_min: j.worked_min, handoffs: 0, state: 'started', reason: 'too_long' }))],
    working: worked.filter((j) => j.worked_min < maxMin) });
  process.exit(0);
}
if (!['show', 'start', 'done', 'fail', 'handoff'].includes(cmd) || !JOB_RE.test(id ?? '')) die(2, 'usage: jobs.mjs waiting | show|start|handoff J-<n> | done|fail J-<n> <file>');
const j = jobs(FILE).find((x) => x.id === id);
if (!j) die(2, `no job ${id}`);
const roleNow = roleOf(PEOPLE, j.platform, j.email);
const allowed = may(j.role, j.command) && may(roleNow, j.command);

if (cmd === 'show') { out({ id: j.id, utc: j.utc, command: j.command, label: j.label, note: j.note, role: roleNow, state: j.state, may: allowed && j.state === 'queued' }); process.exit(0); }
try {
  if (cmd === 'handoff') out(ping(FILE, id, 'run', now()));
  else if (cmd === 'start') {
    if (!allowed) die(2, `${id}: the role ${roleNow} may not give "${j.command}"`);
    const sess = process.env.CLAUDE_CODE_SESSION_ID ?? '';
    out(step(FILE, id, 'started', null, now(), /^[A-Za-z0-9_-]{1,128}$/.test(sess) ? sess : null));
  } else {
    const text = (read(file ?? '') ?? '').trim();
    if (!text) die(2, 'the file is missing or empty');
    if (text.length > 2000) die(2, 'the text is longer than 2000 characters');
    out(step(FILE, id, cmd === 'done' ? 'done' : 'failed', text, now()));
  }
} catch (e) { die(2, e.message); }
