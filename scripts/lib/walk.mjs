// walk.mjs — one test case, several checks (docs/test-authoring.md → One walk, several checks).
// A test case is one `test()` of the suite: one walk through the product. It checks one or more
// criteria on that walk — a `criterion('<id>', …)` block each, tagged `<id>` in lower case, with the
// still `<id>: …` taken right before its block. This file reads a report.json result back as its checks:
//
//   checksOf(result) -> [{ id, at, status }]   in the order of the walk
//     id      AC-k, IN-k or EX-k, from the result's tags (ac-k, in-k, ex-k)
//     at      the 0-based step of the check's still, null when the test took none
//     status  'passed' before the check that stopped the walk, that check the result's status
//             ('failed' or 'timed-out'), 'not-reached' after it. A walk that stopped before its
//             first check reaches none of them. A passed walk keeps the result's own status.
//
// The check that stopped the walk: the one whose still `<id>: the failing check` the run took
// (lib/criterion.ts takes it on every failure inside a block). Without that still (a run of an older
// criterion.ts, a check whose screenshot failed) the failed step decides: a check step (`expect…`,
// `agent.assert`) stopped the last check whose still came at or before it; any other step (an action,
// a page open) failed on the way between two checks, so the checks before it passed and none stopped —
// a passed check is never reported failed for a step that is not its own. A check before it passed only
// when a check step ran after its still: a still of the check taken before its block, with no check
// step after it, is not reached — a block that did not run never reads passed. A test of one check that
// took no still keeps the result's own status unless an action failed (then it was not reached), or
// its file takes the still of that check (`stills`, from stillsOf): then the walk stopped before the
// still, so before the check — a wait or an `expect` of the walk on the way is not the check.
// Pure: no file access, so the catalog, the reports and the reruns read a walk the same way; the
// callers give the test file's `stills` (fileOfResult, stillsOf). Its limit: the file as it is now,
// not as it was at the run — a still added since makes an older run of one check read as not reached.

const TAG = /^(ac|in|ex)-(\d+)$/;
const STILL = /^((?:AC|IN|EX)-\d+):/;
const STOPPED = /^((?:AC|IN|EX)-\d+): the failing check\b/;
const CHECK = /^(expect\b|agent\.assert$)/; // the steps of a check: e2e's `expect` (and `expect.soft`, …), the judged Then

// The ids whose still a test file takes: `app.screenshot('<id>: …')`, before the check's block.
export const stillsOf = (src) => new Set([...String(src ?? '').matchAll(/\bapp\.screenshot\(\s*[`'"]((?:AC|IN|EX)-\d+):/g)].map((m) => m[1]));
// A result's test file: the report's own (`file`, `source.file`), else from its tags: `tests/<stem>.e2e.ts`
// (an exploration's tag `<stem>-ex`, the same file).
const STEM = /^(issue-\d+|scenario-\d+|profile-[a-z0-9][a-z0-9-]*?)(?:-ex)?$/;
const OWN = /(?:^|\/)(tests\/[A-Za-z0-9._-]+\.e2e\.ts)$/;
export const fileOfResult = (result) => {
  const own = OWN.exec(String(result?.file ?? result?.source?.file ?? ''));
  if (own) return own[1];
  const m = (result?.tags ?? []).map((t) => STEM.exec(String(t))).find(Boolean); return m ? `tests/${m[1]}.e2e.ts` : null; };

export const idsOf = (result) => [...new Set((result?.tags ?? []).map((t) => TAG.exec(String(t))).filter(Boolean).map((m) => `${m[1].toUpperCase()}-${m[2]}`))];

export function checksOf(result, { stills = null } = {}) {
  const ids = idsOf(result);
  const steps = result?.attempts?.at(-1)?.steps ?? [];
  const at = new Map();
  steps.forEach((s, n) => { const m = s?.api === 'app.screenshot' ? STILL.exec(String(s.label ?? '')) : null; if (m && ids.includes(m[1]) && !at.has(m[1])) at.set(m[1], n); });
  const pos = (id) => (at.has(id) ? at.get(id) : Infinity);
  const order = ids.slice().sort((a, b) => pos(a) - pos(b));
  const st = result?.status ?? null;
  const one = (id, status) => ({ id, at: at.get(id) ?? null, status });
  if (!['failed', 'timed-out'].includes(st)) return order.map((id) => one(id, st));
  let stop = null;
  for (const s of steps) { const m = STOPPED.exec(String(s?.label ?? '')); if (m && ids.includes(m[1])) stop = m[1]; }
  if (!stop) {
    const failed = steps.findIndex((s) => s?.status === 'failed' || s?.status === 'timed-out');
    const n = failed >= 0 ? failed : steps.length;
    const last = order.filter((id) => at.has(id) && at.get(id) <= n).at(-1) ?? null;
    if (failed >= 0 && !CHECK.test(String(steps[failed]?.api ?? ''))) {
      // A step between two checks failed: the checks before it passed, the rest were not reached. A check
      // passed only when a check step ran after its still: a still `<id>: …` taken earlier on the walk,
      // before its block, does not make it reached.
      const ran = (id) => at.has(id) && at.get(id) < n && steps.slice(at.get(id) + 1, n).some((s) => CHECK.test(String(s?.api ?? '')));
      return order.map((id) => one(id, ran(id) ? 'passed' : 'not-reached'));
    }
    // A test of one check that took no still: no step says where its block began — unless its file
    // takes that still: then the walk stopped before it.
    if (!last && order.length === 1 && !at.size && !stills?.has?.(order[0])) return order.map((id) => one(id, st));
    stop = last;
  }
  if (!stop) return order.map((id) => one(id, 'not-reached'));
  return order.map((id) => one(id, id === stop ? st : pos(id) < pos(stop) ? 'passed' : 'not-reached'));
}

// One criterion's status in a result: its check's, else the result's own.
export const checkOf = (result, id, opts = {}) => checksOf(result, opts).find((c) => c.id === id)?.status ?? result?.status ?? null;

// A reader of the test files' stills under a suite directory, each file read once: (result) -> Set | null.
export function stillsReader(suiteDir, read) {
  const seen = new Map();
  return (result) => { const f = fileOfResult(result); if (!f || !suiteDir) return null;
    if (!seen.has(f)) { let src = null; try { src = read(`${suiteDir}/${f}`); } catch { /* none */ } seen.set(f, src == null ? null : stillsOf(src)); }
    return seen.get(f); };
}

// node walk.mjs <report.json> [<suite dir>] -> one array per result of the report, in its order: [{id, status}] —
// scripts/suite.sh adds it to each result of its summary as `checks`.
if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  const { readFileSync } = await import('node:fs');
  let report = null; try { report = JSON.parse(readFileSync(process.argv[2], 'utf8')); } catch { /* none */ }
  const stillsFor = stillsReader(process.argv[3] ?? null, (f) => readFileSync(f, 'utf8'));
  console.log(JSON.stringify((report?.run?.results ?? []).map((r) => checksOf(r, { stills: stillsFor(r) }).map(({ id, status }) => ({ id, status })))));
}
