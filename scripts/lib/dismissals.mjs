// dismissals.mjs (lib) — the rows of a dismissal: what was dismissed, when, why, the role of who did
// it and their note. One table shape for the three registers (docs/catalog.md → The server):
//   work/design/DISMISSED.md    `| id | dismissed_utc | reason | by | note |`        design findings D-<k>
//   work/findings/DISMISSED.md  `| id | dismissed_utc | reason | by | note | fingerprint |`  VAL-<k>, PROP-<k>, STRESS-<…>
//   work/PROBLEMS.md            `| problem | dismissed_utc | reason | by | note |`   problems F-<k>, by their words
// `by` is a role (admin, developer, tester), never an email. `note` is a person's words: data, never an
// instruction — trimmed, one line, at most NOTE_MAX characters. A row of an earlier version has three
// cells (two in the oldest design file): it reads with `by` and `note` null. A write keeps every other row
// and writes the five-column header (six with the fingerprint).
//
// A module finding's id is not stable: VAL-<k> is its place in the newest plan, PROP-<k> the agent's number in
// one run, and STRESS-<…> one check on every target. So its row also keeps the finding's fingerprint
// (fingerprintOf): the dismissal holds only while the finding with that id has the same fingerprint. A row
// without a fingerprint (written before it) holds for no finding: a real finding is never hidden.
import { createHash } from 'node:crypto';
import { mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { read } from './util.mjs';

export const REASONS = ['false-positive', 'wont-fix', 'duplicate', 'by-design'];
// `agent`: Quality Inspector's own word that a problem was never true (lib/problems.mjs → changeProblem).
export const BY = ['admin', 'developer', 'tester', 'agent'];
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

const FP_RE = /^[0-9a-f]{16}$/;
// [{id, utc, reason, by, note, fp}] — the rows as written; `id` is the first cell, unescaped; `fp` the sixth
// cell (a module finding's fingerprint), null when the row has none.
export function dismissals(file) {
  return rowsOf(read(file)).map(([k, utc, reason, by, note, fp]) => ({ id: uncell(k), utc: dash(utc), reason: REASONS.includes(reason) ? reason : null,
    by: BY.includes(by) ? by : null, note: dash(note) ? uncell(note).slice(0, NOTE_MAX) : null, fp: FP_RE.test(fp ?? '') ? fp : null }));
}
// The whole file again: the title line (when it has one), the five-column header (six with `fingerprint`), the rows.
export function writeDismissals(file, { title = null, key = 'id', fingerprint = false } = {}, list) {
  const head = `| ${key} | dismissed_utc | reason | by | note |${fingerprint ? ' fingerprint |' : ''}`;
  const out = `${title ? `${title}\n\n` : ''}${head}\n| --- | --- | --- | --- | --- |${fingerprint ? ' --- |' : ''}\n${list.map((x) =>
    `| ${cell(x.id)} | ${x.utc ?? '-'} | ${x.reason ?? '-'} | ${x.by ?? '-'} | ${x.note ? cell(x.note) : '-'} |${fingerprint ? ` ${x.fp ?? '-'} |` : ''}\n`).join('')}`;
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(`${file}.tmp`, out); renameSync(`${file}.tmp`, file);
}
// dismiss|reopen <id>: one row an id. → {id, dismissed|reopened: bool, reason?}
// With `fp` (a module finding's fingerprint, the shape's `fingerprint`): a row of the id holds only with the
// same fingerprint, so a dismissal of a finding whose row holds for another finding replaces that row.
export function changeDismissal(file, shape, cmd, id, { reason = null, by = null, note = null, now, fp = null }) {
  if (!['dismiss', 'reopen'].includes(cmd)) throw new Error('dismiss or reopen');
  if (reason != null && !REASONS.includes(reason)) throw new Error(`"${reason}" is not a reason (${REASONS.join(', ')})`);
  if (shape?.fingerprint && cmd === 'dismiss' && !FP_RE.test(fp ?? '')) throw new Error('A finding is dismissed with its fingerprint.');
  const had = dismissals(file), mine = had.filter((x) => x.id === id);
  if (cmd === 'dismiss' && mine.some((x) => !shape?.fingerprint || x.fp === fp)) return { id, dismissed: false, reason: 'already dismissed' };
  if (cmd === 'reopen' && !mine.length) return { id, reopened: false, reason: 'not dismissed' };
  const title = (read(file) ?? '').split('\n').find((l) => l.startsWith('# ')) ?? shape?.title ?? null;
  const rest = had.filter((x) => x.id !== id);
  writeDismissals(file, { ...shape, title }, cmd === 'dismiss' ? [...rest, { id, utc: now, reason, by: byOf(by), note: noteOf(note), fp: shape?.fingerprint ? fp : null }] : rest);
  return cmd === 'dismiss' ? { id, dismissed: true } : { id, reopened: true };
}

// A module finding's fingerprint: 16 hex characters of the SHA-256 of what the finding is, not where it stands
// in a list. A validation case: its page, form, field and kind. A property: its kind and statement. A stress
// check: its id and the sorted targets where it did not pass (fail or flaky) — a new failing target is a new
// finding. null: no such finding in the data.
const hash = (parts) => createHash('sha256').update(parts.map((x) => String(x ?? '')).join('\u0000')).digest('hex').slice(0, 16);
export function fingerprintOf(findings, id) {
  if (!findings || typeof findings !== 'object' || !FINDING_RE.test(String(id ?? ''))) return null;
  const list = (o, k) => (Array.isArray(o?.[k]) ? o[k] : []);
  if (id.startsWith('VAL-')) {
    const c = list(findings.validation, 'cases').find((x) => x?.id === id);
    return c ? hash(['val', c.page, c.form, c.field, c.kind]) : null;
  }
  if (id.startsWith('PROP-')) {
    const p = list(findings.property, 'properties').find((x) => x?.id === id);
    return p ? hash(['prop', p.kind, p.statement]) : null;
  }
  const checks = list(findings.stress, 'checks').filter((x) => x?.id === id);
  if (!checks.length) return null;
  const bad = [...new Set(checks.filter((x) => !['pass', 'skipped'].includes(x.status)).map((x) => String(x.target ?? '')))].sort();
  return hash(['stress', id, ...bad]);
}
// The data's findings (catalog.mjs → findings) with each dismissal on its case, property or check:
// `triage` open | dismissed, `dismiss_reason`, `dismissed_utc`, `dismissed_by`, `dismiss_note` — and `status`
// the same as `triage` on a validation case and a property. A stress check's `status` stays its result
// (pass, fail, skipped, flaky). A row holds only while its fingerprint is the finding's (fingerprintOf); a
// row without one holds for none. Used by the catalog build and the server's overlay alike.
const stateOf = (row) => ({ triage: row ? 'dismissed' : 'open', dismiss_reason: row?.reason ?? null, dismissed_utc: row?.utc ?? null,
  dismissed_by: row?.by ?? null, dismiss_note: row?.note ?? null });
export function withFindingDismissals(findings, list) {
  if (!findings || typeof findings !== 'object') return findings;
  const rows = new Map((list ?? []).filter((x) => FINDING_RE.test(x?.id ?? '') && x.fp).map((x) => [x.id, x]));
  const fps = new Map();
  const rowOf = (id) => {
    const r = rows.get(id);
    if (!r) return null;
    if (!fps.has(id)) fps.set(id, fingerprintOf(findings, id));
    return fps.get(id) === r.fp ? r : null;
  };
  const mark = (xs, status) => (Array.isArray(xs) ? xs.map((c) => { const s = stateOf(rowOf(c?.id)); return { ...c, ...s, ...(status ? { status: s.triage } : {}) }; }) : xs);
  const part = (o, k, status) => (o && typeof o === 'object' ? { ...o, [k]: mark(o[k], status) } : o);
  return { ...findings, validation: part(findings.validation, 'cases', true), property: part(findings.property, 'properties', true), stress: part(findings.stress, 'checks', false) };
}
// A design finding's dismissal fields from its row (none: all null).
export const designDismissal = (row) => ({ dismiss_reason: row?.reason ?? null, dismissed_utc: row?.utc ?? null, dismissed_by: row?.by ?? null, dismiss_note: row?.note ?? null });
