#!/usr/bin/env bash
# scripts/lib/problems.mjs: one problem by its fingerprint (cause and checks; a start failure by its stage),
# stable F-<k> numbers with the earlier `<title>|<where>` keys migrated, still there / not seen now / replaced
# from the newest decisive result (a test that did not run never closes a problem), a raw result never the
# product's by default, and dismissals by any key of the problem.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
cd "$SCRIPTS/lib" || exit 1
run() { node --input-type=module -e "import * as P from './problems.mjs'; const W = process.argv[1]; $1" "$SANDBOX"; }

# Identity: a reworded title or where is the same problem; another cause or check is another; no about: by the title.
out="$(run '
const a = { title: "Renaming loses the tasks", where: "/projects", cause: "product", about: ["#42 AC-1", "#42 AC-2"] };
const b = { ...a, title: "Tasks are lost on rename", where: "/projects/1", about: ["#42 AC-2", "#42 AC-1"] };
const env = (stage, what) => P.runProblems({ type: "regression", verdict: "environment", failure: { stage, cause: what } })[0];
process.stdout.write(JSON.stringify({ same: P.keyOf(a) === P.keyOf(b), cause: P.keyOf(a) === P.keyOf({ ...a, cause: "test" }),
  check: P.keyOf(a) === P.keyOf({ ...a, about: ["#42 AC-1"] }), hex: /^[0-9a-f]{16}$/.test(P.keyOf(a)),
  untitled: P.keyOf({ title: "A  Title", cause: "test" }) === P.keyOf({ title: "a title", cause: "test" }),
  legacy: P.legacyKeyOf(a), stage: env("up", "pull refused").key === env("up", "another cause").key, stage2: env("up").key === env("install").key,
  envp: (({ title, cause, owner, stage }) => ({ title, cause, owner, stage }))(env("up", "x")),
  owner: [P.ownerOf({ cause: "product" }), P.ownerOf({ cause: "test" }), P.ownerOf({ cause: null }), P.ownerOf({ cause: "product", owner: "profile" })] }));')"
assert "identity: reworded is the same problem; another cause or check is not; a start failure by its stage" '.same and (.cause | not) and (.check | not) and .hex and .untitled
  and .legacy == "Renaming loses the tasks|/projects" and .stage and (.stage2 | not)
  and .envp == {title: "The product could not start", cause: "environment", owner: "operator", stage: "up"}
  and .owner == ["product","operator","operator","profile"]' "$out"

# Numbers: a known key keeps its number; a new key takes its old key's number (the upgrade), else highest + 1.
out="$(run '
import("node:fs").then(({ writeFileSync, readFileSync }) => {
const run = (utc, problems) => ({ type: "issue", ref: "#42", utc, analysis: { problems } });
const runs = [run("2026-10-01T00:00:00Z", [{ title: "Old words", where: "/a", cause: "product", about: ["#42 AC-1"] }]),
  run("2026-10-02T00:00:00Z", [{ title: "New words", where: "/b", cause: "product", about: ["#42 AC-1"] }, { title: "Other", cause: "test", about: ["#42 AC-2"] }])];
const plain = P.problemIds(runs).map((p) => p.id + ":" + p.title);
const file = W + "/problem-ids.json";
writeFileSync(file, JSON.stringify({ ids: { "New words|/b": "F-7" } }));
const first = P.numberProblems(runs, file);
const kept = JSON.parse(readFileSync(file, "utf8")).ids;
const again = P.numberProblems([...runs, run("2026-10-03T00:00:00Z", [{ title: "Third", cause: "environment", about: ["#42 AC-3"] }])], file);
process.stdout.write(JSON.stringify({ plain, first: Object.values(first), kept: Object.keys(kept).filter((k) => /^[0-9a-f]{16}$/.test(k)).map((k) => kept[k]).sort(), again: Object.values(again) }));
});')"
assert "numbers: first-seen order; an old key gives its number on the upgrade; a new one the highest + 1" '.plain == ["F-1:New words","F-2:Other"]
  and .first == ["F-7","F-8"] and .kept == ["F-7","F-8"] and .again == ["F-7","F-8","F-9"]' "$out"

# Still there: the newest decisive result. not-run, drift and blocked with no or another cause decide nothing;
# a raw failure with no cause is not the product's; a retired or superseded check is replaced.
out="$(run '
const it = (id, history, x = {}) => ({ key: "issue-42/" + id, id, file: "tests/issue-42.e2e.ts", tier: "regression", origin: { ref: "#42" }, history, verdict: history.at(-1), ...x });
const h = (value, cause = null, run = "regression") => ({ value, cause, run });
const s = (hs, pc = "product") => P.showing(it("AC-1", hs), pc);
const st = (about, items) => P.problemState({ about, cause: "product", runs: [] }, items, []).state;
process.stdout.write(JSON.stringify({
  notRun: s([h("regression", "product"), h("not-run")]), drift: s([h("regression", "product"), h("drift")]),
  blocked: s([h("regression", "product"), h("blocked")]), blockedOther: s([h("regression", "product"), h("blocked", "environment")]),
  passed: s([h("regression", "product"), h("unchanged")]), other: s([h("failed", "test")]), judged: s([h("failed")]),
  raw: s([h("failed", null, "rerun")], "test"), rawCause: P.causeOfResult(h("failed", null, "rerun")), judgedCause: P.causeOfResult(h("failed", null, "issue")),
  none: s([h("not-run")]),
  open: st(["#42 AC-1"], [it("AC-1", [h("regression", "product"), h("not-run")])]),
  gone: st(["#42 AC-1"], [it("AC-1", [h("regression", "product"), h("unchanged")])]),
  retired: st(["#42 AC-1"], [it("AC-1", [h("regression", "product")], { tier: "retired" })]),
  superseded: st(["#42"], [it("AC-1", [h("superseded")]), it("AC-2", [h("superseded")])]),
  noFile: st(["#42 AC-1"], [it("AC-1", [h("failed", "product")], { file: null })]) }));')"
assert "still there: not run, drift and blocked decide nothing; replaced when no check runs" '.notRun == "shows" and .drift == "shows" and .blocked == "shows" and .blockedOther == "shows"
  and .passed == "passes" and .other == "passes" and .judged == "shows" and .raw == "shows" and .rawCause == null and .judgedCause == "product" and .none == "unknown"
  and .open == "open" and .gone == "gone" and .retired == "replaced" and .superseded == "replaced" and .noFile == "replaced"' "$out"

# An environment problem (the product as a whole did not work): a failure of no known cause does not show it —
# the walk reached its check, so the product ran; a newer result that reached a check of it — a pass, or a
# failure not of the environment — ends it, even where another check's newest result stopped before its check.
out="$(run '
const it = (id, history) => ({ key: "issue-5384/" + id, id, file: "tests/issue-5384.e2e.ts", tier: "candidate", origin: { ref: "#5384" }, history, verdict: history.at(-1) });
const h = (value, cause, run, utc) => ({ value, cause, run, utc });
const env = { about: ["#5384"], cause: "environment", runs: [] };
const blockedEnv = h("blocked", "environment", "issue", "2026-12-01T13:00:00Z");
const st = (items) => P.problemState(env, items, []);
const later = [it("AC-1", [blockedEnv, h("passed", null, "rerun", "2026-12-02T13:08:00Z")]), it("AC-3", [blockedEnv, h("blocked", null, "rerun", "2026-12-02T13:20:00Z")])];
const failOnly = [it("AC-3", [blockedEnv, h("failed", null, "rerun", "2026-12-02T13:20:00Z")])];
const stillEnv = [it("AC-1", [blockedEnv, h("passed", null, "rerun", "2026-12-02T13:08:00Z")]), it("AC-3", [blockedEnv, h("blocked", "environment", "issue", "2026-12-02T14:00:00Z")])];
const none = [it("AC-3", [blockedEnv, h("blocked", null, "rerun", "2026-12-02T13:20:00Z")])];
process.stdout.write(JSON.stringify({ later: st(later), failOnly: st(failOnly).state, stillEnv: st(stillEnv).state, none: st(none).state,
  rawFail: P.showing(failOnly[0], "environment"), rawFailProduct: P.showing(failOnly[0], "product") }));')"
assert "environment: a failure of no known cause ends it; a newer pass of another check ends it; a newer environment stop keeps it" '.later.state == "gone" and (.later.checks | map(.state) == ["passes","passes"])
  and .failOnly == "gone" and .stillEnv == "open" and .none == "open" and .rawFail == "passes" and .rawFailProduct == "shows"' "$out"

# A problem with no check: open while the newest run of its kind has it; a night that did not start is skipped.
out="$(run '
const night = (utc, x) => ({ type: "regression", ref: null, utc, ...x });
const P1 = { title: "The menu is gone", cause: "product" };
const runs = [night("2026-10-01T03:00:00Z", { analysis: { problems: [P1] } }), night("2026-10-02T03:00:00Z", { verdict: "environment", failure: { stage: "up" } })];
const a = P.problemsOf(runs, [], null);
const b = P.problemsOf([...runs, night("2026-10-03T03:00:00Z", { verdict: "unchanged" })], [], null);
const c = P.problemsOf([...runs, night("2026-10-03T03:00:00Z", { verdict: "unchanged" })].reverse(), [], null);
process.stdout.write(JSON.stringify({ a: a.map((p) => p.title + ":" + p.state), b: b.map((p) => p.title + ":" + p.state), c: c.map((p) => p.id + ":" + p.title),
  env: a.find((p) => p.env) }));')"
assert "no check: by the newest run of its kind; a start failure is its own problem" '.a == ["The menu is gone:open","The product could not start:open"]
  and .b == ["The menu is gone:gone","The product could not start:gone"] and .c == ["F-1:The menu is gone","F-2:The product could not start"]
  and (.env | .owner == "operator" and .stage == "up" and .where == "environment stage: up" and .severity == "high")' "$out"

# Dismissals: by the problem's key; a row by its old key holds; a reopen takes out every key's row.
out="$(run '
import("node:fs").then(({ writeFileSync, readFileSync }) => {
const runs = [{ type: "issue", ref: "#42", utc: "2026-10-01T00:00:00Z", analysis: { problems: [{ title: "The upload | never ends", where: "/upload", cause: "product", about: ["#42 AC-1"] }] } }];
const file = W + "/PROBLEMS.md";
writeFileSync(file, "| problem | dismissed_utc | reason |\n| --- | --- | --- |\n| The upload \\p never ends\\p/upload | 2026-10-02T00:00:00Z | duplicate |\n");
const [p] = P.problemsOf(runs, [], null);
const held = P.dismissalOf(p, P.dismissedProblems(file));
const again = P.changeProblem(file, runs, "dismiss", "F-1", null, "2026-10-03T00:00:00Z");
const reopened = P.changeProblem(file, runs, "reopen", "F-1", null, "2026-10-03T00:00:00Z");
const after = P.dismissedProblems(file).length;
const fresh = P.changeProblem(file, runs, "dismiss", "F-1", "wont-fix", "2026-10-04T00:00:00Z", { by: "developer" });
const rows = P.dismissedProblems(file);
process.stdout.write(JSON.stringify({ held: held?.key ?? null, again, reopened, after, fresh, rows: rows.map((x) => x.key === p.key && x.by) }));
});')"
assert "dismissals: an old key holds; a reopen takes it out; a new one is written by the fingerprint" '.held == "The upload | never ends|/upload"
  and .again.dismissed == false and .reopened.reopened == true and .after == 0 and .fresh.dismissed == true and .rows == ["developer"]' "$out"
# A problem about a scenario's text: open while the judge's word stands (no test, status rejected); once a changed
# text was accepted, by its checks as any problem (none yet: replaced); `scenario` names it. A run's `next` is a problem's only when the run has one problem.
# A later run that says a told word in another way is a change. A dismissal and a reopen go to the history.
out="$(run '
import("node:fs").then(({ writeFileSync }) => {
const crit = (status, file = null) => ({ key: "profile-assistant/AC-1", id: "AC-1", kind: "criterion", file, tier: "untracked", origin: { kind: "scenario", ref: "P-assistant", status }, history: [] });
const night = (utc, problems, next = null) => ({ type: "regression", ref: null, utc, analysis: { problems, next } });
const T = { title: "The assistant scenario text does not match", cause: "test", owner: "profile", about: ["P-assistant"], severity: "low" };
const runs = [night("2026-12-15T03:00:00Z", [T, { title: "Other", cause: "product", about: ["#9 AC-1"] }], "Drive the GitHub sign-in window"),
  night("2026-12-16T03:00:00Z", [{ ...T, severity: "medium" }])];
const [open] = P.problemsOf(runs.slice(0, 1), [crit("rejected")], null);
const [gone] = P.problemsOf(runs.slice(0, 1), [crit("queued")], null);
const [tested] = P.problemsOf(runs.slice(0, 1), [crit("rejected", "tests/profile-assistant.e2e.ts")], null);
const both = P.problemsOf(runs, [crit("rejected")], null);
const one = P.problemsOf([night("2026-12-17T03:00:00Z", [{ title: "Alone", cause: "product" }], "Open a bug issue")], [], null);
const file = W + "/hist/PROBLEMS.md";
P.changeProblem(file, runs, "dismiss", "F-1", "by-design", "2026-12-18T00:00:00Z", { by: "developer", note: "on purpose" });
P.changeProblem(file, runs, "reopen", "F-1", null, "2026-12-18T01:00:00Z", { by: "admin" });
const hist = P.problemHistory(file);
process.stdout.write(JSON.stringify({ open: [open.state, open.scenario, open.next], gone: [gone.state, gone.scenario], tested: tested.scenario,
  changes: both[0].changes.map((c) => [c.field, c.from, c.to]), next1: one[0].next,
  hist: hist.map((h) => [h.event, h.by, h.reason, h.note, h.key === both[0].key]), still: P.dismissedProblems(file).length }));
});')"
assert "scenario text: open while rejected, by its checks once accepted; next only of a one-problem run; changes; the history keeps a reopen" '.open == ["open","P-assistant",null]
  and .gone == ["replaced",null] and .tested == null and .changes == [["severity","low","medium"]] and .next1 == "Open a bug issue"
  and .hist == [["dismissed","developer","by-design","on purpose",true],["reopened","admin",null,null,true]] and .still == 0' "$out"
exit $FAILED
