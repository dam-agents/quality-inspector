#!/usr/bin/env bash
# changes.sh — what landed in a window of product builds, told by the issues alone: every issue of
# the target closed as completed inside the window, and every issue that a pull request carrying
# qa_label closes when that pull request merged inside it (`via_pr` — the deploy gate's reading,
# docs/issue-qa.md: of the pull request its number, merge time and the issues its closing keywords
# name, never its text), open or closed. Each with its title, labels, spec text (the "Done when"
# section), `landed_at` (the latest such merge, else the close) and who stands behind it: the
# author's association, the close reason and who closed it (the per-issue GET; the listing omits
# closed_by) — the supersede rule of docs/triage.md. Also `prs[]`: the pull requests the Change
# radar recorded as merged inside the window (work/PRSCAN.md, no request here), each with the
# predicted proposals it holds, their tests and the `PR #<n>: <title>` basis of work/MAINTENANCE.md
# (docs/radar.md). No commit or code is read (docs/black-box.md): only GET …/issues and
# GET …/issues/<n>. Read-only. Rationale: docs/change-awareness.md.
#
#   changes.sh <from> <to-build>     -> {from:{tag, utc}, to:{tag, utc}, issues:[…], prs:[…], truncated, notes:[]}
#     <from>: a build (its publish time, the profile's bin/build-time) or a UTC time
#     (YYYY-MM-DDTHH:MM:SSZ; `from.tag` is then null) — a test's window (docs/triage.md → Order of work).
#   changes.sh window <test-file>…   -> {"windows": [{test, since: {build, utc} | null, source, failing: [{id, verdict, first_seen}]}]}
#     A regression-tier test's triage window starts at its last pass (`source`): the newest night
#     (REGRESSION.log `ran candidate=` lines, newest 90) whose work/regression/<c>/verdicts.json has
#     `not_run`, came after the test's promoted_utc, does not name it in `not_run` and holds no entry
#     of it but unchanged, relearned, healed or passed (`night`); else the build of its verified issue
#     run (QA.md) or passed scenario (SCENARIOS.md) (`run`); else its promoted_utc (`promoted`, build
#     null); else null (`unknown`). `since.utc` is the build's publish time (null when unknown).
#     `failing`: the newest night's entries of the test that were not a pass, each with its
#     `first_seen` (the entry's own, else that night's build and time) — tonight's regression of the
#     same criterion carries it (docs/regression.md step 7).
#
# A failure prints {"error": …} and exits 0: the night notes it, and its unexplained failures are
# `needs-review` (docs/triage.md → Order of work). The window is approximate by nature: an issue
# closed minutes before a build may land in the next one. Consumers treat it as context for
# judgment, never as proof.

set -u
export LC_ALL=C

HOME_DIR="${HOME:-/home/agent}"
WORK="${WORK_DIR:-$HOME_DIR/work}"
CONFIG="$WORK/CONFIG.md"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib/config.sh" || { echo "cannot source lib/config.sh" >&2; exit 1; }
. "$SCRIPT_DIR/lib/state.sh" || { echo "cannot source lib/state.sh" >&2; exit 1; }
. "$SCRIPT_DIR/lib/profile.sh" || { echo "cannot source lib/profile.sh" >&2; exit 1; }

UTC_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
tag_utc() { profile_run build-time "$1" 2>/dev/null | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' | head -1 | grep . ; }
err() { jq -nc --arg e "$1" '{error:$e}'; exit 0; }

# The window of each test (header). Pure local reads, but the builds' publish times.
window() {
  [ $# -gt 0 ] || { echo "usage: $0 window <test-file>…" >&2; exit 2; }
  local nights='[]' iso c f tests wins b u
  while read -r iso c; do
    f="$WORK/regression/$c/verdicts.json"
    [ -f "$f" ] || continue
    nights="$(jq -c --arg b "$c" --arg u "$iso" --argjson n "$nights" '$n + [{build:$b, utc:$u, exact:has("not_run"),
        not_run:[.not_run[]?.test | strings], acs:[.acs[]? | {issue:(.issue // null | tostring), scenario:(.scenario // null), id, verdict, first_seen}]}]' "$f" 2>/dev/null)" \
      || nights="$(jq -c --arg b "$c" --arg u "$iso" '. + [{build:$b, utc:$u, exact:false, not_run:[], acs:[]}]' <<<"$nights")"
  done < <(grep -E '^[0-9]{4}-[0-9-]+T[0-9:]+Z ran candidate=' "$WORK/REGRESSION.log" 2>/dev/null \
            | sed -E 's/^([^ ]+) ran candidate=([^ ]+).*/\1 \2/' | awk '{a[NR]=$0} END {for (i = NR; i > 0 && NR - i < 90; i--) print a[i]}')
  tests="$(printf '%s\n' "$@" | jq -R . | jq -sc .)"
  rows() { table_rows "$1" | awk -F'|' -v k="$2" -v b="$3" -v v="$4" '{for (i = 2; i < NF; i++) gsub(/^[ \t]+|[ \t]+$/, "", $i); print $(k+1) "\t" $(b+1) "\t" $(v+1)}' \
             | jq -R 'split("\t") | {key: .[0], value: {build: .[1], verdict: .[2]}}' | jq -sc 'from_entries'; }
  wins="$(jq -nc --argjson nights "$nights" --argjson tests "$tests" \
      --argjson suite "$(rows "$WORK/SUITE.md" 1 5 3)" --argjson qa "$(rows "$WORK/QA.md" 1 3 5)" --argjson sc "$(rows "$WORK/SCENARIOS.md" 1 6 7)" '
    ["unchanged", "relearned", "healed", "passed"] as $pass
    | $tests | map(
      (. | sub("^.*/(?<f>(issue|scenario|profile)-)"; "tests/\(.f)")) as $t
      | ($t | capture("^tests/(?<k>issue|scenario|profile)-(?<v>[^.]+)\\.e2e\\.ts$")? // null) as $m
      | (if $m == null then null elif $m.k == "issue" then {issue: $m.v} elif $m.k == "scenario" then {scenario: "S-\($m.v)"} else {scenario: "P-\($m.v)"} end) as $key
      | (if $key == null then [] else $nights | map(.acs |= map(select(if $key.issue then .issue == $key.issue and .scenario == null else .scenario == $key.scenario end))) end) as $ns
      | ($suite[$t].build // "-") as $promoted
      | ($ns | map(select(.exact and ($promoted | test("^[0-9]{4}-")) and $promoted <= .utc and (any(.not_run[]; . == $t) | not)
                     and all(.acs[]; .verdict as $v | any($pass[]; . == $v)))) | first) as $night
      | ((if $key == null then null elif $key.issue then $qa[$key.issue] | select(.verdict == "verified")
          else $sc[$key.scenario] | select(.verdict == "passed") end) // null) as $run
      | {test: $t,
         since: (if $night then {build: $night.build, utc: null} elif ($run.build // "-") != "-" then {build: $run.build, utc: null}
                 elif ($promoted | test("^[0-9]{4}-")) then {build: null, utc: $promoted} else null end),
         source: (if $night then "night" elif ($run.build // "-") != "-" then "run" elif ($promoted | test("^[0-9]{4}-")) then "promoted" else "unknown" end),
         failing: (($ns[0] // null) as $n | if $n == null then [] else
           $n.acs | map(.verdict as $v | select(any($pass[]; . == $v) | not)
             | {id, verdict, first_seen: (.first_seen // {build: $n.build, utc: $n.utc})}) end)})')"
  # Each build's publish time, once per build.
  for b in $(jq -r '[.[].since.build // empty] | unique[]' <<<"$wins"); do
    u="$(tag_utc "$b")" || continue
    wins="$(jq -c --arg b "$b" --arg u "$u" 'map(if .since.build == $b then .since.utc = $u else . end)' <<<"$wins")"
  done
  jq -c '{windows: .}' <<<"$wins"
}

case "${1:-}" in (window) shift; window "$@"; exit 0 ;; esac

FROM="${1:?from-build-or-utc}"; TO="${2:?to-build}"
TARGET="${QI_TARGET_REPO:-$(cfg target_repo)}"
[ -n "$TARGET" ] || err "target_repo is not configured"
QA_LABEL="$(cfg qa_label)"; QA_LABEL="${QA_LABEL:-qa:ready}"
HA=(); RP="$TARGET"
if [ "$(printf '%s' "$TARGET" | tr -cd '/' | wc -c | tr -d ' ')" = 2 ]; then HA=(--hostname "${TARGET%%/*}"); RP="${TARGET#*/}"; fi

if [[ "$FROM" =~ $UTC_RE ]]; then from_utc="$FROM"; from_tag=""
else from_utc="$(tag_utc "$FROM")" || err "cannot read the push time of $FROM"; from_tag="$FROM"; fi
to_utc="$(tag_utc "$TO")" || err "cannot read the push time of $TO"

# Pages join on stdin, never as an argument (one argument holds 128 KiB). The closed listing holds the
# merged pull requests too.
all=""; truncated=false
for page in 1 2 3 4 5; do
  body="$(gh api ${HA[@]+"${HA[@]}"} -X GET "repos/$RP/issues" -f state=closed -f since="$from_utc" \
          -f per_page=100 -f page="$page" -f sort=updated -f direction=desc 2>/dev/null)" \
    || err "closed-issue listing failed"
  all="$all$body"$'\n'
  [ "$(jq length <<<"$body")" -lt 100 ] && break
  [ "$page" = 5 ] && truncated=true
done
all="$(printf '%s' "$all" | jq -cs 'add // []')" || err "closed-issue listing failed"

# The labelled pull requests merged inside the window, each with the issues it closes (on the raw text,
# lib/pr-text.mjs → closingNumbers; only the numbers leave this step): {"<issue>": {prs, merged_at}}.
via="$(printf '%s' "$all" | node --input-type=module -e "
  import { readFileSync } from 'node:fs';
  import { pathToFileURL } from 'node:url';
  const { closingNumbers } = await import(pathToFileURL(process.argv[2]).href);
  const [label, from, to] = process.argv.slice(3);
  const out = {};
  for (const it of JSON.parse(readFileSync(0, 'utf8'))) {
    const m = it?.pull_request?.merged_at;
    if (!m || !(m > from && m <= to) || !(it.labels ?? []).some((l) => (l?.name ?? l) === label)) continue;
    for (const n of closingNumbers(it)) {
      const v = (out[n] ??= { prs: [], merged_at: m });
      v.prs.push(it.number); if (m > v.merged_at) v.merged_at = m;
    }
  }
  console.log(JSON.stringify(out));" - "$SCRIPT_DIR/lib/pr-text.mjs" "$QA_LABEL" "$from_utc" "$to_utc" 2>/dev/null)" \
  || err "the labelled pull requests could not be read (lib/pr-text.mjs)"

notes='[]'
cands="$(jq -c --arg f "$from_utc" --arg t "$to_utc" \
  'map(select(.pull_request == null and .state_reason == "completed" and .closed_at > $f and .closed_at <= $t))' <<<"$all")"
# An issue a labelled pull request closes but the window's completed issues lack (still open, or
# closed outside the window): its own GET.
for n in $(jq -r --argjson c "$cands" 'keys[] | select(. as $n | any($c[].number | tostring; . == $n) | not)' <<<"$via"); do
  it="$(gh api ${HA[@]+"${HA[@]}"} "repos/$RP/issues/$n" 2>/dev/null)" \
    && jq -e 'type == "object" and .pull_request == null' >/dev/null 2>&1 <<<"$it" \
    && { cands="$(jq -c --argjson i "$it" '. + [$i]' <<<"$cands")"; continue; }
  notes="$(jq -c --arg n "$n" '. + ["issue #\($n), closed by a labelled pull request in the window, could not be read"]' <<<"$notes")"
done

issues='[]'
while IFS= read -r it; do
  [ -n "$it" ] || continue
  title="$(jq -r .title <<<"$it")"; body="$(jq -r '.body // ""' <<<"$it")"
  spec="$(issue_spec_text "$title" "$body" | tail -n +2 | head -c 800)"
  # closed_by: null when the lookup fails or the issue is open — may_supersede then needs a maintainer author.
  closer="$(jq -r '.closed_by.login // ""' <<<"$it" 2>/dev/null)"
  [ -n "$closer" ] || [ "$(jq -r '.state // "closed"' <<<"$it")" = open ] \
    || closer="$(gh api ${HA[@]+"${HA[@]}"} "repos/$RP/issues/$(jq -r .number <<<"$it")" 2>/dev/null | jq -r '.closed_by.login // ""' 2>/dev/null)"
  # may_supersede: docs/triage.md → Retiring a superseded test (the one home of the rule).
  issues="$(jq -c --argjson i "$it" --arg s "$spec" --arg c "$closer" --argjson via "$via" '
     ($i.author_association // null) as $a | (if $c == "" then null else $c end) as $cb
     | ($via[$i.number | tostring] // null) as $v
     | . + [{number:$i.number, title:$i.title, labels:[$i.labels[]?.name], state:($i.state // "closed"), closed_at:($i.closed_at // null),
        author:($i.user.login // null), author_association:$a, state_reason:($i.state_reason // null), closed_by:$cb,
        via_pr:($v.prs // []), landed_at:($v.merged_at // $i.closed_at),
        may_supersede:(($a == "OWNER" or $a == "MEMBER" or $a == "COLLABORATOR")
          or ($i.state_reason == "completed" and $cb != null and $cb != ($i.user.login // null))),
        spec:$s}]' <<<"$issues")"
done < <(jq -c 'sort_by(.closed_at // "9") | .[]' <<<"$cands")
issues="$(jq -c 'sort_by(.landed_at)' <<<"$issues")"

# The Change radar's merged pull requests (work/PRSCAN.md) inside the window, with their proposals'
# tests and titles (work/MAINTENANCE.md) — local files only.
prs="$(table_rows "$WORK/PRSCAN.md" | awk -F'|' '{for (i = 2; i < NF; i++) gsub(/^[ \t]+|[ \t]+$/, "", $i); print $2 "\t" $4 "\t" $5 "\t" $7}' \
  | jq -R 'split("\t") | {pr: .[0], state: .[1], merged_at: .[2], proposals: (.[3] | split(",") | map(gsub("^ +| +$"; "")) | map(select(test("^M-[0-9]+$"))))}' \
  | jq -sc --arg f "$from_utc" --arg t "$to_utc" --argjson m "$(table_rows "$WORK/MAINTENANCE.md" \
        | awk -F'|' '{for (i = 2; i < NF; i++) gsub(/^[ \t]+|[ \t]+$/, "", $i); print $2 "\t" $3 "\t" $6}' \
        | jq -R 'split("\t") | {key: .[0], value: {test: .[1], basis: .[2]}}' | jq -sc 'from_entries')" '
    map(select(.state == "merged" and (.pr | test("^[0-9]+$")) and .merged_at > $f and .merged_at <= $t)
      | {number: (.pr | tonumber), merged_at, proposals,
         tests: [.proposals[] | $m[.].test // empty] | unique,
         title: ([.proposals[] | $m[.].basis // empty | capture("^PR #[0-9]+: (?<t>.+)$").t] | first)})
    | sort_by(.merged_at)' 2>/dev/null)" || prs='[]'

jq -nc --arg f "$from_tag" --arg fu "$from_utc" --arg t "$TO" --arg tu "$to_utc" --argjson i "$issues" --argjson p "$prs" \
  --argjson tr "$truncated" --argjson n "$notes" \
  '{from:{tag:(if $f == "" then null else $f end), utc:$fu}, to:{tag:$t, utc:$tu}, issues:$i, prs:$p, truncated:$tr, notes:$n}'
