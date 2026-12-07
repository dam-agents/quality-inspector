#!/usr/bin/env bash
# changes.sh: the completed issues of the build window, who may supersede a criterion, the issues a labelled
# pull request merged in the window closes (open ones too), the radar's merged pull requests, a UTC start,
# {error} with exit 0; `window`: each test's last pass, its fallbacks, and the failures to carry.
. "$(dirname "$0")/lib.sh"
seed_work
cat > "$QI_PROFILE_DIR/bin/build-time" <<'S'
#!/usr/bin/env bash
case "$1" in (old) echo 2026-10-01T00:00:00Z;; (new) echo 2026-10-08T00:00:00Z;; (c1) echo 2026-10-01T12:00:00Z;; (c2) echo 2026-10-02T12:00:00Z;; (*) exit 1;; esac
S
c() { printf '{"number":%s,"title":"t%s","body":"## Done when\\n- x","labels":[],"state":"closed","state_reason":"%s","closed_at":"%s","user":{"login":"%s"},"author_association":"%s"}' "$@"; }
pr() { printf '{"number":%s,"title":"p%s","body":"%s","labels":[%s],"state":"closed","closed_at":"%s","pull_request":{"merged_at":"%s"},"user":{"login":"dev"}}' "$@"; }
{
  echo "["
  c 1 1 completed 2026-10-02T00:00:00Z maint MEMBER; echo ","
  c 2 2 completed 2026-10-03T00:00:00Z stranger NONE; echo ","
  c 3 3 completed 2026-10-04T00:00:00Z stranger2 FIRST_TIMER; echo ","
  c 4 4 completed 2026-10-05T00:00:00Z stranger3 NONE; echo ","
  c 5 5 not_planned 2026-10-05T00:00:00Z maint OWNER; echo ","
  c 6 6 completed 2026-10-09T00:00:00Z maint OWNER; echo ","
  pr 20 20 'Closes #7' '{"name":"qa:ready"}' 2026-10-06T00:00:00Z 2026-10-06T00:00:00Z; echo ","
  pr 21 21 'Fixes #8' '' 2026-10-06T00:00:00Z 2026-10-06T00:00:00Z; echo ","
  pr 22 22 'Closes #9' '{"name":"qa:ready"}' 2026-10-09T00:00:00Z 2026-10-09T00:00:00Z
  echo "]"
} > "$STUB_DIR/issues.json"
echo '{"number":2,"closed_by":{"login":"maint"}}' > "$STUB_DIR/issue-2.json"      # a maintainer closed it
echo '{"number":3,"closed_by":{"login":"stranger2"}}' > "$STUB_DIR/issue-3.json"  # the author closed it
echo '{"number":4,"closed_by":null}' > "$STUB_DIR/issue-4.json"
echo '{"number":7,"title":"t7","body":"## Done when\n- y","labels":[],"state":"open","state_reason":null,"closed_at":null,"user":{"login":"maint"},"author_association":"MEMBER"}' > "$STUB_DIR/issue-7.json"
# The Change radar's ledger and the proposals its pull requests hold.
printf '| pr | text_hash | state | merged_at | updated_at | proposals | scanned_utc |\n| --- | --- | --- | --- | --- | --- | --- |\n| 30 | 0123456789ab | merged | 2026-10-04T00:00:00Z | 2026-10-04T00:00:00Z | M-1 | 2026-10-04T01:00:00Z |\n| 31 | 0123456789ab | merged | 2026-10-09T00:00:00Z | 2026-10-09T00:00:00Z | - | 2026-10-09T01:00:00Z |\n| 32 | 0123456789ab | open | - | 2026-10-04T00:00:00Z | - | 2026-10-04T01:00:00Z |\n' > "$WORK_DIR/PRSCAN.md"
printf '| id | test | kind | build | basis | proposal | state | opened_utc | closed_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| M-1 | #42 AC-1 | predicted | c1 | PR #30: Rename the API keys tab | review | open | 2026-10-04T01:00:00Z | - |\n' > "$WORK_DIR/MAINTENANCE.md"

out="$(bash "$SCRIPTS/changes.sh" old new)"
assert "completed issues inside the window, and the open one a labelled pull request closed" '[.issues[].number] == [1,2,3,4,7]' "$out"
assert "author association and closer are reported" '.issues[] | select(.number==2) | .author_association=="NONE" and .closed_by=="maint" and .state_reason=="completed"' "$out"
assert "a maintainer author may supersede" '.issues[] | select(.number==1) | .may_supersede == true' "$out"
assert "an outsider closed by a maintainer may supersede" '.issues[] | select(.number==2) | .may_supersede == true' "$out"
assert "an outsider who closed their own issue may not" '.issues[] | select(.number==3) | .may_supersede == false' "$out"
assert "an outsider with no known closer may not" '.issues[] | select(.number==4) | .closed_by == null and .may_supersede == false' "$out"
assert "via_pr: open, landed at the merge, never the pull request's text" '.issues[] | select(.number==7) | .state == "open" and .via_pr == [20] and .landed_at == "2026-10-06T00:00:00Z" and .spec == "- y" and .may_supersede == true' "$out"
assert "an unlabelled or a later pull request names no issue; no pull request is an issue" '[.issues[].number] | (index(8) == null and index(9) == null and index(20) == null)' "$out"
assert "the radar's merged pull request of the window, its test and title" '.prs == [{"number":30,"merged_at":"2026-10-04T00:00:00Z","proposals":["M-1"],"tests":["#42 AC-1"],"title":"Rename the API keys tab"}]' "$out"
assert "from and to" '.from == {"tag":"old","utc":"2026-10-01T00:00:00Z"} and .to.tag == "new" and .notes == []' "$out"
out="$(bash "$SCRIPTS/changes.sh" 2026-10-04T12:00:00Z new)"
assert "a UTC start: no tag, the window from that time" '.from == {"tag":null,"utc":"2026-10-04T12:00:00Z"} and [.issues[].number] == [4,7] and .prs == []' "$out"
out="$(bash "$SCRIPTS/changes.sh" nosuch new)"; rc=$?
assert "an unknown build: {error}, exit 0" '.error | test("push time of nosuch")' "$out"; assert_eq "error exit" 0 "$rc"
out="$(STUB_GH_FAIL=1 bash "$SCRIPTS/changes.sh" old new)"; rc=$?
assert "a failed listing: {error}, exit 0" '.error == "closed-issue listing failed"' "$out"; assert_eq "listing error exit" 0 "$rc"

# window: the last pass of each test, from the nights that name what they did not run.
mkdir -p "$WORK_DIR/regression"/{c0,c1,c2,c3}
printf '| tests/issue-42.e2e.ts | 42 | regression | h | 2026-09-01T00:00:00Z |\n| tests/issue-43.e2e.ts | 43 | regression | h | 2026-09-01T00:00:00Z |\n| tests/scenario-7.e2e.ts | S-7 | regression | h | 2026-10-05T00:00:00Z |\n| tests/issue-45.e2e.ts | 45 | regression | h | 2026-10-05T00:00:00Z |\n| tests/issue-46.e2e.ts | 46 | regression | h | 2026-09-01T00:00:00Z |\n' >> "$WORK_DIR/SUITE.md"
echo '| 45 | abc | c1 | 0.1 | verified | done | 2026-10-05T00:00:00Z |' >> "$WORK_DIR/QA.md"
printf '| id | source | requester | thread | spec_hash | build | verdict | status | updated_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| S-7 | slack | U1 | C1/1 | abc | c0 | passed | reported | 2026-10-05T00:00:00Z |\n' > "$WORK_DIR/SCENARIOS.md"
printf '2026-10-01T03:00:00Z ran candidate=c0 unchanged=1\n2026-10-02T03:00:00Z ran candidate=c1 unchanged=1\n2026-10-02T09:00:00Z ERROR: environment candidate=c2\n2026-10-03T03:00:00Z ran candidate=c2 unchanged=1\n2026-10-04T03:00:00Z ran candidate=c3 regression=1\n' > "$WORK_DIR/REGRESSION.log"
echo '{"mode":"regression","acs":[]}' > "$WORK_DIR/regression/c0/verdicts.json"   # before not_run: never a known pass
echo '{"mode":"regression","acs":[],"not_run":[{"test":"tests/issue-46.e2e.ts","reason":"held"}]}' > "$WORK_DIR/regression/c1/verdicts.json"
echo '{"mode":"regression","acs":[{"issue":43,"id":"AC-1","verdict":"healed"}],"not_run":[{"test":"tests/issue-42.e2e.ts","reason":"drift"},{"test":"tests/issue-46.e2e.ts","reason":"held"}]}' > "$WORK_DIR/regression/c2/verdicts.json"
echo '{"mode":"regression","acs":[{"issue":42,"id":"AC-1","verdict":"regression","first_seen":{"build":"c2x","utc":"2026-10-03T03:00:00Z"}},{"issue":43,"id":"AC-2","verdict":"needs-review"}],"not_run":[{"test":"tests/issue-46.e2e.ts","reason":"held"}]}' > "$WORK_DIR/regression/c3/verdicts.json"
w="$(bash "$SCRIPTS/changes.sh" window tests/issue-42.e2e.ts "$WORK_DIR/suite/tests/issue-43.e2e.ts" tests/scenario-7.e2e.ts tests/issue-45.e2e.ts tests/issue-46.e2e.ts tests/issue-99.e2e.ts)"
W() { jq -c --arg t "$1" '.windows[] | select(.test == $t)' <<<"$w"; }
assert "a drifted night is no pass: the window starts at the night before" '.since == {"build":"c1","utc":"2026-10-01T12:00:00Z"} and .source == "night"' "$(W tests/issue-42.e2e.ts)"
assert "the regression carries its first_seen" '.failing == [{"id":"AC-1","verdict":"regression","first_seen":{"build":"c2x","utc":"2026-10-03T03:00:00Z"}}]' "$(W tests/issue-42.e2e.ts)"
assert "a heal is a pass; a needs-review is not, first seen that night" '.since.build == "c2" and .failing == [{"id":"AC-2","verdict":"needs-review","first_seen":{"build":"c3","utc":"2026-10-04T03:00:00Z"}}]' "$(W tests/issue-43.e2e.ts)"
assert "promoted after every night: its passed scenario run" '.since == {"build":"c0","utc":null} and .source == "run"' "$(W tests/scenario-7.e2e.ts)"
assert "promoted after every night: its verified issue run" '.since == {"build":"c1","utc":"2026-10-01T12:00:00Z"} and .source == "run"' "$(W tests/issue-45.e2e.ts)"
assert "held on every exact night: its promotion" '.since == {"build":null,"utc":"2026-09-01T00:00:00Z"} and .source == "promoted"' "$(W tests/issue-46.e2e.ts)"
assert "no row anywhere: unknown" '.since == null and .source == "unknown" and .failing == []' "$(W tests/issue-99.e2e.ts)"
exit $FAILED
