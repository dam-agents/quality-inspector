#!/usr/bin/env bash
# One test case, several checks (scripts/lib/walk.mjs, docs/test-authoring.md → One walk, several checks):
# a result's tags name the criteria it checks, the stills `<id>: …` put them in order; a walk stops at
# the check that failed — the ones before it passed, the ones after it are not reached. A test of one
# criterion keeps its own status. suite.sh's summary, rerun.mjs and catalog.mjs read it the same way.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
WALK="$SCRIPTS/lib/walk.mjs"
st() { printf '{"api":"app.screenshot","label":"%s"}' "$1"; }
cat > "$SANDBOX/report.json" <<JSON
{"run":{"status":"failed","results":[
 {"tags":["issue-42","ac-3","ac-1","ac-2"],"status":"failed","attempts":[{"steps":[{"api":"app.open","label":"/"},$(st 'AC-1: x'),{"api":"expect","label":"a"},$(st 'AC-2: y'),{"api":"expect","label":"b","status":"failed"},$(st 'AC-2: the failing check [mark 1,2,3,4]'),$(st 'AC-3: z')]}]},
 {"tags":["issue-42","ac-4"],"status":"timed-out","attempts":[{"steps":[]}]},
 {"tags":["issue-42","ac-5","ac-6"],"status":"failed","attempts":[{"steps":[{"api":"app.open","label":"/","status":"failed"},$(st 'AC-5: x'),$(st 'AC-6: y')]}]},
 {"tags":["issue-42","ac-7","ac-8"],"status":"failed","attempts":[{"steps":[$(st 'AC-7: x'),$(st 'AC-8: y'),{"api":"expect","label":"c","status":"failed"}]}]},
 {"tags":["issue-42","ac-9","in-1"],"status":"passed","attempts":[{"steps":[]}]},
 {"tags":["issue-42","ac-10","ac-11"],"status":"failed","attempts":[{"steps":[$(st 'AC-10: x'),{"api":"expect","label":"d"},{"api":"agent.act","label":"open the next page","status":"failed"}]}]},
 {"tags":["issue-42","ac-12"],"status":"failed","attempts":[{"steps":[{"api":"app.open","label":"/","status":"failed"}]}]},
 {"tags":["issue-42","ac-13"],"status":"failed","attempts":[{"steps":[{"api":"expect","label":"e","status":"failed"}]}]},
 {"tags":["issue-42","ac-14","ac-15"],"status":"failed","attempts":[{"steps":[$(st 'AC-14: x'),{"api":"agent.act","label":"open","status":"failed"},$(st 'AC-14: the failing check')]}]},
 {"tags":["issue-42","ac-16"],"status":"failed","attempts":[{"steps":[{"api":"locator.click","label":"a"},$(st 'AC-16: the picker open'),{"api":"locator.waitFor","label":"","status":"failed"}]}]},
 {"tags":["issue-42","ac-17","ac-18"],"status":"failed","attempts":[{"steps":[$(st 'AC-17: x'),{"api":"expect.toBeVisible","label":"f"},$(st 'AC-18: before its block'),{"api":"locator.tap","label":"g","status":"failed"}]}]}]}}
JSON
r="$(node "$WALK" "$SANDBOX/report.json")"
assert "in the walk's order; the failing check's still names it; after it not reached" '.[0] == [{"id":"AC-1","status":"passed"},{"id":"AC-2","status":"failed"},{"id":"AC-3","status":"not-reached"}]' "$r"
assert "one criterion: the test's own status" '.[1] == [{"id":"AC-4","status":"timed-out"}]' "$r"
assert "a walk that stopped before its first check reaches none" '.[2] == [{"id":"AC-5","status":"not-reached"},{"id":"AC-6","status":"not-reached"}]' "$r"
assert "no still of the failing check: the last check before the failed step" '.[3] == [{"id":"AC-7","status":"passed"},{"id":"AC-8","status":"failed"}]' "$r"
assert "a passed walk: every check passed, an intent among them" '.[4] == [{"id":"AC-9","status":"passed"},{"id":"IN-1","status":"passed"}]' "$r"
assert "an action between two checks failed: the check before it passed, none failed" '.[5] == [{"id":"AC-10","status":"passed"},{"id":"AC-11","status":"not-reached"}]' "$r"
assert "one check, an action failed before its block: not reached" '.[6] == [{"id":"AC-12","status":"not-reached"}]' "$r"
assert "one check that took no still, a check step failed: its own status" '.[7] == [{"id":"AC-13","status":"failed"}]' "$r"
assert "the failing-check still without a mark still names the check" '.[8] == [{"id":"AC-14","status":"failed"},{"id":"AC-15","status":"not-reached"}]' "$r"
assert "a still of the check before its block, then an action failed: not reached, never passed" '.[9] == [{"id":"AC-16","status":"not-reached"}]' "$r"
assert "an action failed after one check ran, before the next block: passed, not reached" '.[10] == [{"id":"AC-17","status":"passed"},{"id":"AC-18","status":"not-reached"}]' "$r"
assert_eq "a report that cannot be read: no checks" "[]" "$(node "$WALK" "$SANDBOX/none.json")"

# A test of one check whose file takes its still: a check step that failed before the still is a wait of the
# walk on the way (a reply it waits for), not the check — not reached. Without the file: its own status.
mkdir -p "$SANDBOX/suite/tests"
printf "test('#43 AC-1: x', { tags: ['issue-43', 'ac-1'] }, async ({ app }) => {\n  await expect(screen.getByText('OK')).toBeVisible();\n  await app.screenshot('AC-1: the reply');\n  // AC-1 begin\n});\ntest('#43 AC-2: y', { tags: ['issue-43', 'ac-2'] }, async () => {});\n" > "$SANDBOX/suite/tests/issue-43.e2e.ts"
cat > "$SANDBOX/report43.json" <<JSON
{"run":{"status":"failed","results":[
 {"tags":["issue-43","ac-1"],"status":"failed","attempts":[{"steps":[{"api":"app.open","label":"/"},{"api":"expect","label":"getByText(/^OK$/)","status":"failed"}]}]},
 {"tags":["issue-43","ac-2"],"status":"failed","attempts":[{"steps":[{"api":"expect","label":"e","status":"failed"}]}]},
 {"tags":["issue-43-ex","ex-1"],"file":"/w/suite/tests/issue-43.e2e.ts","status":"failed","attempts":[{"steps":[{"api":"expect","label":"f","status":"failed"}]}]}]}}
JSON
r="$(node "$WALK" "$SANDBOX/report43.json" "$SANDBOX/suite")"
assert "its file takes the still, the walk stopped before it: not reached; a check with no still in its file: its own status" '.[0] == [{"id":"AC-1","status":"not-reached"}] and .[1] == [{"id":"AC-2","status":"failed"}] and .[2] == [{"id":"EX-1","status":"failed"}]' "$r"
assert "without the suite: the result's own status, as before" '.[0] == [{"id":"AC-1","status":"failed"}]' "$(node "$WALK" "$SANDBOX/report43.json")"
r="$(cd "$SCRIPTS/lib" && node --input-type=module -e "import { stillsOf, fileOfResult } from './walk.mjs';
process.stdout.write(JSON.stringify({ stills: [...stillsOf(\"await app.screenshot('AC-2: a');\\nawait app.screenshot(\\\"IN-1: b\\\"); app.screenshot('the page'); await app.screenshot(\\\`EX-3: c\\\`)\")],
  tags: fileOfResult({ tags: ['ac-1', 'scenario-7'] }), ex: fileOfResult({ tags: ['issue-9-ex'] }), own: fileOfResult({ file: '/x/suite/tests/profile-a-b.e2e.ts', tags: ['issue-1'] }), none: fileOfResult({ tags: ['ac-1'] }) }));")"
assert "stillsOf and fileOfResult" '.stills == ["AC-2","IN-1","EX-3"] and .tags == "tests/scenario-7.e2e.ts" and .ex == "tests/issue-9.e2e.ts" and .own == "tests/profile-a-b.e2e.ts" and .none == null' "$r"

# rerun.mjs: each check its own row; only the check that stopped the walk carries the error.
mkdir -p "$SANDBOX/work/suite/.e2e/runs/r1"; cp "$SANDBOX/report.json" "$SANDBOX/work/suite/.e2e/runs/r1/report.json"
WORK_DIR="$SANDBOX/work" node "$SCRIPTS/rerun.mjs" r1 '#42' --build b1 >/dev/null 2>&1
f="$SANDBOX/work/reruns/issue-42/r1.json"
if [ -f "$f" ]; then
  assert "rerun: passed, failed and blocked by the walk" '.results["AC-1"].status == "passed" and .results["AC-2"].status == "failed" and .results["AC-3"].status == "blocked" and (.results["AC-3"].error | test("not reached"))' "$(cat "$f")"
else echo "  assertion failed: rerun.mjs wrote no file"; FAILED=1; fi
# rerun.mjs reads the test file's stills from work/suite: a walk that stopped before its check's still is blocked.
mkdir -p "$SANDBOX/work/suite/tests" "$SANDBOX/work/suite/.e2e/runs/r43"; cp "$SANDBOX/suite/tests/issue-43.e2e.ts" "$SANDBOX/work/suite/tests/"
cp "$SANDBOX/report43.json" "$SANDBOX/work/suite/.e2e/runs/r43/report.json"
WORK_DIR="$SANDBOX/work" node "$SCRIPTS/rerun.mjs" r43 '#43' --build b1 >/dev/null 2>&1
f="$SANDBOX/work/reruns/issue-43/r43.json"
if [ -f "$f" ]; then
  assert "rerun: a stop before the check's still is blocked, a failed check stays failed" '.results["AC-1"].status == "blocked" and .results["AC-2"].status == "failed"' "$(cat "$f")"
else echo "  assertion failed: rerun.mjs wrote no file for r43"; FAILED=1; fi
exit $FAILED
