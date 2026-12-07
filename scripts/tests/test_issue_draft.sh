#!/usr/bin/env bash
# scripts/issue-draft.mjs and scripts/rerun.mjs: a found issue's draft from a failed test (its
# criterion, its steps, the run's error, screenshots and video), a design finding (its crop and
# shot), a validation case and a stress check — one section each in one issue, the marker naming
# every problem, EVIDENCE_LINK where the evidence page goes, a "Done when"; never a verdict's notes
# or a run's credentials. And a run by hand recorded with each criterion's raw result.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
seed_work
W="$WORK_DIR"; R="$W/suite/.e2e/runs"
printf -- '- profile: stub\n- target_repo: acme/widgets\n' > "$W/CONFIG.md"
printf '| 42 | abc | c3 | b1 | failed | reported | 2026-10-12T14:03:11Z |\n' >> "$W/QA.md"
mkdir -p "$W/issues/42" "$W/suite/tests" "$R/issue-42-candidate/artifacts/a1"
cat > "$W/issues/42/criteria-abc.md" <<'C'
# #42 — Rename projects
source: done-when        frozen_utc: 2026-10-02T13:40:02Z        ac_hash: abc

## AC-1 — a renamed project keeps its tasks
Given a project with one task
When the owner renames it
Then the project shows its new name with the task
surface: ui
testable: yes
C
echo '{"issue":42,"title":"Rename projects","candidate":"c2","baseline":"b1","candidate_run":"issue-42-old","verdict":"verified","generated_utc":"2026-10-02T14:00:00Z","acs":[{"id":"AC-1","verdict":"verified"}]}' > "$W/issues/42/verdicts-abc-c2.json"
echo '{"issue":42,"title":"Rename projects","candidate":"c3","baseline":"b1","candidate_run":"issue-42-candidate","verdict":"failed","generated_utc":"2026-10-12T14:00:00Z",
 "acs":[{"id":"AC-1","verdict":"failed","note":"NOTE-SECRET"}],"notes":["NOTE-SECRET"]}' > "$W/issues/42/verdicts-abc-c3.json"
cat > "$W/suite/tests/issue-42.e2e.ts" <<'T'
test('#42 AC-1: a renamed project keeps its tasks', { session: 'owner', tags: ['issue-42', 'ac-1'] },
  async ({ app, agent, screen }) => {
    await app.open('/projects');
    await agent.act('rename the project to Apollo-2');
    await app.screenshot('AC-1: the renamed project');
    // AC-1 begin
    await expect(screen.getByRole('heading', { name: 'Apollo-2' })).toBeVisible();
    // AC-1 end
  });
T
echo png > "$R/issue-42-candidate/artifacts/a1/still.png"; echo webm > "$R/issue-42-candidate/artifacts/a1/video.webm"
cat > "$R/issue-42-candidate/report.json" <<'J'
{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","titlePath":["#42 AC-1"],"attempts":[{"error":{"code":"assert","message":"expected heading Apollo-2 to be visible"},
 "steps":[{"api":"app.open","label":"/projects","status":"passed","artifacts":[]},{"api":"app.screenshot","label":"AC-1: the renamed project","status":"passed","artifacts":["s1"]},
          {"api":"expect","label":"heading Apollo-2","status":"failed","artifacts":[]}],
 "artifacts":[{"id":"s1","kind":"screenshot","path":"a1/still.png","producer":{"kind":"step"}},{"id":"v1","kind":"video","path":"a1/video.webm"}]}]}]}}
J
mkdir -p "$W/design/crops" "$W/design/c3/shots" "$W/validation/c3" "$W/stress/c3"
echo '{"findings":[{"id":"D-1","source":"sweep","check":"overflow-x","severity":"major","pattern":"/projects","viewport":"390x844","target":"table.list","saw":"The table is wider than the phone screen","shot":"design/c3/shots/p.png","crop":"design/crops/D-1.jpg","first_seen":"c2","last_seen":"c3","status":"open"}]}' > "$W/design/findings.json"
echo jpg > "$W/design/crops/D-1.jpg"; echo png > "$W/design/c3/shots/p.png"
printf '| id | category | updated_utc |\n| --- | --- | --- |\n| D-1 | layout | 2026-10-14T13:00:00Z |\n' > "$W/design/CATEGORIES.md"
echo '{"build":"c3","run":"validation-c3","cases":[{"id":"VAL-1","page":"/projects","form":"New project","field":"Name","kind":"html","oracle":"refused-or-intact","result":"finding","severity":"major","message":"[value-intact] the name lost its tags"}]}' > "$W/validation/c3/results.json"
echo '{"build":"c3","cases":[{"id":"VAL-1","example":"/projects/new","submit":"Create","value":"<b>x</b>","fill":{"Owner":"me"}}]}' > "$W/validation/c3/plan.json"
echo '{"build":"c3","config":{"concurrency":10,"duration_s":60},"checks":[{"id":"STRESS-API-2","target":"GET /api/projects","status":"fail","severity":"high","evidence":{"requests":900,"s5xx":3},"reason":"3 5xx answers under load"},{"id":"STRESS-API-2","target":"GET /api/files","status":"pass","severity":"high"}]}' > "$W/stress/c3/stress.json"

D="$SCRIPTS/issue-draft.mjs"
node "$D" '#42 AC-1; rm -rf ~' >/dev/null 2>&1; assert_eq "a malformed ref is a usage error" 2 "$?"
node "$D" '#99 AC-1' >/dev/null 2>&1; assert_eq "nothing known: exit 2" 2 "$?"

out="$(node "$D" '#42 AC-1')"; assert_eq "one problem" 0 "$?"
dir="$(jq -r .dir <<<"$out")"
assert "the newest failure, its run's media" '.refs == ["#42 AC-1"] and .build == "c3" and .images == 1 and .video == 1 and .labels == ["qa:found"] and .missing == []' "$out"
body="$(cat "$dir/body.md")"
case "$body" in (*'<!-- quality-inspector-found refs="#42 AC-1" build=c3 -->'*) ;; (*) echo "  the marker names the problem and the build"; FAILED=1;; esac
for want in '## Evidence' 'expected heading Apollo-2 to be visible' '**The check.** Source: #42 (Rename projects), acceptance criterion AC-1.' \
    '**Then** the project shows its new name with the task' '**Steps to reproduce**' 'with the `owner` role' '2. Open `/projects`.' '3. Rename the project to Apollo-2' \
    '- The test passed last on build `c2`' 'EVIDENCE_LINK' '## Done when' '- Given a project with one task, when the owner renames it, then the project shows its new name with the task'; do
  case "$body" in (*"$want"*) ;; (*) echo "  the body lacks: $want"; FAILED=1;; esac
done
# Evidence, then Assessment, then Recommended fix (docs/reporting.md → The agent's analysis); the facts of the
# runs first, in their order; Done when, then how to ask for its test, under its own heading.
order() { # <description> <text> <part>… — each part found, each after the one before
  local rest="$2" d="$1" w; shift 2
  for w in "$@"; do case "$rest" in (*"$w"*) rest="${rest#*"$w"}";; (*) echo "  $d: '$w' missing or out of order"; FAILED=1; return;; esac; done; }
order "the three parts in order" "$body" '## Evidence' '**The check.**' '**What happened**' '- On build `c3` (issue run, 2026-10-12), #42 AC-1' 'The message of the check: `expected heading' \
  'The step that failed: `expect heading Apollo-2` on the page `/projects`.' '- Screenshots: the evidence page shows' 'The baseline build was `b1`. Its result of this test is not known.' \
  '- The test passed last on build `c2`' '**Steps to reproduce**' '## Assessment' '- Cause: the product.' '## Recommended fix' '- Fix: ' '- Owner: the product team.' '- Next step: ' \
  '## Done when' '## When the fix is ready' 'Add the label `qa:ready` to this issue or to its pull request. Quality Inspector then tests the items of "Done when".' '## Before this issue was written'
# An older verdicts file — no analysis, no expected, wrong or owner — still drafts, its parts named as unknown.
for want in '- Quality Inspector recorded no analysis of this result.' '- Fix: Make the product do what the check above expects.'; do
  case "$body" in (*"$want"*) ;; (*) echo "  an old verdicts file: the body lacks: $want"; FAILED=1;; esac
done
case "$body" in (*'## The problem'*|*'## The correct function'*|*'- Certainty:'*|*'Pre-existing'*) echo "  the body keeps an old part or claims an analysis it has none of"; FAILED=1;; esac
grep -q '<h3>Evidence</h3>.*' "$dir/evidence/index.html" && grep -q '<h3>Assessment</h3><ul><li>Cause: the product.' "$dir/evidence/index.html" \
  && grep -q '<h3>Recommended fix</h3><ul><li>Fix: ' "$dir/evidence/index.html" || { echo "  the evidence page lacks its three parts"; FAILED=1; }
assert "draft.json: each problem's parts" '.problems[0] | .cause == "product" and .verdict == "failed" and .assessment.cause == "product" and .fix.owner == "product" and (.runs | length) >= 1 and (has("lastOk") | not)' "$(cat "$dir/draft.json")"
case "$body$(cat "$dir/evidence/index.html")" in (*NOTE-SECRET*) echo "  a verdict's note reached the draft"; FAILED=1;; esac
[ -f "$dir/evidence/media/42-ac-1-1.png" ] && [ -f "$dir/evidence/media/42-ac-1-video.webm" ] || { echo "  the still and the video are beside the evidence page"; FAILED=1; }
grep -q 'src="media/42-ac-1-1.png"' "$dir/evidence/index.html" || { echo "  the evidence page shows the still"; FAILED=1; }
# Published as one private file (skills/create-issue step 3): the still and the video inline, the still
# once — its link to the full image goes with media/.
pub="$(node "$SCRIPTS/report-media.mjs" publish "$dir/evidence" private)"
assert "the evidence page becomes one file" '.inlined == 2 and .left_out == []' "$pub"
grep -q '"media/' "$dir/evidence/publish.html" && { echo "  the published evidence page links media/"; FAILED=1; }
[ "$(grep -o 'data:image/png;base64,' "$dir/evidence/publish.html" | wc -l | tr -d ' ')" = 1 ] || { echo "  the still is not inline exactly once"; FAILED=1; }

out="$(node "$D" '#42 AC-1, D-1, VAL-1, STRESS-API-2, D-404' --fix)"
dir="$(jq -r .dir <<<"$out")"
assert "four problems in one draft, the unknown one named" '.refs == ["#42 AC-1","D-1","VAL-1","STRESS-API-2"] and .missing == ["D-404"] and .images == 3
  and (.notes | any(test("fix_label is not set")))' "$out"
body="$(cat "$dir/body.md")"
case "$body" in (*'refs="#42 AC-1; D-1; VAL-1; STRESS-API-2" build=c3'*) ;; (*) echo "  the marker names every problem"; FAILED=1;; esac
for want in '## #42 AC-1 —' '## D-1 —' '## VAL-1 —' '## STRESS-API-2 —' 'Category: `layout`.' 'in a browser window of 390x844' 'is not wider than the screen' \
    'Put `<b>x</b>` into `Name`' 'Put values into the other required fields: `Owner` = `me`' 'Open `/projects/new`.' '`GET /api/projects`: 3 5xx answers under load' '(D-1)' '(STRESS-API-2)'; do
  case "$body" in (*"$want"*) ;; (*) echo "  the body lacks: $want"; FAILED=1;; esac
done
case "$body" in (*'GET /api/files'*) echo "  a target the check passed on is no problem"; FAILED=1;; esac
assert "title names the count and the build" 'startswith("4 problems on build c3: ")' "$(jq -Rs . < "$dir/title.txt")"

printf -- '- fix_label: architect:fix\n' >> "$W/CONFIG.md"
printf '| ref | issue | url | build | labels | created_utc |\n| --- | --- | --- | --- | --- | --- |\n| D-1 | #101 | https://github.com/acme/widgets/issues/101 | c3 | qa:found | 2026-10-14T13:00:00Z |\n' > "$W/FOUND.md"
assert "--fix with fix_label; an earlier issue named" '.labels == ["qa:found","architect:fix"] and .already == [{"ref":"D-1","issue":"#101","url":"https://github.com/acme/widgets/issues/101"}]' "$(node "$D" 'D-1' --fix)"

# A run by hand: each criterion's raw result, written under work/reruns/<test>/.
mkdir -p "$R/rerun-issue-42-c3-1200"
# A reworked night counts as the last pass before the failure.
mkdir -p "$W/regression/c2r"
echo '{"mode":"regression","candidate":"c2r","generated_utc":"2026-10-08T03:00:00Z","acs":[{"issue":42,"id":"AC-1","verdict":"reworked"}]}' > "$W/regression/c2r/verdicts.json"
rdir="$(node "$D" '#42 AC-1' | jq -r .dir)"
grep -q 'The test passed last on build `c2r`' "$rdir/body.md" || { echo "  a reworked night is the last pass"; FAILED=1; }
rm -rf "$W/regression/c2r"
cp "$R/issue-42-candidate/report.json" "$R/rerun-issue-42-c3-1200/report.json"
node "$SCRIPTS/rerun.mjs" rerun-issue-42-c3-1200 '#42' >/dev/null 2>&1; assert_eq "rerun: --build is required" 2 "$?"
out="$(node "$SCRIPTS/rerun.mjs" rerun-issue-42-c3-1200 '#42 AC-1' --build c3)"
assert "rerun: the record" '.ref == "#42 AC-1" and .results == {"AC-1":{"status":"failed","error":"expected heading Apollo-2 to be visible"}}' "$out"
assert "rerun: kept under the test's stem" '.label == "rerun-issue-42-c3-1200" and .build == "c3" and (.utc | test("Z$")) and (has("trigger") | not)' "$(cat "$W/reruns/issue-42/rerun-issue-42-c3-1200.json")"
# Who started it (docs/reporting.md → Who started the run): from the call's own trigger file only.
export QI_WORDS_DIR="$SANDBOX"
tf="$(mktemp "$SANDBOX/quality-inspector-trigger.XXXXXX")"; printf '{"via":"chat","who":"operator","why":"run #42 AC-1"}' > "$tf"
node "$SCRIPTS/rerun.mjs" rerun-issue-42-c3-1200 '#42 AC-1' --build c3 --trigger "$tf" >/dev/null
assert "rerun: the trigger in the record" '.trigger == {"via":"chat","who":"operator","why":"run #42 AC-1"} and .ref == "#42 AC-1"' "$(cat "$W/reruns/issue-42/rerun-issue-42-c3-1200.json")"
node "$SCRIPTS/rerun.mjs" rerun-issue-42-c3-1200 '#42 AC-1' --build c3 --trigger "$SANDBOX/elsewhere.json" 2>/dev/null; assert_eq "rerun: a trigger file that is not the call's own, exit 2" 2 "$?"
out="$(node "$D" '#42 AC-1')"
assert "a run by hand is the newest failure a draft cites" '.build == "c3"' "$out"
grep -q 'manual run' "$(jq -r .dir <<<"$out")/body.md" || { echo "  the draft names the run by hand"; FAILED=1; }

# An intent test (docs/intent.md): `#42 IN-1` is a problem like a criterion — its frozen lines from
# intent-<ac_hash>.md, its verdict from "intents", its evidence by issue-42 + in-1; a run by hand records it.
cat > "$W/issues/42/intent-abc.md" <<'C'
# #42 — intent        frozen_utc: 2026-10-02T13:41:30Z        ac_hash: abc

## IN-1 — the renamed project is found by its new name
Goal "so that a team finds a project by the name it uses now"
Given a project with one task
When the owner renames it, then searches for the new name
Then the search lists the renamed project
covers: AC-1
surface: ui
testable: yes
C
jq '. + {intent_verdict: "not-met", intents: [{id: "IN-1", verdict: "failed"}]}' "$W/issues/42/verdicts-abc-c3.json" > "$W/v.tmp" && mv "$W/v.tmp" "$W/issues/42/verdicts-abc-c3.json"
jq '.run.results += [{"tags":["issue-42","in-1"],"status":"failed","titlePath":["#42 IN-1"],"attempts":[{"error":{"code":"assert","message":"search lists nothing"},"steps":[],"artifacts":[]}]}]' \
  "$R/issue-42-candidate/report.json" > "$W/r.tmp" && mv "$W/r.tmp" "$R/issue-42-candidate/report.json"
out="$(node "$D" '#42 IN-1')"
b="$(cat "$(jq -r .dir <<<"$out")/body.md")"
case "$b" in *'intent test IN-1'*'the search lists the renamed project'*) ;; *) echo "  the draft names the intent test and its Then"; FAILED=1;; esac
case "$b" in *'search lists nothing'*) ;; *) echo "  the draft cites the intent test's failure"; FAILED=1;; esac
cp "$R/issue-42-candidate/report.json" "$R/rerun-issue-42-c3-1200/report.json"
assert "rerun: an intent test by its id" '.results == {"IN-1":{"status":"failed","error":"search lists nothing"}}' "$(node "$SCRIPTS/rerun.mjs" rerun-issue-42-c3-1200 '#42 IN-1' --build c3)"
# The mark (docs/reporting.md → The mark): the newest failure's still with the test's red frame comes
# first; else the verdicts entry's agent mark frames the AC still in orange; the run keeps its files.
png() { node --input-type=module -e "import { encodePng } from '$SCRIPTS/lib/shot-mark.mjs'; import { writeFileSync } from 'node:fs';
writeFileSync('$1', encodePng({ w: 20, h: 20, bpp: 3, color: 2, px: Buffer.alloc(1200, 255) }));"; }
pix() { node --input-type=module -e "import { decodePng } from '$SCRIPTS/lib/shot-mark.mjs'; import { readFileSync } from 'node:fs';
const i = decodePng(readFileSync('$1')); process.stdout.write([...i.px.subarray(0, 3)].join(','));"; }
M="$R/issue-42-mark"; mkdir -p "$M/artifacts/a"; png "$M/artifacts/a/s1.png"; png "$M/artifacts/a/s2.png"
cat > "$M/report.json" <<'J'
{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","attempts":[{"error":{"message":"expected hidden"},"artifacts":[{"id":"1","kind":"screenshot","path":"a/s1.png"},{"id":"2","kind":"screenshot","path":"a/s2.png"}],
 "steps":[{"api":"app.screenshot","label":"AC-1: the page","status":"passed","artifacts":["1"]},{"api":"app.screenshot","label":"AC-1: the failing check [mark 1,1,4,4]","status":"passed","artifacts":["2"]}]}]}]}}
J
echo '{"issue":42,"title":"Rename projects","candidate":"c9","baseline":"b1","candidate_run":"issue-42-mark","verdict":"failed","generated_utc":"2026-10-20T14:00:00Z",
 "acs":[{"id":"AC-1","verdict":"failed","mark":{"box":{"x":2,"y":2,"w":4,"h":4},"saw":"The Chat control shows."}}]}' > "$W/issues/42/verdicts-abc-c9.json"
dir="$(node "$D" '#42 AC-1' | jq -r .dir)"
first="$(jq -r '.problems[0].media[0].caption' "$dir/draft.json")"
case "$first" in ('AC-1: the failing check — the red frame shows what the check found') ;; (*) echo "  the test's marked still is not first: $first"; FAILED=1;; esac
assert_eq "the copy beside the evidence page is framed in red" "230,0,0" "$(pix "$dir/evidence/$(jq -r '.problems[0].media[0].src' "$dir/draft.json")")"
grep -q '\[mark ' "$dir/body.md" "$dir/evidence/index.html" && { echo "  the mark's geometry reached the draft"; FAILED=1; }
# A test's frame that cannot be drawn (its box is off the still) claims nothing; the agent's mark is drawn.
sed 's/\[mark 1,1,4,4\]/[mark 50,50,2,2]/' "$M/report.json" > "$M/r.tmp" && mv "$M/r.tmp" "$M/report.json"
dir="$(node "$D" '#42 AC-1' | jq -r .dir)"
jq -r '.problems[0].media[].caption' "$dir/draft.json" | grep -q 'red frame' && { echo "  an undrawn test frame is named in a caption"; FAILED=1; }
first="$(jq -r '.problems[0].media[0].caption' "$dir/draft.json")"
case "$first" in ("AC-1: the page — the orange frame is the agent's mark: The Chat control shows.") ;; (*) echo "  an undrawn test frame blocks the agent's mark: $first"; FAILED=1;; esac
jq '.run.results[0].attempts[0].steps |= .[:1]' "$M/report.json" > "$M/r.tmp" && mv "$M/r.tmp" "$M/report.json"
dir="$(node "$D" '#42 AC-1' | jq -r .dir)"
first="$(jq -r '.problems[0].media[0].caption' "$dir/draft.json")"
case "$first" in ("AC-1: the page — the orange frame is the agent's mark: The Chat control shows.") ;; (*) echo "  the agent's mark is missing: $first"; FAILED=1;; esac
assert_eq "the agent's frame is orange" "245,158,11" "$(pix "$dir/evidence/$(jq -r '.problems[0].media[0].src' "$dir/draft.json")")"
assert_eq "the run's own screenshot stays unmarked" "255,255,255" "$(pix "$M/artifacts/a/s1.png")"
# A person's "discard issue draft <id>": the draft stays, marked discarded; an id that is no draft is refused.
id="$(basename "$dir")"
assert_eq "the discard names the draft's folder" "$dir" "$(node "$D" --discard "$id" | jq -r .dir)"
jq -e '.discarded_utc | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$")' "$dir/draft.json" >/dev/null || { echo "  a discarded draft does not say when"; FAILED=1; }
[ -f "$dir/body.md" ] || { echo "  a discard removed the draft's text"; FAILED=1; }
jq -e '.utc | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$")' "$dir/draft.json" >/dev/null || { echo "  a draft has no time it was written"; FAILED=1; }
node "$D" --discard ../x 2>/dev/null; assert_eq "a path is no draft" 2 "$?"
node "$D" --discard no-such-draft 2>/dev/null; assert_eq "an unknown draft is refused" 2 "$?"

# The research before the draft (skills/create-issue → Research, lib/issue-match.mjs): GitHub not readable is
# a note and no search, never a failure — and never clear: unsearched, which create-issue refuses without --again.
out="$(node "$D" '#42 AC-1')"
assert "no GitHub: the draft, its research says nothing was searched" '.drafted == true and .research.decision == "unsearched" and .research.searched == null
  and (.research.reason | test("the issues were not readable; the pull requests were not readable")) and (.notes | any(test("were not readable")))' "$out"
dir="$(jq -r .dir <<<"$out")"
assert "draft.json: the research in its shape, no internal field" '.research | (keys == ["decision","deliberate","duplicates","in_progress","map_changes","reason","related","repro","searched","truncated","utc","words"])
  and (.words | index("renamed")) != null' "$(cat "$dir/draft.json")"
jq -e '[.problems[] | has("_t")] | any | not' "$dir/draft.json" >/dev/null || { echo "  an internal field reached draft.json"; FAILED=1; }
grep -q '^## Before this issue was written$' "$dir/body.md" && grep -q 'could not read the issues of this repository before it wrote this issue\. It could not read the pull requests\.$' "$dir/body.md" \
  || { echo "  the body lacks its research section"; FAILED=1; }
grep -q 'read 0 issues' "$dir/body.md" && { echo "  the body says it read issues it could not read"; FAILED=1; }
# The source issue is related; an open pull request that closes it is work in progress: no draft without --again.
cat > "$STUB_DIR/issues.json" <<'J'
[{"number":42,"title":"Rename projects","body":"## Done when\n- x","state":"closed","state_reason":"completed","labels":[],"user":{"login":"ann"},"html_url":"https://github.com/acme/widgets/issues/42"},
 {"number":61,"title":"Dark mode","body":"Add a dark theme","state":"open","labels":[],"user":{"login":"bo"},"html_url":"https://github.com/acme/widgets/issues/61"},
 {"number":60,"title":"Keep tasks","body":"Closes #42","state":"open","labels":[],"user":{"login":"dev"},"pull_request":{"url":"x"}}]
J
before="$(ls "$W/found" | wc -l | tr -d ' ')"
out="$(node "$D" --research '#42 AC-1')"
assert "research alone: the source issue related, the pull request in progress" '.research.searched == 2 and .research.decision == "in_progress"
  and .research.related[0] == {"number":42,"title":"Rename projects","state":"closed","state_reason":"completed","url":"https://github.com/acme/widgets/issues/42","why":"the issue the criterion comes from"}
  and .research.in_progress == [{"kind":"pr","number":60,"state":"open","url":"https://github.com/acme/widgets/pull/60","who":"dev"}] and .research.duplicates == []' "$out"
assert_eq "research alone writes nothing" "$before" "$(ls "$W/found" | wc -l | tr -d ' ')"
out="$(node "$D" '#42 AC-1')"
assert "in progress: no draft; each waiting draft of the same problem gets the new research" '.drafted == false and .dir == null and .research.decision == "in_progress" and (.notes | any(test("--again")))
  and (.research_updated | index("'"$(basename "$dir")"'")) != null' "$out"
assert_eq "no draft written" "$before" "$(ls "$W/found" | wc -l | tr -d ' ')"
assert "the waiting draft's research is the new one: create-issue refuses it, the page shows it" '.research.decision == "in_progress" and .research.searched == 2 and .refs == ["#42 AC-1"]' "$(cat "$dir/draft.json")"
out="$(node "$D" '#42 AC-1' --again)"
assert "--again: the draft all the same" '.drafted == true and .research.decision == "in_progress"' "$out"
grep -q '^- Work in progress: pull request #60\.$' "$(jq -r .dir <<<"$out")/body.md" || { echo "  the body names the pull request in progress"; FAILED=1; }
grep -q '^On [0-9-]*, Quality Inspector read 2 issues of this repository\. It read the open pull requests\.$' "$(jq -r .dir <<<"$out")/body.md" || { echo "  the body says what was read"; FAILED=1; }
# A listing cut at its page limit: what was read stands, the rest is unsearched — never clear.
cp "$STUB_DIR/issues.json" "$STUB_DIR/issues.full"
jq -c '[range(0; 100) as $k | {number: (3000 + $k), title: "Other \($k)", body: "x", state: "open", labels: [], user: {login: "x"}}]' -n > "$STUB_DIR/issues.json"
out="$(QI_PRS_PAGES=1 node "$D" '#42 AC-1')"
assert "a cut listing: unsearched, truncated, the draft" '.drafted == true and .research.decision == "unsearched" and .research.searched == 100
  and (.research.reason | test("only the newest 100 issues were read"))' "$out"
assert "draft.json: truncated" '.research.truncated == true' "$(cat "$(jq -r .dir <<<"$out")/draft.json")"
grep -q 'read only the newest 100 issues of this repository\. It did not read the older issues\. It read only the newest pull requests\.' "$(jq -r .dir <<<"$out")/body.md" \
  || { echo "  the body says that it read only a part"; FAILED=1; }
mv "$STUB_DIR/issues.full" "$STUB_DIR/issues.json"
# The agent's own issue for the same ref: open — a duplicate with its assignee; closed as completed — it came
# back; closed as not planned — deliberate.
own() { jq -c --arg s "$1" --arg r "$2" '[.[] | select(.number != 60)] + [{"number":50,"title":"Renaming fails","body":"<!-- quality-inspector-found refs=\"#42 AC-1; D-1\" build=c3 -->\nThe text.",
  "state":$s,"state_reason":(if $r == "" then null else $r end),"labels":[{"name":"qa:found"}],"assignees":[{"login":"kim"}],"html_url":"https://github.com/acme/widgets/issues/50","user":{"login":"qa-bot"}}]' "$STUB_DIR/issues.keep" > "$STUB_DIR/issues.json"; }
cp "$STUB_DIR/issues.json" "$STUB_DIR/issues.keep"
own open ""
out="$(node "$D" --research '#42 AC-1')"
assert "own open issue: a duplicate, its assignee in progress" '.research.decision == "duplicate" and .research.duplicates[0].number == 50 and (.research.duplicates[0].why | test("opened it for #42 AC-1"))
  and .research.in_progress == [{"kind":"assignee","number":50,"state":"open","url":"https://github.com/acme/widgets/issues/50","who":"kim"}]' "$out"
own closed completed
out="$(node "$D" '#42 AC-1')"
assert "own issue closed as completed: it came back, the draft is written" '.drafted == true and .research.decision == "reappeared"' "$out"
grep -q '^This problem came back: #50 was closed as completed\.$' "$(jq -r .dir <<<"$out")/body.md" || { echo "  the body says the problem came back"; FAILED=1; }
own closed not_planned
assert "own issue closed as not planned: deliberate" '.research.decision == "deliberate" and .research.deliberate[0] == {"kind":"issue","ref":"#50","text":"closed as not planned: Renaming fails"}' "$(node "$D" --research '#42 AC-1')"
# An issue in other words: the problem's words in its title and body.
jq -c '. + [{"number":55,"title":"Renamed project loses its tasks","body":"After a rename of the projects page entry, the task list is empty and the old name shows.","state":"open","labels":[],"user":{"login":"cy"},"html_url":"https://github.com/acme/widgets/issues/55"}]' "$STUB_DIR/issues.keep" | jq -c '[.[] | select(.number != 60)]' > "$STUB_DIR/issues.json"
out="$(node "$D" --research '#42 AC-1')"
assert "an issue in the problem's words: a duplicate" '.research.decision == "duplicate" and .research.duplicates[0].number == 55 and (.research.duplicates[0].why | test("words"))' "$out"
jq -c '[.[] | select(.number != 60)]' "$STUB_DIR/issues.keep" > "$STUB_DIR/issues.json"
# Deliberate: an open maintenance proposal of the test; a newer requirement than the one the test checks.
printf '| id | test | kind | build | basis | proposal | state | opened_utc | closed_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| M-4 | #42 AC-1 | rework | c9 | tab "Rename" is gone | rewrite | open | 2026-10-20T03:00:00Z | - |\n| M-5 | #42 AC-1 | drift | c9 | x | heal | open | 2026-10-20T03:00:00Z | - |\n' > "$W/MAINTENANCE.md"
assert "an open rework proposal: deliberate" '.research.decision == "deliberate" and .research.deliberate == [{"kind":"maintenance","ref":"M-4","text":"#42 AC-1: rework — tab \"Rename\" is gone (proposal: rewrite)"}]' "$(node "$D" --research '#42 AC-1')"
rm "$W/MAINTENANCE.md"
{ echo '# Product knowledge'; echo; echo '| id | topic | statement | why | source | quote | state | supersedes | reality | reality_build | reality_ref | reality_utc | tests | added_utc |'
  echo '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |'
  echo '| K-1 | Projects | A renamed project keeps its tasks. | - | #42 | - | superseded | - | matches | c2 | #42 AC-1 | 2026-10-02T14:00:00Z | #42 AC-1 | 2026-10-02T13:40:02Z |'
  echo '| K-2 | Projects | A renamed project starts empty. | - | #70 | - | current | K-1 | unknown | - | - | - | - | 2026-10-15T10:00:00Z |'; } > "$W/KNOWLEDGE.md"
assert "a newer requirement than the test checks: deliberate" '.research.decision == "deliberate" and .research.deliberate[0].kind == "knowledge" and .research.deliberate[0].ref == "K-1" and (.research.deliberate[0].text | test("K-2 \\(#70\\)"))' "$(node "$D" --research '#42 AC-1')"
rm "$W/KNOWLEDGE.md"
# The runs by hand after the failure: none failed — not reproduced; one on the baseline build is its own count.
mkdir -p "$W/reruns/issue-42"
for k in 1 2; do echo "{\"label\":\"rerun-issue-42-c9-$k\",\"ref\":\"#42 AC-1\",\"build\":\"c9\",\"utc\":\"2026-10-21T10:0$k:00Z\",\"results\":{\"AC-1\":{\"status\":\"passed\"}}}" > "$W/reruns/issue-42/rerun-issue-42-c9-$k.json"; done
echo '{"label":"rerun-issue-42-b1-1","ref":"#42 AC-1","build":"b1","utc":"2026-10-21T11:00:00Z","results":{"AC-1":{"status":"passed"}}}' > "$W/reruns/issue-42/rerun-issue-42-b1-1.json"
out="$(node "$D" --research '#42 AC-1')"
assert "two passed runs by hand: not reproduced" '.research.decision == "not_reproduced" and .research.repro == {"runs":2,"failed":0,"baseline":"passed"}' "$out"
assert "not reproduced: no draft" '.drafted == false' "$(node "$D" '#42 AC-1')"
echo '{"label":"rerun-issue-42-c9-3","ref":"#42 AC-1","build":"c9","utc":"2026-10-21T10:03:00Z","results":{"AC-1":{"status":"failed","error":"x"}}}' > "$W/reruns/issue-42/rerun-issue-42-c9-3.json"
out="$(node "$D" '#42 AC-1')"
assert "a run by hand failed again: reproduced, the draft" '.drafted == true and .research.decision == "clear"' "$out"
grep -q '^- Runs by hand after the failure: 1 of 3 failed\. On the baseline build, the test passed\.$' "$(jq -r .dir <<<"$out")/body.md" || { echo "  the body counts the runs by hand"; FAILED=1; }
rm -rf "$W/reruns/issue-42"
# The UI map between the last pass (c2) and the bad build (c9), on the pages the test opens.
mkdir -p "$W/inventory/c2" "$W/inventory/c9"
echo '{"routes":{"/projects":{"title":"Projects","buttons":["Rename project"]},"/files":{"title":"Files","buttons":["Upload"]}}}' > "$W/inventory/c2/inventory.json"
echo '{"routes":{"/projects":{"title":"Projects","buttons":["Rename the project"]},"/files":{"title":"Files","buttons":["Send"]}}}' > "$W/inventory/c9/inventory.json"
assert "UI-map changes on the test's pages only" '.research.map_changes == [{"page":"/projects","change":"button \"Rename project\" is now \"Rename the project\""}]' "$(node "$D" --research '#42 AC-1')"
# The new analysis fields (docs/reporting.md → The agent's analysis): each fact of the runs in Evidence, the agent's
# judgement in Assessment, its fix, owner and next step in Recommended fix.
rm -rf "$W/inventory"
mkdir -p "$R/issue-42-c10" "$R/issue-42-c10-base" "$R/confirm-c10"
jq '.run.results |= map(select(.tags | index("ac-1")))' "$R/issue-42-candidate/report.json" > "$R/issue-42-c10/report.json"
cp -R "$R/issue-42-candidate/artifacts" "$R/issue-42-c10/"
echo '{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed","attempts":[{"steps":[],"artifacts":[]}]}]}}' > "$R/issue-42-c10-base/report.json"
echo '{"run":{"results":[{"tags":["issue-42","ac-1"],"status":"failed"},{"tags":["issue-42","ac-1"],"status":"failed"},{"tags":["issue-42","ac-1"],"status":"passed"},{"tags":["issue-43","ac-1"],"status":"passed"}]}}' > "$R/confirm-c10/report.json"
echo '{"issue":42,"title":"Rename projects","candidate":"c10","baseline":"b1","candidate_run":"issue-42-c10","baseline_run":"issue-42-c10-base","verdict":"failed","generated_utc":"2026-10-25T14:00:00Z",
 "acs":[{"id":"AC-1","verdict":"failed","cause":"product","expected":"The list shows Apollo-2 with its task.","wrong":"The list shows the old name.","error_at_check":"Save failed","baseline_blocked_reason":null,"note":"NOTE-SECRET"}],
 "analysis":{"summary":"x","next":"Ask the product team to examine the rename.","problems":[{"title":"A rename does not save","about":["#42 AC-1"],"cause":"product","what":"The test renamed the project. The list kept the old name.",
  "where":"/projects, the Rename dialog","why":"The request PUT /api/projects/7 answered 500.","fix":"Save the new name of the project.","owner":"product","certainty":"medium","pre_existing":true,
  "suspects":[{"ref":"#61","why":"It changes the project dialog."},{"ref":"PR #812","why":"It touches the projects page."},{"ref":"rm -rf","why":"x"}],"first_seen":{"build":"c9","utc":"2026-10-20T14:00:00Z"}}]}}' > "$W/issues/42/verdicts-abc-c10.json"
printf -- '- qa_label: qa:go\n' >> "$W/CONFIG.md"
out="$(node "$D" '#42 AC-1')"
dir="$(jq -r .dir <<<"$out")"; body="$(cat "$dir/body.md")"
assert "new fields: the draft" '.drafted == true and .build == "c10" and .refused == []' "$out"
order "new fields: each in its part, in order" "$body" '## Evidence' '- On build `c10` (issue run, 2026-10-25)' '- Expected: The list shows Apollo-2 with its task.' '- What was there: The list shows the old name.' \
  '- The message of the check: `expected heading Apollo-2 to be visible`' '- The error on the screen at the check: “Save failed”' '- The step that failed:' '- Where: /projects, the Rename dialog.' \
  '- Screenshots: ' '- On the baseline build `b1`, the test failed.' '- Confirmation runs on build `c10`: 2 of 3 failed.' '- First seen: build `c9`, 2026-10-20T14:00:00Z.' \
  'What the test did and saw: The test renamed the project. The list kept the old name.' '**Steps to reproduce**' \
  '## Assessment' '- Cause: the product.' '- Certainty: medium.' '- Why: The request PUT /api/projects/7 answered 500.' '- Pre-existing: yes.' '- Suspects in the period when the problem started:' '  - #61: It changes the project dialog.' '  - PR #812: It touches the projects page.' \
  '## Recommended fix' '- Fix: Save the new name of the project.' '- Owner: the product team.' '- Next step: Ask the product team to examine the rename.' \
  '## Done when' '## When the fix is ready' 'Add the label `qa:go` to this issue or to its pull request.'
case "$body$(cat "$dir/evidence/index.html")" in (*NOTE-SECRET*|*'rm -rf'*|*'recorded no analysis'*) echo "  a note, an invalid suspect or a false 'no analysis' reached the draft"; FAILED=1;; esac
# A night's regression: where it started (the bisection) in the Assessment.
mkdir -p "$W/issues/44" "$W/regression/c12"
printf '# #44 — Export\nsource: done-when        frozen_utc: 2026-10-02T13:40:02Z        ac_hash: def\n\n## AC-1 — the export has every row\nquote: The CSV export has every row.\nGiven a list of 3 rows\nWhen the owner exports it\nThen the CSV has 3 rows\nsurface: ui\ntestable: yes\n' > "$W/issues/44/criteria-def.md"
echo '{"mode":"regression","candidate":"c12","generated_utc":"2026-10-26T03:00:00Z","acs":[{"issue":44,"id":"AC-1","verdict":"regression","regressed_between":{"from":"c10","to":"c12","builds_between":2}}],
 "analysis":{"problems":[{"title":"The export loses rows","about":["#44 AC-1"],"cause":"product","owner":"product","suspects":[{"ref":"PR #900","why":"It changes the export."}]},{"title":"y","about":["#44 AC-2"]}],"next":"not this one"}}' > "$W/regression/c12/verdicts.json"
body="$(cat "$(node "$D" '#44 AC-1' | jq -r .dir)/body.md")"
order "a regression: its quote, then where it started" "$body" '> The issue says: “The CSV export has every row.”' '## Assessment' '  - PR #900: It changes the export.' \
  '- The problem started between build `c10` (the test passed) and build `c12` (the test failed). 2 builds between them were not tested.' '## Recommended fix'
case "$body" in (*'not this one'*) echo "  the file's next step went to one of its two problems"; FAILED=1;; esac
# Not a product defect — a test, an environment or an unknown cause: no draft, the ref refused (skills/create-issue).
mkdir -p "$W/issues/43"
printf '# #43 — Share\nsource: done-when        frozen_utc: 2026-10-02T13:40:02Z        ac_hash: ghi\n\n## AC-1 — a\nThen a\n\n## AC-2 — b\nThen b\n\n## AC-3 — c\nThen c\n\n## AC-4 — d\nThen d\n' > "$W/issues/43/criteria-ghi.md"
echo '{"issue":43,"title":"Share","candidate":"c10","baseline":"b1","verdict":"blocked","generated_utc":"2026-10-25T14:00:00Z","acs":[{"id":"AC-1","verdict":"blocked","cause":"test"},
 {"id":"AC-2","verdict":"blocked","cause":"environment"},{"id":"AC-3","verdict":"blocked"},{"id":"AC-4","verdict":"flaky"}],
 "analysis":{"problems":[{"title":"t","about":["#43 AC-4"],"cause":"test"}]}}' > "$W/issues/43/verdicts-ghi-c10.json"
before="$(ls "$W/found" | wc -l | tr -d ' ')"
out="$(node "$D" '#43 AC-1, #43 AC-2, #43 AC-3, #43 AC-4')"; assert_eq "no product defect: exit 3" 3 "$?"
assert "each ref refused with its cause" '.refused == [{"ref":"#43 AC-1","verdict":"blocked","cause":"test"},{"ref":"#43 AC-2","verdict":"blocked","cause":"environment"},
  {"ref":"#43 AC-3","verdict":"blocked","cause":null},{"ref":"#43 AC-4","verdict":"flaky","cause":"test"}] and (.notes | any(test("#43 AC-3: the cause is not known")))' "$out"
assert_eq "a refusal writes no draft" "$before" "$(ls "$W/found" | wc -l | tr -d ' ')"
node "$D" --research '#43 AC-2' >/dev/null; assert_eq "the research alone refuses it too" 3 "$?"
node "$D" '#43 AC-1' --again >/dev/null; assert_eq "--again does not override the cause" 3 "$?"
out="$(node "$D" '#43 AC-1, D-1')"
assert "a refused ref is left out, the product defect drafted" '.drafted == true and .refs == ["D-1"] and .refused[0].ref == "#43 AC-1"' "$out"
grep -q '#43' "$(jq -r .dir <<<"$out")/body.md" && { echo "  a refused ref reached the body"; FAILED=1; }
exit $FAILED
