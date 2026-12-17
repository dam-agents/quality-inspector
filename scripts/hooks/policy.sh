#!/usr/bin/env bash
# policy.sh — Claude Code PreToolUse hook: the harness half of the trust boundary
# (docs/black-box.md → Enforcement layers). Registered by scripts/hooks/install.sh.
#
# Contract: one tool-call JSON on stdin ({session_id, cwd, tool_name, tool_input, …}).
# Exit 0 = no objection (the normal permission flow continues); exit 2 = blocked, the one
# stderr line goes to the model. Any other exit would be a NON-blocking error, so every
# path below ends in 0 or 2. Pure bash + jq, no network, no model. Fails closed: no jq or
# unparsable input → deny. It matches command TEXT — it stops mistakes and injected
# instructions; the egress rules stay the boundary against a deliberate bypass.
#
# The agent reaches GitHub only through scripts/github.sh, which requests the target's issues
# endpoints alone; the kit's egress allows nothing else there (docs/black-box.md → GitHub).
# "scheduled" = a session whose transcript holds, in a prompt and not in a tool's output, the
# Precheck's frame `<qi-scheduled-run>` (a scheduled run) or a channel frame — the platform's
# Slack frame `<how-to-respond>`, or its frame of a shared dashboard viewer's button (a
# channel turn) — or whose transcript cannot be read (lib/channel.sh; docs/persistence.md →
# Scheduled or direct session). No clock decides it. Every
# rule id below has a deny fixture in scripts/tests/policy-fixtures.jsonl; the validator
# fails without one.
#
#   rule             tools                 denies
#   github           Bash WebFetch WebSearch  any road to GitHub but scripts/github.sh: every `gh` command;
#                                          git clone|pull|push|ls-remote|submodule|archive --remote, a remote
#                                          other than get-url/-v, and a fetch other than `git fetch origin` in
#                                          a direct session (Kit Update); a URL, or with a fetch tool a bare
#                                          name, of a GitHub host (github.com, *.github.com,
#                                          *.githubusercontent.com, the target's host); a command setting
#                                          QI_TARGET_REPO (the target comes from work/CONFIG.md alone)
#   profile-url      Bash WebFetch WebSearch  a URL under the profile's boundary.urls
#   source-map       Bash WebFetch Read Glob Grep  a *.map URL; a *.map file under work/ or /tmp/quality-inspector-*
#   product-package  Bash Read Glob Grep   node_modules/<entry> for each profile boundary.packages entry
#   chart-template   Bash Read Glob Grep   templates/ under work/env/, anything under /tmp/quality-inspector-chart-*,
#                                          helm pull|fetch|template|get manifest|get all|get hooks|show values|
#                                          show all, helm get values -a|--all, helm install|upgrade --dry-run
#   git-clean        Bash                  git clean, anywhere
#   container-fs     Bash                  kubectl (k3s too) exec|cp|debug|attach, ctr, crictl,
#                                          docker|podman|nerdctl exec|cp|export|save|run|create
#   write-outside    Write Edit MultiEdit NotebookEdit  a path outside work/ and /tmp/quality-inspector-* —
#                                          the live definition included: a change to it is a patch
#                                          (docs/self-modification.md §8)
#   run-mode         Write Edit …          work/env/RUN_MODE.d/ and its files, the old work/env/RUN_MODE
#                                          (only `precheck.sh slack <n>` writes a marker)
#   scheduled-def    Write Edit … (sched.) work/CONFIG.md, work/OPERATOR.md (the operator's standing preferences),
#                                          work/FOCUS.md, work/design/DISMISSED.md, work/design/CATEGORIES.md,
#                                          work/PROBLEMS.md and work/PROBLEMS-history.jsonl (scripts/problems.mjs, the
#                                          dashboard server: a dashboard problem dismissed or reopened),
#                                          work/findings/DISMISSED.md (the dashboard server: a module finding dismissed)
#                                          (docs/modules.md), work/FOUND.md (skills/create-issue), work/RISKS.md
#                                          work/KNOWLEDGE.md (scripts/knowledge.mjs)
#                                          and work/benchmark/cases.json (scripts/risks.mjs, scripts/escapes.mjs),
#                                          work/dashboard/PEOPLE.md and jobs.jsonl (the dashboard server, dashboard/jobs.mjs),
#                                          work/TEST-NAMES.md (the dashboard server: a test renamed)
#   scheduled-git    Bash (scheduled)      git commit
#   policy-tamper    Bash (scheduled)      any command naming RUN_MODE (the Slack marker), scripts/hooks/ or .claude/settings
#   channel-write    Bash (channel turn)   a command naming github.sh, comment or unlabel in any spelling
#                                          bash reads literally (quotes, escapes, $"…", globs, braces,
#                                          heredoc bodies) — unless it is one plain `github.sh <sub> <args>`
#                                          (a read: whoami|check|list|issues-all|issue|comments — a
#                                          scenario's sources, docs/acceptance-criteria.md)
#                                          (`comment|unlabel`: the delivery of a Slack-ordered "test #N",
#                                          docs/slack.md: <n> written out, while RUN_MODE.d/<session> is
#                                          `slack <ISO> - <n> <session>` (precheck.sh slack <n>; <session>
#                                          this one) and the work/QA.md row of <n> is report_pending)
#                                          or one plain read-only grep|rg|cat|head|tail|wc|ls|git log…
#                    Write Edit … (channel turn)  content naming github.sh
#   module-set       Bash (scheduled)      a command naming modules.sh, CLAUDE_CODE_SESSION_ID or CLAUDE_CONFIG_DIR
#                                          in any spelling bash reads literally, $'…' decoded, a glob
#                                          of `*` alone left out (mod_names) — unless
#                                          it is one plain `[bash] "$HOME/scripts/modules.sh"
#                                          status|due|ran|focus-done|check|value|schedules <args>` or one plain
#                                          read-only command, either ending in `2>&1|2>/dev/null` and pipes
#                                          into jq|head|tail|grep|egrep|fgrep|wc, `$HOME/` read as the home
#                                          path (RE_MOD_TAIL): the modules' settings, the focus queue and
#                                          dismissals are the operator's word (docs/modules.md → Control);
#                                          the script refuses them outside the direct session itself, and
#                                          the session variables it judges that by are never set by hand
#   dashboard-api    Bash (scheduled)      a command whose text, its quoting gone (dash_names), names the dashboard
#                                          server on loopback (an address with :5555), QI_DASHBOARD_PORT or its dev
#                                          harness: the server writes the operator's actions for the relay's `owner` alone
#   issue-create     Bash (scheduled)      a command whose text, its quotes, escapes and $'…' read as bash reads
#                                          them (issue_names), holds create-issue: opening an issue
#                                          (scripts/github.sh create-issue) is the operator's word in the direct
#                                          session (skills/create-issue); github.sh refuses it there itself
#   backup-override  Bash                  a command naming QI_WORK_BACKUP_ (the offline tests' remote and clone
#                                          overrides): the backup's destination is work_repo alone
#   backup-direct    Bash (scheduled)      scripts/work-backup.sh — there the Stop hook alone backs up
#                                          (docs/persistence.md → Backup & restore)
#   platform-schedule  the platform's create_schedule, schedule_once, toggle_schedule, delete_schedule
#                    (scheduled)           every call: a schedule's prompt starts a session with no frame,
#                                          which is direct — unless it is the handoff: schedule_once with
#                                          name `qi-handoff`, at most inSession `fresh`, no other key, and a
#                                          task of the line `<qi-handoff>` and then, as they are, the words of
#                                          the newest prompt when the operator wrote it, in a scheduled run
#                                          and not a channel turn (lib/channel.sh → transcript_operator_words);
#                                          or, in a channel turn, of the line `<qi-viewer-handoff>` and then
#                                          the dashboard job's ping (`do dashboard job J-<n>`) a shared person's
#                                          newest prompt holds (transcript_viewer_command; docs/persistence.md → Handoff);
#                                          or, in a scheduled run and not a channel turn, of the line
#                                          `<qi-job-handoff>` and then `do dashboard job J-<n>` of a job
#                                          work/dashboard/jobs.jsonl holds as still queued (its ping was lost:
#                                          docs/persistence.md → A job that waits)
#
# Every denial logs one `policy_denied` event (scripts/log.sh): `tool=<name> rule=<id>`
# plus `at=<host/path or file>` — never a full command or a query string.

set -u
export LC_ALL=C
# A crash would exit 1, which Claude Code treats as "proceed" — turn it into a denial.
trap 'rc=$?; case $rc in (0|2) ;; (*) echo "policy: denied (hook-error): the policy hook failed (exit $rc)" >&2; exit 2;; esac' EXIT

DEF_ROOT="$(cd "${BASH_SOURCE[0]%/*}/../.." 2>/dev/null && pwd)"
SCRIPT_DIR="$DEF_ROOT/scripts"
HOME_DIR="${HOME:-/home/agent}"
WORK="${WORK_DIR:-$HOME_DIR/work}"
CONFIG="$WORK/CONFIG.md"
TOOL="?"; SESSION=""

deny() { # <rule> <where> <reason>
  printf 'policy: denied (%s): %s — docs/black-box.md → Enforcement layers\n' "$1" "$3" >&2
  local at="${2%%[?#]*}"; at="${at//[[:space:]]/}"
  ( export LOG_RUN_ID="${LOG_RUN_ID:-$SESSION}"   # masked before the cut: a cut token escapes log.sh's patterns
    . "$SCRIPT_DIR/log.sh" && at="$(_log_mask "$at")" && logev warn policy_denied "tool=$TOOL rule=$1${at:+ at=${at:0:200}}" ) >/dev/null 2>&1
  exit 2
}

command -v jq >/dev/null 2>&1 || { echo "policy: denied (no-jq): the policy hook needs jq" >&2; exit 2; }
VARS="$(jq -r '
  def s: if . == null then "" elif type == "string" then . else tostring end | @sh;
  "TOOL=\(.tool_name | s) SESSION=\(.session_id | s) CWD=\(.cwd | s)",
  "CMD=\(.tool_input.command | s) FPATH=\((.tool_input.file_path // .tool_input.notebook_path) | s)",
  "GPATH=\(.tool_input.path | s) GPAT=\(.tool_input.pattern | s) GGLOB=\(.tool_input.glob | s)",
  "URL=\(.tool_input.url | s) QUERY=\(((.tool_input.query // "") + " " + ((.tool_input.allowed_domains // []) | join(" "))) | s)",
  "TRANSCRIPT=\(.transcript_path | s) TINPUT=\(.tool_input | tojson | s)",
  "CONTENT=\([.tool_input.content, .tool_input.new_string, .tool_input.new_source,
    (.tool_input.edits // [] | map(.new_string) | join("\n"))] | map(select(. != null)) | join("\n") | s)"' 2>/dev/null)" \
  || deny bad-input "" "the tool call could not be parsed"
eval "$VARS"
[ -n "$CWD" ] || CWD="$PWD"

. "$SCRIPT_DIR/lib/config.sh" 2>/dev/null || deny bad-install "" "scripts/lib/config.sh is missing"
. "$SCRIPT_DIR/lib/profile.sh" 2>/dev/null || deny bad-install "" "scripts/lib/profile.sh is missing"
. "$SCRIPT_DIR/lib/channel.sh" 2>/dev/null || deny bad-install "" "scripts/lib/channel.sh is missing"

# ------------------------------------------------------------------ context ----
# Host, owner and repository names compare case-insensitively (nocasematch is switched on
# for every check except the write allowlist, where it would only widen what is allowed).
TARGET="${QI_TARGET_REPO:-$(cfg target_repo)}"; GH_HOST=github.com; T="$TARGET"
slashes="${TARGET//[^\/]/}"
if [ "${#slashes}" = 2 ]; then GH_HOST="${TARGET%%/*}"; T="${TARGET#*/}"; fi

PROFILE_LOADED=0; P_URLS=""; P_PKGS=""
load_profile() { # lazily: only a rule that needs the profile's boundary reads it
  [ "$PROFILE_LOADED" = 1 ] && return 0; PROFILE_LOADED=1
  local pd out; pd="$(profile_dir 2>/dev/null)" || return 0
  out="$(jq -r '(.boundary.urls // [] | map("u " + .)[]), (.boundary.packages // [] | map("p " + .)[])' "$pd/profile.json" 2>/dev/null)"
  P_URLS="$(printf '%s\n' "$out" | sed -n "s|^u ||p" | sed "s|{repo}|$T|g")"
  P_PKGS="$(printf '%s\n' "$out" | sed -n 's|^p ||p')"
}

CHAN=""
channel_turn() { # lib/channel.sh → transcript_is_channel, once per call
  [ -n "$CHAN" ] && { [ "$CHAN" = 1 ]; return; }
  CHAN=0
  transcript_is_channel "$TRANSCRIPT" && CHAN=1
  [ "$CHAN" = 1 ]
}
# slack_test_issue <n>: the issue a Slack-ordered "test #N" delivers to — this session's marker
# work/env/RUN_MODE.d/<session> is `slack <ISO> <schedule> <n> <session>`, its session this one,
# and work/QA.md's row of <n> is report_pending.
slack_test_issue() {
  case "$SESSION" in (''|*[!A-Za-z0-9_-]*) return 1;; esac
  local f="$WORK/env/RUN_MODE.d/$SESSION" kind="" iso="" sid="" num="" sess=""
  read -r kind iso sid num sess _ < "$f" 2>/dev/null
  [ "$kind" = slack ] && [ -n "$num" ] && [ "$num" = "$1" ] || return 1
  [ -n "$SESSION" ] && [ "$sess" = "$SESSION" ] || return 1
  awk -F'|' -v n="$1" '{i=$2; s=$7; gsub(/[ \t]/, "", i); gsub(/[ \t]/, "", s)} i == n && s == "report_pending" {f=1} END {exit !f}' \
    "$WORK/QA.md" 2>/dev/null
}
SCHED=""
scheduled() { # a scheduled run (lib/channel.sh → transcript_is_scheduled), a channel turn
  # (above), or a session whose transcript cannot be read — that fails closed
  [ -n "$SCHED" ] && { [ "$SCHED" = 1 ]; return; }
  SCHED=1
  [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ] && [ -r "$TRANSCRIPT" ] \
    && ! transcript_is_scheduled "$TRANSCRIPT" && ! channel_turn && SCHED=0
  [ "$SCHED" = 1 ]
}

# Lexical normalization into $N: ~, relative to cwd, . and .. collapsed (no symlinks).
norm() {
  local p="$1" seg; local -a st=()
  case "$p" in ("~") p="$HOME_DIR";; ("~/"*) p="$HOME_DIR/${p#\~/}";; esac
  case "$p" in (/*) ;; (*) p="$CWD/$p";; esac
  local IFS=/; set -f
  for seg in $p; do
    case "$seg" in (''|.) ;; (..) [ ${#st[@]} -gt 0 ] && unset "st[$(( ${#st[@]} - 1 ))]";; (*) st[${#st[@]}]="$seg";; esac
  done; set +f
  N=""; for seg in ${st[@]+"${st[@]}"}; do N="$N/$seg"; done
  N="${N:-/}"
}
norm "$WORK"; WORK="$N"
under() { case "$1" in ("$2"|"$2"/*) return 0;; esac; return 1; }
in_tmp_qi() { case "$1" in (/tmp/quality-inspector-*|/private/tmp/quality-inspector-*) return 0;; esac; return 1; }

# ------------------------------------------------------------- path rules ----
check_read_path() { # <normalized path or path/glob>
  local p="$1" e
  case "$p" in (*/node_modules/*)
    load_profile
    for e in $P_PKGS; do
      case "$p" in (*/node_modules/"$e"|*/node_modules/"$e"/*) deny product-package "$p" "files of the product's installed packages are off limits";; esac
    done;; esac
  if under "$p" "$WORK/env"; then case "$p" in (*/templates|*/templates/*) deny chart-template "$p" "deployment templates are off limits";; esac; fi
  case "$p" in (/tmp/quality-inspector-chart-*|/private/tmp/quality-inspector-chart-*) deny chart-template "$p" "the pulled chart is off limits";; esac
  if under "$p" "$WORK" || in_tmp_qi "$p"; then
    case "$p" in (*.map) deny source-map "$p" "source maps are off limits";; esac
  fi
  return 0
}

# --------------------------------------------------------------- URL rules ----
# A GitHub host: github.com and its subdomains, githubusercontent.com and its subdomains,
# and the target's own host (GitHub Enterprise).
is_github_host() { # <host>
  case "$1" in (github.com|*.github.com|githubusercontent.com|*.githubusercontent.com|"$GH_HOST"|*."$GH_HOST") return 0;; esac
  return 1
}
GH_DENY="the agent never reaches GitHub itself — the target's issues come through scripts/github.sh"
check_url() { # <host> <path> <url without scheme>
  local h="$1" p="$2" u
  h="${h##*@}"; h="${h%%:*}"
  is_github_host "$h" && deny github "$h${p%%[?#]*}" "$GH_DENY"
  case "${p%%[?#]*}" in (*.map) deny source-map "$h${p%%[?#]*}" "source maps are off limits";; esac
  load_profile
  for u in $P_URLS; do
    case "$3" in ("${u#*://}"*) deny profile-url "$h${p%%[?#]*}" "the profile lists this URL as off limits";; esac
  done
  return 0
}
# All URLs in a text: scheme URLs, plus — with <bare> — bare and scp-style mentions of the
# GitHub hosts.
RE_URL='(https?|git|ssh)://([^/[:space:]"'"'"'<>`)]+)(/[^[:space:]"'"'"'<>`)]*)?'
GH_HOSTS='([a-z0-9-]+\.)*(github\.com|githubusercontent\.com)'
[ "$GH_HOST" = github.com ] || GH_HOSTS="$GH_HOSTS|${GH_HOST//./\\.}"
RE_BARE='(^|[^a-z0-9.-])('"$GH_HOSTS"')([:/][^[:space:]"'"'"'<>`)]*|[[:space:]"'"'"']|$)'
check_urls() { # <text> [bare]
  local s="$1" m
  while [[ "$s" =~ $RE_URL ]]; do
    m="${BASH_REMATCH[0]}"; s="${s#*"$m"}"
    check_url "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${m#*://}"
  done
  [ -n "${2:-}" ] && [[ "$1" =~ $RE_BARE ]] && deny github "${BASH_REMATCH[2]}" "$GH_DENY"
  return 0
}

# -------------------------------------------------------------- Bash rules ----
# The command is cut into simple commands at ; & | ( ) and newlines; each one's leading
# wrappers (sudo, env, xargs, VAR=value, bash -c "…", a /path/ prefix) are dropped and its
# words inspected. Word loops and short regexes only — no backtracking on the hot path.
RE_ENV_TPL='(^|[^a-z0-9_-])env/([^[:space:]"'"'"']*/)?templates([/[:space:]"'"'"']|$)'
RE_MAP='[a-z0-9_*-]\.map([[:space:]"'"'"'?#;|&)]|$)'
FETCHES=0
unq() { U="${1#[\"\']}"; U="${U%[\"\']}"; }

# `git fetch` from word <k> on (check_simple's w and n) names the remote origin alone — its
# first operand, or none — with no URL, no other remote and no upload-pack of its own: the
# platform's seed and Kit Update fetch this definition so (docs/persistence.md).
fetch_origin() { # <k>
  local j="$1" pos=0
  while [ "$j" -lt "$n" ]; do
    unq "${w[$j]}"
    case "$U" in
      (--all|--multiple|--upload-pack*|--recurse-submodules*|-u) return 1;;
      (-*) ;;
      (*://*|*@*|*:*/*) return 1;;
      (*) [ "$pos" = 0 ] && [ "$U" != origin ] && return 1; pos=$((pos+1));;
    esac
    j=$((j+1))
  done
  return 0
}

check_simple() { # <one simple command>
  local -a w; local i=0 n cmd sub x rest=" "
  read -r -a w <<<"$1" || true
  n=${#w[@]}
  while [ "$i" -lt "$n" ]; do
    unq "${w[$i]}"
    case "$U" in
      (sudo|env|xargs|exec|nohup|time|command|builtin|then|do|else|if|while|until|'!'|'$'|'{'|'}'|-*|[A-Za-z_]*=*) i=$((i+1));;
      (bash|sh|zsh|dash) unq "${w[$((i+1))]:-}"; case "$U" in (-c|-lc|-ec|-xc) i=$((i+2));; (*) break;; esac;;
      (*) break;;
    esac
  done
  [ "$i" -lt "$n" ] || return 0
  unq "${w[$i]}"; cmd="${U##*/}"; i=$((i+1))
  if [ "$cmd" = k3s ]; then unq "${w[$i]:-}"; cmd="$U"; i=$((i+1)); fi
  for x in ${w[@]+"${w[@]:$i}"}; do unq "$x"; rest="$rest$U "; done
  case "$cmd" in
    (gh) deny github "gh" "$GH_DENY";;
    (git)
      FETCHES=1
      while [ "$i" -lt "$n" ]; do unq "${w[$i]}"
        case "$U" in (-C|-c|--git-dir|--work-tree|--namespace) i=$((i+2));; (-*) i=$((i+1));; (*) break;; esac
      done
      unq "${w[$i]:-}"; sub="$U"; unq "${w[$((i+1))]:-}"
      [ "$sub" = clean ] && deny git-clean "" "git clean is never run (it would wipe \$HOME)"
      case "$sub" in
        (fetch) { fetch_origin "$((i+1))" && ! scheduled; } \
                  || deny github "git fetch" "only \`git fetch origin\` of this definition, in a direct session (Kit Update)";;
        (clone|pull|push|ls-remote|submodule|request-pull) deny github "git $sub" "$GH_DENY";;
        (remote) case "$U" in (''|-v|--verbose|get-url) ;; (*) deny github "git remote" "$GH_DENY";; esac;;
        (archive) case "$rest" in (*" --remote"*) deny github "git archive" "$GH_DENY";; esac;;
        (commit) scheduled && deny scheduled-git "" "a scheduled run never commits";;
      esac;;
    (kubectl)
      case "$rest" in (*" exec "*|*" cp "*|*" debug "*|*" attach "*) deny container-fs "" "container filesystems are off limits; use the profile's read-only diagnosis";; esac;;
    (ctr|crictl) deny container-fs "" "image filesystems are off limits";;
    (docker|podman|nerdctl)
      case "$rest" in (*" exec "*|*" cp "*|*" export "*|*" save "*|*" run "*|*" create "*) deny container-fs "" "container and image filesystems are off limits";; esac;;
    (helm)
      case "$rest" in (*" pull "*|*" fetch "*|*" template "*|*" get manifest "*|*" get all "*|*" get hooks "*|*" show values "*|*" show all "*) deny chart-template "" "chart templates and default values are off limits";; esac
      # the computed values hold the chart's defaults; a dry run prints the rendered templates
      case "$rest" in (*" get values"*" -a "*|*" get values"*" --all"*|*" install"*" --dry-run"*|*" upgrade"*" --dry-run"*|*" --dry-run"*" install"*|*" --dry-run"*" upgrade"*)
        deny chart-template "" "chart templates and default values are off limits";; esac;;
    (curl|wget|http|https|xh|aria2c|lynx|w3m|node|python|python3|perl|ruby|php|deno|bun) FETCHES=1;;
  esac
  return 0
}

# channel-write — in a channel turn a closed set, not a parse of the shell's syntax. Every
# command that names github.sh, `comment` or `unlabel` (chan_names) is refused unless the
# whole command is one of two plain shapes; "plain" = one line, no shell operator,
# expansion, escape or redirection but a trailing `2>&1`, so no spelling bash accepts adds
# a second command, a copy or a hidden subcommand:
#   GH_PLAIN  `[bash] "$HOME/scripts/github.sh" <subcommand> <args>` (${HOME}, ~ or /home/agent
#             for $HOME); `comment|unlabel` names <n> written out and passes slack_test_issue
#   RO_PLAIN  grep|egrep|fgrep|rg|cat|head|tail|wc|ls|git log|grep|show|diff, with no option that
#             runs a program or writes a file — rg --pre, --hostname-bin; git -O in any short-option
#             cluster (-3O), --open-files-in-pager,
#             --output, as any prefix git accepts — read with the quotes dropped
# Out of reach of text: a name joined at run time (a variable, a substitution, arithmetic) or a
# program that builds one — the limit docs/slack.md states.
RE_CH_W='([^][:space:];&|<>(){}$`!\\"'"'"'*?]|"[^"$`\\]*"|'"'"'[^'"'"']*'"'"')+'
RE_CH_RW='([^][:space:];&|<>(){}$`!\\"'"'"']|"[^"$`\\]*"|'"'"'[^'"'"']*'"'"')+'
RE_GH_PLAIN='^[ 	]*(bash[ 	]+)?("?(\$HOME|\$\{HOME\}|/home/agent)/scripts/github\.sh"?|~/scripts/github\.sh)[ 	]+(whoami|check|list|issues-all|issue|comments|comment|unlabel)(([ 	]+'"$RE_CH_W"')*)([ 	]+2>&1)?[ 	]*$'
RE_RO_CMD='^[ 	]*(grep|egrep|fgrep|rg|cat|head|tail|wc|ls|git[ 	]+(log|grep|show|diff))([ 	]+'"$RE_CH_RW"')*'
RE_RO_PLAIN="$RE_RO_CMD"'[ 	]*$'
RE_RO_RUNS='[ 	](--pre|--hostname|--op|--ou|-[^- 	][^ 	]*O|-O)'
CHAN_WHY="a channel turn writes to GitHub only a Slack-ordered test's comment and retest label on its issue (docs/slack.md)"
# The words bash reads literally from $1 (line continuations joined, $"…" as "…", quotes and
# backslashes dropped, split on blanks, operators and `=`) name github.sh, comment(s) or
# unlabel — a glob or brace word that can expand to one, or any $'…', counts. Returns 0 when
# one does; with a second argument only github.sh counts.
glob_ere() { # <glob or brace word> → $ERE matching every word it can expand to; an
  # unbalanced [ ] { } stays literal, as in bash
  local w="$1" i ch d=0 br=0; ERE=""
  while [[ "$w" =~ \{[^{}]*\.\.[^{}]*\} ]]; do w="${w/"${BASH_REMATCH[0]}"/*}"; done
  for ((i = 0; i < ${#w}; i++)); do
    ch="${w:i:1}"
    case "$ch" in
      ('*') ERE="$ERE.*";; ('?') ERE="$ERE.";;
      ('[') case "${w:i+1}" in (*']'*) ERE="$ERE["; br=1;; (*) ERE="$ERE\\[";; esac;;
      (']') [ "$br" = 1 ] && { ERE="$ERE]"; br=0; } || ERE="$ERE\\]";;
      ('{') case "${w:i+1}" in (*'}'*) ERE="$ERE("; d=$((d+1));; (*) ERE="$ERE\\{";; esac;;
      ('}') [ "$d" -gt 0 ] && { ERE="$ERE)"; d=$((d-1)); } || ERE="$ERE\\}";;
      (',') [ "$d" -gt 0 ] && ERE="$ERE|" || ERE="$ERE,";;
      ([.^\$+\(\)\|]) ERE="$ERE\\$ch";; (*) ERE="$ERE$ch";;
    esac
  done
}
names_words() { # <text> <word>… — 0 when a word bash reads literally from <text>, or its
  # last path segment, is one of the words (a glob or brace word that can expand to one counts)
  local bsnl=$'\\\n' t="$1" w ch ws=(); shift
  case "$t" in (*"\$'"*) return 0;; esac # $'\143…' spells a name in escapes
  t="${t//"$bsnl"/}"; t="${t//\$\"/\"}"; t="${t//[\"\'\\]/}"
  read -ra ws <<<"$(printf '%s' "$t" | tr ';&|()<>`=\n\t' '           ')"
  for w in ${ws[@]+"${ws[@]}"}; do
    for ch in "$@"; do [ "$w" = "$ch" ] || [ "${w##*/}" = "$ch" ] && return 0; done
    case "$w" in (*[*?[{]*) ;; (*) continue;; esac
    if [ -n "$NW_STAR_FREE" ]; then # module-set: a last segment of `*` alone (or `{a..b}`), with an
      ch="${w##*/}"                  # optional extension, picks no one file among its siblings
      while [[ "$ch" =~ \{[^{}]*\.\.[^{}]*\} ]]; do ch="${ch/"${BASH_REMATCH[0]}"/*}"; done
      [[ "$ch" =~ ^\*+(\.[A-Za-z0-9]+)?$ ]] && continue
    fi
    for ch in "$@"; do
      glob_ere "${w##*/}"; [[ "$ch" =~ ^($ERE)$ ]]; [ $? = 1 ] || return 0
      glob_ere "$w"; [[ "$ch" =~ ^($ERE)$ ]]; [ $? = 1 ] || return 0
    done
  done
  return 1
}
chan_names() { # <text> [github-only]
  if [ -n "${2:-}" ]; then names_words "$1" github.sh; else names_words "$1" github.sh comment comments unlabel; fi
}
NW_STAR_FREE=""
# module-set — the same closed set for the testing modules in a scheduled or channel turn.
# Which commands it judges (mod_names) is narrower than chan_names, because it applies to
# every scheduled run: each $'…' span is read as bash decodes it, and also as a plain '…'
# span, and a glob word whose last segment is `*` alone with an optional extension does not
# count. Limit: such a word, or a name a run builds at run time, can still reach modules.sh;
# modules.sh itself then refuses set|focus|dismiss outside the direct session.
RE_ANSI_C='\$'"'"'(([^'"'"'\]|\\.)*)'"'"
ansi_c_decoded() { # <text> → $X: every $'…' span replaced by the text bash makes of it
  local t="$1" out="" d=""
  while [[ "$t" =~ $RE_ANSI_C ]]; do
    out="$out${t%%"${BASH_REMATCH[0]}"*}"
    # Safe: the span holds no unescaped quote, and $'…' expands nothing.
    eval "d=\$'${BASH_REMATCH[1]}'"
    out="$out$d"; t="${t#*"${BASH_REMATCH[0]}"}"
  done
  X="$out$t"
}
mod_names() { # <text> — 0 when it names modules.sh or a session variable direct_session reads
  local t="$1" dq="\$'" sq="'" r=1
  ansi_c_decoded "$t"; NW_STAR_FREE=1
  names_words "$X" modules.sh CLAUDE_CODE_SESSION_ID CLAUDE_CONFIG_DIR && r=0
  [ "$r" = 0 ] || { names_words "${t//"$dq"/$sq}" modules.sh CLAUDE_CODE_SESSION_ID CLAUDE_CONFIG_DIR && r=0; }
  NW_STAR_FREE=""
  return "$r"
}
# dashboard-api — the dashboard server in the text once bash's quoting is gone, as issue_names reads it:
# a loopback address with its port (127.0.0.1, localhost, [::1] or 0.0.0.0, then :5555), its port's
# variable (QI_DASHBOARD_PORT), or its dev harness. A product's own `/api/settings` on another host is no
# match. Limit: an address or port built at run time is out of reach of text; the server's own checks
# (the relay's caller headers) stay the first layer.
RE_DASH='(127\.0\.0\.1|localhost|\[::1\]|0\.0\.0\.0):5555([^0-9]|$)'
dash_names() { # <text>
  local bsnl=$'\\\n'
  ansi_c_decoded "$1"; X="${X//"$bsnl"/}"; X="${X//[\"\'\\]/}"
  [[ "$X" =~ $RE_DASH ]] && return 0
  case "$X" in (*QI_DASHBOARD_PORT*|*dashboard/dev/harness*) return 0;; esac
  return 1
}
# issue-create — the text `create-issue` once bash's quoting is gone: each $'…' span decoded,
# quotes, backslashes and line continuations dropped (create-"issue", cr\eate-issue). A glob or a
# name joined at run time is out of reach of text; github.sh then refuses outside the direct session.
issue_names() { # <text>
  local bsnl=$'\\\n'
  ansi_c_decoded "$1"; X="${X//"$bsnl"/}"; X="${X//[\"\'\\]/}"
  case "$X" in (*create-issue*) return 0;; esac
  return 1
}
# Its two shapes are wider than channel-write's: either may end in `2>&1` or
# `2>/dev/null` and pipe into read-only filters (RE_MOD_TAIL: jq|head|tail|grep|egrep|fgrep|wc,
# none of which writes a file or runs a program), and `$HOME/` or `${HOME}/` counts as the home
# path written out (mod_home) — the one expansion allowed. Anything else stays refused.
RE_MOD_TAIL='([ 	]+2>(&1|/dev/null))?([ 	]*\|[ 	]*(jq|head|tail|grep|egrep|fgrep|wc)([ 	]+'"$RE_CH_RW"')*)*[ 	]*$'
RE_MOD_PLAIN='^[ 	]*(bash[ 	]+)?("?/home/agent/scripts/modules\.sh"?|~/scripts/modules\.sh|scripts/modules\.sh)[ 	]+(status|due|ran|focus-done|check|value|schedules)(([ 	]+'"$RE_CH_W"')*)'"$RE_MOD_TAIL"
RE_MOD_RO="$RE_RO_CMD$RE_MOD_TAIL"
mod_home() { # <command> → $X: every `${HOME}/` and `$HOME/` written as /home/agent/ — with
  # nocasematch off, or `$home/` would count too
  local b='${HOME}/' p='$HOME/' h=/home/agent/
  X="${1//"$b"/$h}"; X="${X//"$p"/$h}"
}
check_module_cmd() { # <raw command> — it names modules.sh or a session variable (names_words)
  local c ok=0
  shopt -u nocasematch
  mod_home "$1"; c="$X"
  if [[ "$c" =~ $RE_MOD_PLAIN ]]; then ok=1
  elif [[ "$c" =~ $RE_MOD_RO ]] && ! [[ "${c//[\"\']/}" =~ $RE_RO_RUNS ]]; then ok=1
  fi
  shopt -s nocasematch
  [ "$ok" = 1 ] || deny module-set "scripts/modules.sh" "the testing modules' settings, the focus queue and dismissals change only on the operator's word in the direct session (docs/modules.md)"
  return 0
}
check_channel_writes() { # <raw command, heredoc bodies included> — it names one (chan_names)
  local c="$1" ok=0 a=()
  shopt -u nocasematch # an allowlist: case-folding would only widen it
  if [[ "$c" =~ $RE_GH_PLAIN ]]; then
    ok=1
    case "${BASH_REMATCH[4]}" in (comment|unlabel)
      read -ra a <<<"${BASH_REMATCH[5]}"
      [[ "${a[0]:-}" =~ ^[0-9]+$ ]] && slack_test_issue "${a[0]}" || ok=0;; esac
  elif [[ "$c" =~ $RE_RO_PLAIN ]] && ! [[ "${c//[\"\']/}" =~ $RE_RO_RUNS ]]; then ok=1
  fi
  shopt -s nocasematch
  [ "$ok" = 1 ] || deny channel-write "" "$CHAN_WHY"
  return 0
}

# The command without the bodies of literal heredocs (<<'EOF', <<"EOF", <<\EOF) — text being
# written, not run — unless the heredoc feeds a shell.
RE_HEREDOC="<<-?[[:space:]]*('([A-Za-z_][A-Za-z0-9_]*)'|\"([A-Za-z_][A-Za-z0-9_]*)\"|\\\\([A-Za-z_][A-Za-z0-9_]*))"
RE_SHELL_IN='(^|[^a-z0-9_-])(bash|sh|zsh|dash|ksh)([[:space:]]+-[a-z]+)*[[:space:]]*<<'
strip_heredocs() {
  local line t d="" out="" tab=$'\t'
  while IFS= read -r line || [ -n "$line" ]; do
    if [ -n "$d" ]; then t="${line#"${line%%[!$tab]*}"}"; [ "$t" = "$d" ] && d=""; continue; fi
    out="$out$line"$'\n'
    if [[ "$line" =~ $RE_HEREDOC ]]; then
      t="${BASH_REMATCH[2]:-}${BASH_REMATCH[3]:-}${BASH_REMATCH[4]:-}"
      [[ "$line" =~ $RE_SHELL_IN ]] || d="$t"
    fi
  done <<<"$1"
  X="$out"
}

check_bash() {
  local seg e
  case "$CMD" in (*RUN_MODE*|*scripts/hooks/*|*.claude/settings*)
    scheduled && deny policy-tamper "" "a scheduled run or a channel turn never touches the policy or the Slack marker";; esac
  case "$CMD" in (*QI_WORK_BACKUP_*) deny backup-override "" "the backup's destination comes from work_repo alone";; esac
  case "$CMD" in (*work-backup.sh*) scheduled && deny backup-direct "" "a scheduled run or a channel turn never backs up by hand — the Stop hook does";; esac
  case "$CMD" in (*QI_TARGET_REPO*) deny github "QI_TARGET_REPO" "the target comes from work/CONFIG.md alone";; esac
  chan_names "$CMD" && channel_turn && check_channel_writes "$CMD"
  mod_names "$CMD" && scheduled && check_module_cmd "$CMD"
  dash_names "$CMD" && scheduled \
    && deny dashboard-api "the dashboard server" "a scheduled run or a channel turn never calls the dashboard server: it writes the operator's settings for the platform's relay only (docs/catalog.md → The server)"
  issue_names "$CMD" && scheduled \
    && deny issue-create "scripts/github.sh" "a new issue is opened only on the operator's word in the direct session (skills/create-issue)"
  case "$CMD" in (*'<<'*) strip_heredocs "$CMD"; CMD="$X";; esac
  while IFS= read -r seg; do check_simple "$seg"; done <<<"$(printf '%s\n' "$CMD" | tr ';&|()' '\n\n\n\n\n')"
  case "$CMD" in (*node_modules/*)
    load_profile
    for e in $P_PKGS; do
      case "$CMD" in (*node_modules/"$e"/*|*node_modules/"$e"|*node_modules/"$e"[\ \"\']*)
        deny product-package "node_modules/$e" "files of the product's installed packages are off limits";; esac
    done;; esac
  case "$CMD" in (*quality-inspector-chart-*) deny chart-template "/tmp/quality-inspector-chart-*" "the pulled chart is off limits";; esac
  case "$CMD" in (*env/*templates*) [[ "$CMD" =~ $RE_ENV_TPL ]] && deny chart-template "work/env/…/templates" "deployment templates are off limits";; esac
  case "$CMD" in (*.map*) [[ "$CMD" =~ $RE_MAP ]] && deny source-map "*.map" "source maps are off limits";; esac
  check_urls "$CMD" $([ "$FETCHES" = 1 ] && echo bare)
  return 0
}

# ------------------------------------------------------------- write rules ----
check_write() {
  norm "$FPATH"; local p="$N"
  [ -n "$CONTENT" ] && chan_names "$CONTENT" github && channel_turn \
    && deny channel-write "$p" "a channel turn writes no file that names github.sh (docs/slack.md)"
  case "$p" in ("$WORK/env/RUN_MODE"|"$WORK/env/RUN_MODE.d"|"$WORK/env/RUN_MODE.d/"*)
    deny run-mode "$p" "only precheck.sh slack <n> writes the Slack marker";; esac
  if under "$p" "$WORK"; then
    case "$p" in ("$WORK/CONFIG.md"|"$WORK/OPERATOR.md"|"$WORK/FOCUS.md"|"$WORK/design/DISMISSED.md"|"$WORK/design/CATEGORIES.md"|"$WORK/PROBLEMS.md"|"$WORK/PROBLEMS-history.jsonl"|"$WORK/findings/DISMISSED.md"|"$WORK/FOUND.md"|"$WORK/RISKS.md"|"$WORK/KNOWLEDGE.md"|"$WORK/benchmark/cases.json"|"$WORK/dashboard/PEOPLE.md"|"$WORK/dashboard/jobs.jsonl"|"$WORK/TEST-NAMES.md")
      scheduled && deny scheduled-def "$p" "a scheduled run or a channel turn never changes the configuration, the operator's preferences, the focus queue, the design findings' triage, the dismissed problems and module findings, the tests' names, the found issues, the risk rules, the product knowledge, the benchmark cases, the dashboard's people or its jobs (their scripts write them: risks.mjs, knowledge.mjs, escapes.mjs, the dashboard server, dashboard/jobs.mjs)";; esac
    return 0
  fi
  in_tmp_qi "$p" && return 0
  case "$p" in ("$HOME"/.claude/projects/*/memory/*)
    deny write-outside "$p" "the harness memory is outside work/ and never backed up: an operator preference goes to work/OPERATOR.md (docs/persistence.md → Operator preferences)";; esac
  deny write-outside "$p" "writes go to work/ or /tmp/quality-inspector-* only; a definition change is a patch (docs/self-modification.md §8)"
}

# -------------------------------------------------------- platform schedules ----
# A schedule's prompt opens a session with no frame — a direct one. So a scheduled run or a
# channel turn starts, changes and removes no schedule; the one exception is the handoff to a
# fresh session of the operator's own words, as they are, of the one dashboard job's ping a
# shared person sent, or of the ping of a job that still waits (docs/persistence.md → Handoff).
HANDOFF_LEAD='<qi-handoff>'
VIEWER_HANDOFF_LEAD='<qi-viewer-handoff>'
JOB_HANDOFF_LEAD='<qi-job-handoff>'
# handoff_words <lead>: the words after the lead line of a handoff's one shape, or nothing.
handoff_words() {
  jq -er --arg lead "$1" '
    select(type == "object" and (keys - ["name", "task", "inSession"]) == []
           and .name == "qi-handoff" and ((.inSession // "fresh") == "fresh")
           and (.task | type) == "string" and (.task | startswith($lead + "\n")))
    | .task | ltrimstr($lead + "\n")' <<<"$TINPUT" 2>/dev/null
}
# job_queued <J-n>: the job's state in work/dashboard/jobs.jsonl is queued — read as lib/jobs.mjs
# reads it: rows from its first `queued` on; its state the last of started, done, failed.
job_queued() {
  local f="$WORK/dashboard/jobs.jsonl"
  [ -f "$f" ] || return 1
  [ "$(jq -nRr --arg id "$1" '
      [inputs | (fromjson? // null) | select(type == "object" and .id == $id)
        | select(.event == "queued" or .event == "started" or .event == "done" or .event == "failed")]
      | (map(.event == "queued") | index(true)) as $q
      | if $q == null then "none" else ([.[$q:][] | select(.event != "queued")] | last | .event // "queued") end' "$f" 2>/dev/null)" = queued ]
}
check_schedule() {
  scheduled || return 0
  local words said lead
  case "$TOOL" in (*__schedule_once)
    # A job whose ping was lost, handed on by a run: the job's ping of the page, as the server wrote it.
    if ! channel_turn && words="$(handoff_words "$JOB_HANDOFF_LEAD")" \
       && jq -en --arg w "$words" '$w | test("\\Ado dashboard job J-[0-9]{1,6}\\z")' >/dev/null 2>&1 \
       && job_queued "${words#do dashboard job }"; then
      return 0
    fi
    if channel_turn; then lead="$VIEWER_HANDOFF_LEAD"; said="$(transcript_viewer_command "$TRANSCRIPT")"
    else lead="$HANDOFF_LEAD"; said="$(transcript_operator_words "$TRANSCRIPT")"; fi
    if [ -n "$said" ] && words="$(handoff_words "$lead")" \
       && [ -n "$words" ] && [ "$words" = "$said" ]; then
      return 0
    fi;;
  esac
  deny platform-schedule "${TOOL##*__}" "a scheduled run or a channel turn starts, changes or removes no schedule; it only hands the operator's newest words, as they are, a shared person's dashboard job (do dashboard job J-<n>), or a job that still waits, to a fresh session (docs/persistence.md → Handoff)"
}

# ------------------------------------------------------------------ dispatch ----
case "$TOOL" in (Write|Edit|MultiEdit|NotebookEdit) ;; (*) shopt -s nocasematch;; esac
case "$TOOL" in
  Bash) check_bash ;;
  Read) [ -n "$FPATH" ] && { norm "$FPATH"; check_read_path "$N"; } ;;
  Glob) norm "${GPATH:-.}"; b="$N"; check_read_path "$b"; [ -n "$GPAT" ] && { norm "$b/$GPAT"; check_read_path "$N"; } ;;
  Grep) norm "${GPATH:-.}"; b="$N"; check_read_path "$b"; [ -n "$GGLOB" ] && { norm "$b/$GGLOB"; check_read_path "$N"; } ;;
  Write|Edit|MultiEdit|NotebookEdit) check_write ;;
  WebFetch) check_urls "$URL" bare ;;
  WebSearch) check_urls "$QUERY" bare ;;
  mcp__platform-outbound__create_schedule|mcp__platform-outbound__schedule_once|mcp__platform-outbound__toggle_schedule|mcp__platform-outbound__delete_schedule)
    check_schedule ;;
esac
exit 0
