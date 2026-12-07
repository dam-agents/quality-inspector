// jobs.mjs (lib) — the dashboard's jobs J-<n>: work a person gave Quality Inspector with a press of the
// page (docs/dashboard-page.md → Commands). One file, work/dashboard/jobs.jsonl, append only:
//   {"id":"J-<n>","utc","event":"queued","command","label","item","note","role","platform","email"}  the server
//   {"id":"J-<n>","utc","event":"started"|"done"|"failed","text"?,"session"?}                jobs.mjs (the agent);
//                                      `session` on started: the session that does it (CLAUDE_CODE_SESSION_ID)
//   {"id":"J-<n>","utc","event":"pinged","via":"page"|"run"}  its ping sent again: by the page's Send again
//                                      (the server), or handed to a fresh session by a run (jobs.mjs)
// A job's state is its last event but `pinged`, which changes no state. The server writes a job only for a role that may give its command
// (lib/people.mjs); the agent starts it only when that is still so.
import { appendFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { read } from './util.mjs';

export const JOB_RE = /^J-\d{1,6}$/;
export const STATES = { queued: 'Waiting', started: 'Working', done: 'Done', failed: 'Did not work' };
const rowsOf = (file) => (read(file) ?? '').split('\n').filter(Boolean).map((l) => { try { return JSON.parse(l); } catch { return null; } })
  .filter((r) => r && JOB_RE.test(r.id ?? '') && ['queued', 'started', 'done', 'failed', 'pinged'].includes(r.event));
const append = (file, row) => { mkdirSync(dirname(file), { recursive: true }); appendFileSync(file, `${JSON.stringify(row)}\n`, { mode: 0o600 }); };

// [{id, utc, command, label, item, note, role, platform, email, state, started, session, finished, text, pinged, handoffs}],
// oldest first. `pinged`: the last time its ping went again; `handoffs`: how many times a run handed it on;
// `session`: the one that started it, or null.
export function jobs(file) {
  const m = new Map();
  for (const r of rowsOf(file)) {
    if (r.event === 'queued') { if (!m.has(r.id)) m.set(r.id, { id: r.id, utc: r.utc, command: r.command, label: r.label ?? null, item: r.item ?? null, note: r.note ?? null, role: r.role, platform: r.platform, email: r.email ?? null, state: 'queued', started: null, session: null, finished: null, text: null, pinged: null, handoffs: 0 }); continue; }
    const j = m.get(r.id); if (!j) continue;
    if (r.event === 'pinged') { j.pinged = r.utc; if (r.via === 'run') j.handoffs += 1; continue; }
    j.state = r.event;
    if (r.event === 'started') { j.started = r.utc; j.session = typeof r.session === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(r.session) ? r.session : null; } else { j.finished = r.utc; j.text = typeof r.text === 'string' ? r.text.slice(0, 2000) : null; }
  }
  return [...m.values()];
}
export function queue(file, { command, label, item, note, role, platform, email }, now) {
  const id = `J-${jobs(file).length + 1}`;
  append(file, { id, utc: now, event: 'queued', command, label: label ?? null, item: item ?? null, ...(note ? { note } : {}), role, platform, email: email ?? null });
  return id;
}
// The agent's step of a job: started (from queued), done (from started), failed (from queued or started).
// `session`: the session that starts it, kept on `started` only.
export function step(file, id, event, text, now, session = null) {
  const j = jobs(file).find((x) => x.id === id);
  if (!j) throw new Error(`no job ${id}`);
  const from = { started: ['queued'], done: ['started'], failed: ['queued', 'started'] }[event];
  if (!from) throw new Error(`no step ${event}`);
  if (!from.includes(j.state)) throw new Error(`${id} is ${j.state}, not ${from.join(' or ')}`);
  append(file, { id, utc: now, event, ...(text ? { text: String(text).slice(0, 2000) } : {}),
    ...(event === 'started' && session ? { session } : {}) });
  return { id, state: event };
}
// The ping of a job that still waits went again: `via` page (Send again) or run (a run handed it on).
export function ping(file, id, via, now) {
  const j = jobs(file).find((x) => x.id === id);
  if (!j) throw new Error(`no job ${id}`);
  if (j.state !== 'queued') throw new Error(`${id} is ${j.state}, not queued`);
  if (!['page', 'run'].includes(via)) throw new Error(`no via ${via}`);
  append(file, { id, utc: now, event: 'pinged', via });
  return { id, state: j.state, pinged: now };
}
// When its ping last went: the press, or the newest Send again or handoff.
export const lastSent = (j) => (j.pinged && j.pinged > j.utc ? j.pinged : j.utc);
// Minutes since its ping last went.
export const waitedMin = (j, nowMs) => Math.max(0, Math.floor((nowMs - Date.parse(lastSent(j))) / 60000));
