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
# The agent's dismissal: only a problem it proved was never true — false-positive, with its evidence, never a product cause.
out="$(run '
const runs = [{ type: "issue", ref: "#7", utc: "2026-10-01T00:00:00Z", analysis: { problems: [
  { title: "A test step clicked the wrong tab", cause: "test", about: ["#7 AC-1"] }, { title: "The save fails", cause: "product", about: ["#7 AC-2"] }] } }];
const file = W + "/PROBLEMS-agent.md", err = (f) => { try { f(); return null; } catch (e) { return e.message; } };
const ids = P.problemsOf(runs, [], null).map((p) => [p.title, p.id]);
const testId = ids.find(([t]) => t.startsWith("A test"))[1], prodId = ids.find(([t]) => t.startsWith("The save"))[1];
const noNote = err(() => P.changeProblem(file, runs, "dismiss", testId, "false-positive", "2026-10-02T00:00:00Z", { by: "agent" }));
const wrongWhy = err(() => P.changeProblem(file, runs, "dismiss", testId, "wont-fix", "2026-10-02T00:00:00Z", { by: "agent", note: "x" }));
const product = err(() => P.changeProblem(file, runs, "dismiss", prodId, "false-positive", "2026-10-02T00:00:00Z", { by: "agent", note: "Passed when run again" }));
const ok = P.changeProblem(file, runs, "dismiss", testId, "false-positive", "2026-10-02T00:00:00Z", { by: "agent", note: "Run again on the same build: it passed" });
const rows = P.dismissedProblems(file).map((x) => [x.by, x.reason, x.note]);
const hist = P.problemHistory(file).map((a) => [a.event, a.by]);
process.stdout.write(JSON.stringify({ noNote: Boolean(noNote), wrongWhy: Boolean(wrongWhy), product: /only a person/.test(product || ""), ok: ok.dismissed, rows, hist }));')"
assert "agent dismissal: false-positive with evidence only, never a product cause, in the history as the agent" '.noNote and .wrongWhy and .product and .ok == true
  and .rows == [["agent","false-positive","Run again on the same build: it passed"]] and .hist[-1] == ["dismissed","agent"]' "$out"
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
# Repaired (docs/autonomy.md → Revisit the problems): a blocker resolved after the newest result that shows an
# environment problem repairs it — never a product cause; the agent's `repaired` act too. A newer result that
# shows it opens it again; one that decides nothing is its try; an open rework proposal makes the retest wait.
# `noted` acts after the newest result are its news. The revisits: repaired first, then a problem found once.
out="$(run '
import("node:fs").then(({ writeFileSync }) => {
const it = (id, history, ref = "P-full-day") => ({ key: "profile-full-day/" + id, id, file: "tests/profile-full-day.e2e.ts", tier: "regression", origin: { ref }, history, verdict: history.at(-1) });
const h = (value, cause, run, utc, build = "b1") => ({ value, cause, run, utc, build });
const stop = h("blocked", "environment", "regression", "2026-12-17T04:02:00Z");
const run = (utc, problems) => ({ type: "regression", ref: null, utc, build: "b1", analysis: { problems } });
const ENV = { title: "The 2FA checkup page is refused by the network rule", cause: "environment", owner: "operator", about: ["P-full-day AC-2"] };
const PROD = { title: "The connection fails", cause: "product", about: ["P-full-day AC-3"] };
const runs = [run("2026-12-17T04:02:00Z", [ENV, PROD])];
const B = (state, utc) => ({ id: "B-7", scope: "tests", tests: ["P-full-day"], owner: "operator", state, last_utc: utc, signature: "deny github.com, method *, path /*" });
const items = (ac2 = [stop]) => [it("AC-2", ac2), it("AC-3", [h("failed", "product", "regression", "2026-12-17T04:02:00Z")])];
const st = (ctx, its = items()) => P.problemsOf(runs, its, null, ctx).map((p) => ({ id: p.id, state: p.state, src: p.repair?.source ?? null, retest: p.retest?.state ?? null, waits: p.retest?.waits ?? null, refs: p.retest?.refs ?? null, news: (p.news || []).map((n) => n.note) }));
const resolved = st({ blockers: [B("resolved", "2026-12-17T07:40:00Z")] });
const early = st({ blockers: [B("resolved", "2026-12-17T03:00:00Z")] });
const stillOpen = st({ blockers: [B("open", "2026-12-17T07:40:00Z")] });
const shownAgain = st({ blockers: [B("resolved", "2026-12-17T07:40:00Z")] }, items([stop, h("blocked", "environment", "regression", "2026-12-18T03:00:00Z")]));
const passed = st({ blockers: [B("resolved", "2026-12-17T07:40:00Z")] }, items([stop, h("passed", null, "rerun", "2026-12-17T08:00:00Z")]));
const tried = st({ blockers: [B("resolved", "2026-12-17T07:40:00Z")] }, items([stop, h("not-run", null, "regression", "2026-12-18T03:00:00Z")]));
const waits = st({ blockers: [B("resolved", "2026-12-17T07:40:00Z")], maintenance: [{ id: "M-10", test: "P-full-day", kind: "rework" }] });
const hist = [{ utc: "2026-12-17T08:00:00Z", key: P.problemIds(runs)[0].key, event: "repaired", by: "agent", note: "Both egress rules are in the list; a diagnostic run passed the checkup page." },
  { utc: "2026-12-17T08:01:00Z", key: P.problemIds(runs)[1].key, event: "noted", by: "agent", note: "The callback answers oauth=error." }];
const own = st({ history: hist });
// The writer and the reader of the revisions.
const file = W + "/rev/PROBLEMS.md";
const wrote = P.reviseProblem(file, runs, "repaired", "F-1", "2026-12-17T08:00:00Z", { note: "Both rules are in the list.", blocker: "B-7", waits: "M-10" });
let noNote = null; try { P.reviseProblem(file, runs, "noted", "F-2", "2026-12-17T08:00:00Z", {}); } catch (e) { noNote = e.message; }
const read = P.problemHistory(file).map((x) => [x.event, x.by, x.blocker ?? null, x.waits ?? null]);
// The revisits.
const data = P.problemsOf(runs, items(), null, { blockers: [B("resolved", "2026-12-17T07:40:00Z")] });
const due = P.dueProblems(data, { now: "2026-12-17T09:00:00Z" });
const looked = P.dueProblems(data, { now: "2026-12-17T09:00:00Z", history: [{ utc: "2026-12-17T08:30:00Z", key: data[1].key, event: "noted" }] });
const dismissed = P.dueProblems(data, { now: "2026-12-17T09:00:00Z", dismissed: [{ key: data[0].key }, { key: data[1].key }] });
const lookedH = [{ utc: "2026-12-17T08:30:00Z", key: data[1].key, event: "noted" }], job = (finished) => [{ state: "done", finished, command: `repair ${data[1].about[0]}` }];
const acted = P.dueProblems(data, { now: "2026-12-17T09:00:00Z", history: lookedH, jobs: job("2026-12-17T08:45:00Z") });
const actedBefore = P.dueProblems(data, { now: "2026-12-17T09:00:00Z", history: lookedH, jobs: job("2026-12-17T08:00:00Z") });
const later = P.dueProblems(P.problemsOf(runs, items(), null, {}), { now: "2026-12-18T09:00:00Z", history: [{ utc: "2026-12-17T05:00:00Z", key: data[1].key, event: "noted" }, { utc: "2026-12-17T05:00:00Z", key: data[0].key, event: "noted" }] });
const build = P.dueProblems(P.problemsOf(runs, items(), null, {}), { now: "2026-12-17T09:00:00Z", candidate: "b2", built: "2026-12-17T06:00:00Z", history: [{ utc: "2026-12-17T05:00:00Z", key: data[1].key, event: "noted" }, { utc: "2026-12-17T05:00:00Z", key: data[0].key, event: "noted" }] });
process.stdout.write(JSON.stringify({ resolved, early, stillOpen, shownAgain, passed, tried, waits, own, wrote, noNote, read,
  due: due.due.map((d) => [d.id, d.why]), looked: looked.due.map((d) => [d.id, d.why]), dismissed: dismissed.due.length,
  acted: acted.due.map((d) => [d.id, d.why]), actedBefore: actedBefore.due.map((d) => [d.id, d.why]),
  later: later.due.map((d) => [d.id, d.why]), build: build.due.map((d) => [d.id, d.why]), refs: due.due[0]?.refs }));
});')"
assert "repaired: a resolved blocker repairs an environment problem, never a product one; a newer result decides; a rework proposal makes it wait" '
  (.resolved | map([.id, .state, .src, .retest]) == [["F-1","repaired","blocker","due"],["F-2","open",null,null]]) and .resolved[0].refs == ["P-full-day AC-2"]
  and .early[0].state == "open" and .stillOpen[0].state == "open" and .shownAgain[0].state == "open" and .passed[0].state == "gone"
  and .tried[0].state == "repaired" and .tried[0].retest == "tried" and .waits[0].retest == "waits" and .waits[0].waits == "M-10"
  and .own[0].state == "repaired" and .own[0].src == "agent" and .own[1].state == "open" and .own[1].news == ["The callback answers oauth=error."]' "$out"
assert "revisions: written with the blocker and the proposal; a revision needs a note" '.wrote.repaired == true and .wrote.blocker == "B-7"
  and (.noNote | test("needs a note")) and .read == [["repaired","agent","B-7","M-10"]]' "$out"
assert "revisits: repaired first, then a problem found once; a revision since, a dismissal end them; a job that ended after the last look, a day or a new build brings them back" '
  .due == [["F-1","repaired"],["F-2","unconfirmed"]] and .looked == [["F-1","repaired"]] and .dismissed == 0
  and .acted == [["F-1","repaired"],["F-2","acted"]] and .actedBefore == [["F-1","repaired"]]
  and .later == [["F-1","stale"],["F-2","stale"]] and (.build | map(.[1]) | unique) == ["new-build"] and .refs == ["P-full-day AC-2"]' "$out"
# Stopped (docs/autonomy.md → Revisit the problems): a product problem whose check only stopped before the check
# since it was shown is `stopped` — nobody knows whether it is still there. Its revisit repairs the test (`stopped`),
# once; while a proposal M-<k> changes the test it waits for the person (never due but `acted`). A result that
# reaches the check ends it; a test problem that stops is itself, never `stopped`.
out="$(run '
const h = (value, cause, utc, build = "b1") => ({ value, cause, run: "regression", utc, build });
const it = (history) => [{ key: "issue-5220/AC-13", id: "AC-13", file: "tests/issue-5220.e2e.ts", tier: "regression", origin: { ref: "#5220" }, history, verdict: history.at(-1) }];
const found = h("failed", "product", "2026-11-25T03:00:00Z", "b0");
const stops = [h("blocked", "test", "2026-12-14T03:00:00Z", "b7"), h("blocked", null, "2026-12-15T03:00:00Z", "b8"), h("blocked", "test", "2026-12-17T03:00:00Z", "b9")];
const runs = [{ type: "regression", ref: null, utc: "2026-11-25T03:00:00Z", build: "b0", analysis: { problems: [{ title: "Row action buttons are dead at their edges", cause: "product", about: ["#5220 AC-13"] }] } }];
const TEST = [{ ...runs[0], analysis: { problems: [{ title: "The test clicks the old sidebar", cause: "test", about: ["#5220 AC-13"] }] } }];
const M = [{ id: "M-11", test: "#5220", kind: "rework" }];
const [bare] = P.problemsOf(runs, it([found, ...stops]), null, {});
const [gated] = P.problemsOf(runs, it([found, ...stops]), null, { maintenance: M });
const [reached] = P.problemsOf(runs, it([found, ...stops, h("failed", "product", "2026-12-18T03:00:00Z", "b10")]), null, {});
const [passed] = P.problemsOf(runs, it([found, ...stops, h("passed", null, "2026-12-18T03:00:00Z", "b10")]), null, {});
const [test] = P.problemsOf(TEST, it([found, ...stops]), null, {});
const now = "2026-12-18T09:00:00Z", noted = [{ utc: "2026-12-17T09:34:00Z", key: bare.key, event: "noted" }];
const due = (p, o = {}) => P.dueProblems([p], { now, ...o }).due.map((d) => [d.why, d.refs]);
process.stdout.write(JSON.stringify({ bare: [bare.state, bare.stopped], gated: gated.stopped?.waits, reached: [reached.state, reached.stopped], passed: passed.state, test: test.stopped,
  due: due(bare), dueNoted: due(bare, { history: noted }), dueGated: due(gated), dueGatedLater: due(gated, { now: "2026-12-25T09:00:00Z", candidate: "b11", built: "2026-12-24T00:00:00Z" }),
  dueActed: due(gated, { jobs: [{ state: "done", finished: "2026-12-18T08:00:00Z", command: "run #5220 AC-13" }] }) }));')"
assert "stopped: a product problem whose check stops before it since it was shown; its revisit repairs the test, then waits for the person" '
  .bare == ["open", {"since":"2026-12-14T03:00:00Z","utc":"2026-12-17T03:00:00Z","build":"b9","run":"regression","tries":3,"refs":["#5220 AC-13"],"waits":null}]
  and .gated == "M-11" and .reached == ["open", null] and .passed == "gone" and .test == null
  and .due == [["stopped",["#5220 AC-13"]]] and (.dueNoted | map(.[0]) | index("stopped")) == null
  and .dueGated == [] and .dueGatedLater == [] and .dueActed == [["acted",["#5220 AC-13"]]]' "$out"
exit $FAILED
