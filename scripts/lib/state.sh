#!/usr/bin/env bash
# state.sh — readers for the quality-inspector state tables and the issue-text hash.
# Sourced by preflight.sh, verify-onboarding.sh and check-asserts.sh; the table
# shapes are documented in ONBOARDING.md Step 2 (the seeds) and must match here.
# Expects $WORK to be set by the caller.

# Header lines of each table, verbatim — the verifier compares against these.
QA_HEADER='| issue | ac_hash | candidate | baseline | verdict | status | updated_utc |'
SUITE_HEADER='| test | issue | tier | assert_hash | promoted_utc |'
HEALS_HEADER='| utc | test | ac | build | old_hash | new_hash | basis |'
FLAKY_HEADER='| utc | test | ac | build | runs | passes |'
COVERAGE_HEADER='| page | title | tests | covered |'   # written by scripts/coverage.mjs --md
SCENARIOS_HEADER='| id | source | requester | thread | spec_hash | build | verdict | status | updated_utc |'
# The values of its columns — one home for scenarios.sh (the writer) and verify-onboarding.sh.
SCEN_SOURCES='slack|operator|discovery|dashboard|profile'
SCEN_STATUSES='proposed|queued|in_progress|report_pending|reported|rejected|retired'
SCEN_VERDICTS='passed|failed|regression|needs-review|blocked|flaky|not-testable|-'
CATALOG_HEADER='| collection | members |'   # work/CATALOG.md, the operator's collections (docs/catalog.md)
FOCUS_HEADER='| area | queued_utc | status | build |'   # work/FOCUS.md, written by scripts/modules.sh (docs/modules.md)
DISMISSED_HEADER='| id | dismissed_utc | reason | by | note |'   # work/design/DISMISSED.md, written by scripts/modules.sh dismiss and the dashboard server (docs/ui-sweep.md, lib/dismissals.mjs); a two- or three-column file of an earlier version reads the same
DISMISS_REASONS='false-positive|wont-fix|duplicate|by-design'   # its reason column; `-` = none given
CATEGORIES_HEADER='| id | category | updated_utc |'   # work/design/CATEGORIES.md, written by scripts/modules.sh categorize (docs/ui-sweep.md)
FOUND_HEADER='| ref | issue | url | build | labels | created_utc | title |'   # work/FOUND.md, written by scripts/github.sh create-issue (skills/create-issue)

# Data rows of a markdown table file (everything after the header + separator).
table_rows() { grep '^|' "$1" 2>/dev/null | tail -n +3; }

# Scenario runs that took the environment today (UTC): the `scenario_run` events, which
# `max_scenarios_per_day` caps (docs/scenarios.md).
scenario_runs_today() {
  jq -r 'select(.event == "scenario_run") | .msg' "$WORK/logs/events-$(date -u +%Y-%m-%d).jsonl" 2>/dev/null \
    | wc -l | tr -d ' '
}

# Cell <n> (1-based) of a table row, trimmed.
cell() { printf '%s\n' "$1" | awk -F'|' -v n="$(( $2 + 1 ))" '{gsub(/^[ \t]+|[ \t]+$/, "", $n); print $n}'; }

# Epoch seconds of an ISO-8601 UTC time (GNU date, else BSD); 0 when it does not parse.
iso2epoch() { date -d "$1" +%s 2>/dev/null || date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2>/dev/null || echo 0; }

# The text an AC freeze reads: the "Done when" section when present (up to the next
# heading of the same or a higher level), else the whole body. Title prepended.
issue_spec_text() { # <title> <body>
  local title="$1" body="$2" section
  section="$(printf '%s\n' "$body" | tr -d '\r' | awk '
    /^#{1,6}[ \t]+[Dd]one[ \t]+[Ww]hen[ \t]*$/ { on=1; lvl=index($0," ")-1; next }
    on && /^#{1,6}[ \t]/ { l=index($0," ")-1; if (l<=lvl) exit }
    on { print }')"
  if [ -n "$(printf '%s' "$section" | tr -d '[:space:]')" ]; then
    printf '%s\n%s\n' "$title" "$section"
  else
    printf '%s\n%s\n' "$title" "$body" | tr -d '\r'
  fi
}

# The operator's answers to issue <n>'s open questions: the lines of work/OPERATOR.md naming
# "#<n> Q-<k>:". The AC hash covers them (docs/acceptance-criteria.md → Contradictions).
operator_answers() { # <n> [<OPERATOR.md>]
  local f="${2:-${WORK_DIR:-${HOME_DIR:-$HOME}/work}/OPERATOR.md}"
  [ -f "$f" ] || return 0
  tr -d '\r' < "$f" | grep -E "#$1 Q-[0-9]+:" || true
}

# Deterministic spec lint: is there something observable to test? JSON on stdout.
VAGUE_WORDS='better|faster|improve[sd]?|properly|correctly|nicer|cleaner|robust|seamless|intuitive|as expected|should work|works? well|user-friendly|etc\.?'
spec_lint() { # <title> <body>
  local spec items vague words
  spec="$(issue_spec_text "$1" "$2" | tail -n +2)"
  items="$(printf '%s\n' "$spec" | grep -cE '^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]+' )"
  vague="$(printf '%s\n' "$spec" | grep -oiE "\b($VAGUE_WORDS)\b" | tr '[:upper:]' '[:lower:]' | sort -u | jq -R . | jq -sc .)"
  words="$(printf '%s' "$spec" | wc -w | tr -d ' ')"
  jq -nc --argjson d "$(has_done_when "$2" && echo true || echo false)" --argjson i "${items:-0}" \
     --argjson v "${vague:-[]}" --argjson w "${words:-0}" \
     '{has_done_when:$d, items:$i, vague:$v, words:$w,
       weak: ($i == 0 and (($d|not) or $w < 8))}'
}

has_done_when() { printf '%s\n' "$1" | grep -qiE '^#{1,6}[[:space:]]+done[[:space:]]+when[[:space:]]*$'; }

# 12-hex hash of a text, whitespace-normalized so a reflow is not a spec change.
text_hash() { printf '%s' "$1" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//' \
              | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-12; }
