#!/usr/bin/env bash
# preflight.sh issues, the work around the listing (docs/issue-qa.md → State, A found issue's fix):
# every listing page, rows the listing does not show, a verdict final for its build only (retest on a
# newer build, reruns), the comments of a maintainer, a delivery blocker per report, the found issues'
# rechecks, and dashboard jobs that started and stopped.
. "$(dirname "$0")/lib.sh"
. "$SCRIPTS/lib/state.sh"
C=0.0.0-main.bbb2222   # the stub profile's candidate, published 2026-10-01
# A gh in front of the stub: labelled listings served page by page from labelled.json, and a 404 for an
# issue with a gone-<n> file; everything else goes to the stub.
mkdir -p "$SANDBOX/wrap"
cat > "$SANDBOX/wrap/gh" <<S
#!/usr/bin/env bash
[ "\${STUB_GH_FAIL:-0}" = 1 ] && { echo "stub: failure" >&2; exit 1; }
args="\$*"
case "\$args" in (*"labels="*"page="*)
  printf '%s\n' "\$args" >> "\$STUB_DIR/gh.calls"
  p="\${args##*page=}"; p="\${p%% *}"
  jq -c --argjson p "\$p" '.[(\$p - 1) * 100:\$p * 100]' "\$STUB_DIR/labelled.json"; exit 0 ;; esac
for a in "\$@"; do case "\$a" in (*/issues/[0-9]*) n="\${a##*/issues/}"
  case "\$n" in (*[!0-9]*) ;; (*) [ -f "\$STUB_DIR/gone-\$n" ] && { echo "gh: Not Found (HTTP 404)" >&2; exit 1; } ;; esac ;; esac; done
exec "$TESTS_DIR/bin/gh" "\$@"
S
chmod +x "$SANDBOX/wrap/gh"; export PATH="$SANDBOX/wrap:$PATH"
pf() { bash "$SCRIPTS/preflight.sh" issues; }
h() { text_hash "$(issue_spec_text "$1" "$2")"; }
row() { echo "| $1 | $2 | $3 | b | $4 | $5 | $(iso_ago 60) |" >> "$WORK_DIR/QA.md"; }
claim() { mkdir -p "$WORK_DIR/issues/$1"; printf '%s\n' "$2" > "$WORK_DIR/issues/$1/claim.json"; }

# 1. Every page of the labelled listing: the 150th issue is read, and github.sh list reads it too.
seed_work 9
jq -nc '[range(1; 151) | {number: ., title: "T\(.)", body: "## Done when\n- a", state: "open", labels: [{name: "qa:ready"}]}]' > "$STUB_DIR/labelled.json"
out="$(pf)"
assert "pages: all 150 issues are scanned" '(.issues_due | length) == 9 and (.logs | map(select(test("^issue #150: first"))) | length) == 1' "$out"
grep -q 'page=2' "$STUB_DIR/gh.calls" || { echo "  assertion failed: the second page was not requested"; FAILED=1; }
grep -q -- '--paginate' "$STUB_DIR/gh.calls" && { echo "  assertion failed: --paginate was used"; FAILED=1; }
assert_eq "github.sh list: every page" 150 "$(bash "$SCRIPTS/github.sh" list | jq length)"
out="$(QI_LIST_PAGES=1 bash "$SCRIPTS/preflight.sh" issues)"
assert "pages: a cut listing says so" '.logs | map(select(test("fill 1 listing pages"))) | length == 1' "$out"
STUB_GH_FAIL=1; export STUB_GH_FAIL
out="$(pf)"; unset STUB_GH_FAIL
assert "a failed listing is never nothing to do" '(.error | test("listing failed")) and .title == "Issues run: pre-flight error"' "$out"

# 2. Rows the listing does not show, a retest label that came during the run, a gone issue, a lost label.
seed_work 9; rm -rf "$WORK_DIR/issues"
echo '[{"number":34,"title":"Listed","body":"b","state":"open","labels":[{"name":"qa:ready"},{"name":"qa:retest"}]}]' > "$STUB_DIR/labelled.json"
echo '{"number":30,"title":"Unlabelled","body":"b","state":"open","labels":[{"name":"qa:retest"}]}' > "$STUB_DIR/issue-30.json"
echo '{"number":32,"title":"Lost label","body":"b","state":"open","labels":[]}' > "$STUB_DIR/issue-32.json"
touch "$STUB_DIR/gone-31"
row 30 x c failed report_pending; row 31 x c failed report_pending; row 32 x c - in_progress; row 34 y c failed report_pending
claim 30 '{"candidate":"c","ac_hash":"x","retest_label_present":false,"slack":{"channel":"C0123ABCD","thread":"1733580000.123456","requester":"U0123ABCD"}}'
claim 34 '{"candidate":"c","ac_hash":"y","retest_label_present":true}'
out="$(pf)"
assert "rows: every report_pending row is delivered, listed or not" '[.reports_due[].issue] == [30,31,34]' "$out"
assert "rows: a retest label that came during the run stays, then is due" '.reports_due[0] == {"issue":30,"retest_label_present":false,"retest_after":true,
  "slack":{"channel":"C0123ABCD","thread":"1733580000.123456","requester":"U0123ABCD"}}' "$out"
assert "rows: a gone issue's GitHub steps are final" '.reports_due[1] == {"issue":31,"retest_label_present":false,"gone":"404"}' "$out"
assert "rows: the run's own retest label goes with the delivery" '.reports_due[2] == {"issue":34,"retest_label_present":true}' "$out"
assert "rows: an in_progress row that lost its label is taken over, to end" '(.issues_due[] | select(.issue == 32) | .kind == "takeover")
  and (.logs | map(select(test("#32: .*no longer carries the QA label"))) | length) == 1' "$out"
claim 30 '{"candidate":"other","ac_hash":"x","retest_label_present":false}'
assert "rows: another claim's file does not count" '.reports_due[0] == {"issue":30,"retest_label_present":true}' "$(pf)"
# A delivery blocker that names #30 holds that report alone; one that names none holds every report.
export QI_WORDS_DIR="$SANDBOX"   # stands for /tmp (lib/words.mjs)
sig="$(mktemp "$SANDBOX/quality-inspector-signature.XXXXXX")"; printf 'publication refused' > "$sig"
node "$SCRIPTS/blockers.mjs" open --scope delivery --owner platform --stage upload --build "$C" --signature-file "$sig" >/dev/null
out="$(pf)"
assert "delivery: a row naming no report holds them all" '.reports_due == [] and (.logs | map(select(test("reports are not delivered now"))) | length) == 1' "$out"
sed -i.bak -E 's/^(\| B-[0-9]+ \| delivery \| )- /\1#30 /' "$WORK_DIR/BLOCKERS.md" && rm -f "$WORK_DIR/BLOCKERS.md.bak"
out="$(pf)"
assert "delivery: a row naming #30 holds that report alone" '[.reports_due[].issue] == [31,34] and (.logs | map(select(test("issue #30: its report waits for blocker B-"))) | length) == 1' "$out"
rm -f "$WORK_DIR/BLOCKERS.md" "$STUB_DIR/gone-31" "$STUB_DIR"/issue-3*.json

# 3. A verdict is final for its build: a retest waits for a newer build; blocked, inconclusive and a build
# before the merge are tested again (after every other kind), at most 3 reruns in a row.
seed_work 9; rm -rf "$WORK_DIR/issues"; sed -i.bak '/^- deploy_gate:/d' "$WORK_DIR/CONFIG.md" && rm -f "$WORK_DIR/CONFIG.md.bak"
B='## Done when\n- a'; HB="$(h T "## Done when
- a")"
jq -nc --arg b "$(printf "$B")" '[
  {number: 40, labels: [{name: "qa:ready"}, {name: "qa:retest"}]},
  {number: 41, labels: [{name: "qa:ready"}]}, {number: 42, labels: [{name: "qa:ready"}]},
  {number: 43, labels: [{name: "qa:ready"}]}, {number: 44, labels: [{name: "qa:ready"}]},
  {number: 45, labels: [{name: "qa:ready"}]}, {number: 46, labels: [{name: "qa:ready"}, {name: "qa:retest"}]},
  {number: 47, labels: [{name: "qa:ready"}, {name: "qa:retest"}]}]
  | map(. + {title: "T", body: $b, state: "closed", state_reason: "completed", closed_at: "2026-09-15T00:00:00Z"})' > "$STUB_DIR/labelled.json"
row 40 "$HB" "$C" verified reported; row 41 "$HB" c blocked reported; row 42 "$HB" c verified reported
row 43 "$HB" c verified reported; row 44 "$HB" c inconclusive reported; row 46 "$HB" c verified reported
row 47 "$HB" "$C" blocked reported
claim 42 "{\"candidate\":\"c\",\"ac_hash\":\"$HB\",\"kind\":\"first\",\"candidate_built\":\"2026-09-01T00:00:00Z\"}"
claim 43 "{\"candidate\":\"c\",\"ac_hash\":\"$HB\",\"kind\":\"first\",\"candidate_built\":\"2026-09-20T00:00:00Z\"}"
claim 44 "{\"candidate\":\"c\",\"ac_hash\":\"$HB\",\"kind\":\"rerun\",\"reruns\":3}"
out="$(pf)"
assert "retest: waits for a newer build than the row's, its label left" '([.issues_due[].issue] | index(40) == null)
  and (.logs | map(select(. == "issue #40: retest waits for a newer build than '"$C"'")) | length) == 1' "$out"
assert "retest: on a newer build it is due" '.issues_due[] | select(.issue == 46) | .kind == "retest"' "$out"
assert "retest: a blocked verdict on the same build is due again (a repaired environment)" '.issues_due[] | select(.issue == 47) | .kind == "retest"' "$out"
assert "rerun: new work first, then the reruns" '[.issues_due[].issue] == [45,46,47,41,42] and (.title | startswith("Test issue #45 · Retest issue #46 · Retest issue #47"))' "$out"
assert "rerun: a blocked verdict on an older build" '.issues_due[] | select(.issue == 41) | .kind == "rerun" and .rerun_of == "c" and .reruns == 1 and (.why | test("was blocked"))' "$out"
assert "rerun: a build published before the merge" '.issues_due[] | select(.issue == 42) | .kind == "rerun" and (.why | test("before the merge 2026-09-15"))' "$out"
assert "rerun: a build after the merge is final" '[.issues_due[].issue] | index(43) == null' "$out"
assert "rerun: three in a row are enough" '([.issues_due[].issue] | index(44) == null) and (.logs | map(select(test("#44: .*3 reruns in a row"))) | length) == 1' "$out"
echo '- max_issues_per_run: 2' >> "$WORK_DIR/CONFIG.md"; sed -i.bak '/^- max_issues_per_run: 9/d' "$WORK_DIR/CONFIG.md" && rm -f "$WORK_DIR/CONFIG.md.bak"
assert "rerun: the cap defers reruns first" '[.issues_due[].issue] == [45,46] and .issues_waiting == []' "$(pf)"

# 4. The comments of a maintainer: fingerprinted once per listed change, part of the freeze; the upgrade re-tests nothing.
seed_work 9; rm -rf "$WORK_DIR/issues" "$WORK_DIR/.cache"
H50="$(h T50 "b")"
echo '[{"number":50,"title":"T50","body":"b","state":"open","updated_at":"2026-10-05T00:00:00Z","labels":[{"name":"qa:ready"}]},
       {"number":51,"title":"T51","body":"b","state":"open","updated_at":"2026-10-05T00:00:00Z","labels":[{"name":"qa:ready"}]}]' > "$STUB_DIR/labelled.json"
row 50 "$H50" "$C" verified reported; row 51 "$(h T51 b)" "$C" verified reported
echo '[{"id":1,"user":{"login":"m"},"author_association":"MEMBER","updated_at":"2026-10-04T00:00:00Z","body":"the list keeps 20 items"},
       {"id":2,"user":{"login":"qa-bot"},"author_association":"MEMBER","updated_at":"2026-10-04T00:00:00Z","body":"<!-- quality-inspector issue=50 -->"}]' > "$STUB_DIR/comments-50.json"
echo '[{"id":3,"user":{"login":"x"},"author_association":"NONE","updated_at":"2026-10-04T00:00:00Z","body":"and 30 items"}]' > "$STUB_DIR/comments-51.json"
: > "$STUB_DIR/gh.calls"
out="$(pf)"
assert "comments: a row frozen before the fingerprint is not re-tested" '.issues_due == [] and .nothing_to_do == true' "$out"
assert "comments: the cache keeps the first fingerprint; no maintainer, no fingerprint" '(.["50"].fp | test("^[0-9a-f]{12}$")) and .["50"].base == .["50"].fp and .["51"].fp == null' "$(cat "$WORK_DIR/.cache/comments.json")"
assert_eq "comments: one read per issue" 2 "$(grep -c '/comments' "$STUB_DIR/gh.calls")"
pf >/dev/null
assert_eq "comments: an unchanged listing reads none again" 2 "$(grep -c '/comments' "$STUB_DIR/gh.calls")"
# The agent's own verdict comment and a non-maintainer change nothing; a maintainer's comment does.
jq '.[0].updated_at = "2026-10-06T00:00:00Z" | .[1].updated_at = "2026-10-06T00:00:00Z"' "$STUB_DIR/labelled.json" > "$SANDBOX/l" && mv "$SANDBOX/l" "$STUB_DIR/labelled.json"
jq '. + [{"id":4,"user":{"login":"qa-bot"},"author_association":"MEMBER","updated_at":"2026-10-06T00:00:00Z","body":"<!-- quality-inspector-data {} -->"}]' "$STUB_DIR/comments-50.json" > "$SANDBOX/c" && mv "$SANDBOX/c" "$STUB_DIR/comments-50.json"
jq '. + [{"id":5,"user":{"login":"y"},"author_association":"CONTRIBUTOR","updated_at":"2026-10-06T00:00:00Z","body":"40?"}]' "$STUB_DIR/comments-51.json" > "$SANDBOX/c" && mv "$SANDBOX/c" "$STUB_DIR/comments-51.json"
assert "comments: own markers and non-maintainers change nothing" '.issues_due == []' "$(pf)"
jq '.[0].updated_at = "2026-10-07T00:00:00Z"' "$STUB_DIR/labelled.json" > "$SANDBOX/l" && mv "$SANDBOX/l" "$STUB_DIR/labelled.json"
jq '. + [{"id":6,"user":{"login":"lead"},"author_association":"OWNER","updated_at":"2026-10-07T00:00:00Z","body":"no: 25 items"}]' "$STUB_DIR/comments-50.json" > "$SANDBOX/c" && mv "$SANDBOX/c" "$STUB_DIR/comments-50.json"
out="$(pf)"
assert "comments: a maintainer's new comment is a new freeze" '.issues_due[0] | .issue == 50 and .kind == "ac_changed" and .ac_hash != "'"$H50"'"' "$out"
A50="$(jq -r '.issues_due[0].ac_hash' <<<"$out")"
sed -i.bak "s/^| 50 | $H50 /| 50 | $A50 /" "$WORK_DIR/QA.md" && rm -f "$WORK_DIR/QA.md.bak"
assert "comments: frozen with them, done" '.issues_due == []' "$(pf)"
parity="$(node --input-type=module -e "import('$SCRIPTS/lib/scan-issues.mjs').then(m => console.log(m.freezeHash(50, 'T50', 'b', '', null)))")"
assert_eq "comments: no fingerprint, the hash of lib/state.sh" "$H50" "$parity"

# 5. A found issue whose fix merged is rechecked once, on a build after it.
seed_work 9; echo '[]' > "$STUB_DIR/labelled.json"
printf '%s\n| --- | --- | --- | --- | --- | --- | --- |\n' "$FOUND_HEADER" > "$WORK_DIR/FOUND.md"
printf '| #42 AC-1 | #101 | u | c | qa:found | 2026-09-01T00:00:00Z | t |\n| D-3 | #102 | u | c | qa:found | 2026-09-01T00:00:00Z | t |\n| STRESS-X-1 | #103 | u | c | qa:found | 2026-09-01T00:00:00Z | t |\n| VAL-2 | #104 | u | c | qa:found | 2026-09-01T00:00:00Z | t |\n' >> "$WORK_DIR/FOUND.md"
mkdir -p "$WORK_DIR/catalog"
echo '{"stages":{"101":{"stage":"fix-merged","seq":1,"utc":"2026-09-20T00:00:00Z"},"102":{"stage":"closed-completed","seq":1,"utc":"2026-10-05T00:00:00Z"},
  "103":{"stage":"fix-merged","seq":1,"utc":"2026-09-20T00:00:00Z"},"104":{"stage":"fix-open","seq":1,"utc":"2026-09-20T00:00:00Z"}},"events":[]}' > "$WORK_DIR/catalog/bugs.json"
out="$(pf)"
assert "found: a fix merged before the build is rechecked; one after it, one not merged and one with no recheck wait" '.nothing_to_do == false
  and .found_due == [{"ref":"#42 AC-1","issue":101,"stage":"fix-merged","since":"2026-09-20T00:00:00Z","command":"run #42 AC-1"}]
  and .title == "Recheck the fix of found issue #101"' "$out"
WORK_DIR="$WORK_DIR" node "$SCRIPTS/lib/bugs.mjs" rechecked '#42 AC-1' --build "$C" --result passed >/dev/null; assert_eq "found: the recheck is recorded" 0 "$?"
assert "found: recorded for its move" '.["#42 AC-1"] | .issue == 101 and .since == "2026-09-20T00:00:00Z" and .result == "passed" and .build == "'"$C"'"' "$(cat "$WORK_DIR/found/rechecks.json")"
assert "found: rechecked once" '.found_due == [] and .nothing_to_do == true' "$(pf)"
WORK_DIR="$WORK_DIR" node "$SCRIPTS/lib/bugs.mjs" rechecked 'D-9' --build "$C" --result passed >/dev/null 2>&1; assert_eq "found: a ref with no fixed issue is refused" 2 "$?"
assert "found: a stage kept from before gets its time at the next catalog build" '.stages["7"].utc == "2026-11-01T00:00:00Z" and .stages["7"].seq == 1' \
  "$(node --input-type=module -e "
    import { writeFileSync } from 'node:fs';
    const f = '$SANDBOX/bugs.json'; writeFileSync(f, JSON.stringify({ stages: { 7: { stage: 'fix-merged', seq: 1 } }, events: [] }));
    const m = await import('$SCRIPTS/lib/bugs.mjs');
    m.track(f, [{ issue: 7, state: 'open', closers: [{ number: 9, merged: true }] }], () => null, '2026-11-01T00:00:00Z');
    process.stdout.write((await import('node:fs')).readFileSync(f, 'utf8'));")"

# 6. Dashboard jobs that started and stopped: a session the runtime says ended, a job past the budget.
seed_work 9; echo '[]' > "$STUB_DIR/labelled.json"; rm -f "$WORK_DIR/FOUND.md"
mkdir -p "$WORK_DIR/dashboard" "$SANDBOX/rt"
cat > "$SANDBOX/rt/curl" <<'S'
#!/usr/bin/env bash
case "$*" in (*/api/trpc/sessions.list*) ;; (*) exit 22;; esac
id="$(printf '%s' "$*" | sed -n 's/.*"sessionId":"\([^"]*\)".*/\1/p')"
case "$id" in (s-live) printf '{"result":{"data":{"sessions":[{"id":"s-live","running":true}]}}}';; (*) printf '{"result":{"data":{"sessions":[]}}}';; esac
S
chmod +x "$SANDBOX/rt/curl"
q() { printf '{"id":"%s","utc":"%s","event":"queued","command":"run #7 AC-1","role":"admin","platform":"owner","email":null}\n' "$1" "$(iso_ago "$2")"; }
st() { printf '{"id":"%s","utc":"%s","event":"started"%s}\n' "$1" "$(iso_ago "$2")" "${3:+,\"session\":\"$3\"}"; }
{ q J-1 300; st J-1 200 s-live; q J-2 30; st J-2 20 s-dead; q J-3 30; st J-3 20 s-live; q J-4 30; st J-4 20; } > "$WORK_DIR/dashboard/jobs.jsonl"
out="$(PATH="$SANDBOX/rt:$PATH" PLATFORM_RUNTIME_URL=http://runtime.test bash "$SCRIPTS/preflight.sh" issues)"
assert "jobs: one past the budget and one whose session ended are stuck; a live one and an unknown one work on" '(.jobs_stuck | map({id, state, reason})) == [
  {"id":"J-1","state":"started","reason":"too_long"},{"id":"J-2","state":"started","reason":"session_ended"}] and .nothing_to_do == false' "$out"
printf '{"id":"J-5","utc":"%s","event":"queued","command":"run #7 AC-1","role":"admin","platform":"owner","email":null}\n' "$(iso_ago 1)" >> "$WORK_DIR/dashboard/jobs.jsonl"
CLAUDE_CODE_SESSION_ID=s-new WORK_DIR="$WORK_DIR" node "$SCRIPTS/dashboard/jobs.mjs" start J-5 >/dev/null
assert "jobs: start records its session" '.event == "started" and .session == "s-new"' "$(tail -1 "$WORK_DIR/dashboard/jobs.jsonl")"
printf 'The work stopped before it was done.\n' > "$SANDBOX/why.txt"
WORK_DIR="$WORK_DIR" node "$SCRIPTS/dashboard/jobs.mjs" fail J-2 "$SANDBOX/why.txt" >/dev/null; assert_eq "jobs: a stopped job fails with why" 0 "$?"
assert "jobs: failed, no longer stuck" '(.stuck | map(.id)) == ["J-1"]' "$(WORK_DIR="$WORK_DIR" QI_JOB_MAX_MIN=150 node "$SCRIPTS/dashboard/jobs.mjs" waiting)"
# 7. Dashboard problems to revisit (docs/autonomy.md → Revisit the problems): a repaired problem with no result
# since wakes the run; the agent's revision ends it; a dismissed problem never comes.
seed_work 9; echo '[]' > "$STUB_DIR/labelled.json"; rm -f "$WORK_DIR/FOUND.md" "$WORK_DIR/dashboard/jobs.jsonl"
mkdir -p "$WORK_DIR/catalog"
NOWISO="$(iso_ago 60)"
cat > "$WORK_DIR/catalog/data.json" <<J
{"runs":[{"type":"regression","ref":null,"utc":"$NOWISO","build":"$C","analysis":{"problems":[{"title":"Refused by the network rule","cause":"environment","about":["P-day AC-2"]}]}}],
 "problem_ids":null,
 "problems":[{"id":"F-1","key":"aaaaaaaaaaaaaaaa","keys":["aaaaaaaaaaaaaaaa"],"title":"Refused by the network rule","cause":"environment","state":"repaired","about":["P-day AC-2"],"runs":["R-1","R-2"],
   "last":"$NOWISO","repair":{"utc":"$NOWISO","source":"blocker","blocker":"B-7"},"retest":{"state":"due","refs":["P-day AC-2"],"waits":null,"tried":null},
   "look":{"shown":"$NOWISO","shown_build":"$C","result":"$NOWISO","revised":null}},
  {"id":"F-2","key":"bbbbbbbbbbbbbbbb","keys":["bbbbbbbbbbbbbbbb"],"title":"Dismissed one","cause":"product","state":"open","about":["#7 AC-1"],"runs":["R-1"],"last":"$NOWISO",
   "look":{"shown":"$NOWISO","shown_build":"$C","result":"$NOWISO","revised":null}}]}
J
printf '| problem | dismissed_utc | reason | by | note |\n| --- | --- | --- | --- | --- |\n| bbbbbbbbbbbbbbbb | %s | duplicate | admin | - |\n' "$NOWISO" > "$WORK_DIR/PROBLEMS.md"
out="$(pf)"
assert "problems: a repaired problem with no result since wakes the run; a dismissed one never" '.nothing_to_do == false
  and (.problems_due | map({id, why, refs})) == [{"id":"F-1","why":"repaired","refs":["P-day AC-2"]}] and .title == "Revisit problem F-1"' "$out"
printf '{"utc":"%s","key":"aaaaaaaaaaaaaaaa","id":"F-1","event":"noted","by":"agent","note":"The test stops before the check: M-10 waits."}\n' "$(iso_ago 1)" > "$WORK_DIR/PROBLEMS-history.jsonl"
assert "problems: the agent's revision since the repair ends the revisit" '.problems_due == [] and .nothing_to_do == true' "$(pf)"
exit $FAILED
