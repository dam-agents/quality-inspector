#!/usr/bin/env bash
# scripts/catalog.mjs: items from criteria, tests, verdicts, nights, heals and flakes; the runs (nights,
# environment failures, issue and scenario runs) with their reports; the product map's hotspots; test-related
# content only (who asked and what they asked travel, never notes or lessons; the agent's analysis and explanations travel); escaped data; a stable
# hash and `changed` against the published one; collections; coverage pages; drift nights; the
# image budget; the credential and token refusal; the verifier's CATALOG.md and test_catalog checks;
# the profile scenarios still to adopt; the open blockers (their register's fields, never a notes file).
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
seed_work
W="$WORK_DIR"
printf -- '- profile: stub\n- target_repo: acme/widgets\n- display_name: QA Bot\n' > "$W/CONFIG.md"
printf '| tests/issue-42.e2e.ts | 42 | regression | 9c1e44a0f2b3 | 2026-10-03T08:12:40Z |\n| tests/scenario-7.e2e.ts | S-7 | exploratory | 1a2b3c4d5e6f | - |\n| tests/profile-sign-in.e2e.ts | P-sign-in | regression | 2b3c4d5e6f7a | 2026-10-05T03:00:00Z |\n' >> "$W/SUITE.md"
printf '| 42 | abc | c1 | b1 | partial | reported | 2026-10-02T14:03:11Z |\n' >> "$W/QA.md"
printf '| id | source | requester | thread | spec_hash | build | verdict | status | updated_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| S-7 | slack | U0SECRETUSER | C0SECRET/1728900000.000100 | s1 | c1 | passed | reported | 2026-10-04T10:03:11Z |\n| P-sign-in | profile | - | - | p1 | c1 | passed | reported | 2026-10-05T03:10:00Z |\n| S-9 | dashboard | - | - | s9 | - | - | queued | 2026-10-22T08:00:00Z |\n| S-10 | slack | U0SECRETUSER | C0SECRET/1 | s10 | - | - | rejected | 2026-10-21T08:00:00Z |\n' > "$W/SCENARIOS.md"
printf '| utc | test | ac | build | old_hash | new_hash | basis |\n| --- | --- | --- | --- | --- | --- | --- |\n| 2026-10-10T03:30:00Z | tests/issue-42.e2e.ts | AC-1 | c2 | aaa | bbb | ui-map |\n' > "$W/HEALS.md"
printf '| utc | test | ac | build | runs | passes |\n| --- | --- | --- | --- | --- | --- |\n| 2026-10-11T03:30:00Z | tests/issue-42.e2e.ts | AC-1 | c3 | 3 | 2 |\n' > "$W/FLAKY.md"
printf '# Catalog collections\n\n| collection | members |\n| --- | --- |\n| Upload | #42, S-7 AC-1 |\n' > "$W/CATALOG.md"
echo 'LESSON-SECRET: the registry is slow' > "$W/LESSONS.md"
# The profile's scenarios: sign-in's text changed since its row (p1), upload has no row yet.
mkdir -p "$QI_PROFILE_DIR/scenarios"
printf '# Sign-in\n\n## AC-1 — Owner signs in\nThen the dashboard shows\n' > "$QI_PROFILE_DIR/scenarios/sign-in.md"
printf '# Upload a <b>file</b>\n\n## AC-1 — Upload\nThen the file is listed\n' > "$QI_PROFILE_DIR/scenarios/upload.md"
printf '2026-10-09T03:00:00Z ERROR: environment candidate=c2\n2026-10-10T03:00:00Z ran candidate=c2 unchanged=0 relearned=0 healed=1 needs_review=0 superseded=0 flaky=0 regression=0 blocked=0 drift=0\n2026-10-12T02:10:00Z due candidate=c3 tests=1\n2026-10-12T03:00:00Z ran candidate=c3 unchanged=1 relearned=0 healed=0 needs_review=0 superseded=0 flaky=0 regression=0 blocked=0 drift=0\n' > "$W/REGRESSION.log"
mkdir -p "$W/issues/42" "$W/scenarios/S-7" "$W/scenarios/P-sign-in" "$W/regression/c2" "$W/suite/tests" "$W/security/c1"
jq -n '{mode:"regression",verdict:"environment",candidate:"c2",utc:"2026-10-09T03:00:00Z",stage:"up",exit:4,cause:"The image pull was refused.",
  evidence:["pull refused","x"],repair:"Reset and up again: the same refusal.",next:"The operator adds the registry to the egress.",trigger:{via:"evil",who:"x"}}' > "$W/regression/c2/environment.json"
cat > "$W/issues/42/criteria-abc.md" <<'C'
# #42 — Rename <b>projects</b>
source: done-when        frozen_utc: 2026-10-02T13:40:02Z        ac_hash: abc
summary: The owner can rename a project. The tasks of the project stay with it.

## AC-1 — a renamed project keeps its tasks
quote: The owner renames a project. The tasks stay with it.
Given a project with one task
When the owner renames it
Then the project shows its new name with the task
surface: ui
testable: yes

## AC-2 — internal cache
from: comment 2026-10-02
Given nothing
When anything
Then the cache is warm
surface: api
testable: no — internal

## Q-1 — who renames the project
about: AC-1
question: Does an editor rename a project, or only the owner?
says A: the issue — "When the owner renames it"
says B: a comment of 2026-10-02 — "an editor renames a project"
C
cat > "$W/issues/42/explorations-abc.md" <<'C'
# #42 — explorations        frozen_utc: 2026-10-02T13:41:10Z        ac_hash: abc

## EX-1 (from AC-1, heuristic: roles-isolation)
Given a viewer
When the viewer opens the project
Expected renaming is not offered
surface: ui
requires: viewer

## EX-2 (from AC-1, heuristic: risk)
risk: R-1
Given a project with a 200-character name
When the owner renames it
Expected the whole name is saved
surface: ui
requires: nothing
C
cat > "$W/issues/42/verdicts-abc-c1.json" <<'J'
{"issue":42,"title":"Rename <b>projects</b>","ac_hash":"abc","candidate":"c1","baseline":"b1","candidate_run":"cand","baseline_run":"base",
 "verdict":"partial","generated_utc":"2026-10-02T14:00:00Z","trigger":{"via":"github","who":null,"why":"label qa:ready on #42"},
 "acs":[{"id":"AC-1","name":"renamed","verdict":"verified","wrong":"A PASS HAS NO WRONG","expected":"A PASS EXPECTS NOTHING"},{"id":"AC-2","name":"internal","testable":false,"verdict":"not-testable"}],
 "explorations":[{"id":"EX-1","verdict":"observation","note":"NOTE-SECRET"},{"id":"EX-2","risk":"R-1","mode":"observe","verdict":"observation"}],
 "notes":["NOTE-SECRET in the notes"]}
J
echo abc123 > "$W/issues/42/artifact.id"
echo 'http://share.example/a/plain' > "$W/issues/42/artifact.url" # not https: the reference stays
cat > "$W/regression/c2/verdicts.json" <<'J'
{"mode":"regression","candidate":"c2","trigger":{"via":"schedule","who":"Regression run","why":"nightly regression of the new build c2"},"acs":[{"issue":42,"id":"AC-1","verdict":"healed","explanation":"The tab moved to the side bar."}],
 "analysis":{"summary":"One check was repaired.","next":null,"problems":[{"title":"The tab moved","about":["#42 AC-1","rm -rf /","#42"],"cause":"bogus","severity":"low","certainty":"high",
   "what":"The tab is not in the top bar.","where":"/projects","why":"The new build moved it.","fix":"Nothing: the agent repaired the check.","extra":"dropped"},{"what":"no title: dropped"}]},
 "context":{"previous":"c1","issues":[{"number":40,"title":"Projects get tabs"}],"ui_diff":"- renamed tab \"Tasks\" → \"To-dos\" on /projects","signals":{"console_errors_new":["E1"],"slow_tests":[]}}}
J
printf '# S-7 — upload a <i>large</i> file\n\n## AC-1 — the upload finishes\nquote: REQUEST-SECRET the owner uploads a large file\nfrom: issue #42\nGiven a 50 MB file\nWhen the owner uploads it\nThen it is listed\nsurface: ui\ntestable: yes\n' > "$W/scenarios/S-7/criteria-s1.md"
printf '# S-7 — request\n\n- source: slack\n- requester: U0SECRETUSER\n- thread: C0SECRET/1728900000.000100\n- received_utc: 2026-10-04T09:40:00Z\n- attachments: none\n\n## Message (verbatim)\n\nREQUEST-WORDS please test the upload, my boss asked <@U0SECRETUSER>\n' > "$W/scenarios/S-7/request.md"
echo '{"scenario":"S-7","candidate":"c1","started_utc":"2026-10-04T09:45:00Z","generated_utc":"2026-10-04T10:00:00Z","cost_usd":1.234,"trigger":{"via":"slack","who":"Jana Nováková","why":"scenario request"},"acs":[{"id":"AC-1","verdict":"passed"}],"notes":["NOTE-SECRET"]}' > "$W/scenarios/S-7/verdicts-s1-c1.json"
echo 'https://claude.ai/artifact/s7' > "$W/scenarios/S-7/artifact.id"
echo '{"candidate":"c1","counts":{"critical":0,"high":2,"medium":1},"findings":[{"id":"SEC-SECRET","explanation":"SEC-SECRET recipe"}]}' > "$W/security/c1/verdicts.json"
# A report's share link (docs/reporting.md → Delivery step 1): the night's links; the security run's never.
echo night2 > "$W/regression/c2/artifact.id"; echo 'https://share.example/a/Night2Slug' > "$W/regression/c2/artifact.url"
echo sec1 > "$W/security/c1/artifact.id"; echo 'https://share.example/a/SecSlug' > "$W/security/c1/artifact.url"
# The control center's sources: design findings with a crop, validation results, stress results.
mkdir -p "$W/design/crops" "$W/validation/c3" "$W/stress/c3" "$W/focus/upload-c3"
echo '{"area":"Upload","build":"c3","checks":[{"id":"FX-1","heuristic":"negative-path","expected":"refused visibly","verdict":"observation","severity":"minor","note":"FOCUS-NOTE-SECRET"}]}' > "$W/focus/upload-c3/results.json"
echo '{"schema":"qi-design/v1","next_id":3,"findings":[{"id":"D-1","source":"sweep","check":"clipped-text","severity":"minor","suspect":false,"pattern":"/projects","viewport":"390x844","target":"“Rename” button","saw":"Text of “Rename” button is clipped","box":{"x":1,"y":2,"w":3,"h":4},"shot":"design/c3/shots/x.png","crop":"design/crops/D-1.jpg","first_seen":"c3","last_seen":"c3","status":"open","resolved_build":null},
 {"id":"D-2","source":"noticed","check":"noticed","severity":"minor","pattern":"/files","viewport":"-","saw":"An empty state says undefined","first_seen":"c2","last_seen":"c2","status":"dismissed"},{"id":"evil","saw":"x"}]}' > "$W/design/findings.json"
echo jpg > "$W/design/crops/D-1.jpg"
echo '{"build":"c3","run":"validation-c3","cases":[{"id":"VAL-1","page":"/projects","form":"New project","field":"Name","kind":"html","oracle":"refused-or-intact","result":"finding","severity":"major","message":"[value-intact] changed"},{"id":"VAL-2","page":"/projects","form":"New project","field":"Name","kind":"unicode","oracle":"refused-or-intact","result":"ok","severity":null,"message":null}]}' > "$W/validation/c3/results.json"
echo '{"build":"c3","config":{"concurrency":10,"duration_s":60},"counts":{"critical":0,"high":1},"checks":[{"id":"STRESS-API-2","target":"GET /api/projects","status":"fail","severity":"high","evidence":"3 of 900 answered 5xx"}]}' > "$W/stress/c3/stress.json"
cat > "$W/suite/tests/issue-42.e2e.ts" <<'T'
/** @qi-summary Renaming a project keeps its tasks.
 *  @qi-area projects
 *  @qi-scenario
 *   - The owner opens Projects and renames a project,
 *     with the menu of the project.
 *   - The list shows the new name, with its task.
 */
import { test } from '@e2e-dev/web';
test('#42 AC-1: a renamed project keeps its tasks', { session: 'owner', tags: ['issue-42', 'ac-1'] },
  async ({ app, agent, screen }) => {
    await app.open('/projects');
    await agent.act('rename the project {name} to {name}-2', { params: { name } });
    await app.screenshot('AC-1: the renamed project');
    // AC-1 begin
    await criterion('AC-1', 'the project shows its new name', { agent, app }, async () => {
      await expect(screen.getByRole('heading', { name: `${name}-2` })).toBeVisible();
    });
    // AC-1 end
  });
test('#42 EX-1: a viewer cannot rename', { session: 'viewer', tags: ['issue-42-ex', 'ex-1', 'from-ac-1'] },
  async ({ app, agent, screen }) => {
    await app.open('/projects');
    // EX-1 begin
    await agent.assert('renaming is not offered');
    // EX-1 end
  });
T
printf '# P-sign-in — the owner signs in\n\n## AC-1 — the dashboard shows\nGiven the sign-in page\nWhen the owner signs in\nThen the dashboard shows\nsurface: ui\ntestable: yes\n' > "$W/scenarios/P-sign-in/criteria-p1.md"
printf 'SOURCE-SECRET verbatim text\nowner: Petr Svoboda\n' > "$W/scenarios/P-sign-in/source-p1.md"
# A rejected scenario: its criteria, the judge's reason, no test (Product → Criteria, never a test).
mkdir -p "$W/scenarios/S-10"
printf '# S-10 — export the report\n\n## AC-1 — the export starts\nGiven a report\nWhen the owner exports it\nThen a file downloads\nsurface: ui\ntestable: yes\n' > "$W/scenarios/S-10/criteria-s10.md"
echo '{"verdict":"reject","reason":"The outcome is not observable on a screen.","acs":[{"id":"AC-1","ok":false,"problems":["no result a person can see"],"fix":"name what the screen shows"},{"id":"AC-2","ok":true}]}' > "$W/scenarios/S-10/judge-spec-s10.json"
cat > "$W/suite/tests/profile-sign-in.e2e.ts" <<'T'
test('P-sign-in AC-1: the dashboard shows', { session: 'owner', tags: ['profile-sign-in', 'ac-1'] },
  async ({ app }) => { await app.open('/'); });
T
cat > "$W/suite/tests/scenario-7.e2e.ts" <<'T'
/** @qi-summary Big uploads finish. @qi-area files */
test('S-7 AC-1: the upload finishes', { session: 'owner', tags: ['scenario-7', 'ac-1'] },
  async ({ app, agent }) => { await app.open('/files'); await agent.act('upload a large file'); });
T
mkdir -p "$W/inventory/c3"
echo '{"routes":{"/":{"title":"Home","navigates":{"Projects":"/projects","Files":"/files","Recent":"/files"},"links":["All files → /files"],"viewport":[1000,500],"boxes":[["nav","Projects",0,0,100,20],["headings","Welcome home",200,100,300,40],["links","All files",400,300,100,20],
   ["tabs","Recent",600,0,100,20],["rows","Quarterly plan",0,400,500,50,"/projects"]]},
 "/projects":{"title":"Projects","buttons":["Rename"],"viewport":[1000,500],"boxes":[["buttons","Rename",100,50,200,25],["tabs","Recent",600,0,100,20],["buttons","toString",0,0,50,20],["links","Files",0,100,50,20,"/files"],["tabs","Members",300,0,100,20],["headings","Members",0,200,100,20],["inputs","Members",0,250,100,20]],"navigates":{"Members":"/files"}},"/files":{"title":"Files"}}}' > "$W/inventory/c3/inventory.json"
echo '[{"number":42,"title":"Rename <b>projects</b>","state":"closed","closed_at":"2026-10-02T12:00:00Z","created_at":"2026-09-30T08:00:00Z","labels":[{"name":"area:projects"}],"user":{"login":"ann-writes"},"assignees":[{"login":"kim"},{"login":"<b>no</b>"}]},{"number":57,"title":"Upload progress","state":"open","labels":[]},{"number":63,"title":"Bulk delete","state":"open","labels":[]},{"number":65,"title":"A labelled pull request","state":"open","labels":[],"pull_request":{"url":"x"},"user":{"login":"dev-ann"},"assignees":[{"login":"bo"}],"body":"A long text first. Fixes #42"},{"number":67,"title":"Retest in progress","state":"open","labels":[{"name":"qa:retest"}]}]' > "$STUB_DIR/issues.json"
# Overview → Activity: the lock (never its session), the rows on their way, the waiting issues, the schedules.
mkdir -p "$W/env"; echo 'issues 2026-10-22T19:35:00Z SESSION-SECRET-ID' > "$W/env/LOCK"
printf '| 57 | def | c4 | b1 | - | in_progress | 2026-10-22T19:50:00Z |\n| 67 | jkl | c4 | b1 | - | in_progress | 2026-10-22T19:40:00Z |\n' >> "$W/QA.md"
echo '{"taken_utc":"2026-10-22T15:00:00Z","schedules":{"quality-inspector-issues-1h":{"enabled":true,"cron":"7 * * * *","task":"TASK-SECRET"},"quality-inspector-audit-weekly":{"enabled":null,"cron":"0 7 * * 5"},"other-agent-job":{"enabled":true,"cron":"0 1 * * *"}}}' > "$W/schedules.json"
# Overview → Needs attention: the open rows of the blocker register (docs/autonomy.md), written as a run
# writes them; a resolved row is gone, a row's notes file never travels.
export QI_WORDS_DIR="$SANDBOX"
SIG() { local f; f="$(mktemp "$SANDBOX/quality-inspector-signature.XXXXXX")"; printf '%s' "$*" > "$f"; echo "$f"; }
BL() { node "$SCRIPTS/blockers.mjs" "$@" >/dev/null; }
BL open --scope env --owner profile --stage up --build c3 --signature-file "$(SIG 'helm: a value is required')"
BL open --scope tests --test '#42' --test S-7 --owner unknown --stage replay --build c3 --signature-file "$(SIG 'no node advertises devices.kubevirt.io/kvm')"
BL open --scope preflight --owner unknown --stage issues --build none --signature-file "$(SIG 'issue listing failed for the target repository')"
BL open --scope delivery --owner platform --stage upload --build c3 --signature-file "$(SIG 'video served application/octet-stream')"
BL resolve B-4
mkdir -p "$W/blockers"; echo 'BLOCKER-NOTES-SECRET: what the agent examined' > "$W/blockers/B-1.md"

mkdir -p "$W/catalog/thumbs"; echo old > "$W/catalog/thumbs/issue-99-ac-1.jpg"; echo old > "$W/catalog/thumbs/issue-99-ac-1.full.webp"
printf '%s\n' '{"ts":"2026-10-02T14:05:00Z","run":"r","job":"issues","level":"info","event":"issue_done","msg":"issue=42 verdict=partial minutes=37 model_steps=120"}' \
  '{"ts":"2026-10-02T14:06:00Z","run":"r","job":"issues","level":"info","event":"issue_done","msg":"issue=420 verdict=failed minutes=5 model_steps=9"}' > "$W/logs/events-2026-10-02.jsonl"
# A problem's history: a job that names its check (the role, never the email) and a dismissal and a reopen.
mkdir -p "$W/dashboard"
printf '%s\n' '{"id":"J-1","utc":"2099-01-01T00:00:00Z","event":"queued","command":"run #42 AC-1","label":"Run the tests again","item":null,"role":"developer","platform":"viewer","email":"dev@example.invalid"}' \
  '{"id":"J-1","utc":"2099-01-01T00:05:00Z","event":"started"}' '{"id":"J-1","utc":"2099-01-01T00:20:00Z","event":"done","text":"The check passes on build c3."}' \
  '{"id":"J-2","utc":"2099-01-01T00:00:00Z","event":"queued","command":"run #77 AC-1","role":"admin","platform":"owner","email":"a@example.invalid"}' > "$W/dashboard/jobs.jsonl"
printf '%s\n' '{"utc":"2099-01-02T00:00:00Z","key":"0123456789abcdef","event":"dismissed","reason":"wont-fix","by":"tester","note":"later"}' \
  '{"utc":"2099-01-03T00:00:00Z","key":"0123456789abcdef","event":"reopened","by":"admin"}' '{"utc":"x","key":"bad","event":"eaten"}' > "$W/PROBLEMS-history.jsonl"
out="$(node "$SCRIPTS/catalog.mjs")"; rc=$?
assert_eq "catalog exits 0" 0 "$rc"
assert "summary" '.items == 6 and .changed == true and (.hash | test("^[0-9a-f]{12}$")) and (.thumbnails | test("none due|unavailable")) and .notes == []' "$out"
[ -e "$W/catalog/thumbs/issue-99-ac-1.jpg" ] || [ -e "$W/catalog/thumbs/issue-99-ac-1.full.webp" ] && { echo "  a thumbnail of a gone item was kept"; FAILED=1; }
html="$(cat "$W/catalog/index.html")"
page_data() { node -e 'const h=require("fs").readFileSync(process.argv[1],"utf8");const m=h.match(/<script type="application\/json" id="qi-catalog-data">([\s\S]*?)<\/script>/);process.stdout.write(m[1])' "$W/catalog/index.html"; }
data="$(page_data)"
# A criterion quotes its source verbatim (docs/acceptance-criteria.md); a `## Q-<k>` section of a
# contradiction is no criterion.
assert "a criterion quotes its source, and a Q section is no criterion" '(.items[] | select(.key == "issue-42/AC-1") | .quote == "The owner renames a project. The tasks stay with it.")
  and ([.items[] | select(.key | test("/Q-"))] | length == 0)' "$data"
# A criterion's source (docs/acceptance-criteria.md → from:), else the file's source: line; the test in plain
# words (docs/test-authoring.md → @qi-scenario); what was expected and what was there instead, never for a pass.
assert "a criterion's source, the test in plain words, expected and wrong" '(.items[] | select(.key == "issue-42/AC-1") | .from == {kind: "done-when"})
  and (.items[] | select(.key == "issue-42/AC-2") | .from == {kind: "comment", date: "2026-10-02"})
  and (.suites[] | select(.key == "issue-42") | .scenario == ["The owner opens Projects and renames a project, with the menu of the project.", "The list shows the new name, with its task."])
  and (.suites[] | select(.key == "scenario-7") | .scenario == [])
  and ([.. | objects | select(.wrong == "A PASS HAS NO WRONG" or .expected == "A PASS EXPECTS NOTHING")] | length == 0)' "$data"
# The viewer's script parses: no test drives the page, so a syntax error would ship silently.
node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");require("fs").writeFileSync(process.argv[2],[...s.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((x)=>x[1]).join("\n"))' \
  "$SCRIPTS/catalog/viewer.html" "$SANDBOX/viewer.js" && node --check "$SANDBOX/viewer.js" 2>/dev/null
assert_eq "the viewer's script parses" 0 "$?"
# A run's window is {from, to} with a build tag and a time at each end (docs/regression.md -> step 7):
# it prints as text, never `[object Object]`. A side panel opens at half the screen (docs/catalog.md).
win="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const f=(s.match(/^function winText\([\s\S]*?^}$/m)||[""])[0];eval(f);process.stdout.write(winText({from:{tag:"c1",utc:"2026-10-24T02:02:55Z"},to:{tag:"c2",utc:"2026-10-25T21:36:01Z"}}))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: a run's window as text, never [object Object]" "c1 · 2026-10-24 02:02 → c2 · 2026-10-25 21:36" "$win"
# Problems found (docs/catalog.md → A problem's number): the data's problems, the same model as the new page's —
# a problem with a run up to the build looked at, its state (a dismissal by any of its keys), the open, the
# most severe, then the newest first.
prob="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
const line=(n)=>(s.match(new RegExp(`^const ${n} = .*$`,"m"))||[""])[0];
const until=(n,next)=>{const a=s.indexOf(`const ${n} = `);return s.slice(a,s.indexOf(`\nconst ${next} `,a));};
const block=s.slice(s.indexOf("const PS = "),s.indexOf("function viewProblems()"));
const it=(id)=>({key:`i42/${id}`,ref:"#42",id,label:`#42 ${id}`,origin:{kind:"issue"}});
var ALL=[it("AC-1"),it("AC-2")];var byKey=new Map(ALL.map((i)=>[i.key,i]));
const run=(n,utc)=>({id:`x${n}`,rid:`R-${n}`,type:"regression",utc});
var runs=[run(1,"2026-10-01T03:00:00Z"),run(2,"2026-10-02T03:00:00Z"),run(3,"2026-10-03T03:00:00Z"),run(4,"2026-10-04T03:00:00Z")];var runsAt=runs;
var D={problems:[{id:"F-1",key:"k1",keys:["k1","The product could not start|"],title:"The product could not start",cause:"environment",severity:"high",about:[],runs:["R-1","R-4"],state:"gone",checks:[]},
  {id:"F-2",key:"k2",keys:["k2"],title:"Renaming loses the tasks",cause:"product",severity:"critical",about:["#42 AC-1"],runs:["R-2","R-3"],state:"open",checks:[{key:"i42/AC-1",state:"shows"}]},
  {id:"F-3",key:"k3",keys:["k3"],title:"The old check",cause:"test",about:["#42 AC-2"],runs:["R-3"],state:"replaced",checks:[{key:"i42/AC-2",state:"gone"}]},
  {id:"F-4",key:"k4",keys:["k4","Dismissed|"],title:"Dismissed",cause:"product",about:[],runs:["R-4"],state:"open",checks:[]},
  {id:"F-5",key:"k5",keys:["k5"],title:"Not on the page",cause:"product",about:[],runs:["R-9"],state:"open",checks:[]}],problems_dismissed:[{key:"Dismissed|"}]};
eval([...["str","arr","own","num","casesOf","PROB_RE","problemRef","CERTAINTY"].map(line),until("CAUSE","CAUSE_OF"),until("PROBLEM_SEV","analysisIn"),block].join("\n").replace(/^const /gm,"var "));
process.stdout.write(problemsFound().map((g)=>[g.id,g.st,g.runs,g.sev||"-",g.refs.join("+")||"-"].join("|")).join(";"))' "$SCRIPTS/catalog/viewer.html" 2>&1)"
assert_eq "the viewer: the data's problems with their state, dismissed by an old key; the open, most severe and newest first" \
  "F-2|open|2|critical|#42 AC-1;F-1|gone|2|high|-;F-4|dismissed|1|-|-;F-3|replaced|1|-|#42 AC-2" "$prob"
dw=0
grep -q 'width:min(var(--dw,max(360px,50vw)),100%)' "$SCRIPTS/catalog/viewer.html" && grep -q 'right:min(var(--dw,max(360px,50vw)),100%)' "$SCRIPTS/catalog/viewer.html" && dw=1
assert_eq "the viewer: a side panel opens at half the screen" 1 "$dw"
# Every move to another place is a history step the browser's back undoes, with an in-memory "back" where
# the frame may not touch the history (docs/catalog.md → Links and navigation).
nav="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
process.stdout.write([/history\[push \? .pushState. : .replaceState.\]/, /addEventListener\(.popstate./, /^function back\(\)/m, /^function originDrawer\(/m, /onclick: back \}/].map((re)=>re.test(s)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: history steps, popstate, back, the origin panel" 11111 "$nav"
# Nothing goes to the agent but from the box at the bottom: one sendPrompt call, inside askAgent.
send="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const calls=[...s.matchAll(/\.sendPrompt\(/g)].length;
const box=(s.match(/^function askAgent\([\s\S]*?^}$/m)||[""])[0];process.stdout.write(`${calls}:${(box.match(/\.sendPrompt\(/g)||[]).length}`)' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer sends to the agent only from the box" "1:1" "$send"
# A filter of a view refines the place: the run-type chips and a picked map control add no history step.
refine="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
process.stdout.write([/go\(\{ rt: /.test(s), /go\(\{ hs: /.test(s), /onclick: \(\) => pickRt\(k\)/.test(s), /pickHs\(S\.hs === k/.test(s)].map((x)=>x?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: a run type and a map control are refinements, not steps" 0011 "$refine"
# A scenario request the page sends has one shape (docs/scenarios.md → A request from the dashboard).
scen="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const m=s.match(/^const SCEN_RE = (\/.*\/);$/m);const re=eval(m[1]);
const w="Rename a project and save: the new name shows in the list.";
const t=[`test this scenario: On the page /projects/:id, the button "Save": ${w}`, `test this scenario: On the page /: ${w}\nAnd then the list is sorted.`,
  "test this scenario: On the page /projects: too short", `promote #42: ${w}`, `test this scenario: On the page /x, the button "a"b": ${w}`,
  `test this scenario: On the page /x: ${w}\u0007`, `test this scenario: On the page /x: ${"a".repeat(2001)}`];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "a scenario request: the composed shape only, bounded, no control characters" 1100000 "$scen"
# The Test builder's steps go out as that scenario request, or as the operator's live walk in the same
# bounded shape (docs/catalog.md → Test builder, docs/on-demand.md → "walk these steps live").
walk="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const WALK_RE = (\/.*\/);$/m)[1]);
const sc=eval(s.match(/^const SCEN_RE = (\/.*\/);$/m)[1]);
const w="1. Open: /agents\n2. Do: Click the button \"Send\"\n3. Check: The chat shows the message";
const t=[`walk these steps live: On the page /agents: ${w}`, `walk these steps live: On the page /agents, the button "Send": ${w}`, "walk these steps live: On the page /: short",
  `walk these steps live: On the page /x: ${w}\u0007`, `walk these steps live: On the page https://x.example/: ${w}`, `walk these steps live: On the page /x: ${"a".repeat(2001)}`];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join("") + (sc.test(`test this scenario: On the page /agents: ${w}`)?1:0)
  + [/allowed = \(t\) => CMD_RE\.test\(t\) \|\| SCEN_RE\.test\(t\) \|\| WALK_RE\.test\(t\) \|\| DISCUSS_RE\.test\(t\);/, /\[.builder., .Test builder., /, /builder: viewBuilder \}/].map((r)=>r.test(s)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the Test builder: its walk command bounded like a request, its steps a scenario request, the view drawn" 1000001111 "$walk"
# A report opens only by its own link: the page never asks the agent to open one (docs/catalog.md → Content).
cmd="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
process.stdout.write([re.test("open the report abc123"), /open the report/.test(s), /sendPrompt\(c\)/.test(s)].map((x)=>x?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "no command opens a report" 000 "$cmd"
# Each kind of control says what it does (docs/catalog.md → Explained on the page): a move, a new tab, a command.
kinds="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
process.stdout.write([/^function goLink\(/m, /^const extLink = /m, /class: .btn agent., type: .button., .data-kind.: .agent./, /^const prepBtn = /m, /^function showTip\(/m].map((re)=>re.test(s)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: go links, new-tab links, agent commands, prepared commands, tooltips" 11111 "$kinds"
# Five sections, each view in exactly one; Home's agent look and the blocker commands are page commands;
# Home's "Ask for a test" sends the scenario shape with any page (docs/catalog.md → Home).
sec="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
const V=eval(s.match(/^const VIEWS = (\[[\s\S]*?\]\]);$/m)[1]);const S=eval(s.match(/^const SECTIONS = (\[[\s\S]*?\]\]);$/m)[1]);
const ids=S.map((x)=>x[0]);const cmd=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);const sc=eval(s.match(/^const SCEN_RE = (\/.*\/);$/m)[1]);
process.stdout.write([S.length===5, V.every((v)=>ids.includes(v[3])), ids.every((k)=>V.some((v)=>v[3]===k)), V.length===13,
  cmd.test("look into what needs attention"), cmd.test("show blockers"), cmd.test("retry B-3"), !cmd.test("look into what needs attention now"), !cmd.test("retry B-3; rm -rf /"),
  sc.test("test this scenario: On the page /: A user uploads a file. The file shows in the list.")].map((x)=>x?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: five sections hold every view; the agent look and the blocker commands; Home asks for a test" 1111111111 "$sec"
# A link to another site opens by the page's script, also in a frame; with no new tab, a box shows the address.
ext="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
process.stdout.write([/^function openExt\(/m, /window\.open\(href, ._blank.\)/, /^\s*linkBox\(href\);/m, /document\.addEventListener\(.click., \(e\) => \{\n\s*if \(e\.defaultPrevented/].map((re)=>re.test(s)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer opens a link to another site by its script, else shows its address" 1111 "$ext"
# Day / night (docs/catalog.md → Day / night): the system's dark tokens and the switch's dark tokens are the same set.
dark="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
const sys=(s.match(/@media \(prefers-color-scheme:dark\)\{:root:not\(\[data-theme=light\]\)\{([^}]*)\}\}/)||[])[1];
const pick=(s.match(/:root\[data-theme=dark\]\{([^}]*)\}/)||[])[1];
process.stdout.write(sys&&pick&&sys.includes("--bg:")&&sys===pick?"same":"differ")' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: the dark colours of the system and of the switch are the same" same "$dark"
# Gherkin (docs/catalog.md → Gherkin): criteria only, in their frozen words, the ref named when a list spans origins.
gk="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");
const fn=(s.match(/^function gherkinText\([\s\S]*?^}$/m)||[""])[0];
const str=(v)=>(v==null?"":String(v)), num=(r)=>{const m=str(r).match(/\d+/);return m?+m[0]:0;};
const gherkinText=eval(`(${fn})`);
process.stdout.write(gherkinText("Upload", [
 {kind:"criterion",ref:"S-7",id:"AC-1",name:"listed",given:"a file",when:"they upload\n it",then:"it is listed",testable:true},
 {kind:"exploration",ref:"#42",id:"EX-1",name:"x",given:"g",when:"w",then:"t"},
 {kind:"criterion",ref:"#42",id:"AC-2",name:"cache",given:null,when:"w",then:"t",testable:false}]))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the viewer: Copy as Gherkin" "# Exported from the test catalog.
# The frozen acceptance criteria, in words. No step definitions run them.
Feature: Upload

  @not-testable
  Scenario: #42 AC-2 — cache
    When w
    Then t

  Scenario: S-7 AC-1 — listed
    Given a file
    When they upload it
    Then it is listed" "$gk"
assert "activity: lock without its session, rows on their way, waiting issues, own schedules only" '.activity.lock == {"owner":"issues","since":"2026-10-22T19:35:00Z"}
  and ([.activity.issues[] | {issue, status, build}] == [{"issue":57,"status":"in_progress","build":"c4"},{"issue":67,"status":"in_progress","build":"c4"}])
  and .activity.budget_min == 150
  and .activity.schedules.list == [{"name":"quality-inspector-issues-1h","enabled":true,"cron":"7 * * * *"},{"name":"quality-inspector-audit-weekly","enabled":null,"cron":"0 7 * * 5"}]' "$data"
assert "activity: waiting holds the open issues only — no pull request, no issue already in progress" '.activity.waiting == [{"issue":63,"title":"Bulk delete","kind":"new"}]' "$data"
case "$html" in (*SESSION-SECRET-ID*|*TASK-SECRET*) echo "  the lock's session or a schedule's task reached the page"; FAILED=1;; esac
assert "schema and header" '.schema == "qi-catalog/v1" and .agent.display_name == "QA Bot" and .target == "acme/widgets" and .issue_url == "https://github.com/acme/widgets/issues/{n}"' "$data"
i='.items[] | select(.key == "issue-42/AC-1")'
assert "AC-1 from criteria, test and SUITE" "$i"' | .tier == "regression" and .then == "the project shows its new name with the task" and .area == "projects"
  and .summary == "Renaming a project keeps its tasks." and .session == "owner" and .pages == ["/projects"] and .evidence == "platform://artifacts/abc123"
  and .origin.title == "Rename <b>projects</b>" and .origin.labels == ["area:projects"] and .origin.state == "closed"' "$data"
assert "AC-1 steps" "$i"' | [.steps[].kind] == ["open","act","shot","expect"] and (.steps[1].text | test("\\{name\\}-2"))' "$data"
assert "AC-1 history: issue verdict, healed night, implied unchanged night" "$i"' | [.history[] | .run + ":" + .value] == ["issue:verified","regression:healed","regression:unchanged"] and .verdict.build == "c3"' "$data"
assert "AC-1 heals and flakes" "$i"' | .heals == [{"utc":"2026-10-10T03:30:00Z","build":"c2","basis":"ui-map"}] and .flaky[0].passes == 2' "$data"
assert "a risk check in observe mode is no item and no run entry" '([.items[] | select(.key == "issue-42/EX-2")] | length == 0)
  and ([.runs[]? | .entries[]? | select(.key == "issue-42/EX-2")] | length == 0)' "$data"
assert "AC-2 not testable" '.items[] | select(.key == "issue-42/AC-2") | .testable == false and .tier == "untracked" and .verdict.value == "not-testable"' "$data"
assert "EX-1 exploration" '.items[] | select(.key == "issue-42/EX-1") | .kind == "exploration" and .tier == "exploratory" and (.history | all(.run != "regression")) and .session == "viewer" and .then == "renaming is not offered" and .checks.agent_asserts == 1' "$data"
assert "scenario item" '.items[] | select(.key == "scenario-7/AC-1") | .origin == {"kind":"scenario","ref":"S-7","title":"upload a <i>large</i> file","source":"slack","frozen_utc":null,"status":"reported","result":{"verdict":"passed","build":"c1","utc":"2026-10-04T10:03:11Z"},"judge":null,"judge_verdict":null,"judge_acs":[],"duplicate_of":null,"file":null,"owner":null,"received_utc":"2026-10-04T09:40:00Z","basis":null,"basis_issue":null} and .verdict.value == "passed"
  and .summary == "Big uploads finish." and .area == "files" and [.steps[].kind] == ["open","act"]' "$data"
assert "profile scenario item" '.items[] | select(.key == "profile-sign-in/AC-1") | .origin == {"kind":"scenario","ref":"P-sign-in","title":"the owner signs in","source":"profile","frozen_utc":null,"status":"reported","result":{"verdict":"passed","build":"c1","utc":"2026-10-05T03:10:00Z"},"judge":null,"judge_verdict":null,"judge_acs":[],"duplicate_of":null,"file":"scenarios/sign-in.md","owner":"Petr Svoboda","received_utc":null,"basis":null,"basis_issue":null} and .tier == "regression" and .then == "the dashboard shows"' "$data"
# People (docs/catalog.md → People): the issue's author and assignees (a login GitHub would not allow is
# dropped), the labelled pull request that closes it with its author and assignees; no further ask then.
assert "people: the issue's author, assignees and the pull request that closes it" "$i"' | .origin.author == "ann-writes" and .origin.assignees == ["kim"]
  and .origin.prs == [{"number":65,"state":"open","author":"dev-ann","assignees":["bo"]}]' "$data"
grep -q 'sort=updated' "$STUB_DIR/gh.calls" && { echo "  a closer was asked for although the labelled pull request names it"; FAILED=1; }
# An issue the listing does not have (the QA label on its pull request only): its author, title and state
# from the issue the run kept (issues/<n>/issue-<ac_hash>.json); it never joins the waiting issues.
cp "$STUB_DIR/issues.json" "$W/issues.keep"
jq -c '[.[] | select(.number != 42)]' "$W/issues.keep" > "$STUB_DIR/issues.json"
echo '{"number":42,"title":"Rename projects (kept)","state":"closed","user":"kept-author","labels":[],"closed_at":"2026-10-02T12:00:00Z"}' > "$W/issues/42/issue-abc.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data2="$(page_data)"
assert "an issue not listed: its author, title and state from the kept issue" "$i"' | .origin.author == "kept-author" and .origin.title == "Rename projects (kept)" and .origin.state == "closed" and .origin.labels == []' "$data2"
assert "an issue not listed never waits" '[.activity.waiting[]?.issue] | index(42) == null' "$data2"
mv "$W/issues.keep" "$STUB_DIR/issues.json"; rm -f "$W/issues/42/issue-abc.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
# The tests (docs/dashboard-page.md → A test's page): one per test file, its group, checks and criteria, who asked.
assert "the tests: one per test file, grouped by where they came from" '[.suites[] | .key + ":" + .group] == ["issue-42:issues","profile-sign-in:product","scenario-7:requested"]' "$data"
assert "a test's checks are what its file covers; a criterion with none stays out" '.suites[] | select(.key == "issue-42") | .ref == "#42" and .tier == "regression"
  and (.checks | index("issue-42/AC-1")) != null and (.checks | index("issue-42/EX-1")) != null and .criteria == ["issue-42/AC-2"] and .asked.via == "github"' "$data"
# Where a criterion comes from (docs/catalog.md → Where it comes from): a scenario's words as received, without
# its title and header lines (ids, not words for a reader); a profile scenario's file as written; when each was
# received and frozen; an issue's opening time.
assert "a scenario's words as received: no title, no header lines" '.spec_texts["S-7"] == "## Message (verbatim)\n\nREQUEST-WORDS please test the upload, my boss asked <@U0SECRETUSER>"
  and .spec_texts["P-sign-in"] == "SOURCE-SECRET verbatim text\nowner: Petr Svoboda"' "$data"
assert "a scenario's origin: when it was received; an issue's: when it was opened and frozen" '(.items[] | select(.key == "scenario-7/AC-1") | .origin.received_utc == "2026-10-04T09:40:00Z" and .origin.basis == null)
  and (.items[] | select(.key == "issue-42/AC-1") | .origin.created_utc == "2026-09-30T08:00:00Z" and .origin.frozen_utc == "2026-10-02T13:40:02Z")' "$data"
# A scenario's criterion names its source (docs/acceptance-criteria.md → A scenario's sources): an issue with its
# title and author, whom a reader asks.
assert "a scenario's criterion: its quote and the issue it comes from, with the issue's author" '.items[] | select(.key == "scenario-7/AC-1")
  | .quote == "REQUEST-SECRET the owner uploads a large file" and .from == {"kind":"issue","issue":42,"title":"Rename <b>projects</b>","author":"ann-writes"}' "$data"
assert "a requested test: who asked, from its first run" '.suites[] | select(.key == "scenario-7") | .asked == {"via":"slack","who":"Jana Nováková","why":"scenario request"} and .first_run == "2026-10-04T10:00:00Z"' "$data"
assert "a problem's history: the jobs about it (a role, no email), the dismissals and reopens" '(.problems[] | select(.title == "The tab moved") | .jobs == [{"id":"J-1","utc":"2099-01-01T00:00:00Z","command":"run #42 AC-1","label":"Run the tests again","role":"developer","state":"done","started":"2099-01-01T00:05:00Z","finished":"2099-01-01T00:20:00Z","text":"The check passes on build c3."}] and .changes == [] and .bug_events == [])
  and ([.problems_history[] | [.event, .by, .reason]] == [["dismissed","tester","wont-fix"],["reopened","admin",null]]) and (tostring | test("example.invalid") | not)' "$data"
assert "a rejected scenario: its criteria and the judge's reason, never a test" '(.items[] | select(.key == "scenario-10/AC-1") | .file == null and .origin.status == "rejected" and .origin.judge == "The outcome is not observable on a screen." and .origin.judge_verdict == "reject"
  and .origin.judge_acs == [{"id":"AC-1","problems":["no result a person can see"],"fix":"name what the screen shows"}])
  and ([.suites[] | select(.ref == "S-10")] | length == 0)' "$data"
assert "nights and builds" '(.nights | length) == 2 and .nights[0].counts.healed == 1 and ([.builds[].id] | index("c3")) != null' "$data"
# What a build is (docs/catalog.md → Builds): work/builds/<build>.json from env.sh up; a kept Environment's
# label and expiry only; a commit that is not a hex id dropped; the commit link for people.
mkdir -p "$W/builds"
echo '{"build":"c3","version":"0.3.2-dev-0123456789ab","commit":"0123456789ab","published_utc":"2026-10-14T05:00:00Z"}' > "$W/builds/c3.json"
echo '{"build":"c2","version":"x","commit":"not-a-sha","published_utc":"soon"}' > "$W/builds/c2.json"
echo '[{"name":"qi-1","label":"issue-42","build":"c3","url":"https://SECRET-ENV-URL","account":"qa-owner","kept_utc":"2026-10-14T06:00:00Z","expires_utc":"2026-10-17T06:00:00Z"}]' > "$W/ENVIRONMENTS.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data3="$(page_data)"
assert "a build: its version, commit, publish time and a kept Environment without its address" '(.builds[] | select(.id == "c3") | .version == "0.3.2-dev-0123456789ab" and .commit == "0123456789ab" and .published_utc == "2026-10-14T05:00:00Z" and .kept == [{"label":"issue-42","expires_utc":"2026-10-17T06:00:00Z"}])
  and (.builds[] | select(.id == "c2") | .commit == null and .published_utc == null) and (.commit_url | endswith("/acme/widgets/commit/{sha}"))' "$data3"
case "$data3" in (*SECRET-ENV-URL*|*qa-owner*) echo "  a kept Environment's address or account reached the page"; FAILED=1;; esac
rm -rf "$W/builds" "$W/ENVIRONMENTS.json"; node "$SCRIPTS/catalog.mjs" >/dev/null
assert "runs: newest first; nights, an environment failure, issue and scenario runs" '[.runs[] | .type + ":" + (.ref // "-") + ":" + .build + ":" + .verdict]
  == ["regression:-:c3:unchanged","regression:-:c2:healed","regression:-:c2:environment","scenario:S-7:c1:passed","issue:#42:c1:partial"]' "$data"
assert "runs: each its report's number, R-1 the oldest, kept in work/catalog/runs.json" '[.runs[] | .id] == ["R-5","R-4","R-3","R-2","R-1"]' "$data"
assert "the numbers given" '.next == 6 and (.ids | length) == 5' "$(cat "$W/catalog/runs.json")"
assert "an environment failure: its step, cause, repair, next step and evidence" '.runs[2].failure == {"stage":"up","exit":4,"cause":"The image pull was refused.","repair":"Reset and up again: the same refusal.","next":"The operator adds the registry to the egress.","evidence":["pull refused","x"]}
  and .runs[1].failure == null' "$data"
assert "a run's length: a night from its due line, an issue run from issue_done, a scenario from its file with its cost" '[.runs[] | [.secs, .cost_usd]]
  == [[3000,null],[null,null],[null,null],[900,1.23],[2220,null]]' "$data"
assert "who started each run: from where, who and why; an unknown source dropped, a file without one says nothing" '[.runs[] | .trigger]
  == [null,{"via":"schedule","who":"Regression run","why":"nightly regression of the new build c2"},null,{"via":"slack","who":"Jana Nováková","why":"scenario request"},{"via":"github","who":null,"why":"label qa:ready on #42"}]' "$data"
assert "a night: its entries, change context and signal counts, its report" '.runs[1] | .entries == [{"key":"issue-42/AC-1","value":"healed","cause":null,"why":"The tab moved to the side bar."}] and .previous == "c1"
  and .issues == [{"number":40,"title":"Projects get tabs"}] and (.ui_diff | test("To-dos")) and .signals == {"console_errors_new":1,"slow_tests":0} and .report == "https://share.example/a/Night2Slug" and .counts.healed == 1' "$data"
assert "an issue run: its verdicts and report; a scenario run: its link" '(.runs[4] | .entries == [{"key":"issue-42/AC-1","value":"verified","cause":null},{"key":"issue-42/AC-2","value":"not-testable","cause":null},{"key":"issue-42/EX-1","value":"observation","cause":null}]
  and .report == "platform://artifacts/abc123" and .baseline == "b1") and .runs[3].report == "https://claude.ai/artifact/s7"
  and (.items[] | select(.key == "scenario-7/AC-1") | .evidence) == "https://claude.ai/artifact/s7"' "$data"
assert "hotspots: a page-only control names its tests; a nav item stands for its page" '(.pages[] | select(.pattern == "/projects") | .viewport == [1000,500]
  and .hotspots[0] == {"kind":"buttons","name":"Rename","box":[0.1,0.1,0.2,0.05],"items":["issue-42/AC-1","issue-42/EX-1"]})
  and (.pages[] | select(.pattern == "/") | .hotspots[0:2] == [{"kind":"nav","name":"Projects","box":[0,0,0.1,0.04],"to":"/projects","items":["issue-42/AC-1","issue-42/EX-1"]},
    {"kind":"headings","name":"Welcome home","box":[0.2,0.2,0.3,0.08],"items":[]}])
  and (.pages[] | select(.pattern == "/") | .hotspots[2] | .kind == "links" and .name == "All files" and .to == "/files") and (.pages[] | select(.pattern == "/files") | .hotspots == [])' "$data"
assert "hotspots: a tab walks where it led on its own page, a list row and a link where their link leads; nothing by an inherited name, nor for a heading or a field of a clicked tab's name" '(.pages[] | select(.pattern == "/") | .hotspots[3:5] == [{"kind":"tabs","name":"Recent","box":[0.6,0,0.1,0.04],"to":"/files","items":["scenario-7/AC-1"]},
    {"kind":"rows","name":"Quarterly plan","box":[0,0.8,0.5,0.1],"to":"/projects","items":["issue-42/AC-1","issue-42/EX-1"]}])
  and (.pages[] | select(.pattern == "/projects") | (.hotspots[1] | has("to") | not) and (.hotspots[2] | has("to") | not) and .hotspots[3].to == "/files" and [.hotspots[4:7][] | .to] == ["/files",null,null])' "$data"
assert "collections" '.collections == [{"name":"Upload","members":["#42","S-7 AC-1"]}]' "$data"
assert "control center: the modules' state" '(.modules.modules | length) == 17 and (.modules.modules[] | select(.id == "ui-sweep") | .state == "disabled") and .interactive == false and (.modules | has("generated_utc") | not)' "$data"
assert "design findings: register fields, a crop, nothing else" '(.design | length) == 2 and (.design[0] | .id == "D-1" and .saw == "Text of “Rename” button is clipped" and (.crop | test("^i[0-9]+$")) and (has("shot") | not) and (has("box") | not))
  and .design[1].status == "dismissed" and .design[1].crop == null' "$data"
assert "findings: validation and stress as they are, security only counted" '.findings.validation.cases[0].message == "[value-intact] changed" and .findings.stress.checks[0].id == "STRESS-API-2"
  and .findings.security == {"candidate":"c1","utc":null,"counts":{"critical":0,"high":2,"medium":1},"report":"platform://artifacts/sec1"}' "$data"
assert "findings: no property run yet is null" '.findings.property == null' "$data"
assert "requests on their way: id, source, state, title" '.findings.requests == [{"id":"S-9","source":"dashboard","status":"queued","build":null,"verdict":null,"utc":"2026-10-22T08:00:00Z","title":null},
  {"id":"S-10","source":"slack","status":"rejected","build":null,"verdict":null,"utc":"2026-10-21T08:00:00Z","title":"export the report"}]' "$data"
assert "profile scenarios to adopt: id, the file's title, kind and when, in the nightly order" '.findings.profile_queue == {"cap":3,"list":[
  {"id":"P-sign-in","title":"Sign-in","kind":"changed","when":"next"},{"id":"P-upload","title":"Upload a <b>file</b>","kind":"new","when":"next"}]}' "$data"
assert "a focus run, its checks without their notes" '.findings.focus == [{"run":"upload-c3","area":"Upload","build":"c3","utc":null,"checks":[{"id":"FX-1","heuristic":"negative-path","given":null,"when":null,"expected":"refused visibly","verdict":"observation","severity":"minor"}]}]' "$data"
assert "areas for a focus" '.areas | index("projects") != null and index("files") != null' "$data"
assert "coverage pages" '[.pages[] | {pattern, covered, nav}] | (map(select(.pattern == "/projects"))[0] == {"pattern":"/projects","covered":"regression","nav":"Projects"})
  and (map(select(.pattern == "/files"))[0].covered == "exploratory")' "$data"
# The agent's analysis and its sentence on a result are written for the page (docs/reporting.md →
# The agent's analysis): text only, a bad cause or reference dropped, a problem without a title dropped.
assert "a night: the agent's analysis" '(.runs[1].analysis | .problems[0].key | test("^[0-9a-f]{16}$")) and (.runs[1].analysis | del(.problems[].key)) == {"summary":"One check was repaired.","next":null,"problems":[{"title":"The tab moved","cause":null,"severity":"low","certainty":"high",
  "about":["#42 AC-1","#42"],"what":"The tab is not in the top bar.","where":"/projects","why":"The new build moved it.","fix":"Nothing: the agent repaired the check.","next":null,"owner":"operator","pre_existing":false}]}
  and .runs[4].analysis == null' "$data"
assert "a result's sentence in the history of its test case" '[.items[] | select(.key == "issue-42/AC-1") | .history[] | select(.build == "c2")][0].why == "The tab moved to the side bar."' "$data"
assert "the open blockers: the register's fields, the signature as the agent's own text" '[.blockers[] | {id, scope, tests, owner, stage, signature, build, hits}] == [
  {"id":"B-1","scope":"env","tests":[],"owner":"profile","stage":"up","signature":"helm: a value is required","build":"c3","hits":1},
  {"id":"B-2","scope":"tests","tests":["#42","S-7"],"owner":"unknown","stage":"replay","signature":"no node advertises devices.kubevirt.io/kvm","build":"c3","hits":1},
  {"id":"B-3","scope":"preflight","tests":[],"owner":"unknown","stage":"issues","signature":"issue listing failed for the target repository","build":null,"hits":1}]
  and all(.blockers[]; (.first_utc | test("^[0-9-]{10}T[0-9:]{8}Z$")) and (.retry_utc | test("^[0-9-]{10}T[0-9:]{8}Z$")) and (has("told") or has("last_utc") or has("notes") | not))' "$data"
# The viewer knows every scope and owner of the register, no more.
sync="$(node -e 'const fs=require("fs");const v=fs.readFileSync(process.argv[1],"utf8");const b=fs.readFileSync(process.argv[2],"utf8");
const keys=(name)=>[...(v.match(new RegExp(`^const ${name} = \\{\\n([\\s\\S]*?)\\n\\};`,"m"))||["",""])[1].matchAll(/^  (\w+): \[/gm)].map((m)=>m[1]).sort().join(",");
const list=(name)=>eval(b.match(new RegExp(`^const ${name} = (\\[.*\\]);$`,"m"))[1]).sort().join(",");
process.stdout.write(`${keys("BLOCKER_SCOPE")===list("SCOPES")}:${keys("BLOCKER_OWNER")===list("OWNERS")}`)' "$SCRIPTS/catalog/viewer.html" "$SCRIPTS/blockers.mjs" 2>/dev/null)"
assert_eq "the viewer names every scope and owner of blockers.mjs" "true:true" "$sync"
for secret in NOTE-SECRET LESSON-SECRET SEC-SECRET FOCUS-NOTE-SECRET BLOCKER-NOTES-SECRET; do
  case "$html" in (*"$secret"*) echo "  not test-related, must not be in the page: $secret"; FAILED=1;; esac
done
case "$html" in (*'<b>projects'*|*'<i>large'*) echo "  data not escaped inside the page"; FAILED=1;; esac

# Stable hash; `changed` follows the published hash.
h1="$(jq -r .hash <<<"$out")"; echo "$h1" > "$W/catalog/published.hash"
out2="$(node "$SCRIPTS/catalog.mjs")"
assert "same data, same hash, unchanged" '.hash == "'"$h1"'" and .changed == false' "$out2"
assert "a failed issues listing is a note, not a failure" '.notes | any(test("issue labels and state unavailable"))' "$(STUB_GH_FAIL=1 node "$SCRIPTS/catalog.mjs")"
printf '| Smoke | #42 AC-1 |\n' >> "$W/CATALOG.md"
assert "a collection change changes the hash" '.changed == true' "$(node "$SCRIPTS/catalog.mjs")"

# A drifted file is not run: the trailing nights that skipped a drift show `drift`, not `unchanged`.
printf '2026-10-13T03:00:00Z ran candidate=c4 unchanged=0 relearned=0 healed=0 needs_review=0 superseded=0 flaky=0 regression=0 blocked=0 drift=1\n' >> "$W/REGRESSION.log"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "a drifted test's skipped night is drift, its run nights stay" "$i"' | .drift == true and ([.history[] | select(.run == "regression") | .value] == ["healed","unchanged","drift"]) and .verdict.value == "drift"' "$data"

# Images within the budget, the regression tier first; the rest is dropped.
head -c 900 /dev/zero | tr '\0' 'x' > "$W/catalog/thumbs/issue-42-ac-1.jpg"; cp "$W/catalog/thumbs/issue-42-ac-1.jpg" "$W/catalog/thumbs/scenario-7-ac-1.jpg"
out="$(QI_CATALOG_IMG_BUDGET=2000 node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "the regression still and a design crop fit, the other still is dropped" '.images == 2 and .dropped_images == 1' "$out"
assert "a design crop comes before the other tiers' stills" '.design[0].crop != null' "$data"
assert "the regression-tier still wins the budget" '(.items[] | select(.key == "issue-42/AC-1") | .still) != null and (.items[] | select(.key == "scenario-7/AC-1") | .still) == null' "$data"
assert "all fit in the default budget" '.images == 3 and .dropped_images == 0' "$(node "$SCRIPTS/catalog.mjs")"
# The product map's page shots come after the regression tier's stills and the design crops, before the other stills.
cp "$W/catalog/thumbs/issue-42-ac-1.jpg" "$W/catalog/thumbs/map-projects.jpg"
out="$(QI_CATALOG_IMG_BUDGET=2600 node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "the regression still, the design crop and the page shot fit; one is dropped" '.images == 3 and .dropped_images == 1' "$out"
assert "the page shot wins over a non-regression still" '(.items[] | select(.key == "issue-42/AC-1") | .still) != null
  and (.pages[] | select(.pattern == "/projects") | .shot) != null and (.items[] | select(.key == "scenario-7/AC-1") | .still) == null' "$data"
rm -f "$W/catalog/thumbs/map-projects.jpg"
# The sharp copies: after every small one, in the same order; a place keeps its small one when its sharp copy does not fit.
head -c 900 /dev/zero | tr '\0' 'y' > "$W/catalog/thumbs/issue-42-ac-1.full.webp"
out="$(node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "a sharp copy is embedded beside its small one" '.images == 4 and .sharp_images == 1 and .sharp_dropped == 0' "$out"
assert "the sharp copy is a WebP, the small one stays" '(.items[] | select(.key == "issue-42/AC-1") | .still != null and .still_sharp != null and .still != .still_sharp)
  and (.images[(.items[] | select(.key == "issue-42/AC-1") | .still_sharp)] | startswith("data:image/webp;base64,"))
  and (.items[] | select(.key == "scenario-7/AC-1") | .still_sharp == null)' "$data"
head -c 20000 /dev/zero | tr '\0' 'y' > "$W/catalog/thumbs/issue-42-ac-1.full.webp"
out="$(QI_CATALOG_IMG_BUDGET=10000 node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "a sharp copy that does not fit: every small one stays" '.images == 3 and .dropped_images == 0 and .sharp_images == 0 and .sharp_dropped == 1' "$out"
assert "the place shows its small one" '(.items[] | select(.key == "issue-42/AC-1") | .still != null and .still_sharp == null)' "$data"
rm -f "$W/catalog/thumbs/issue-42-ac-1.full.webp"

# A credential value or a token in the data refuses the page; the last page stays.
cp "$W/catalog/index.html" "$SANDBOX/last.html"
mkdir -p "$W/env"; printf 'E2E_USER_OWNER_PASSWORD=s3cret-value\n' > "$W/env/credentials.env"
cp "$W/suite/tests/scenario-7.e2e.ts" "$SANDBOX/scenario-7.e2e.ts"
printf "test('S-7 AC-2: sign in', {}, async ({ agent }) => { await agent.act('type s3cret-value'); });\n" >> "$W/suite/tests/scenario-7.e2e.ts"
out="$(node "$SCRIPTS/catalog.mjs")"; rc=$?
assert_eq "a credential value refuses the page" 1 "$rc"
assert "refused, not changed" '(.refused | test("credential")) and .changed == false' "$out"
cmp -s "$W/catalog/index.html" "$SANDBOX/last.html" || { echo "  the refused page replaced the last one"; FAILED=1; }
cp "$SANDBOX/scenario-7.e2e.ts" "$W/suite/tests/scenario-7.e2e.ts"
printf "test('S-7 AC-2: token', {}, async ({ agent }) => { await agent.act('use ghp_%s'); });\n" "$(head -c 36 /dev/zero | tr '\0' 'a')" >> "$W/suite/tests/scenario-7.e2e.ts"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a token refuses the page" 1 "$?"
cp "$SANDBOX/scenario-7.e2e.ts" "$W/suite/tests/scenario-7.e2e.ts"
# The walk's code goes only to the server's copy (`code`), and the scan reads it there too: a value in a
# line no step names refuses the page as well.
printf "test('S-7 AC-2: kept', {}, async ({ agent }) => {\n  const k = 's3cret-value';\n  await agent.act('sign in');\n});\n" >> "$W/suite/tests/scenario-7.e2e.ts"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a credential value only in a walk's code refuses the page" 1 "$?"
cp "$SANDBOX/scenario-7.e2e.ts" "$W/suite/tests/scenario-7.e2e.ts"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a clean source builds again" 0 "$?"

# The verifier: the CATALOG.md header and the test_catalog value.
v="$(HOME="$SANDBOX" bash "$SCRIPTS/verify-onboarding.sh" 2>/dev/null | grep ' catalog_collections ')"
case "$v" in (ok*) ;; (*) echo "  an intact CATALOG.md fails the verifier: $v"; FAILED=1;; esac
sed -i.bak 's/^| collection | members |$/| name | members |/' "$W/CATALOG.md" && rm -f "$W/CATALOG.md.bak"
v="$(HOME="$SANDBOX" bash "$SCRIPTS/verify-onboarding.sh" 2>/dev/null | grep ' catalog_collections ')"
case "$v" in (FAIL*) ;; (*) echo "  a changed CATALOG.md header passes the verifier: $v"; FAILED=1;; esac
printf -- '- test_catalog: maybe\n' >> "$W/CONFIG.md"
bash "$SCRIPTS/verify-onboarding.sh" --config 2>/dev/null | grep -q '^FAIL cfg:test_catalog ' \
  || { echo "  assertion failed: verify-onboarding --config fails test_catalog: maybe"; FAILED=1; }
# A failed issue listing leaves the waiting issues unknown, never an empty queue.
STUB_GH_FAIL=1 node "$SCRIPTS/catalog.mjs" >/dev/null 2>&1
assert "activity: a failed listing is unknown, not empty" '.activity.waiting == null' "$(page_data)"

# Managing from the page: a run by hand joins the history (its raw result, never its message), the
# found issues, the design triage, the labels a new issue gets; the commands' closed set.
mkdir -p "$W/reruns/scenario-7"
echo '{"label":"rerun-scenario-7-c3-1200","ref":"S-7 AC-1","build":"c3","utc":"2026-10-14T12:00:00Z","trigger":{"via":"dashboard","who":"Pat Viewer","why":"run S-7 AC-1"},"results":{"AC-1":{"status":"failed","error":"RERUN-ERROR-SECRET"},"bogus":{"status":"failed"}}}' > "$W/reruns/scenario-7/rerun-scenario-7-c3-1200.json"
printf '| ref | issue | url | build | labels | created_utc |\n| --- | --- | --- | --- | --- | --- |\n| S-7 AC-1 | #101 | https://github.com/acme/widgets/issues/101 | c3 | qa:found,architect:fix | 2026-10-14T13:00:00Z | The upload / never ends |\n| D-1 | #101 | https://github.com/acme/widgets/issues/101 | c3 | qa:found,architect:fix | 2026-10-14T13:00:00Z |\n| D-9 | #x | javascript:alert(1) | c3 | - | - |\n' > "$W/FOUND.md"
printf '| id | category | updated_utc |\n| --- | --- | --- |\n| D-1 | layout | 2026-10-14T13:00:00Z |\n| D-2 | Not A Slug | 2026-10-14T13:00:00Z |\n' > "$W/design/CATEGORIES.md"
printf '| id | dismissed_utc | reason |\n| --- | --- | --- |\n| D-2 | 2026-10-14T13:00:00Z | duplicate |\n' > "$W/design/DISMISSED.md"
# The dismissed findings of the testing modules (lib/dismissals.mjs): who (a role) and why, the note's pipe escaped.
mkdir -p "$W/findings"
# A row holds only with the finding's fingerprint (lib/dismissals.mjs → fingerprintOf): VAL-2's row was written for
# another case (a new form moved the ids), so VAL-2 stays open.
fp() { node --input-type=module -e 'const { fingerprintOf } = await import(process.argv[1]); console.log(fingerprintOf(JSON.parse(process.argv[2]), process.argv[3]))' "$SCRIPTS/lib/dismissals.mjs" "$1" "$2"; }
FP1="$(fp '{"validation":{"cases":[{"id":"VAL-1","page":"/projects","form":"New project","field":"Name","kind":"html"}]}}' VAL-1)"
FP2="$(fp '{"validation":{"cases":[{"id":"VAL-2","page":"/invite","form":"Invite","field":"Email","kind":"unicode"}]}}' VAL-2)"
FPS="$(fp '{"stress":{"checks":[{"id":"STRESS-API-2","target":"GET /api/projects","status":"fail"}]}}' STRESS-API-2)"
printf '# Dismissed findings\n\n| id | dismissed_utc | reason | by | note | fingerprint |\n| --- | --- | --- | --- | --- | --- |\n| VAL-1 | 2026-10-14T14:00:00Z | by-design | developer | The field keeps HTML \\p on purpose. | %s |\n| VAL-2 | 2026-10-14T14:01:00Z | wont-fix | developer | - | %s |\n| STRESS-API-2 | 2026-10-14T14:05:00Z | - | owner | - | %s |\n' "$FP1" "$FP2" "$FPS" > "$W/findings/DISMISSED.md"
printf -- '- fix_label: architect:fix\n' >> "$W/CONFIG.md"
# Bug issue drafts that wait for a person (skills/create-issue → Ask): one written after the last issue of
# its ref shows; one whose ref got an issue after it, one discarded and one without its text do not.
for d in waits opened gone half; do mkdir -p "$W/found/$d"; echo 'A title' > "$W/found/$d/title.txt"; printf '<!-- m -->\nThe body.\n' > "$W/found/$d/body.md"; done
echo '{"refs":["#42 AC-1"],"build":"c3","labels":["qa:found"],"utc":"2026-10-15T09:00:00Z"}' > "$W/found/waits/draft.json"
echo '{"refs":["S-7 AC-1"],"build":"c3","labels":["qa:found"],"utc":"2026-10-14T12:30:00Z"}' > "$W/found/opened/draft.json"
echo '{"refs":["#42 AC-1"],"build":"c3","labels":[],"utc":"2026-10-15T09:00:00Z","discarded_utc":"2026-10-15T10:00:00Z"}' > "$W/found/gone/draft.json"
echo '{"refs":["#42 AC-1"],"build":"c3","labels":[],"utc":"2026-10-15T09:00:00Z"}' > "$W/found/half/draft.json"; rm "$W/found/half/body.md"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with the triage and a run by hand" 0 "$?"
data="$(page_data)"
assert "new runs get the next numbers, the oldest first; every earlier run keeps its own" '([.runs[] | .build + ":" + .id] | .[:2]) == ["c3:R-7","c4:R-6"]
  and ([.runs[] | .id] | .[2:]) == ["R-5","R-4","R-3","R-2","R-1"]' "$data"
assert "a run by hand: in the history and the runs, its raw result only" '(.items[] | select(.key == "scenario-7/AC-1") | .history[-1] == {"build":"c3","run":"rerun","value":"failed","utc":"2026-10-14T12:00:00Z","cause":null})
  and ([.runs[] | select(.type == "rerun")] | length == 1 and .[0].ref == "S-7" and .[0].scope == "S-7 AC-1" and .[0].entries == [{"key":"scenario-7/AC-1","value":"failed","cause":null}] and .[0].report == null
    and .[0].trigger == {"via":"dashboard","who":"Pat Viewer","why":"run S-7 AC-1"})' "$data"
assert "found issues: a row per problem, a non-https address dropped" '[.found[] | .ref + ":" + (.issue|tostring)] == ["S-7 AC-1:101","D-1:101"] and .found[0].labels == ["qa:found","architect:fix"] and .found[0].title == "The upload / never ends" and .found[1].title == null' "$data"
assert "design triage: a category, a dismissal reason, a malformed category dropped" '(.design[] | select(.id == "D-1") | .category == "layout" and .dismiss_reason == null)
  and (.design[] | select(.id == "D-2") | .category == null)' "$data"
assert "design dismissal: when and why; a row of an earlier version has no role and no note" '(.design[] | select(.id == "D-2") | .dismiss_reason == "duplicate"
  and .dismissed_utc == "2026-10-14T13:00:00Z" and .dismissed_by == null and .dismiss_note == null) and (.design[] | select(.id == "D-1") | .dismissed_utc == null)' "$data"
assert "module findings: a dismissed case with its role and note, an open one (its row is another case's); a stress check keeps its result" '(.findings.validation.cases[] | select(.id == "VAL-1")
  | .triage == "dismissed" and .status == "dismissed" and .dismiss_reason == "by-design" and .dismissed_utc == "2026-10-14T14:00:00Z" and .dismissed_by == "developer"
  and .dismiss_note == "The field keeps HTML | on purpose.") and (.findings.validation.cases[] | select(.id == "VAL-2") | .triage == "open" and .status == "open" and .dismissed_by == null)
  and (.findings.stress.checks[0] | .status == "fail" and .triage == "dismissed" and .dismiss_reason == null and .dismissed_by == null)' "$data"
assert "the labels a new issue gets" '.issue_labels == {"found":"qa:found","fix":"architect:fix"}' "$data"
assert "bug issue drafts: only the one that waits, with its text" '.drafts == [{"id":"waits","refs":["#42 AC-1"],"title":"A title","build":"c3","labels":["qa:found"],"utc":"2026-10-15T09:00:00Z","body":"<!-- m -->\nThe body.\n","research":null}]' "$data"
assert "found issues: no found issues listing in the stub, no GitHub fields" '.found[0] | has("state") or has("closers") | not' "$data"
# A draft's research (skills/create-issue → Research): its shape only — a field outside it, a non-https
# address, a login GitHub would not allow and a decision outside the set do not travel.
jq -c '. + {research: {utc: "2026-10-15T08:59:00Z", searched: 140, words: ["rename", "project"], secret: "RESEARCH-SECRET",
  duplicates: [{number: 12, title: "Rename loses tasks", state: "closed", state_reason: "completed", url: "https://github.com/acme/widgets/issues/12", why: "QI opened it", extra: 1}],
  related: [{number: 13, title: "t", state: "open", state_reason: null, url: "javascript:alert(1)", why: "2 of 2 words"}],
  in_progress: [{kind: "pr", number: 77, state: "open", url: "https://github.com/acme/widgets/pull/77", who: "<b>x</b>"}, {kind: "bogus", number: 1}],
  deliberate: [{kind: "knowledge", ref: "K-3", text: "superseded"}], map_changes: [{page: "/projects", change: "button \"Rename\" is gone"}],
  repro: {runs: 2, failed: 2, baseline: "passed"}, decision: "reappeared", reason: "#12 was closed as completed"}}' "$W/found/waits/draft.json" > "$W/d.tmp" && mv "$W/d.tmp" "$W/found/waits/draft.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
r="$(page_data)"
assert "a draft's research travels in its shape" '.drafts[0].research == {"utc":"2026-10-15T08:59:00Z","searched":140,"words":["rename","project"],
  "duplicates":[{"number":12,"title":"Rename loses tasks","state":"closed","state_reason":"completed","url":"https://github.com/acme/widgets/issues/12","why":"QI opened it"}],
  "related":[{"number":13,"title":"t","state":"open","state_reason":null,"url":null,"why":"2 of 2 words"}],
  "in_progress":[{"kind":"pr","number":77,"state":"open","url":"https://github.com/acme/widgets/pull/77","who":null}],
  "deliberate":[{"kind":"knowledge","ref":"K-3","text":"superseded"}],"map_changes":[{"page":"/projects","change":"button \"Rename\" is gone"}],
  "repro":{"runs":2,"failed":2,"baseline":"passed"},"decision":"reappeared","reason":"#12 was closed as completed","truncated":false}' "$r"
case "$(cat "$W/catalog/index.html")" in (*RESEARCH-SECRET*) echo "  a field outside the research's shape reached the page"; FAILED=1;; esac
jq -c '.research += {decision: "unsearched", searched: null, truncated: true}' "$W/found/waits/draft.json" > "$W/d.tmp" && mv "$W/d.tmp" "$W/found/waits/draft.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "a research that could not read everything: unsearched, searched null, truncated" '.drafts[0].research | .decision == "unsearched" and .searched == null and .truncated == true' "$(page_data)"
jq -c '.research.decision = "maybe"' "$W/found/waits/draft.json" > "$W/d.tmp" && mv "$W/d.tmp" "$W/found/waits/draft.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "a research with a decision outside the set is none" '.drafts[0].research == null' "$(page_data)"
# What became of a found issue on GitHub (docs/catalog.md): the found_label listing's state, why it closed and
# when, its assignees and labels now, and the pull requests that close it — a labelled one (#101), an open one of
# the open items (#102), one of the items updated since it closed (#103, asked once per close time).
cp "$W/FOUND.md" "$W/FOUND.keep"
printf '| VAL-1 | #102 | https://github.com/acme/widgets/issues/102 | c3 | qa:found | 2026-10-14T13:00:00Z | Open one |\n| D-5 | #103 | https://github.com/acme/widgets/issues/103 | c3 | qa:found | 2026-10-14T13:00:00Z | Closed one |\n| D-6 | #104 | https://github.com/acme/widgets/issues/104 | c3 | qa:found | 2026-10-14T13:00:00Z | Not listed |\n| D-8 | #105 | https://github.com/acme/widgets/issues/105 | c3 | qa:found | 2026-10-14T13:00:00Z | Label removed |\n' >> "$W/FOUND.md"
# #105 lost its label: not in the listing, read by itself (GET repos/<target>/issues/105). #104 GitHub does not give.
echo '{"number":105,"title":"Label removed","state":"open","state_reason":null,"labels":[],"assignees":[{"login":"dev-bo"}]}' > "$STUB_DIR/issue-105.json"
# One line, as gh --jq prints it (the stub ignores --jq).
jq -c . > "$STUB_DIR/issues-label-qa_found.json" <<'J'
[{"number":101,"title":"The upload never ends","state":"closed","state_reason":"completed","closed_at":"2026-10-20T10:00:00Z","labels":[{"name":"qa:found"},{"name":"in review"}],"assignees":[{"login":"dev-ann"},{"login":"<b>no</b>"}]},
 {"number":102,"title":"Open one","state":"open","state_reason":null,"labels":[{"name":"qa:found"}],"assignees":[]},
 {"number":103,"title":"Closed one","state":"closed","state_reason":"not_planned","closed_at":"2026-10-21T10:00:00Z","labels":[{"name":"qa:found"}],"assignees":[]},
 {"number":120,"title":"Fix the upload","state":"closed","labels":[{"name":"qa:found"}],"pull_request":{"merged_at":"2026-10-20T09:59:00Z"},"draft":false,"html_url":"https://github.com/acme/widgets/pull/120","body":"Fixes #101","user":{"login":"dev-ann"}}]
J
echo '[{"number":130,"title":"WIP","state":"open","pull_request":{"merged_at":null},"draft":true,"html_url":"javascript:x","body":"Closes #102"},{"number":131,"title":"Other","state":"open","pull_request":{},"body":"Closes #57"}]' > "$STUB_DIR/issues-open.json"
echo '[{"number":140,"title":"Revert","state":"closed","pull_request":{"merged_at":null},"html_url":"https://github.com/acme/widgets/pull/140","body":"Resolves #103"}]' > "$STUB_DIR/issues-closed.json"
: > "$STUB_DIR/gh.calls"
node "$SCRIPTS/catalog.mjs" >/dev/null; f="$(page_data)"
assert "a found issue closed as completed: when, by whom, its labels now, its merged pull request" '.found[] | select(.issue == 101) | .state == "closed" and .state_reason == "completed"
  and .closed_utc == "2026-10-20T10:00:00Z" and .assignees == ["dev-ann"] and .labels_now == ["qa:found","in review"] and .labels == ["qa:found","architect:fix"]
  and .closers == [{"number":120,"state":"closed","merged":true,"draft":false,"url":"https://github.com/acme/widgets/pull/120"}]' "$f"
assert "an open found issue: its open draft pull request, its address made from the target" '.found[] | select(.issue == 102) | .state == "open" and .state_reason == null and .closed_utc == null
  and .assignees == [] and .closers == [{"number":130,"state":"open","merged":false,"draft":true,"url":"https://github.com/acme/widgets/pull/130"}]' "$f"
assert "a found issue closed as not planned: the pull request of the items since it closed" '.found[] | select(.issue == 103) | .state == "closed" and .state_reason == "not_planned"
  and .closers == [{"number":140,"state":"closed","merged":false,"draft":false,"url":"https://github.com/acme/widgets/pull/140"}]' "$f"
assert "a found issue GitHub does not give: no GitHub fields, the reason why" '.found[] | select(.issue == 104) | ((has("state") or has("closers")) | not)
  and (.state_unknown_reason | test("^not in the found issues listing; GitHub did not give the issue"))' "$f"
assert "a found issue without its label: read by itself, its state and assignee" '.found[] | select(.issue == 105) | .state == "open" and .assignees == ["dev-bo"] and .labels_now == [] and .closers == []
  and (has("state_unknown_reason") | not)' "$f"
assert_eq "each found issue the listing lacks is asked by itself, once" "1 1" "$(grep -c -- '-X GET repos/acme/widgets/issues/104 ' "$STUB_DIR/gh.calls") $(grep -c -- '-X GET repos/acme/widgets/issues/105 ' "$STUB_DIR/gh.calls")"
assert_eq "the closed found issue is asked for once" 1 "$(grep -c 'state=closed' "$STUB_DIR/gh.calls")"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert_eq "its pull requests come from closers.json the next time" 1 "$(grep -c 'state=closed' "$STUB_DIR/gh.calls")"
assert "closers.json keeps it under found:<n>" '.["found:103"].prs[0].number == 140' "$(cat "$W/catalog/closers.json")"
assert "the second build has the same closers" '.found[] | select(.issue == 103) | .closers[0].number == 140' "$(page_data)"
# A full page of open items (100) does not name every closer: #102 keeps the closers the last build knew
# (closers.json, open:102), and without them it has none known — its stage stays fix-open, no event.
cp "$STUB_DIR/issues-open.json" "$W/open.keep"
jq -nc '[range(0; 100) as $k | {number: (2000 + $k), title: "Other", state: "open", pull_request: {}, body: "Closes #57"}]' > "$STUB_DIR/issues-open.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "a full page without its closer: the closers of the last build" '.found[] | select(.issue == 102) | .closers == [{"number":130,"state":"open","merged":false,"draft":true,"url":"https://github.com/acme/widgets/pull/130"}]' "$(page_data)"
jq 'del(.["open:102"])' "$W/catalog/closers.json" > "$W/c.tmp" && mv "$W/c.tmp" "$W/catalog/closers.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "none kept: no closers known" '.found[] | select(.issue == 102) | .state == "open" and (has("closers") | not)' "$(page_data)"
assert "its stage stays fix-open, no event" '.stages["102"].stage == "fix-open" and .events == []' "$(cat "$W/catalog/bugs.json")"
mv "$W/open.keep" "$STUB_DIR/issues-open.json"
# A bug issue that moves (lib/bugs.mjs): the first stage seen is no event; a move is one event, its words in
# the server's notifications. #102 closes as completed (its close time), #101 opens again with its fix merged.
assert "bugs.json: each found issue's stage, no event at first" '.events == [] and .stages["101"].stage == "closed-completed" and .stages["102"].stage == "fix-open"
  and .stages["103"].stage == "closed-not-planned" and (.stages | has("104") | not)' "$(cat "$W/catalog/bugs.json")"
jq -c 'map(if .number == 102 then . + {state: "closed", state_reason: "completed", closed_at: "2026-10-25T10:00:00Z"} elif .number == 101 then . + {state: "open", state_reason: "reopened", closed_at: null} else . end)' \
  "$STUB_DIR/issues-label-qa_found.json" > "$W/l.tmp" && mv "$W/l.tmp" "$STUB_DIR/issues-label-qa_found.json"
export T0="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "bugs.json: one event a move, its item the ref's test key or the finding" '([.events[] | {issue, seq, from, to, pr, item}] | sort_by(.issue)) == [
  {"issue":101,"seq":1,"from":"closed-completed","to":"fix-merged","pr":120,"item":"scenario-7/AC-1"},
  {"issue":102,"seq":1,"from":"fix-open","to":"closed-completed","pr":null,"item":"VAL-1"}]
  and (.events[] | select(.issue == 102) | .closed_utc == "2026-10-25T10:00:00Z" and .utc >= env.T0)
  and (.events[] | select(.issue == 101) | .closed_utc == null and .utc >= env.T0)' "$(cat "$W/catalog/bugs.json")"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert_eq "the same stages again: no new event" 2 "$(jq '.events | length' "$W/catalog/bugs.json")"
STUB_GH_FAIL=1 node "$SCRIPTS/catalog.mjs" >/dev/null 2>&1
assert "offline: the found rows stay, without GitHub fields, with the reason" '([.found[] | select(has("state") or has("closers"))] | length == 0) and ([.found[].issue] | index(102)) != null
  and ([.found[].state_unknown_reason] | unique) == ["the found issues listing failed"]' "$(page_data)"
mv "$W/FOUND.keep" "$W/FOUND.md"; rm -f "$STUB_DIR/issues-label-qa_found.json" "$STUB_DIR/issues-open.json" "$STUB_DIR/issues-closed.json" "$STUB_DIR/issue-105.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
case "$(cat "$W/catalog/index.html")" in (*RERUN-ERROR-SECRET*) echo "  a run by hand's error message reached the page"; FAILED=1;; esac
cmd="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
const t=["run #42", "run #42 AC-1", "run S-7 AC-1", "run P-sign-in", "create issue for #42 AC-1", "create issue for #42 AC-1, D-3, VAL-2, STRESS-API-2, S-7 AC-1 for the architect",
  "categorize D-3 layout", "categorize D-3 -", "dismiss D-3 as wont-fix", "reopen D-3", "add #42 AC-1 to the collection Upload", "remove S-7 from the collection My set",
  "run #42; rm -rf ~", "create issue for #42", "create issue for D-3 for everyone", "categorize D-3 Layout", "dismiss D-3 as boring", `create issue for ${Array(21).fill("D-1").join(", ")}`, "add #42 to the collection ../x",
  "run feature renaming", "accept M-1", "keep M-12", "run feature Bad Id", "accept M-1; rm -rf ~",
  "run #42 IN-1", "create issue for #42 IN-1", "add #42 IN-1 to the collection Goals", "run S-7 IN-1", "create issue for S-7 IN-1",
  "recheck D-3", "discuss D-3", "recheck D-3 now", "recheck #42", "discuss VAL-2"];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "the managing commands: their shapes only, at most 20 problems" 1111111111110000000111001110011000 "$cmd"
# A bug issue draft's answers (skills/create-issue → Ask): its folder's name, nothing around it.
drafted="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
const t=["send issue draft 42-ac-1-c3", "send issue draft 42-ac-1-c3 for the architect", "revise issue draft 2-problems-c3-x", "discard issue draft d-7-c3",
  "send issue draft ../x", "send issue draft 42-AC-1", "discard issue draft 42-ac-1-c3 for the architect", "send issue draft 42-ac-1-c3; rm -rf ~", `send issue draft ${"a".repeat(61)}`];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "a draft's answers: send, send for the architect, revise, discard — its id only" 111100000 "$drafted"
# A problem's dismissal and a test's deletion (docs/dashboard-page.md): a problem's number, a test's ref, nothing around them.
gone="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
const t=["dismiss F-3", "dismiss F-3 as wont-fix", "reopen F-3", "delete #42", "delete #42 AC-1", "delete #42 IN-2", "delete S-7", "delete S-7 AC-1",
  "dismiss F-3 as boring", "reopen F-3 as wont-fix", "delete P-sign-in", "delete #42 EX-1", "delete #42; rm -rf ~", "delete D-3", "dismiss F-"];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "dismiss or reopen F-<k>, delete a test: their shapes only" 111111110000000 "$gone"
# A scenario corrected from the page (docs/on-demand.md → "correct S-<k>"): a scenario's number only — its words go in the job's note.
fixed="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
const t=["correct S-22", "correct S-1", "correct #42", "correct S-22 AC-1", "correct P-sign-in", "correct S-22: it should say yes", "correct S-22; rm -rf ~", "correct S-1234567"];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "correct S-<k>: a scenario's number, nothing around it" 11000000 "$fixed"
# About this test (docs/dashboard-page.md): the agent's lines as who acts, the action as an order, and the product's answer.
say="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8"),g=(re)=>s.match(re)[0];
const f=new Function("cap1",[g(/const ACTOR_RE = .*;/),g(/const orderOf = .*;/),g(/const THEN_VERB = .*;/),g(/function sayParts\(list\) \{[\s\S]*?\n  \}\n/)].join("\n")+";return sayParts;")((t)=>String(t).replace(/^./,(c)=>c.toUpperCase()));
const p=f(["The owner opens the chat.","The owner types text, sends a prompt and presses Escape; the typed text stays.","The message leaves the chat and its text returns.","The editor renames the agent; the new name shows.","Activity does not change the order."]);
process.stdout.write(p.map((x)=>[x.who,x.act||"-",x.res||"-"].join("/")).join("|"))' "$SCRIPTS/dashboard/page.html" 2>/dev/null)"
assert_eq "about this test: who acts, the action as an order, the product's answer" "owner/Open the chat/-|owner/Type text, send a prompt and press Escape/the typed text stays|owner/-/The message leaves the chat and its text returns|editor/Rename the agent/the new name shows|editor/-/Activity does not change the order" "$say"
same="$(node -e 'const f=require("fs"),r=(p)=>f.readFileSync(p,"utf8").match(/^\s*const CMD_RE = (\/.*\/);$/m)[1];process.stdout.write(String(r(process.argv[1])===r(process.argv[2])))' "$SCRIPTS/catalog/viewer.html" "$SCRIPTS/dashboard/page.html" 2>/dev/null)"
assert_eq "the new page and the server read the same commands" true "$same"
# Run it again (docs/catalog.md → Managing from the page): a list of test cases, a repair, a
# validation case, a profile scenario's full run — and nothing around them.
again="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const CMD_RE = (\/.*\/);$/m)[1]);
const t=["run #42 AC-1, #42 AC-3", "run #42, S-7 AC-1, P-sign-in EX-2", `run ${Array(20).fill("#42 AC-1").join(", ")}`, "repair #42 AC-1", "repair S-7 AC-1", "recheck VAL-12", "recheck F-16", "test scenario sign-in", "module regression run now",
  `run ${Array(21).fill("#42 AC-1").join(", ")}`, "run #42 AC-1,#42 AC-2", "run #42 AC-1, ", "run #42 AC-1, S-7 IN-1", "repair #42 EX-1", "recheck VAL-1 now", "recheck STRESS-API-1", "recheck F-16 now", "test scenario Sign-In", "test scenario sign-in; rm -rf ~"];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "run it again: up to 20 test cases, a repair, a validation or problem recheck, a profile scenario" 1111111110000000000 "$again"
# A question about a design finding: the operator's words, bounded (docs/ui-sweep.md → Discuss).
disc="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const re=eval(s.match(/^const DISCUSS_RE = (\/.*\/);$/m)[1]);
const t=["discuss D-15: Is it the same defect as D-26?", "discuss D-15: Je to stejná chyba jako D-26?", "discuss D-15: ", "discuss D-15: a\u0007b",
  "discuss D-15: line\nbreak", `discuss D-15: ${"a".repeat(1001)}`, "discuss VAL-2: why?", "recheck D-15: now"];
process.stdout.write(t.map((x)=>re.test(x)?1:0).join(""))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "discuss with a question: printable, one line, at most 1000 characters, D-<k> only" 11000000 "$disc"

# The agent's features, the open maintenance proposals and a feature run (docs/features.md,
# docs/maintenance.md): a malformed feature id and a closed proposal stay out; a feature run joins the
# runs and the history with its criteria's raw results, a malformed key dropped.
printf '# Features\n\n| feature | name | aliases | members | updated_utc |\n| --- | --- | --- | --- | --- |\n| renaming | Renaming projects | Přejmenování | #42 AC-1, S-7 | 2026-10-20T00:00:00Z |\n| Bad Id | x | - | #42 | - |\n' > "$W/FEATURES.md"
printf '# Maintenance\n\n| id | test | kind | build | basis | proposal | state | opened_utc | closed_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| M-1 | #42 AC-1 | needs-review | c3 | ui-map: tab moved | heal | open | 2026-10-20T00:00:00Z | - |\n| M-2 | S-7 | drift | c3 | x | re-promote | kept | 2026-10-20T00:00:00Z | 2026-10-21T00:00:00Z |\n| M-3 | #42 AC-2 | rework | c3 | no specification: the Export button is gone | rewrite | open | 2026-10-20T00:00:00Z | - |\n| M-4 | S-7 AC-1 | rework | c3 | #9 | rewrite | open | 2026-10-20T00:00:00Z | - |\n| M-7 | #42 AC-1 | drift | c3 | x | re-promote | open | 2026-10-14T13:30:00Z | - |\n| M-5 | #42 IN-1 | rework | c3 | x | rewrite | open | 2026-10-20T00:00:00Z | - |\n| M-6 | #42 AC-1 | intervention | c3 | setup: connect a provider | prepare | applied | 2026-10-20T00:00:00Z | 2026-10-20T01:00:00Z |\n| M-7 | #42 AC-2 | intervention | c3 | setup: a tour | prepare | removed | 2026-10-20T00:00:00Z | 2026-10-21T00:00:00Z |\n| M-8 | #42 AC-2 | intervention | c3 | flow: a dialog | rewrite | accepted | 2026-10-20T00:00:00Z | 2026-10-21T00:00:00Z |\n' > "$W/MAINTENANCE.md"
# A rework's details (docs/maintenance.md → The proposal's details): spec false keeps no reason; a reason
# without a number is dropped, and spec true with none left reads as false; a file of another shape is out.
mkdir -p "$W/maintenance"
echo '{"spec":false,"because":[{"issue":9,"quote":"q"}],"before":["Open /projects","Click Export"],"after":["Open /projects","Click Share"],"found":"The share menu."}' > "$W/maintenance/M-3.json"
printf -- '--- a/x.e2e.ts\n+++ b/x.e2e.ts\n-  await click("Export")\n+  await click("Share")\n' > "$W/maintenance/M-3.diff"
echo '{"spec":true,"because":[{"issue":"9","quote":"no number"},{"pr":12,"quote":"The export becomes a share link."}],"before":[],"after":["a"]}' > "$W/maintenance/M-4.json"
echo '{"spec":"yes"}' > "$W/maintenance/M-5.json"
echo '{"step_in":"setup","saw":"The page asks to connect a provider.","did":"Connected CurveBender.","step":"If the page asks to connect a model provider: connect CurveBender with {CB_KEY}.","stopped":["#42 AC-1"]}' > "$W/maintenance/M-6.json"
mkdir -p "$W/reruns/feature-renaming"
echo '{"label":"feature-renaming-c3-1300","feature":"renaming","build":"c3","utc":"2026-10-14T13:00:00Z","results":{"issue-42/AC-1":{"status":"passed","error":null},"../x/AC-1":{"status":"failed"}}}' > "$W/reruns/feature-renaming/feature-renaming-c3-1300.json"
# Where the map comes from (docs/catalog.md → pages): the crawl's build and time.
jq '. + {build: "c3+1", generated_utc: "2026-10-13T03:10:00Z"}' "$W/inventory/c3/inventory.json" > "$W/i.tmp" && mv "$W/i.tmp" "$W/inventory/c3/inventory.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with features, maintenance and a feature run" 0 "$?"
data="$(page_data)"
assert "features: the well-formed rows" '.features == [{"id":"renaming","name":"Renaming projects","aliases":["Přejmenování"],"members":["#42 AC-1","S-7"]}]' "$data"
assert "maintenance: the open proposals only" '[.maintenance[] | .id + ":" + .test + ":" + .kind + ":" + .proposal] == ["M-1:#42 AC-1:needs-review:heal","M-3:#42 AC-2:rework:rewrite","M-4:S-7 AC-1:rework:rewrite","M-7:#42 AC-1:drift:re-promote","M-5:#42 IN-1:rework:rewrite"]
  and .maintenance[0].basis == "ui-map: tab moved" and (.maintenance[0] | has("spec") or has("diff") | not)' "$data"
assert "a rework's details: no specification, its steps, its diff; a reason with a number only; another shape left out" '(.maintenance[1] | .spec == false and .because == [] and .before == ["Open /projects","Click Export"] and .after == ["Open /projects","Click Share"] and .found == "The share menu." and (.diff | contains("+  await click(\"Share\")")))
  and (.maintenance[2] | .spec == true and .because == [{"pr":12,"quote":"The export becomes a share link."}] and .found == null and (has("diff") | not))
  and (.maintenance[4] | has("spec") | not)' "$data"
assert "maintenance: the run that opened a proposal — of its build, near its time, one that ran its test; none near, null" '(.runs[] | select(.type == "feature") | .id) as $f
  | (.maintenance[] | select(.id == "M-7") | .run == $f) and (.maintenance[] | select(.id == "M-1") | .run == null)' "$data"
assert "pages: the build and time of the map" '[.pages[] | .map_build + "@" + .map_utc] | unique == ["c3+1@2026-10-13T03:10:00Z"]' "$data"
# The preparation (docs/stepping-in.md → The preparation): a step-in's prepare row the agent applied or a
# person accepted, with its words; a removed one and a flow step are not in it.
assert "preparation: the applied and accepted prepare steps only, with their words" '[.preparation[] | .id + ":" + .state] == ["M-6:applied"]
  and .preparation[0].step == "If the page asks to connect a model provider: connect CurveBender with {CB_KEY}." and .preparation[0].utc == "2026-10-20T01:00:00Z"' "$data"
assert "a feature run: in the runs and the history" '([.runs[] | select(.type == "feature")] | length == 1 and .[0].ref == "renaming" and .[0].entries == [{"key":"issue-42/AC-1","value":"passed","cause":null}])
  and (.items[] | select(.key == "issue-42/AC-1") | [.history[] | select(.run == "feature")] | length == 1)' "$data"

# An intent test (docs/intent.md): its own item kind, its goal from intent-<ac_hash>.md, its verdict from
# "intents" in the history, never mixed into the criteria.
cat > "$W/issues/42/intent-abc.md" <<'C'
# #42 — intent        frozen_utc: 2026-10-02T13:41:30Z        ac_hash: abc

## IN-1 — a renamed project is found by its new name
Goal "so that a team finds a project by the name it uses now"
Given a project with one task
When the owner renames it, then searches for the new name
Then the search lists the renamed project
covers: AC-1
surface: ui
testable: yes
C
jq '. + {intent_verdict: "met", intents: [{id: "IN-1", verdict: "verified"}]}' "$W/issues/42/verdicts-abc-c1.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c1.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with an intent test" 0 "$?"
data="$(page_data)"
assert "an intent test is its own item, with its goal and its verdict" '(.items[] | select(.key == "issue-42/IN-1") | .kind == "intent" and .goal == "\"so that a team finds a project by the name it uses now\"" and .then == "the search lists the renamed project" and ([.history[] | select(.run == "issue")][-1].value == "verified"))
  and ([.items[] | select(.key == "issue-42/AC-1") | .kind] == ["criterion"])' "$data"
# An intent test run by hand ("run #42 IN-1") and in a feature run joins its history; a scenario has no IN.
mkdir -p "$W/reruns/issue-42"
echo '{"label":"rerun-issue-42-c3-1400","ref":"#42 IN-1","build":"c3","utc":"2026-10-14T14:00:00Z","results":{"IN-1":{"status":"failed","error":null}}}' > "$W/reruns/issue-42/rerun-issue-42-c3-1400.json"
echo '{"label":"feature-renaming-c3-1500","feature":"renaming","build":"c3","utc":"2026-10-14T15:00:00Z","results":{"issue-42/IN-1":{"status":"passed","error":null},"scenario-7/IN-1":{"status":"failed"}}}' > "$W/reruns/feature-renaming/feature-renaming-c3-1500.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with intent test runs by hand" 0 "$?"
data="$(page_data)"
assert "an intent test run by hand and in a feature run: in its history; a scenario's IN key dropped" '(.items[] | select(.key == "issue-42/IN-1") | [.history[] | select(.run == "rerun" or .run == "feature") | .run + ":" + .value] == ["rerun:failed","feature:passed"])
  and ([.runs[] | select(.type == "feature" and .utc == "2026-10-14T15:00:00Z")][0].entries == [{"key":"issue-42/IN-1","value":"passed","cause":null}])' "$data"

# One "run <ref>, <ref>…" is one run (docs/on-demand.md): its records `…-<HHMM>-<position>` of one test join,
# at the time of the last; a record of another time stays its own run.
echo '{"label":"rerun-issue-42-c3-1600-1","ref":"#42 AC-1","build":"c3","utc":"2026-10-14T16:00:01Z","trigger":{"via":"chat","why":"run #42 AC-1"},"results":{"AC-1":{"status":"failed","error":null}}}' > "$W/reruns/issue-42/rerun-issue-42-c3-1600-1.json"
echo '{"label":"rerun-issue-42-c3-1600-2","ref":"#42 AC-2","build":"c3","utc":"2026-10-14T16:00:02Z","trigger":{"via":"chat","why":"run #42 AC-2"},"results":{"AC-2":{"status":"passed","error":null}}}' > "$W/reruns/issue-42/rerun-issue-42-c3-1600-2.json"
# A run by hand is a run like any other: its suite run's steps are its report on the page (docs/catalog.md).
# The walk takes the still the test file takes before the AC-1 block, so its failure is in the check.
mkdir -p "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1"
echo '{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","attempts":[{"error":{"message":"the name stays old"},"steps":[{"api":"app.open","label":"/projects","status":"passed"},{"api":"app.screenshot","label":"AC-1: the renamed project","status":"passed"},{"api":"agent.assert","label":"the new name shows","status":"failed"}]}]}]}}' > "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1/report.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "a run by hand shows its suite run's steps; a check whose suite run is gone says so" '[.runs[] | select(.type == "rerun" and .label == "rerun-issue-42-c3-1600")][0].rep.results
  | (.["issue-42/AC-1"].c | .st == "failed" and (.steps | length) == 3 and (.err | test("the name stays old"))) and .["issue-42/AC-2"].c.st == "missing" and .["issue-42/AC-1"].b == null' "$data"
# The evidence kept (docs/catalog.md): the steps and screenshots stay on the page when the media sweep took the
# suite run; a suite run of the same label that began after the run's record is a later run's, never its evidence.
ls "$W/catalog/evidence" | grep -qx 'rerun-issue-42-c3-1600-1--20261014T160002Z.json' || { echo "  the evidence of a run by hand is not kept"; FAILED=1; }
rm -rf "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1"
node "$SCRIPTS/catalog.mjs" >/dev/null
kept='[.runs[] | select(.type == "rerun" and .label == "rerun-issue-42-c3-1600")][0].rep.results["issue-42/AC-1"].c'
assert "the suite run gone: its steps from the evidence kept, without a video" "$kept"' | .st == "failed" and (.steps | length) == 3 and .kept == true and .video == null' "$(page_data)"
mkdir -p "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1"
echo '{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"passed","attempts":[{"startedAt":"2026-10-15T09:00:00Z","steps":[{"api":"app.open","label":"/projects","status":"passed"}]}]}]}}' > "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1/report.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "a later suite run of the same label is not this run's evidence" "$kept"' | .st == "failed" and (.steps | length) == 3 and .kept == true' "$(page_data)"
rm -rf "$W/suite/.e2e/runs/rerun-issue-42-c3-1600-1"
assert "the runs of one command by hand: one run, both checks, the last time, the refs as its scope" '([.runs[] | select(.type == "rerun" and (.label // "" | startswith("rerun-issue-42-c3-1600")))] | length == 1 and (.[0] | .utc == "2026-10-14T16:00:02Z" and .verdict == "failed" and .scope == "#42 AC-1, #42 AC-2" and .trigger.why == "run #42 AC-1, #42 AC-2" and ([.entries[].key] == ["issue-42/AC-1","issue-42/AC-2"])))
  and ([.runs[] | select(.type == "rerun" and .label == "rerun-issue-42-c3-1400")] | length == 1)
  and (.items[] | select(.key == "issue-42/AC-1") | [.history[] | select(.run == "rerun") | .utc] | index("2026-10-14T16:00:02Z") != null)' "$data"

# An issue's summary (the criteria file's `summary:` line) on its origin; a scenario has none.
assert "an issue's summary from its frozen criteria" '(.items[] | select(.key == "issue-42/AC-1") | .origin.summary == "The owner can rename a project. The tasks of the project stay with it.")
  and (.items[] | select(.key == "scenario-7/AC-1") | .origin | has("summary") | not)' "$data"
# The cause of a result that is not a pass (docs/reporting.md → Cause of a failure): the verdict's own,
# else a failed is product and a needs-review test; an unknown value or a pass has none.
jq -n '{issue:42,title:"Rename",ac_hash:"abc",candidate:"c9",verdict:"failed",generated_utc:"2026-10-20T10:00:00Z",
  acs:[{id:"AC-1",verdict:"blocked",cause:"environment"},{id:"AC-2",verdict:"failed"}],intents:[{id:"IN-1",verdict:"flaky",cause:"bogus"}],
  explorations:[{id:"EX-1",verdict:"observed-ok",cause:"test"}]}' > "$W/issues/42/verdicts-abc-c9.json"
printf '| 42 | abc | c9 | b1 | failed | reported | 2026-10-20T10:00:00Z |\n' >> "$W/QA.md"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with causes" 0 "$?"
data="$(page_data)"
assert "causes: given, by default, none" '([.runs[] | select(.type == "issue" and .build == "c9")][0].entries | map(.key + ":" + (.cause // "-"))) == ["issue-42/AC-1:environment","issue-42/AC-2:product","issue-42/IN-1:-","issue-42/EX-1:-"]
  and (.items[] | select(.key == "issue-42/AC-1") | .verdict.cause == "environment")' "$data"
# A night's entry: its own cause, else a regression is product and a needs-review test.
jq '.acs += [{issue:42,id:"IN-1",verdict:"needs-review"}]' "$W/regression/c2/verdicts.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/regression/c2/verdicts.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
# A night of only reworked tests: its counts and its top verdict.
printf '2026-10-14T03:00:00Z ran candidate=c5 unchanged=0 relearned=0 healed=0 reworked=1 needs_review=0 superseded=0 flaky=0 regression=0 blocked=0 drift=0\n' >> "$W/REGRESSION.log"
node "$SCRIPTS/catalog.mjs" >/dev/null; rdata="$(page_data)"
assert "a reworked night: its count and top verdict" '[.runs[] | select(.type == "regression" and .build == "c5")][0] | .counts.reworked == 1 and .verdict == "reworked"' "$rdata"
# The repair rule of the viewer: a test cause repairs and does not highlight a bug issue; product and
# environment causes, or an open proposal, give no repair.
rp="$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8");const f=(s.match(/^function repairOf\([\s\S]*?^}$/m)||[""])[0];eval(f);
const r=(...a)=>{const x=repairOf(...a);return (x.repair?"R":"-")+(x.hotBug?"B":"-")};
process.stdout.write([r(true,"test",true,false),r(true,"unknown",true,false),r(true,"product",true,false),r(true,"environment",true,false),r(true,"test",true,true),r(true,"test",false,false),r(false,"test",true,false)].join(" "))' "$SCRIPTS/catalog/viewer.html" 2>/dev/null)"
assert_eq "repair rule: test, unknown, product, environment, open proposal, no file, passing" "R- RB -B -- -- -- --" "$rp"
assert "a night's causes" '([.runs[] | select(.type == "regression" and .build == "c2" and .verdict != "environment")][0].entries | map(.key + ":" + (.cause // "-")) | sort) == ["issue-42/AC-1:-","issue-42/IN-1:test"]' "$data"
# Who asked and what they asked are no secret (docs/catalog.md → Content): the agent's text that names a
# requester or repeats a request travels as written, and nothing is left out for it.
jq '.acs[0].explanation = "The requester asked: please test the upload, my boss asked. EXPLAIN-QUOTE-CANARY"
  | .analysis.summary = "Asked by U0SECRETUSER. EXPLAIN-WHO-CANARY" | .analysis.problems[0].why = "The new build moved it."' "$W/regression/c2/verdicts.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/regression/c2/verdicts.json"
BL open --scope delivery --owner agent --stage upload --build c3 --signature-file "$(SIG 'the requester asked: please test the upload, my boss asked')"
out="$(node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "the agent's text that names a requester or quotes a request travels" '[.runs[] | select(.type == "regression" and .build == "c2" and .verdict != "environment")][0]
  | (.analysis.summary == "Asked by U0SECRETUSER. EXPLAIN-WHO-CANARY" and .analysis.problems[0].why == "The new build moved it." and ([.entries[] | select(.key == "issue-42/AC-1")][0].why | test("EXPLAIN-QUOTE-CANARY")))' "$data"
assert "a blocker's signature that quotes a request travels" '[.blockers[] | select(.id == "B-5") | .signature] == ["the requester asked: please test the upload, my boss asked"]' "$data"
assert "no text of the agent's own is left out" '.notes | any(test("of the agent.s own left out")) | not' "$out"
# A scenario's words that hold a token are left out on their own, with a note: the page is still built.
cp "$W/scenarios/S-7/request.md" "$W/req.keep"; printf 'my token ghp_%s\n' "$(printf 'a%.0s' $(seq 1 36))" >> "$W/scenarios/S-7/request.md"
out="$(node "$SCRIPTS/catalog.mjs")"; rc=$?; data="$(page_data)"
assert_eq "a scenario's words with a token do not refuse the page" 0 "$rc"
assert "the words with a token are left out, a note says so" '.spec_texts | has("S-7") | not' "$data"
assert "a note names the scenario whose words are left out" '.notes | any(test("^1 scenario text\\(s\\) left out \\(S-7\\)"))' "$out"
mv "$W/req.keep" "$W/scenarios/S-7/request.md"
# A criterion whose only source is the request: its quote is the requester's words, left out on its own when
# it holds a token; its other fields stay.
cp "$W/scenarios/S-7/criteria-s1.md" "$W/crit.keep"
printf '# S-7 — upload\n\n## AC-1 — the upload finishes\nquote: it is listed, my token ghp_%s\nfrom: request\nGiven a 50 MB file\nWhen the owner uploads it\nThen it is listed\n' "$(printf 'a%.0s' $(seq 1 36))" > "$W/scenarios/S-7/criteria-s1.md"
out="$(node "$SCRIPTS/catalog.mjs")"; rc=$?; data="$(page_data)"
assert_eq "a request's quote with a token does not refuse the page" 0 "$rc"
assert "the quote with a token is left out, its source kept" '.items[] | select(.key == "scenario-7/AC-1") | .quote == null and .from == {"kind":"request"} and .then == "it is listed"' "$data"
assert "a note names the criterion whose quote is left out" '.notes | any(test("left out \\(S-7 AC-1\\)"))' "$out"
mv "$W/crit.keep" "$W/scenarios/S-7/criteria-s1.md"
# The mark on a still (docs/reporting.md → The mark): the test's marked still wins and is framed in a
# cached copy; else the agent's `mark` frames the AC still; with neither, the plain still and no copy.
mkdir -p "$W/suite/.e2e/runs/cand/artifacts/a"
for f in s1 s2; do node --input-type=module -e "import { encodePng } from '$SCRIPTS/lib/shot-mark.mjs'; import { writeFileSync } from 'node:fs';
writeFileSync('$W/suite/.e2e/runs/cand/artifacts/a/$f.png', encodePng({ w: 20, h: 20, bpp: 3, color: 2, px: Buffer.alloc(1200, 255) }));"; done
cat > "$W/suite/.e2e/runs/cand/report.json" <<'J'
{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","attempts":[{"artifacts":[{"id":"1","kind":"screenshot","path":"a/s1.png"},{"id":"2","kind":"screenshot","path":"a/s2.png"}],
 "steps":[{"api":"app.screenshot","label":"AC-1: the page","artifacts":["1"]},{"api":"app.screenshot","label":"AC-1: the failing check [mark 2,2,5,5]","artifacts":["2"]}]}]}]}}
J
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "the test's mark wins" '(.items[] | select(.key == "issue-42/AC-1") | .marked == "test" and .mark_saw == null)' "$data"
[ "$(ls "$W/catalog/thumbs" | grep -c '^issue-42-ac-1\.mark-[0-9a-f]*\.png$')" = 1 ] || { echo "  the framed copy of the still is not cached"; FAILED=1; }
jq '.run.results[0].attempts[0].steps |= .[:1]' "$W/suite/.e2e/runs/cand/report.json" > "$W/r.tmp" && mv "$W/r.tmp" "$W/suite/.e2e/runs/cand/report.json"
jq '.acs[0].mark = {box: {x: 1, y: 1, w: 4, h: 4}, saw: "The <b>Chat</b> control shows."}' "$W/issues/42/verdicts-abc-c1.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c1.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "else the agent's mark, with its sentence" '(.items[] | select(.key == "issue-42/AC-1") | .marked == "agent" and .mark_saw == "The <b>Chat</b> control shows.")' "$data"
[ "$(ls "$W/catalog/thumbs" | grep -c '^issue-42-ac-1\.mark-')" = 1 ] || { echo "  the stale framed copy was kept"; FAILED=1; }
jq 'del(.acs[0].mark)' "$W/issues/42/verdicts-abc-c1.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c1.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "no mark: the plain still" '(.items[] | select(.key == "issue-42/AC-1") | .marked == null)' "$data"
ls "$W/catalog/thumbs" | grep -q '\.mark-' && { echo "  a framed copy without its mark was kept"; FAILED=1; }
# A test's frame that cannot be drawn (its box is off the still): the agent's mark, else the plain still.
cat > "$W/suite/.e2e/runs/cand/report.json" <<'J'
{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","attempts":[{"artifacts":[{"id":"1","kind":"screenshot","path":"a/s1.png"},{"id":"2","kind":"screenshot","path":"a/s2.png"}],
 "steps":[{"api":"app.screenshot","label":"AC-1: the page","artifacts":["1"]},{"api":"app.screenshot","label":"AC-1: the failing check [mark 50,50,2,2]","artifacts":["2"]}]}]}]}}
J
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "an undrawn test frame: the plain still, not marked" '(.items[] | select(.key == "issue-42/AC-1") | .marked == null)' "$data"
jq '.acs[0].mark = {box: {x: 1, y: 1, w: 4, h: 4}, saw: "The Chat control shows."}' "$W/issues/42/verdicts-abc-c1.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c1.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "an undrawn test frame: the agent's mark is tried" '(.items[] | select(.key == "issue-42/AC-1") | .marked == "agent")' "$data"
# The interactive dashboard (docs/catalog.md → The server): data.json with every picture by reference
# under work/, live.html the new page (scripts/dashboard/page.html) with no data, a page hash that
# only the page itself changes; index.html stays the old page with its data.
out="$(node "$SCRIPTS/catalog.mjs")"
assert "the build names data.json, live.html and the page's hash" '(.data | endswith("catalog/data.json")) and (.live | endswith("catalog/live.html")) and (.page_hash | test("^[0-9a-f]{12}$")) and .page_changed == true' "$out"
assert "data.json: the same items, every picture a path under work/" '(.items | length) > 0 and ([.images[]] | all(test("^(catalog/thumbs|design/crops)/[^/]+\\.(jpg|webp|png)$"))) and .hash != null' "$(cat "$W/catalog/data.json")"
assert "data.json: a still names a reference of its images" '[.items[] | select(.still != null) | .still] as $s | ($s | length) > 0 and ($s | all(test("^r[0-9]+$")))' "$(cat "$W/catalog/data.json")"
cmp -s "$W/catalog/live.html" "$SCRIPTS/dashboard/page.html" || { echo "  live.html is not the new page (scripts/dashboard/page.html)"; FAILED=1; }
grep -q 'qi-catalog-data' "$W/catalog/live.html" && { echo "  live.html carries data"; FAILED=1; }
grep -q '<script type="application/json" id="qi-catalog-data">{' "$W/catalog/index.html" || { echo "  index.html is not the old page with its data"; FAILED=1; }
ph="$(jq -r .page_hash <<<"$out")"; echo "$ph" > "$W/catalog/page.hash"
assert "the same page: page_changed false" '.page_changed == false' "$(node "$SCRIPTS/catalog.mjs")"
grep -o '"[^"]*_[a-z]*":"/[^"]*"' "$W/catalog/data.json" | head -1 | grep -q . && { echo "  data.json carries a private path field"; FAILED=1; }
# The test's code (docs/dashboard-page.md → The test's code): each item names its walk by `<file>:<line>`,
# data.json holds the walk from its `test(` line; the static page holds none.
assert "data.json: an item's code is its walk, from its first line" '(.items[] | select(.key == "issue-42/AC-1") | .code) as $k | $k == "tests/issue-42.e2e.ts:9" and (.code[$k] | startswith("test(\u0027#42 AC-1:") and contains("criterion(\u0027AC-1\u0027") and (contains("EX-1") | not))' "$(cat "$W/catalog/data.json")"
grep -q '"code":{"tests/' "$W/catalog/index.html" && { echo "  the static page carries the tests' code"; FAILED=1; }

# The look (docs/catalog.md → The look): Design Desk's scale in the page's style sheet — text in five
# sizes (a glyph's or a figure's own size aside), weights up to 600, no gradient, no white text on a fill.
css="$(awk '/<style>/,/<\/style>/' "$SCRIPTS/catalog/viewer.html")"
bad="$(grep -o '[^{}]*{[^}]*font-size:[0-9.]*px' <<<"$css" | grep -vE '^\s*(\.hico|\.fact \.fi|\.rico|\.welcome \.em|\.vico|\.kpi \.ke|\.kpi b|\.celebrate \.em|\.star|\.empty \.em|\.bstep \.grip|\.bph \.em|\.vhead \.vico)\{')"
[ -z "$bad" ] || { echo "  a text size off the scale: $(head -c 200 <<<"$bad")"; FAILED=1; }
grep -qE 'font-weight:(650|700|800|900|bold)' <<<"$css" && { echo "  a weight above 600"; FAILED=1; }
grep -qE 'gradient\(1[0-9]{2}deg|--grad' <<<"$css" && { echo "  a gradient"; FAILED=1; }
grep -qE 'color:#fff[;}]' <<<"$css" && { echo "  white text on a fill"; FAILED=1; }
for v in '--fs-title:26px' '--fs-head:17px' '--fs-ui:14px' '--fs-meta:12.5px' '--fs-micro:11px' '--bg:#fcfbfc' '--fg:#1b1b1a' '--link:#2f5bd3'; do
  grep -qF -- "$v" <<<"$css" || { echo "  the token $v is missing"; FAILED=1; }
done

# The report on the page (docs/catalog.md → The report on the page): per result its test on each
# side — status, error, steps, screenshots — from the run's candidate_run and baseline_run; no
# internal key travels; over its text budget a run keeps only its link, with a note.
jq '.run.results[0].attempts[0] += {durationMs: 4200, error: {code: "assert", message: "The list shows the old name."}} | .run.results[0].attempts[0].steps[0] += {status: "passed", durationMs: 900}' \
  "$W/suite/.e2e/runs/cand/report.json" > "$W/r.tmp" && mv "$W/r.tmp" "$W/suite/.e2e/runs/cand/report.json"
# A rendered report picture, as the renderer leaves it (no browser here): rep-<sha256 of the source path>.jpg,
# and its sharp copy rep-<…>.full.webp.
mkdir -p "$W/catalog/thumbs"
while IFS= read -r src; do
  h="$(printf '%s' "$src" | sha256sum | cut -c1-16)"; cp "$src" "$W/catalog/thumbs/rep-$h.jpg"; cp "$src" "$W/catalog/thumbs/rep-$h.full.webp"
  touch "$W/catalog/thumbs/rep-$h.jpg" "$W/catalog/thumbs/rep-$h.full.webp"
done < <(find "$W/suite/.e2e/runs/cand" -name 's*.png')
out="$(node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "an issue run carries its report: candidate and baseline sides" '(.runs[] | select(.type == "issue" and .ref == "#42") | .rep.side == "both"
  and .rep.results["issue-42/AC-1"].c.st == "failed" and .rep.results["issue-42/AC-1"].c.ms == 4200
  and .rep.results["issue-42/AC-1"].c.err == "assert: The list shows the old name."
  and .rep.results["issue-42/AC-1"].c.steps[0] == ["app.screenshot", "AC-1: the page", "passed", 900]
  and .rep.results["issue-42/AC-1"].b.st == "missing")' "$data"
assert "a report screenshot has its caption, and its image when it fits" '[.runs[] | select(.type == "issue" and .rep) | .rep.results["issue-42/AC-1"].c.shots[]] | length >= 1 and (.[0].cap == "AC-1: the page")' "$data"
assert "data.json: a report screenshot is a reference to its rep- picture" '.images as $im | [.runs[] | select(.type == "issue" and .rep) | .rep.results["issue-42/AC-1"].c.shots[].img] | length >= 1 and all(. != null and test("^r[0-9]+$") and ($im[.] | test("^catalog/thumbs/rep-[0-9a-f]{16}\\.jpg$")))' "$(cat "$W/catalog/data.json")"
# Its sharp copy (docs/catalog.md → The report on the page): by reference for the server's copy, never in the static page.
assert "data.json: a report screenshot's sharp copy, the WebP beside it" '.images as $im | [.runs[] | select(.type == "issue" and .rep) | .rep.results["issue-42/AC-1"].c.shots[]] | length >= 1 and all(.img_sharp != null and ($im[.img_sharp] == ($im[.img] | sub("\\.jpg$"; ".full.webp"))))' "$(cat "$W/catalog/data.json")"
assert "the static page carries no sharp report screenshot" '[.runs[] | select(.rep) | .rep.results[] | (.c, .b) | select(.) | .shots[]? | has("img_sharp")] | any | not' "$data"
[ "$(ls "$W/catalog/thumbs" | grep -c '^rep-[0-9a-f]*\.full\.webp$')" -ge 1 ] || { echo "  a report screenshot's sharp copy was taken as stale"; FAILED=1; }
rm -f "$W"/catalog/thumbs/rep-*.full.webp; node "$SCRIPTS/catalog.mjs" >/dev/null
assert "data.json: without its sharp copy, the screenshot keeps its thumbnail" '[.runs[] | select(.type == "issue" and .rep) | .rep.results["issue-42/AC-1"].c.shots[]] | length >= 1 and all(.img != null and .img_sharp == null)' "$(cat "$W/catalog/data.json")"
assert "no internal key of a run travels" '[.runs[] | has("_ev")] | any | not' "$data"
assert "the output counts the reports on the page" '.reports >= 1 and (.report_shots | type == "number") and (.report_shots_dropped | type == "number")' "$out"
out="$(QI_CATALOG_REPORT_MAX=10 node "$SCRIPTS/catalog.mjs")"; data="$(page_data)"
assert "over its text budget a run keeps only its link" '[.runs[] | select(.rep)] | length == 0' "$data"
assert "a note says so" '.notes | any(test("older report\\(s\\) not on the page"))' "$out"

# What was expected and what was there instead (docs/reporting.md → What is wrong), on a result that is
# not a pass; where the agent stepped in (docs/stepping-in.md → Record and tell), on a pass too, and an
# unknown class of it dropped.
jq '.acs += [{"scenario":"S-7","id":"AC-1","verdict":"regression","cause":"product","expected":"The list shows the uploaded file.","wrong":"The list is empty after the upload."}]' \
  "$W/regression/c2/verdicts.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/regression/c2/verdicts.json"
jq '.acs |= map(if .id == "AC-1" then . + {intervened: {kind: "setup", at: 2, saw: "The page asks to connect a provider.", did: "Connected the lent model in Settings."}}
  elif .id == "AC-2" then . + {intervened: {kind: "bogus", saw: "x", did: "y"}} else . end)' \
  "$W/issues/42/verdicts-abc-c1.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c1.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "expected and wrong reach the page for a regression" '([.runs[] | .entries[]? | select(.key == "scenario-7/AC-1" and .value == "regression")][0]
  | .expected == "The list shows the uploaded file." and .wrong == "The list is empty after the upload.")' "$data"
assert "a step-in reaches the page, on a pass too; an unknown class does not" '([.runs[] | select(.type == "issue" and .ref == "#42") | .entries[] | select(.key == "issue-42/AC-1" and .value == "verified")][0].intervened
    == {kind: "setup", at: 2, saw: "The page asks to connect a provider.", did: "Connected the lent model in Settings."})
  and ([.runs[] | .entries[]? | select(.intervened.kind == "bogus")] | length == 0)' "$data"

# Stable problem numbers (lib/problems.mjs): kept in work/catalog/problem-ids.json; a key keeps the number
# it got, a key the file lacks gets the highest + 1.
p="$(jq -c '.problem_ids' <<<"$data")"
assert "problem_ids: every problem of the runs, as F-<k>" '(.problem_ids | length) >= 2 and ([.problem_ids[]] | all(test("^F-[0-9]+$"))) and ([.problem_ids[]] | unique | length) == (.problem_ids | length)' "$data"
assert "problem-ids.json keeps the same numbers" "(($p | to_entries) - (.ids | to_entries)) == []" "$(cat "$W/catalog/problem-ids.json")"
export K1="$(jq -r 'keys[0]' <<<"$p")" K2="$(jq -r 'keys[1]' <<<"$p")"
jq '.ids[env.K1] = "F-40" | del(.ids[env.K2])' "$W/catalog/problem-ids.json" > "$W/p.tmp" && mv "$W/p.tmp" "$W/catalog/problem-ids.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "a kept number stays, a new key gets the highest + 1" '.problem_ids[env.K1] == "F-40" and .problem_ids[env.K2] == "F-41"' "$(page_data)"
assert "the new key is kept too" '.ids[env.K2] == "F-41"' "$(cat "$W/catalog/problem-ids.json")"
# problem-ids.json cannot be written (its temporary file is a directory): the numbers it keeps still hold.
jq 'del(.ids[env.K2])' "$W/catalog/problem-ids.json" > "$W/p.tmp" && mv "$W/p.tmp" "$W/catalog/problem-ids.json"
mkdir "$W/catalog/problem-ids.json.tmp"
out="$(node "$SCRIPTS/catalog.mjs")"
assert "not written: a note" '.notes | any(test("problem numbers not kept"))' "$out"
assert "not written: a kept number stays, a new key gets the highest + 1" '.problem_ids[env.K1] == "F-40" and .problem_ids[env.K2] == "F-41"' "$(page_data)"
rmdir "$W/catalog/problem-ids.json.tmp"

# A pull request against the issue it closes (docs/pr-alignment.md): each conflict C-<k> of the ledger with its
# criterion, the agent's sentence, when, and the issue's tested build of the same ac_hash — never a quote.
printf '| 77 | 3f9a0c12b7de | c4 | b1 | verified | reported | 2026-10-23T10:00:00Z |\n' >> "$W/QA.md"
mkdir -p "$W/issues/77"
cat > "$W/issues/77/alignment-3f9a0c12b7de.md" <<'A'
# #77 — pull requests against the issue
ac_hash: 3f9a0c12b7de        checked_utc: 2026-10-23T10:00:00Z

## PR #812
pr_hash: 1a2b3c4d5e6f        state: open        against: criteria
result: conflicts

## C-1 — the size limit of an upload
pr: 812
about: AC-2
conflict: The issue refuses an upload over 10 MB. The pull request accepts an upload of 20 MB.
issue says: the issue's Done when — "ISSUE-QUOTE-SECRET over 10 MB is refused"
pr says: "PR-QUOTE-SECRET up to 20 MB"
A
printf '# Pull requests against the issues they close (docs/pr-alignment.md)\n\n| issue | pr | ac_hash | pr_hash | conflicts | checked_utc | alerted_utc |\n| --- | --- | --- | --- | --- | --- | --- |\n| 77 | 812 | 3f9a0c12b7de | 1a2b3c4d5e6f | C-1 | 2026-10-23T10:00:00Z | - |\n| 77 | 813 | 3f9a0c12b7de | 1a2b3c4d5e6f | - | 2026-10-23T10:00:00Z | - |\n| 78 | 9 | 3f9a0c12b7de | 1a2b3c4d5e6f | C-1 | 2026-10-23T10:00:00Z | - |\n' > "$W/ALIGNMENT.md"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "alignment: the conflict, its criterion, the agent's sentence, its build; a pair without its file is left out" '.alignment == [{"id":"C-1","issue":77,"pr":812,"criterion":"AC-2",
  "text":"The issue refuses an upload over 10 MB. The pull request accepts an upload of 20 MB.","utc":"2026-10-23T10:00:00Z","build":"c4"}]' "$(page_data)"
case "$(cat "$W/catalog/index.html" "$W/catalog/data.json")" in (*QUOTE-SECRET*) echo "  a quote of an alignment file reached the page"; FAILED=1;; esac
# ---------------------------------------------------------------- causes, problems, criteria and listings
# Issue 55: a test, its criteria (ac_hash h55), an issue run with causes and an analysis, a run on earlier
# criteria (old55), a run by hand of its three checks without causes.
mkdir -p "$W/issues/55" "$W/reruns/issue-55"
{ printf '# #55 — Archive projects\nsource: done-when        frozen_utc: 2026-10-20T08:00:00Z        ac_hash: h55\n'
  for k in 1 2 3; do printf '\n## AC-%s — check %s\nquote: The owner archives a project.\nGiven a project\nWhen the owner archives it\nThen check %s holds\nsurface: ui\ntestable: yes\n' "$k" "$k" "$k"; done; } > "$W/issues/55/criteria-h55.md"
{ printf "import { test } from '@e2e-dev/web';\n"
  for k in 1 2 3; do printf "test('#55 AC-%s: check', { session: 'owner', tags: ['issue-55', 'ac-%s'] }, async ({ app, agent }) => {\n  await app.open('/projects');\n  // AC-%s begin\n  await agent.assert('check %s holds');\n  // AC-%s end\n});\n" "$k" "$k" "$k" "$k" "$k"; done; } > "$W/suite/tests/issue-55.e2e.ts"
printf '| tests/issue-55.e2e.ts | 55 | promotable | 5a5a5a5a5a5a | - |\n' >> "$W/SUITE.md"
printf '| 55 | h55 | c6 | b1 | failed | reported | 2026-10-21T10:00:00Z |\n' >> "$W/QA.md"
jq -n '{issue:55,title:"Archive",ac_hash:"h55",candidate:"c6",verdict:"failed",generated_utc:"2026-10-21T10:00:00Z",
  acs:[{id:"AC-1",verdict:"failed",cause:"test"},{id:"AC-2",verdict:"failed"},{id:"AC-3",verdict:"verified"}],
  analysis:{summary:"Two checks fail.",next:"Repair the test of AC-1.",problems:[{title:"The archive button moved",cause:"test",about:["#55 AC-1"],severity:"low"},
    {title:"Restore does nothing",cause:"product",about:["#55 AC-2"],severity:"high",where:"/projects",pre_existing:false,
     suspects:[{ref:"#50",why:"It changed the archive."},{ref:"PR #812",why:"It closes #50."},{ref:"bogus",why:"x"}],first_seen:{build:"c6",utc:"2026-10-21T10:00:00Z"}}]}}' > "$W/issues/55/verdicts-h55-c6.json"
jq -n '{issue:55,title:"Old words",ac_hash:"old55",candidate:"c5",verdict:"failed",generated_utc:"2026-10-19T10:00:00Z",acs:[{id:"AC-1",verdict:"failed",cause:"product"}]}' > "$W/issues/55/verdicts-old55-c5.json"
echo artifact55 > "$W/issues/55/artifact.id"; echo 'https://share.example/a/R55' > "$W/issues/55/artifact.url"
mkdir -p "$W/issues/55/report-h55-c6"; echo 'https://share.example/a/R55?v=7' > "$W/issues/55/report-h55-c6/artifact.run"
echo '{"label":"rerun-issue-55-c6-1700","ref":"#55","build":"c6","utc":"2026-10-21T17:00:00Z","results":{"AC-1":{"status":"failed"},"AC-2":{"status":"failed"},"AC-3":{"status":"failed"}}}' > "$W/reruns/issue-55/rerun-issue-55-c6-1700.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with issue 55" 0 "$?"
data="$(page_data)"
# Task: a raw failure is never the product's by default — the cause of the check's last judged failure, else none.
assert "a raw failure takes the cause of its check's last judged failure, never the product by default" '[.items[] | select(.key | startswith("issue-55/")) | .key + ":" + ([.history[] | select(.run == "rerun")][0] | (.cause // "-") + ":" + ((.cause_inherited // false) | tostring))]
    == ["issue-55/AC-1:test:true","issue-55/AC-2:product:true","issue-55/AC-3:-:false"]
  and ([.runs[] | select(.type == "rerun" and .ref == "#55")][0].entries | map(.cause // "-")) == ["test","product","-"]' "$data"
# Earlier criteria: the run stays, marked, out of the history; an older run of one report links the newest report.
assert "a run on earlier criteria: marked, not in the history; its link is the newest report" '([.runs[] | select(.type == "issue" and .ref == "#55") | .build + ":" + ((.earlier_criteria // false) | tostring) + ":" + ((.report_newer // false) | tostring)] | sort) == ["c5:true:true","c6:false:false"]
  and ([.runs[] | select(.type == "issue" and .ref == "#55") | .build + " " + .report] | sort) == ["c5 https://share.example/a/R55","c6 https://share.example/a/R55?v=7"]
  and ([.items[] | select(.key == "issue-55/AC-1") | .history[] | select(.build == "c5")] | length) == 0' "$data"
# An older run whose delivery kept its revision's link opens its own report, not the newest one.
mkdir -p "$W/issues/55/report-old55-c5"; echo 'https://share.example/a/R55?v=6' > "$W/issues/55/report-old55-c5/artifact.run"
node "$SCRIPTS/catalog.mjs" >/dev/null
assert "an older run with its own revision: its link, not the newest report" '[.runs[] | select(.type == "issue" and .ref == "#55" and .build == "c5") | [.report, (.report_newer // false), (.report_own // false)]] == [["https://share.example/a/R55?v=6", false, true]]' "$(page_data)"
rm -rf "$W/issues/55/report-old55-c5"
# The analysis carries owner, pre_existing, suspects (a bad ref dropped) and first_seen; each problem its key.
assert "a problem's owner, suspects and first seen" '[.runs[] | select(.type == "issue" and .ref == "#55" and .build == "c6")][0].analysis.problems
  | (.[0].owner == "operator" and .[1].owner == "product" and .[1].pre_existing == false and .[1].suspects == [{"ref":"#50","why":"It changed the archive."},{"ref":"PR #812","why":"It closes #50."}]
     and .[1].first_seen == {"build":"c6","utc":"2026-10-21T10:00:00Z"} and all(.key | test("^[0-9a-f]{16}$")))' "$data"
assert "problems: one model in the data, with its number, owner, state and checks" '[.problems[] | select(.about == ["#55 AC-2"])] | length == 1 and (.[0] | .cause == "product" and .owner == "product" and .state == "open"
  and (.id | test("^F-[0-9]+$")) and (.key | test("^[0-9a-f]{16}$")) and (.keys | index("Restore does nothing|/projects")) != null and .checks == [{"key":"issue-55/AC-2","state":"shows"}] and (.suspects | length) == 2)' "$data"
assert "a start failure is one problem by its stage, the operator's" '[.problems[] | select(.env)] | length == 1 and (.[0] | .title == "The product could not start" and .stage == "up" and .cause == "environment" and .owner == "operator" and .tried != null)' "$data"
assert "the static data carries the dismissed problems" '.problems_dismissed == []' "$data"
# The suite runs of an open problem's runs: listed for the media sweep, so its video stays at the finding.
jq '.candidate_run = "issue-55-cand"' "$W/issues/55/verdicts-h55-c6.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/55/verdicts-h55-c6.json"
node "$SCRIPTS/catalog.mjs" >/dev/null
grep -qx 'issue-55-cand' "$W/catalog/keep-runs.txt" || { echo "  the suite run of an open problem is not kept from the media sweep"; FAILED=1; }
grep -qx 'issues/55/report-h55-c6' "$W/catalog/keep-media.txt" || { echo "  the report media of an open problem's run are not kept from the media sweep"; FAILED=1; }
jq 'del(.candidate_run)' "$W/issues/55/verdicts-h55-c6.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/55/verdicts-h55-c6.json"
export ID55="$(jq -r '.problems[] | select(.about == ["#55 AC-2"]) | .id' <<<"$data")" KEY55="$(jq -r '.problems[] | select(.about == ["#55 AC-2"]) | .key' <<<"$data")"
# A reworded title and where: the same problem, the same number.
jq '.analysis.problems[1].title = "Restoring a project has no effect" | .analysis.problems[1].where = "/archive"' "$W/issues/55/verdicts-h55-c6.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/55/verdicts-h55-c6.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "a reworded problem keeps its key and its number" '[.problems[] | select(.about == ["#55 AC-2"])] | length == 1 and .[0].id == env.ID55 and .[0].key == env.KEY55 and .[0].title == "Restoring a project has no effect"' "$data"
# The upgrade: problem-ids.json keyed by the old words gives the old number to the fingerprint.
jq --arg k "$KEY55" '.ids |= (del(.[$k]) | . + {"Restoring a project has no effect|/archive": "F-77"})' "$W/catalog/problem-ids.json" > "$W/p.tmp" && mv "$W/p.tmp" "$W/catalog/problem-ids.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "an old key's number moves to the fingerprint" '(.problems[] | select(.about == ["#55 AC-2"]) | .id) == "F-77" and .problem_ids[env.KEY55] == "F-77"' "$data"
# A dismissal by the old words still holds; the static data carries it.
printf '| problem | dismissed_utc | reason | by | note |\n| --- | --- | --- | --- | --- |\n| Restoring a project has no effect\\p/archive | 2026-10-22T00:00:00Z | duplicate | admin | - |\n' > "$W/PROBLEMS.md"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "a dismissal by the old key: in the data, one of the problem's keys" '(.problems_dismissed | map(.key)) == ["Restoring a project has no effect|/archive"]
  and (.problems[] | select(.about == ["#55 AC-2"]) | .keys | index("Restoring a project has no effect|/archive")) != null' "$data"
rm -f "$W/PROBLEMS.md"
# Retired checks: their problems are replaced, never "not seen now".
grep -v '^| tests/issue-55.e2e.ts ' "$W/SUITE.md" > "$W/s.tmp"; mv "$W/s.tmp" "$W/SUITE.md"
printf '| tests/issue-55.e2e.ts | 55 | retired | 5a5a5a5a5a5a | - |\n' >> "$W/SUITE.md"
node "$SCRIPTS/catalog.mjs" >/dev/null; data="$(page_data)"
assert "a problem of retired checks is replaced" '[.problems[] | select((.about[0] // "") | startswith("#55 ")) | .state] == ["replaced","replaced"]' "$data"

# Not run (docs/regression.md → not_run): a kept test the night did not run is `not-run` with its reason in the
# history and the night's report, never a pass; a night without `not_run` (an earlier version) reads as before.
mkdir -p "$W/regression/c3"
jq -n '{mode:"regression",candidate:"c3",verdict:"unchanged",acs:[],not_run:[{test:"tests/issue-42.e2e.ts",reason:"budget",note:"Over the time budget."},{test:"../x.e2e.ts",reason:"held"}]}' > "$W/regression/c3/verdicts.json"
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with a night that did not run a test" 0 "$?"; data="$(page_data)"
assert "not run: in the history with its reason, in the night's report; an older night unchanged" '(.items[] | select(.key == "issue-42/AC-1") | [.history[] | select(.run == "regression") | .build + ":" + .value + ":" + (.reason // "-")]
    | index("c3:not-run:budget") != null and index("c5:unchanged:-") != null)
  and ([.runs[] | select(.type == "regression" and .build == "c3")][0].entries | map(select(.key == "issue-42/AC-1"))[0] | .value == "not-run" and .reason == "budget" and .why == "Over the time budget.")' "$data"
rm -rf "$W/regression/c3"

# Issue 57: an issue run stopped before every check (environment, no model provider); a run by hand later.
# AC-1 failed in its check: it takes no cause of the stop (a stop says nothing about a failure in the check).
# AC-2's record says failed, but its walk stopped on an `expect` before its check's still (a wait for a
# reply): read again from the run's report.json, it is blocked. The environment problem is gone: AC-3 passed.
mkdir -p "$W/issues/57" "$W/reruns/issue-57" "$W/suite/.e2e/runs/rerun-issue-57-c7-1700"
{ printf '# #57 — Take back a prompt\nsource: body        frozen_utc: 2026-12-01T08:00:00Z        ac_hash: h57\n'
  for k in 1 2 3; do printf '\n## AC-%s — check %s\nquote: The agent does not see it.\nGiven a prompt\nWhen the user takes it back\nThen check %s holds\nsurface: ui\ntestable: yes\n' "$k" "$k" "$k"; done; } > "$W/issues/57/criteria-h57.md"
{ printf "import { test } from '@e2e-dev/web';\n"
  for k in 1 2 3; do printf "test('#57 AC-%s: check', { session: 'owner', tags: ['issue-57', 'ac-%s'] }, async ({ app, agent }) => {\n  await expect(screen.getByText('OK')).toBeVisible();\n  await app.screenshot('AC-%s: the reply');\n  // AC-%s begin\n  await agent.assert('check %s holds');\n  // AC-%s end\n});\n" "$k" "$k" "$k" "$k" "$k" "$k"; done; } > "$W/suite/tests/issue-57.e2e.ts"
printf '| tests/issue-57.e2e.ts | 57 | promotable | 5c5c5c5c5c5c | - |\n' >> "$W/SUITE.md"
printf '| 57 | h57 | c7 | b1 | blocked | reported | 2026-12-01T13:00:00Z |\n' >> "$W/QA.md"
jq -n '{issue:57,title:"Take back",ac_hash:"h57",candidate:"c7",verdict:"blocked",generated_utc:"2026-12-01T13:00:00Z",
  acs:[{id:"AC-1",verdict:"blocked",cause:"environment"},{id:"AC-2",verdict:"blocked",cause:"environment"},{id:"AC-3",verdict:"blocked",cause:"environment"}],
  analysis:{summary:"No provider.",problems:[{title:"The chat cannot send: no model provider",cause:"environment",about:["#57"],severity:"high",what:"The composer is disabled."}]}}' > "$W/issues/57/verdicts-h57-c7.json"
echo '{"label":"rerun-issue-57-c7-1700","ref":"#57","build":"c8","utc":"2026-12-02T17:00:00Z","results":{"AC-1":{"status":"failed"},"AC-2":{"status":"failed"},"AC-3":{"status":"passed"}}}' > "$W/reruns/issue-57/rerun-issue-57-c7-1700.json"
cat > "$W/suite/.e2e/runs/rerun-issue-57-c7-1700/report.json" <<'JSON'
{"run":{"status":"failed","results":[
 {"tags":["issue-57","ac-1"],"status":"failed","attempts":[{"steps":[{"api":"expect","label":"getByText('OK')"},{"api":"app.screenshot","label":"AC-1: the reply"},{"api":"agent.assert","label":"check 1 holds","status":"failed"},{"api":"app.screenshot","label":"AC-1: the failing check"}]}]},
 {"tags":["issue-57","ac-2"],"status":"failed","attempts":[{"steps":[{"api":"app.open","label":"/"},{"api":"expect","label":"getByText(/^OK\\.?$/).first()","status":"failed"}]}]},
 {"tags":["issue-57","ac-3"],"status":"passed","attempts":[{"steps":[]}]}]}}
JSON
node "$SCRIPTS/catalog.mjs" >/dev/null; assert_eq "a build with issue 57" 0 "$?"; data="$(page_data)"
assert "a stop before the check gives no cause to a failure in it; a walk that stopped before its check's still is blocked" '[.items[] | select(.key | startswith("issue-57/")) | .key + ":" + ([.history[] | select(.run == "rerun")][0] | .value + ":" + (.cause // "-") + ":" + ((.cause_inherited // false) | tostring))]
    == ["issue-57/AC-1:failed:-:false","issue-57/AC-2:blocked:-:false","issue-57/AC-3:passed:-:false"]
  and ([.runs[] | select(.type == "rerun" and .ref == "#57")][0] | (.entries | map(.value)) == ["failed","blocked","passed"] and (.rep.results["issue-57/AC-2"].c.st == "not-reached"))' "$data"
assert "the environment problem is gone: a later run reached a check of it" '[.problems[] | select(.title == "The chat cannot send: no model provider")][0] | .state == "gone" and (.checks | map(.state) | all(. == "passes"))' "$data"
rm -rf "$W/issues/57" "$W/reruns/issue-57" "$W/suite/.e2e/runs/rerun-issue-57-c7-1700" "$W/suite/tests/issue-57.e2e.ts"
sed -i.bak '/issue-57\.e2e\.ts/d' "$W/SUITE.md"; sed -i.bak '/^| 57 | h57 /d' "$W/QA.md"; rm -f "$W/SUITE.md.bak" "$W/QA.md.bak"

# Listings page by page (scripts/github.sh → list_all): `page=<n>`, never gh's --paginate; a full page asks the
# next, at most 20, then a note.
: > "$STUB_DIR/gh.calls"; node "$SCRIPTS/catalog.mjs" >/dev/null
assert_eq "a short listing: one page, no --paginate" "1 0" "$(grep -c 'labels=qa:ready.* -f page=1$' "$STUB_DIR/gh.calls") $(grep -c -- '--paginate' "$STUB_DIR/gh.calls")"
jq -nc '[range(1; 101) | {number: (1000 + .), title: "x", state: "open", labels: []}]' > "$STUB_DIR/issues-label-qa_ready.json"
: > "$STUB_DIR/gh.calls"; out="$(node "$SCRIPTS/catalog.mjs")"
assert_eq "full pages: the next page each, at most 20" "20 0" "$(grep -c 'labels=qa:ready' "$STUB_DIR/gh.calls") $(grep -c -- '--paginate' "$STUB_DIR/gh.calls")"
assert "full pages: a note" '.notes | any(test("the issues listing: only the first 2000 items were read"))' "$out"
rm -f "$STUB_DIR/issues-label-qa_ready.json"
grep -q -- '--paginate' "$SCRIPTS/catalog.mjs" && grep -v '^ *//' "$SCRIPTS/catalog.mjs" | grep -q -- "'--paginate'" && { echo "  catalog.mjs still asks gh --paginate"; FAILED=1; }
node "$SCRIPTS/catalog.mjs" >/dev/null
exit $FAILED
