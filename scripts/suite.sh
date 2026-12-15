#!/usr/bin/env bash
# suite.sh — the e2e test project under work/suite/: create it, run it, summarize.
# The agent calls it; the pre-flight never does. Conventions: docs/test-authoring.md.
#
#   suite.sh init                 create work/suite from scripts/suite-skeleton/ (missing
#                                 files only), install the pinned deps, pick the browser
#   suite.sh run <label> [--evidence full|failures] [--strict] [e2e run args…]
#                                 run against the nested product; <label> names the output
#                                 dir (.e2e/runs/<label>) and the summary JSON on stdout.
#                                 `full` records video and a trace page for every test (issue
#                                 verification); `failures` (default) keeps them for failures.
#                                 --strict turns off criterion()'s judged fallback (red-green).
#                                 A `failures` run attaches to live_browser when lib/config.sh
#                                 → live_cdp allows it; a `full` (evidence) run never does.
#                                 Extra args go to `e2e run`; a confirmation re-run adds
#                                 `--repeat-each 3 --no-cache`, and by_test[].stability reads it.
#                                 Always a harness background task with the tool's `timeout`
#                                 at 7200000 (an unattended run stops one at 30 minutes
#                                 otherwise), then `wait` — a test may wait longer than the
#                                 tool's 10-minute foreground limit (its own timeout)
#   suite.sh wait <label> [<seconds>]
#                                 block until this session's background `run <label>` ends
#                                 (default 540 s): exit 0 with its summary on stdout, 3 it
#                                 still runs (call again), 1 it failed, died, or was never started
#   suite.sh summary <label>      re-print the summary of an earlier run
#   suite.sh roles                the e2e identities the profile provided, as a JSON array
#                                 of role names (`["owner","member"]`) — names only, never a
#                                 value (docs/explorations.md → Identities)
#   suite.sh budget <claim-iso>   the per-issue budgets since the claim, JSON with `exceeded`
#   suite.sh step <label> <tests/file.e2e.ts> [--title <test title>] [--to <k>] [--minutes <m>]
#                                 one test, one step at a time, live in the Browser Panel
#                                 (scripts/step.mjs, docs/stepping-through.md): it stops before
#                                 step <k> (default 1) and waits for `go`. Never a verdict: no
#                                 video, no trace, the replay cache read-only. Needs the live
#                                 browser and the environment held by `operator` (env.sh hold).
#                                 A background task, like `run`; when it ends it unlocks
#   suite.sh hand <label> [--role <role>] [--path </page>] [--minutes <m>]
#                                 the product for a person: that page, signed in as <role>
#                                 (default owner), live in the Browser Panel, until `go stop`
#                                 or the minutes end. Same needs, same end
#   suite.sh go next|to <k>|on|stop
#                                 a command to the running `step` (`stop` also ends a `hand`);
#                                 waits up to 540 s for its next stop or its end and prints
#                                 where it is: {kind, status, at, step, steps, ended}
#   suite.sh where                that state, now (exit 1: nothing runs one step at a time)
#
# Every run uses work/suite/qi.config.ts (scripts/suite-skeleton/qi.config.ts, copied over before
# each run): the suite's own e2e.config.ts plus the live feed, .e2e/live/<label>.jsonl — the test and
# the step that run now, for the dashboard (docs/catalog.md → The server → Now). A feed older than a
# day is removed at the next run.
#
# The base URL is fixed to the nested product; any APP_URL that is not localhost
# is refused (CLAUDE.md → Hard invariants: nested target only). After every run the
# credential values of work/env/credentials.env are masked in the run dir's text files
# and in every summary (lib/secrets.mjs; the audit's secrets_in_runs proves it).

set -u
export LC_ALL=C

HOME_DIR="${HOME:-/home/agent}"
WORK="${WORK_DIR:-$HOME_DIR/work}"
CONFIG="$WORK/CONFIG.md"
SUITE="$WORK/suite"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib/config.sh" || { echo "cannot source lib/config.sh" >&2; exit 1; }
. "$SCRIPT_DIR/lib/profile.sh" || { echo "cannot source lib/profile.sh" >&2; exit 1; }
if ! . "$SCRIPT_DIR/log.sh" 2>/dev/null; then logev() { :; }; fi

E2E_VERSION="$(cfg e2e_version)"; E2E_VERSION="${E2E_VERSION:-0.21.3}"
E2E_WEB_VERSION="$(cfg e2e_web_version)"; E2E_WEB_VERSION="${E2E_WEB_VERSION:-0.15.3}"
AXE_VERSION=4.10.2   # axe-core for the ui-sweep module's accessibility checks (docs/ui-sweep.md)
FAST_CHECK_VERSION=4.10.2   # fast-check for the property module's generated inputs and shrinking (docs/property.md)
E2E_MODEL="$(cfg e2e_model)"; E2E_MODEL="${E2E_MODEL:-claude-sonnet-5}"
APP_URL="${APP_URL:-$(profile_field '.app.url')}"

die() { echo "suite: $*" >&2; logev error suite_failed "$*"; exit 1; }
CRED="$WORK/env/credentials.env"
unsecret() { node "$SCRIPT_DIR/lib/secrets.mjs" filter "$CRED"; }  # stdin -> stdout, masked

cmd_init() {
  mkdir -p "$SUITE"
  # The core skeleton, then the profile's own suite/ files (fixtures, helpers); missing files only.
  local src pdir; pdir="$(profile_dir 2>/dev/null)"
  for src in "$SCRIPT_DIR/suite-skeleton" ${pdir:+"$pdir/suite"}; do
    [ -d "$src" ] || continue
    ( cd "$src" && find . -type f ) | while read -r f; do
      [ -e "$SUITE/$f" ] && continue
      mkdir -p "$SUITE/$(dirname "$f")" && cp "$src/$f" "$SUITE/$f"
    done
  done
  if [ "$(jq -r .version "$SUITE/node_modules/e2e/package.json" 2>/dev/null)" != "$E2E_VERSION" ] \
     || [ "$(jq -r .version "$SUITE/node_modules/@e2e-dev/web/package.json" 2>/dev/null)" != "$E2E_WEB_VERSION" ] \
     || [ "$(jq -r .version "$SUITE/node_modules/axe-core/package.json" 2>/dev/null)" != "$AXE_VERSION" ] \
     || [ "$(jq -r .version "$SUITE/node_modules/fast-check/package.json" 2>/dev/null)" != "$FAST_CHECK_VERSION" ]; then
    ( cd "$SUITE" && npm install --no-audit --no-fund --save-exact -D \
        "e2e@$E2E_VERSION" "@e2e-dev/web@$E2E_WEB_VERSION" ai @ai-sdk/anthropic "axe-core@$AXE_VERSION" "fast-check@$FAST_CHECK_VERSION" >/dev/null 2>"/tmp/quality-inspector-npm.err" ) \
      || { local e; e="$(tail -5 /tmp/quality-inspector-npm.err)"; rm -f /tmp/quality-inspector-npm.err; die "npm install failed: $e"; }
    rm -f /tmp/quality-inspector-npm.err
  fi
  pick_browser
  ( cd "$SUITE" && E2E_TELEMETRY_DISABLED=1 npx e2e telemetry disable >/dev/null 2>&1 ) || true
  echo "suite: ready at $SUITE (e2e $E2E_VERSION)" >&2
}

# @e2e-dev/web pins its own playwright-core. The image bakes one Chromium for one
# Playwright version; when the two differ, the matching Chromium goes into the home.
pick_browser() {
  local core baked path
  core="$(find "$SUITE/node_modules" -maxdepth 4 -path '*playwright-core/package.json' 2>/dev/null | head -1)"
  core="$(jq -r .version "$core" 2>/dev/null)"
  baked="$(playwright --version 2>/dev/null | awk '{print $2}')"
  if [ -n "$core" ] && [ "$core" = "$baked" ]; then
    path="${PLAYWRIGHT_BROWSERS_PATH:-/opt/ms-playwright}"
  else
    path="$HOME_DIR/.cache/ms-playwright"
    ( cd "$SUITE" && PLAYWRIGHT_BROWSERS_PATH="$path" npx playwright-core install chromium >/dev/null 2>&1 ) \
      || die "playwright-core $core differs from the image's $baked and its Chromium download failed (docs/black-box.md → Egress rules)"
    logev warn browser_download "playwright-core $core differs from the baked $baked; Chromium installed into $path"
  fi
  printf '%s\n' "$path" > "$SUITE/.browsers-path"
}

summarize() { # <report.json> <label>
  # Each result's checks (lib/walk.mjs): one walk may check several criteria, each with its own status.
  local walks; walks="$(node "$SCRIPT_DIR/lib/walk.mjs" "$1" "$SUITE" 2>/dev/null)" || walks='[]'
  case "$walks" in (\[*) ;; (*) walks='[]';; esac
  jq -c --arg label "$2" --argjson walks "$walks" '
    .run as $r
    | [($r.results // []) | to_entries[] | .key as $i | .value | select(.selected != false) | {
        title: (.titlePath | join(" › ")),
        file: (.file // .source.file // null),
        tags: (.tags // []),
        status,
        code: ([.attempts[]?.error.code // empty] | last // null),
        judged: (if .status == "passed" then [.attempts[-1].steps[]? | select((.api | startswith("expect.")) and .status == "failed") | .label] else [] end),
        relearned: [.attempts[-1].steps[]? | select(.cache.mode == "agent-concluded" or .cache.mode == "missed") | .label],
        checks: ($walks[$i] // [])
      }] as $res
    | [$r.results[]?.attempts[]?.steps[]?.cache.mode // empty] as $modes
    | ($res | group_by(.title) | map({title: .[0].title, tags: .[0].tags, runs: length,
         passes: (map(select(.status == "passed")) | length),
         codes: ([.[].code // empty] | unique)})
       | map(. + {stability: (if .passes == .runs then "stable-pass" elif .passes == 0 then "stable-fail" else "flaky" end)})) as $by
    | {label: $label, status: $r.status, exit_code: $r.exitCode, summary: $r.summary,
       results: $res, by_test: $by,
       cache: {replayed: ($modes | map(select(. == "self-finalized")) | length),
               handed_off: ($modes | map(select(. == "agent-concluded")) | length),
               missed: ($modes | map(select(. == "missed")) | length)}}' "$1"
}

# Before any run: the suite is set up, and the files that belong to the definition are its own.
prepare_run() {
  [ -d "$SUITE/node_modules/e2e" ] || die "suite not initialized — run: bash \"\$HOME/scripts/suite.sh\" init"
  [ -f "$CRED" ] || die "work/env/credentials.env missing — run: bash \"\$HOME/scripts/env.sh\" init"
  # lib/criterion.ts, qi.config.ts and qi/hand.e2e.ts belong to the definition, not to the suite: the run
  # uses the skeleton's copy, so a walk's stills are what scripts/lib/walk.mjs reads (docs/test-authoring.md
  # → One walk, several checks) and the live feed is the dashboard's (qi.config.ts).
  local f
  for f in lib/criterion.ts qi.config.ts qi/hand.e2e.ts; do
    cmp -s "$SCRIPT_DIR/suite-skeleton/$f" "$SUITE/$f" \
      || { mkdir -p "$(dirname "$SUITE/$f")" && cp "$SCRIPT_DIR/suite-skeleton/$f" "$SUITE/$f"; } \
      || die "cannot refresh work/suite/$f"
  done
  # A config from before 2.22.0 sends a key the gateway never swaps (CHANGELOG.md → 2.22.0).
  [ ! -f "$SUITE/e2e.config.ts" ] || grep -q 'createAnthropic' "$SUITE/e2e.config.ts" \
    || die "work/suite/e2e.config.ts predates 2.22.0 and sends no model credential — apply CHANGELOG.md → 2.22.0"
  mkdir -p "$SUITE/.e2e/live" && find "$SUITE/.e2e/live" -type f -name '*.jsonl' -mtime +1 -delete 2>/dev/null
  return 0
}
# The environment of a run, in its subshell, from work/suite: the credentials, the model's placeholder,
# the profile's values, the browsers, and the live feed of <label>.
run_env() { # <label>
  set -a; . "$CRED"; set +a
  export APP_URL E2E_MODEL E2E_TELEMETRY_DISABLED=1 NODE_USE_ENV_PROXY=1 QI_STRICT="${QI_STRICT:-0}"
  # What the injection canary creates (docs/profile-contract.md → canary).
  QI_CANARY_THING="$(profile_field '.canary.thing')" QI_CANARY_FIELD="$(profile_field '.canary.field')"
  QI_CANARY_NONE="$(profile_field '.canary.none')"
  export QI_CANARY_THING QI_CANARY_FIELD QI_CANARY_NONE
  # The profile's config values (a sandbox repository's name), for its suite/ helpers.
  QI_PROFILE_CONFIG="$(profile_config)"; export QI_PROFILE_CONFIG
  # Model calls leave through the gateway with the connection's placeholder, which it swaps
  # for the credential (lib/profile.sh → model_auth); e2e.config.ts picks the header.
  while IFS='=' read -r k v; do [ -n "$k" ] && export "$k=$v"; done < <(model_auth)
  # The connection lent to the product (lend_model), as its placeholder: the preparation's
  # params (suite-skeleton/lib/prepare.ts, docs/stepping-in.md). All empty when not lent.
  IFS='|' read -r QI_MODEL_KEY QI_MODEL_KIND QI_MODEL_BASE_URL <<<"$(model_env)"
  export QI_MODEL_KEY QI_MODEL_KIND QI_MODEL_BASE_URL
  # The operator credentials the profile declares, by name: the preparation's other params
  # (their values are the E2E_<NAME> lines of credentials.env, read above).
  QI_OPERATOR_CREDENTIALS="$(operator_credentials | cut -f1 | paste -sd, -)"; export QI_OPERATOR_CREDENTIALS
  PLAYWRIGHT_BROWSERS_PATH="$(cat .browsers-path 2>/dev/null || echo "${PLAYWRIGHT_BROWSERS_PATH:-/opt/ms-playwright}")"
  export PLAYWRIGHT_BROWSERS_PATH
  # The live feed (qi.config.ts): a run's own, started empty.
  QI_LIVE_FILE="$SUITE/.e2e/live/$1.jsonl"; : > "$QI_LIVE_FILE"; chmod 600 "$QI_LIVE_FILE"; export QI_LIVE_FILE
}

cmd_run() {
  local label="${1:?label}"; shift
  local evidence=failures rec
  local strict=0
  while :; do case "${1:-}" in
    (--evidence) evidence="${2:?full|failures}"; shift 2;;
    (--strict) strict=1; shift;;
    (*) break;;
  esac; done
  case "$evidence" in (full) rec=on;; (failures) rec=retain-on-failure;; (*) die "--evidence must be full or failures";; esac
  case "$label" in (*[!A-Za-z0-9._-]*) die "label must be [A-Za-z0-9._-]";; esac
  case "$APP_URL" in
    (http://localhost:*|http://localhost/*|http://localhost|http://127.0.0.1:*) ;;
    (*) die "refusing APP_URL=$APP_URL — only the nested product on localhost is a test target";;
  esac
  prepare_run
  local out=".e2e/runs/$label" cdp=""; QI_STRICT="$strict"
  [ "$evidence" = failures ] && cdp="$(live_cdp)"
  (
    cd "$SUITE" || exit 1
    [ -n "$cdp" ] && export E2E_CDP_ENDPOINT="$cdp"
    run_env "$label"
    npx e2e run "$@" --config qi.config.ts --output "$out" --reporter list --trace="$rec" --video="$rec" \
      >"/tmp/quality-inspector-run-$label.log" 2>&1
  )
  local rc=$?
  if [ ! -f "$SUITE/$out/report.json" ]; then
    local e; e="$(tail -20 "/tmp/quality-inspector-run-$label.log" 2>/dev/null | unsecret)"; rm -f "/tmp/quality-inspector-run-$label.log"
    [ -d "$SUITE/$out" ] && node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/$out"
    die "e2e produced no report (exit $rc): $e"
  fi
  mv -f "/tmp/quality-inspector-run-$label.log" "$SUITE/$out/run.log" 2>/dev/null || true
  # run.log and report.json carry agent-step params — the setup test's password among them.
  node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/$out" \
    || die "masking credentials in $out failed — publish nothing from it (audit: secrets_in_runs)"
  node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/.e2e/live" 2>/dev/null || true
  logev info suite_run "$label exit=$rc"
  masked_summary "$SUITE/$out/report.json" "$label"
}

# run <label>, its result kept for `wait`: `running <label> <ISO> <pid> <session>`, then
# `done <label> <ISO> <exit> <session>` — so a wait never reads an earlier run's result.
ME="${CLAUDE_CODE_SESSION_ID:-}"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
run_state() { printf '%s\n' "$SUITE/.e2e/state/$1"; }
put_state() { printf '%s\n' "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"; }  # never an empty file to read
cmd_run_tracked() {
  local label="${1:?label}" st rc
  case "$label" in (*[!A-Za-z0-9._-]*) die "label must be [A-Za-z0-9._-]";; esac
  st="$(run_state "$label")"; mkdir -p "$(dirname "$st")"
  put_state "$st" "running $label $(now) $$ ${ME:--}"
  ( cmd_run "$@" ); rc=$?
  put_state "$st" "done $label $(now) $rc ${ME:--}"
  return "$rc"
}
# step and hand: tracked as a run (env.sh unlock waits for them, `wait` works), and at their end the
# environment the person held goes back: env.sh unlock operator.
cmd_step_tracked() { # step|hand <label> …
  local what="$1" label="${2:-}" st rc; shift
  case "$label" in (''|*[!A-Za-z0-9._-]*) die "label must be [A-Za-z0-9._-]";; esac
  st="$(run_state "$label")"; mkdir -p "$(dirname "$st")"
  put_state "$st" "running $label $(now) $$ ${ME:--}"
  ( "cmd_$what" "$@" ); rc=$?
  put_state "$st" "done $label $(now) $rc ${ME:--}"
  bash "$SCRIPT_DIR/env.sh" unlock operator >/dev/null 2>&1 || true
  return "$rc"
}
cmd_wait() { # <label> [<seconds>]
  local want="${1:?label}" max="${2:-540}" end f st l ts x who
  case "$max" in (''|*[!0-9]*) max=540;; esac
  end=$(( $(date -u +%s) + max )); f="$(run_state "$want")"
  while :; do
    st=""; [ -f "$f" ] && read -r st l ts x who < "$f"
    if [ -z "$st" ] || [ "$l" != "$want" ] || { [ -n "$ME" ] && [ "${who:--}" != "$ME" ]; }; then
      echo "suite: this session started no run $want — suite.sh run $want as a background task first" >&2; return 1
    fi
    case "$st" in
      (done) [ "$x" = 0 ] && { cmd_summary "$want"; return; }
             echo "suite: the run $want failed (exit $x, $ts) — its background task's output says why" >&2; return 1;;
      (running) kill -0 "$x" 2>/dev/null || { echo "suite: the run $want (started $ts) died without a result — a background task's time limit stops one so (docs/nested-env.md → Shape)" >&2; return 1; };;
      (*) echo "suite: unreadable $f" >&2; return 1;;
    esac
    [ "$(date -u +%s)" -lt "$end" ] || { echo "suite: $want still runs (since $ts) — run suite.sh wait again" >&2; return 3; }
    sleep 5
  done
}

# A role is provided when credentials.env sets a non-empty E2E_USER_<ROLE>_USERNAME (lib/profile.sh).
cmd_roles() {
  local f="$WORK/env/credentials.env"
  [ -f "$f" ] || die "work/env/credentials.env missing — run: bash \"\$HOME/scripts/env.sh\" init"
  provided_roles "$f"
}

# The summary on stdout is masked too; fails when either half of the pipe failed.
masked_summary() { summarize "$1" "$2" | unsecret; [ "${PIPESTATUS[0]}${PIPESTATUS[1]}" = 00 ]; }
cmd_summary() { local f="$SUITE/.e2e/runs/${1:?label}/report.json"; [ -f "$f" ] || die "no report for $1"; masked_summary "$f" "$1"; }

# Per-issue budgets (docs/nested-env.md → Budgets): minutes since the claim, and the
# model-backed steps — agent.act / agent.assert not replayed from the cache — of every run
# written since then (the environment lock makes those runs this issue's).
cmd_budget() { # <claim-iso>
  local since="${1:-}" wall cap se el f m n=0 steps=0 k
  wall="$(reg max_wallclock_min_per_issue)"; case "$wall" in (''|*[!0-9]*) wall=150;; esac
  cap="$(reg max_model_steps_per_issue)"; case "$cap" in (''|*[!0-9]*) cap=400;; esac
  se="$(date -u -d "$since" +%s 2>/dev/null || date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$since" +%s 2>/dev/null)"
  [ -n "$se" ] || { echo "suite: budget needs the claim time as ISO UTC, got '$since'" >&2; exit 2; }
  el=$(( ($(date -u +%s) - se) / 60 ))
  while IFS= read -r f; do
    m="$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f" 2>/dev/null)"; [ "${m:-0}" -ge "$se" ] || continue
    k="$(jq '[.run.results[]?.attempts[]? | .. | objects | (.api? // "") as $a
              | select(($a == "agent.act" or $a == "agent.assert") and .cache.mode? != "self-finalized")] | length' "$f" 2>/dev/null)"
    n=$((n+1)); steps=$((steps + ${k:-0}))
  done < <(find "$SUITE/.e2e/runs" -mindepth 2 -maxdepth 2 -name report.json 2>/dev/null)
  jq -nc --arg s "$since" --argjson el "$el" --argjson w "$wall" --argjson n "$n" --argjson k "$steps" --argjson c "$cap" \
    '{since:$s, elapsed_min:$el, max_wallclock_min:$w, runs:$n, model_steps:$k, max_model_steps:$c,
      exceeded: ([if $el > $w then "wallclock" else empty end, if $k > $c then "model_steps" else empty end])}'
}


# ------------------------------------------------------------------ one step at a time (docs/stepping-through.md)
STEPD="$SUITE/.e2e/step"
# A person's work on the product needs the live browser — they see it in the Browser Panel — and the
# environment held by `operator` (env.sh hold), so no scheduled run installs or resets under their hands.
hand_ready() {
  local held _
  [ -f "$WORK/env/LOCK" ] && read -r held _ < "$WORK/env/LOCK"
  [ "${held:-}" = operator ] || die "the environment is not held for a person — first: env.sh hold operator <minutes>"
  [ -n "$(live_cdp 2>/dev/null)" ] || die "this needs the live browser, and $(live_cdp 2>&1 >/dev/null | head -1 | sed 's/ — running headless//')"
}
step_minutes() { local m="${1:-60}"; case "$m" in (''|*[!0-9]*) m=60;; esac; [ "$m" -ge 5 ] || m=5; [ "$m" -le 120 ] || m=120; echo "$m"; }
# One run one step at a time, or one product in a person's hands, at once: both read the same commands
# ($STEPD/cmd) and write the same state. A state not ended whose process lives is busy.
step_busy() {
  local f="$STEPD/state.json" st pid
  [ -f "$f" ] || return 0
  st="$(jq -r '.status // empty' "$f" 2>/dev/null)"; pid="$(jq -r '.pid // empty' "$f" 2>/dev/null)"
  [ "$st" != ended ] && [ -n "$pid" ] && case "$pid" in (*[!0-9]*) false;; esac && kill -0 "$pid" 2>/dev/null \
    && die "$(jq -r '"a \(if .kind == "hand" then "person has the product" else "test runs one step at a time" end) already (\(.label // "-"), since \(.since // "-"))"' "$f") — suite.sh go stop ends it"
  return 0
}
# work/env/TOUCHED: a person had the product by hand; the next env.sh up resets first.
touched() { mkdir -p "$WORK/env" && printf '%s %s %s\n' "$(now)" "$1" "$2" > "$WORK/env/TOUCHED"; }

cmd_step() { # <label> <file> [--title <t>] [--to <k>] [--minutes <m>]
  local label="${1:?label}" file="${2:?tests/<file>.e2e.ts}" title="" to=1 min=60; shift 2
  while [ $# -gt 0 ]; do case "$1" in
    (--title) title="${2:?title}"; shift 2;;
    (--to) to="${2:?k}"; shift 2;;
    (--minutes) min="${2:?minutes}"; shift 2;;
    (*) die "step: unknown argument $1";;
  esac; done
  case "$label" in (*[!A-Za-z0-9._-]*) die "label must be [A-Za-z0-9._-]";; esac
  case "$file" in (tests/*.e2e.ts) ;; (*) die "step: a test file of the suite, tests/<name>.e2e.ts";; esac
  case "$file" in (*..*|*[!A-Za-z0-9._/-]*) die "step: no such test file $file";; esac
  case "$to" in (''|*[!0-9]*) die "step: --to takes a step number";; esac
  [ -f "$SUITE/$file" ] || die "step: no such test file $file"
  node "$SCRIPT_DIR/step.mjs" steps "$SUITE/$file" ${title:+"$title"} >/dev/null \
    || { [ -n "$title" ] && die "step: $file has no test titled “$title”"; die "step: $file has more than one test — name one with --title"; }
  hand_ready; step_busy; prepare_run; min="$(step_minutes "$min")"
  local cdp grep=(); cdp="$(live_cdp)"
  [ -n "$title" ] && grep=(--grep "$(printf '%s' "$title" | sed 's/[][\.*^$+?(){}|/]/\\&/g')")
  touched step "$file"
  logev info suite_step "$label $file${title:+ › $title} from step $to, $min min"
  (
    cd "$SUITE" || exit 1
    export E2E_CDP_ENDPOINT="$cdp" QI_STEP_TIMEOUT_MS=$((min * 60000)) QI_STRICT=0
    run_env "$label"
    node "$SCRIPT_DIR/step.mjs" run --dir "$STEPD" --suite "$SUITE" --file "$file" ${title:+--title "$title"} --to "$to" --label "$label" \
      -- "$file" "${grep[@]}" --config qi.config.ts --workers 1 --retries 0 --trace off --video off \
      --output ".e2e/runs/$label" --reporter list >"$STEPD.log" 2>&1
  )
  local rc=$?
  node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/.e2e/live" 2>/dev/null || true
  [ -d "$SUITE/.e2e/runs/$label" ] && node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/.e2e/runs/$label" 2>/dev/null
  logev info suite_step_end "$label exit=$rc"
  cmd_where
}

cmd_hand() { # <label> [--role <r>] [--path </p>] [--minutes <m>]
  local label="${1:?label}" role=owner path=/ min=60; shift
  while [ $# -gt 0 ]; do case "$1" in
    (--role) role="${2:?role}"; shift 2;;
    (--path) path="${2:?path}"; shift 2;;
    (--minutes) min="${2:?minutes}"; shift 2;;
    (*) die "hand: unknown argument $1";;
  esac; done
  case "$label" in (*[!A-Za-z0-9._-]*) die "label must be [A-Za-z0-9._-]";; esac
  case "$role" in (owner|member|viewer|outsider) ;; (*) die "hand: a role is owner, member, viewer or outsider";; esac
  provided_roles "$CRED" 2>/dev/null | jq -e --arg r "$role" 'index($r) != null' >/dev/null 2>&1 \
    || die "hand: the profile provides no $role account"
  case "$path" in (/*) ;; (*) die "hand: a page of the product, as a path: /…";; esac
  case "$path" in (//*|*[!A-Za-z0-9_./:?=\&%#~+-]*) die "hand: no such page $path";; esac
  hand_ready; step_busy; prepare_run; min="$(step_minutes "$min")"
  local cdp until e; cdp="$(live_cdp)"
  e=$(( $(date -u +%s) + min * 60 )); until="$(date -u -d "@$e" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -r "$e" +%Y-%m-%dT%H:%M:%SZ)"
  mkdir -p "$STEPD"; rm -f "$STEPD/cmd"
  hand_state() { jq -nc --arg l "$label" --arg r "$role" --arg p "$path" --arg s "$1" --arg since "$2" --arg u "$until" --argjson pid $$ --argjson ended "${3:-null}" \
    '{seq: (now | floor), kind: "hand", label: $l, role: $r, path: $p, status: $s, since: $since, until: $u, pid: $pid, ended: $ended}' > "$STEPD/state.json.tmp" \
    && mv -f "$STEPD/state.json.tmp" "$STEPD/state.json"; }
  local since; since="$(now)"
  hand_state running "$since"
  touched hand "$role $path"
  logev info suite_hand "$label $role $path, $min min"
  (
    cd "$SUITE" || exit 1
    export E2E_CDP_ENDPOINT="$cdp" QI_STEP_TIMEOUT_MS=$((min * 60000)) QI_HAND=1 QI_HAND_ROLE="$role" QI_HAND_PATH="$path" QI_HAND_BACK="$STEPD/cmd"
    run_env "$label"
    npx e2e run qi/hand.e2e.ts --config qi.config.ts --workers 1 --retries 0 --trace off --video off \
      --output ".e2e/runs/$label" --reporter list >"$STEPD.log" 2>&1
  )
  local rc=$?
  rm -f "$STEPD/cmd"
  hand_state ended "$since" "$(jq -nc --argjson c "$rc" '{status: (if $c == 0 then "given back" else "failed" end), code: $c}')"
  node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/.e2e/live" 2>/dev/null || true
  [ -d "$SUITE/.e2e/runs/$label" ] && node "$SCRIPT_DIR/lib/secrets.mjs" mask "$CRED" "$SUITE/.e2e/runs/$label" 2>/dev/null
  logev info suite_hand_end "$label exit=$rc"
  cmd_where
}

# Where the run one step at a time is: {kind, status, at, step, steps, ended, …} (exit 1: none ever ran).
cmd_where() {
  local f="$STEPD/state.json"
  [ -f "$f" ] || { echo "suite: nothing runs one step at a time" >&2; return 1; }
  jq -c '{kind, label, file, title, role, path, status, at, until, since, ended, error,
          step: (if .at then (.steps // [])[.at - 1] else null end), steps: ((.steps // []) | length)}
         | with_entries(select(.value != null))' "$f"
}
# go <command>: one command, then the next stop or the end (at most 540 s, under the tool's limit).
cmd_go() {
  local cmd="$*" f="$STEPD/state.json" seq0 st end
  [ -f "$f" ] || die "nothing runs one step at a time"
  st="$(jq -r .status "$f")"; [ "$st" = ended ] && { cmd_where; die "it ended already"; }
  if [ "$(jq -r .kind "$f")" = hand ]; then
    [ "$cmd" = stop ] || die "the product is in a person's hands: go stop gives it back"
    printf 'stop\n' > "$STEPD/cmd"
  else
    node "$SCRIPT_DIR/step.mjs" send "$STEPD" "$cmd" || exit 2
  fi
  seq0="$(jq -r .seq "$f")"; end=$(( $(date -u +%s) + 540 ))
  while :; do
    st="$(jq -r 'select(.seq != '"$seq0"') | .status' "$f" 2>/dev/null)"
    case "$st" in (paused|ended) cmd_where; return 0;; esac
    [ "$(date -u +%s)" -lt "$end" ] || { cmd_where; echo "suite: still running — suite.sh where says where it is" >&2; return 3; }
    sleep 1
  done
}

case "${1:-}" in
  init)    cmd_init ;;
  run)     shift; cmd_run_tracked "$@" ;;
  wait)    [ -n "${2:-}" ] || { echo "usage: $0 wait <label> [<seconds>]" >&2; exit 2; }; cmd_wait "$2" "${3:-}" ;;
  summary) cmd_summary "${2:-}" ;;
  roles)   cmd_roles ;;
  budget)  cmd_budget "${2:-}" ;;
  step)    shift; [ $# -ge 2 ] || { echo "usage: $0 step <label> <tests/file.e2e.ts> [--title <t>] [--to <k>] [--minutes <m>]" >&2; exit 2; }; cmd_step_tracked step "$@" ;;
  hand)    shift; [ $# -ge 1 ] || { echo "usage: $0 hand <label> [--role <r>] [--path </p>] [--minutes <m>]" >&2; exit 2; }; cmd_step_tracked hand "$@" ;;
  go)      shift; case "$*" in (next|on|stop|to\ [1-9]*) cmd_go "$@" ;; (*) echo "usage: $0 go next|to <k>|on|stop" >&2; exit 2;; esac ;;
  where)   cmd_where ;;
  *) echo "usage: $0 init | run <label> [--evidence full|failures] [--strict] [e2e run args…] | wait <label> [<seconds>] | summary <label> | roles | budget <claim-iso> | step <label> <file> [--title <t>] [--to <k>] [--minutes <m>] | hand <label> [--role <r>] [--path </p>] [--minutes <m>] | go next|to <k>|on|stop | where" >&2; exit 2 ;;
esac
