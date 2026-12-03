// problems.mjs (lib) — the dashboard's problems F-<k>, their numbers, and the one writer of their dismissals,
// work/PROBLEMS.md `| problem | dismissed_utc | reason | by | note |` (docs/dashboard-page.md → Problems;
// the rows' shape: lib/dismissals.mjs). scripts/problems.mjs calls it in the operator's direct session; the
// dashboard server for a press on the page (docs/modules.md → Control).
//
// A problem is one by its words: its title and where it is (its key, `<title>|<where>`). The catalog build
// numbers them (numberProblems): a key keeps the number it got first, work/catalog/problem-ids.json; a new
// key gets the highest number given + 1, new keys in the order a run found each first. The data carries the
// numbers (`problem_ids`); the server and the page read them from there, so F-<k> in a command names the
// problem the page showed. Without the file (an earlier version), the first build numbers by first-seen
// order over the runs kept, as the page did: no number changes on the upgrade. The row keeps the problem's
// words, not its number.
import { existsSync, mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { REASONS, changeDismissal, dismissals } from './dismissals.mjs';
import { readJson } from './util.mjs';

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
// [{id: "F-<k>", key: "<title>|<where>", title, about}] — the problems of the runs, oldest first. `ids`
// ({key: "F-<k>"}, the data's problem_ids) gives a known key its number; a key it lacks gets the highest + 1.
// Without `ids`: first-seen order.
export function problemIds(runs, ids = null) {
  const keys = new Map();
  for (const r of ordered(runs)) {
    const found = [...(r.analysis?.problems || []), ...(r.failure ? [{ title: 'The product could not start', where: null }] : [])];
    for (const p of found) {
      const k = `${p.title}|${p.where || ''}`;
      const had = keys.get(k) ?? keys.set(k, { title: p.title, about: new Set() }).get(k);
      for (const a of Array.isArray(p.about) ? p.about : []) had.about.add(a);
    }
  }
  const map = known(ids);
  const taken = map ? Object.values(map).filter((v) => F_RE.test(String(v))).map((v) => +v.slice(2)) : [];
  let next = Math.max(0, ...taken) + 1;
  return [...keys].map(([key, { title, about }], n) => ({
    id: !map ? `F-${n + 1}` : Object.hasOwn(map, key) && F_RE.test(String(map[key])) ? map[key] : `F-${next++}`, key, title, about: [...about] }));
}
// The catalog build's numbering: the numbers of work/catalog/problem-ids.json ({"ids": {key: "F-<k>"}}),
// a new key added with the next one; the file written again when a key was added. → {key: "F-<k>"} of the runs.
export function numberProblems(runs, file) {
  const kept = readJson(file);
  const ids = known(kept?.ids) ? { ...kept.ids } : {};
  const list = problemIds(runs, ids);
  let added = false;
  for (const p of list) if (!Object.hasOwn(ids, p.key)) { ids[p.key] = p.id; added = true; }
  if (added || !existsSync(file)) {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(`${file}.tmp`, JSON.stringify({ ids })); renameSync(`${file}.tmp`, file);
  }
  return Object.fromEntries(list.map((p) => [p.key, p.id]));
}
// [{key, utc, reason, by, note}] — the dismissed problems.
export function dismissedProblems(file) {
  return dismissals(file).map(({ id, utc, reason, by, note }) => ({ key: id, utc, reason, by, note }));
}
// dismiss|reopen F-<k> [reason]: by the runs of the catalog data and its numbers (`ids`: the data's
// problem_ids). `by` the presser's role, `note` their words (lib/dismissals.mjs). Returns what it did.
export function changeProblem(file, runs, cmd, id, reason, now, { by = null, note = null, ids = null } = {}) {
  if (!['dismiss', 'reopen'].includes(cmd)) throw new Error('dismiss or reopen');
  if (reason != null && !REASONS.includes(reason)) throw new Error(`"${reason}" is not a reason (${REASONS.join(', ')})`);
  const p = problemIds(runs, ids).find((x) => x.id === id);
  if (!p) throw new Error(`${id} is not a problem the page shows`);
  const done = changeDismissal(file, SHAPE, cmd, p.key, { reason, by, note, now });
  const { id: _key, ...rest } = done;
  return { id, title: p.title, ...rest };
}
export { ordered as orderedRuns };
