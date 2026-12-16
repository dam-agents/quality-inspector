#!/usr/bin/env bash
# scripts/knowledge.mjs: learn (a rule, a supersede with its outdated tests, the refusals: a quoted pull request
# or scenario, a test on a pull request's rule, a statement twice), saw (a behaviour nobody asked for), observe
# (one rule; a verdicts file of an issue and of a night with --rest-passed and --not-run), status (conflicts,
# outdated, old behaviour still there, unasked, untested), history, confirm/retire (direct session only), unasked
# (UI and interface additions no text names), check; maintenance.mjs sweep closes an `outdated` row whose test
# checks a current rule again.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
seed_work
W="$WORK_DIR"
K() { node "$SCRIPTS/knowledge.mjs" "$@"; }
export QI_WORDS_DIR="$SANDBOX"   # stands for /tmp (lib/words.mjs)
T() { local f; f="$(mktemp "$SANDBOX/quality-inspector-words.XXXXXX")"; printf '%s' "$*" > "$f"; echo "$f"; }
B() { local f; f="$(mktemp "$SANDBOX/quality-inspector-basis.XXXXXX")"; printf '%s' "$*" > "$f"; echo "$f"; }
export CLAUDE_CONFIG_DIR="$SANDBOX/claude" CLAUDE_CODE_SESSION_ID=s1
mkdir -p "$CLAUDE_CONFIG_DIR/projects/p"; TR="$CLAUDE_CONFIG_DIR/projects/p/s1.jsonl"
scheduled() { printf '{"type":"user","message":{"content":"QA issues run.\\n<qi-scheduled-run>issues</qi-scheduled-run>\\n{}"}}\n' > "$TR"; }
direct() { printf '{"type":"user","message":{"content":"%s"}}\n' "$1" > "$TR"; }
scheduled

assert "check: no register yet is fine" '.ok and .counts.conflicts == 0 and .rules == 0' "$(K check)"
out="$(K learn --topic-file "$(T 'Files on a task')" --statement-file "$(T 'A member uploads a file of up to 50 MB to a task.')" \
  --why-file "$(T 'People attach recordings.')" --quote-file "$(T 'Files up to 50 MB must upload.')" --source '#108' --test '#108 AC-1')"
assert "learn: K-1, current" '.id == "K-1" and .topic == "Files on a task" and .superseded == []' "$out"
K learn --topic-file "$(T 'Files on a task')" --statement-file "$(T 'A member uploads a file of up to 50 MB to a task.')" --source '#108' >/dev/null 2>&1
assert_eq "the same statement of the same source twice is refused" 2 "$?"
K learn --topic-file "$(T 'Sharing')" --statement-file "$(T 'An owner shares a project with a link.')" --source 'PR #9' --quote-file "$(T 'share it')" >/dev/null 2>&1
assert_eq "a pull request's text is never quoted" 2 "$?"
K learn --topic-file "$(T 'Sharing')" --statement-file "$(T 'An owner shares a project with a link.')" --source 'PR #9' --test '#9 AC-1' >/dev/null 2>&1
assert_eq "a pull request's rule takes no test" 2 "$?"
K learn --topic-file "$(T 'Sharing')" --statement-file "$(T 'short')" --source '#9' >/dev/null 2>&1
assert_eq "a statement under 10 characters is refused" 2 "$?"
K learn --topic-file "$(T 'Sharing')" --statement-file "$W/nope" --source '#9' >/dev/null 2>&1
assert_eq "a words file that is not the call's own mktemp is refused" 2 "$?"
assert "learn: a pull request's rule, in a new topic" '.id == "K-2" and .topic == "Sharing"' \
  "$(K learn --topic-file "$(T 'Sharing')" --statement-file "$(T 'An owner shares a project with a read-only link.')" --source 'PR #9')"

# A newer requirement supersedes the old rule: its test is outdated.
out="$(K learn --topic-file "$(T 'FILES ON A TASK')" --statement-file "$(T 'A member uploads a file of up to 100 MB to a task.')" --source '#139' --supersedes K-1)"
assert "learn --supersedes: the old test is outdated; the topic keeps its first spelling" '.id == "K-3" and .superseded == ["K-1"] and .outdated_tests == ["#108 AC-1"] and .topic == "Files on a task"' "$out"
K learn --topic-file "$(T 'Files on a task')" --statement-file "$(T 'Another statement of the same thing.')" --source '#140' --supersedes K-1 >/dev/null 2>&1
assert_eq "a superseded rule is not superseded again" 2 "$?"
assert "history: oldest first" '[.chain[].id] == ["K-1","K-3"] and .chain[0].state == "superseded"' "$(K history K-3)"

# Reality: an issue run's verdicts, then a night.
printf '{"issue":139,"acs":[{"id":"AC-1","verdict":"failed"}]}\n' > "$SANDBOX/v139.json"
K link K-3 --test '#139 AC-1' >/dev/null
out="$(K observe --verdicts "$SANDBOX/v139.json" --build b2)"
assert "observe: a failed criterion is a new conflict" '.observed == [{"id":"K-3","test":"#139 AC-1","reality":"differs"}] and .conflicts_new == ["K-3"]' "$out"
assert "observe again: no new conflict" '.conflicts_new == []' "$(K observe --verdicts "$SANDBOX/v139.json" --build b2)"
printf '| test | issue | tier | assert_hash | promoted_utc |\n| --- | --- | --- | --- | --- |\n| tests/issue-108.e2e.ts | 108 | regression | h | - |\n| tests/issue-139.e2e.ts | 139 | promotable | h | - |\n' > "$W/SUITE.md"
sleep 1
printf '{"mode":"regression","acs":[]}\n' > "$SANDBOX/night.json"
assert "a night: an unnamed regression-tier test passed; a drifted one is not run; a promotable one is not counted" \
  '.observed == [{"id":"K-1","test":"#108 AC-1","reality":"matches"}]' "$(K observe --verdicts "$SANDBOX/night.json" --build b3 --rest-passed --not-run '#139')"
assert "--not-run leaves a regression-tier test out" '.observed == []' "$(K observe --verdicts "$SANDBOX/night.json" --build b3 --rest-passed --not-run '#108')"
printf '{"issue":108,"acs":[{"id":"AC-1","verdict":"blocked"}]}\n' > "$SANDBOX/v108.json"
assert "a blocked criterion changes no reality" '.observed == [] and .skipped == ["#108 AC-1"]' "$(K observe --verdicts "$SANDBOX/v108.json" --build b3)"
K observe K-2 --reality matches --build b3 --ref 'src/x.ts' >/dev/null 2>&1; assert_eq "observe: a ref that is no test, run or look is refused" 2 "$?"
assert "observe: the agent's own look" '.reality == "matches" and .was == "unknown"' "$(K observe K-2 --reality matches --build b3 --ref look)"

# A behaviour nobody asked for.
assert "saw: unspecified, matches" '.id == "K-4"' "$(K saw --topic-file "$(T 'Members')" --statement-file "$(T 'An invited person shows as Pending until they accept.')" --build b3 --ref look)"
assert "saw the same again: the same rule, seen again" '.id == "K-4" and .again' "$(K saw --topic-file "$(T 'Members')" --statement-file "$(T 'An invited person shows as Pending until they accept.')" --build b4 --ref look)"

s="$(K status)"
assert "status: the conflict" '[.conflicts[].id] == ["K-3"]' "$s"
assert "status: the outdated test, with what replaced its rule" '.outdated == [{"test":"#108 AC-1","rule":"K-1","by":["K-3"],"source":["#139"]}]' "$s"
assert "status: the old behaviour still there" '[.still_old[].id] == ["K-1"] and .still_old[0].by == ["K-3"]' "$s"
assert "status: the behaviour nobody asked for" '[.unasked[].id] == ["K-4"]' "$s"
assert "list: current and unspecified only, by topic" '[.topics[] | "\(.id):\(.rules | map(.id) | join(","))"] == ["files-on-a-task:K-3","members:K-4","sharing:K-2"]' "$(K list)"
assert "check: counts" '.ok and .counts == {"conflicts":1,"outdated":1,"still_old":1,"unasked":1,"untested":0} and .rules == 2' "$(K check)"

# An outdated proposal closes once the test checks a current rule.
printf -- '- product_knowledge: enabled\n' >> "$W/CONFIG.md"
node "$SCRIPTS/maintenance.mjs" open '#108 AC-1' --kind outdated --build b3 --proposal rewrite --basis-file "$(B 'K-1 → K-3 (#139)')" >/dev/null
assert "sweep: an outdated test stays open" '.resolved == []' "$(node "$SCRIPTS/maintenance.mjs" sweep 2>/dev/null)"
K link K-3 --test '#108 AC-1' >/dev/null
assert "sweep: the test checks the current rule — resolved" '.resolved == ["M-1"]' "$(node "$SCRIPTS/maintenance.mjs" sweep 2>/dev/null)"

# The operator's words.
K confirm K-4 >/dev/null 2>&1; assert_eq "confirm in a scheduled run is refused" 2 "$?"
direct "confirm K-4"
assert "confirm: the operator's requirement now" '.state == "current" and .source == "operator"' "$(K confirm K-4)"
K confirm K-3 >/dev/null 2>&1; assert_eq "confirm takes only an unspecified rule" 2 "$?"
assert "retire" '.state == "retired"' "$(K retire K-2)"
K observe K-2 --reality matches --build b5 --ref look >/dev/null 2>&1; assert_eq "a retired rule takes no observation" 2 "$?"
scheduled

# Unasked: the additions no text names.
printf '{"pages_added":["/reports/export"],"added":[{"kind":"buttons","name":"Pending","routes":["/settings/members"]},{"kind":"buttons","name":"Archive","routes":["/projects"]},{"kind":"tabs","name":"OK","routes":["/x"]}]}\n' > "$SANDBOX/diff.json"
printf '{"issues":[{"number":150,"title":"Export reports","spec":"A member exports a report as CSV."}]}\n' > "$SANDBOX/changes.json"
printf '{"commands_added":[{"command":"purge"}],"flags_added":[],"endpoints_added":[{"endpoint":"POST /api/v1/reports/export"}]}\n' > "$SANDBOX/iface.json"
assert "unasked: Archive and purge no text names; the page, Pending and the endpoint are named; a 2-letter name is skipped" \
  '.unasked == [{"kind":"buttons","name":"Archive","where":"/projects"},{"kind":"command","name":"purge","where":"cli"}] and .asked == 3' \
  "$(K unasked --diff "$SANDBOX/diff.json" --changes "$SANDBOX/changes.json" --iface "$SANDBOX/iface.json")"

# A scenario's criterion whose request is its only source keeps the request's words as its quote.
assert "a scenario's request is quoted: it is the only source of its criterion" '.id | test("^K-[0-9]+$")' \
  "$(K learn --topic-file "$(T 'Sharing')" --statement-file "$(T 'An owner shares a project by email.')" --source 'S-4' --quote-file "$(T 'share it by email')")"

printf 'garbage\n' > "$W/KNOWLEDGE.md"
K list >/dev/null 2>&1; assert_eq "a changed header is refused" 2 "$?"
assert "check: a changed header is a problem" '(.ok | not) and (.problems[0] | test("header"))' "$(K check)"
exit $FAILED
