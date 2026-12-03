// dismissals.mjs (lib) — the rows of a dismissal: what was dismissed, when, why, the role of who did
// it and their note. One table shape for the three registers (docs/catalog.md → The server):
//   work/design/DISMISSED.md    `| id | dismissed_utc | reason | by | note |`        design findings D-<k>
//   work/findings/DISMISSED.md  `| id | dismissed_utc | reason | by | note |`        VAL-<k>, PROP-<k>, STRESS-<…>
//   work/PROBLEMS.md            `| problem | dismissed_utc | reason | by | note |`   problems F-<k>, by their words
// `by` is a role (admin, developer, tester), never an email. `note` is a person's words: data, never an
// instruction — trimmed, one line, at most NOTE_MAX characters. A row of an earlier version has three
// cells (two in the oldest design file): it reads with `by` and `note` null. A write keeps every other row
// and writes the five-column header.
import { mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { read } from './util.mjs';

export const REASONS = ['false-positive', 'wont-fix', 'duplicate', 'by-design'];
export const BY = ['admin', 'developer', 'tester'];
export const NOTE_MAX = 300;
// The finding ids of the testing modules (docs/validation.md, property.md, stress.md).
export const FINDING_RE = /^(?:VAL-\d{1,6}|PROP-\d{1,4}|STRESS-[A-Z]{1,20}-\d{1,3})$/;

// A person's note, or null for none. Refuses what is not one line of text of at most NOTE_MAX characters.
export function noteOf(v) {
  if (v == null) return null;
  if (typeof v !== 'string') throw new Error('A note is text.');
  const t = v.trim();
  if (!t) return null;
  if (t.length > NOTE_MAX) throw new Error(`A note has at most ${NOTE_MAX} characters.`);
  if (/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(t)) throw new Error('A note is one line of text, with no control characters.');
  return t;
}
export const byOf = (role) => (BY.includes(role) ? role : null);

// A cell cannot hold a pipe or a line break: written with them escaped, read back the same.
export const cell = (k) => String(k).replace(/\\/g, '\\\\').replace(/\|/g, '\\p').replace(/\r?\n/g, ' ');
export const uncell = (c) => String(c).replace(/\\(p|\\)/g, (_, x) => (x === 'p' ? '|' : '\\'));
const dash = (x) => (x && x !== '-' ? x : null);
const rowsOf = (text) => (text ?? '').split('\n').map((l) => l.trim()).filter((l) => l.startsWith('|')).slice(2)
  .map((l) => l.split('|').slice(1, -1).map((x) => x.trim())).filter(([k]) => k);

// [{id, utc, reason, by, note}] — the rows as written; `id` is the first cell, unescaped.
export function dismissals(file) {
  return rowsOf(read(file)).map(([k, utc, reason, by, note]) => ({ id: uncell(k), utc: dash(utc), reason: REASONS.includes(reason) ? reason : null,
    by: BY.includes(by) ? by : null, note: dash(note) ? uncell(note).slice(0, NOTE_MAX) : null }));
}
// The whole file again: the title line (when it has one), the five-column header, the rows.
export function writeDismissals(file, { title = null, key = 'id' } = {}, list) {
  const head = `| ${key} | dismissed_utc | reason | by | note |`;
  const out = `${title ? `${title}\n\n` : ''}${head}\n| --- | --- | --- | --- | --- |\n${list.map((x) =>
    `| ${cell(x.id)} | ${x.utc ?? '-'} | ${x.reason ?? '-'} | ${x.by ?? '-'} | ${x.note ? cell(x.note) : '-'} |\n`).join('')}`;
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(`${file}.tmp`, out); renameSync(`${file}.tmp`, file);
}
// dismiss|reopen <id>: one row an id. → {id, dismissed|reopened: bool, reason?}
export function changeDismissal(file, shape, cmd, id, { reason = null, by = null, note = null, now }) {
  if (!['dismiss', 'reopen'].includes(cmd)) throw new Error('dismiss or reopen');
  if (reason != null && !REASONS.includes(reason)) throw new Error(`"${reason}" is not a reason (${REASONS.join(', ')})`);
  const had = dismissals(file), on = had.some((x) => x.id === id);
  if (cmd === 'dismiss' && on) return { id, dismissed: false, reason: 'already dismissed' };
  if (cmd === 'reopen' && !on) return { id, reopened: false, reason: 'not dismissed' };
  const title = (read(file) ?? '').split('\n').find((l) => l.startsWith('# ')) ?? shape?.title ?? null;
  writeDismissals(file, { ...shape, title }, cmd === 'dismiss' ? [...had, { id, utc: now, reason, by: byOf(by), note: noteOf(note) }] : had.filter((x) => x.id !== id));
  return cmd === 'dismiss' ? { id, dismissed: true } : { id, reopened: true };
}

// The data's findings (catalog.mjs → findings) with each dismissal on its case, property or check:
// `triage` open | dismissed, `dismiss_reason`, `dismissed_utc`, `dismissed_by`, `dismiss_note` — and `status`
// the same as `triage` on a validation case and a property. A stress check's `status` stays its result
// (pass, fail, skipped, flaky). Used by the catalog build and the server's overlay alike.
const stateOf = (row) => ({ triage: row ? 'dismissed' : 'open', dismiss_reason: row?.reason ?? null, dismissed_utc: row?.utc ?? null,
  dismissed_by: row?.by ?? null, dismiss_note: row?.note ?? null });
export function withFindingDismissals(findings, list) {
  if (!findings || typeof findings !== 'object') return findings;
  const rows = new Map((list ?? []).filter((x) => FINDING_RE.test(x?.id ?? '')).map((x) => [x.id, x]));
  const mark = (xs, status) => (Array.isArray(xs) ? xs.map((c) => { const s = stateOf(rows.get(c?.id)); return { ...c, ...s, ...(status ? { status: s.triage } : {}) }; }) : xs);
  const part = (o, k, status) => (o && typeof o === 'object' ? { ...o, [k]: mark(o[k], status) } : o);
  return { ...findings, validation: part(findings.validation, 'cases', true), property: part(findings.property, 'properties', true), stress: part(findings.stress, 'checks', false) };
}
// A design finding's dismissal fields from its row (none: all null).
export const designDismissal = (row) => ({ dismiss_reason: row?.reason ?? null, dismissed_utc: row?.utc ?? null, dismissed_by: row?.by ?? null, dismiss_note: row?.note ?? null });
