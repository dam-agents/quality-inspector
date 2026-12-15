#!/usr/bin/env bash
# lock.sh — the environment lock, work/env/LOCK: one run at a time on the nested product
# (docs/nested-env.md → Shape). Sourced by scripts/env.sh and scripts/preflight.sh; its
# short lock (lock_take, lock_mutex) also by scripts/scenarios.sh and scripts/work-backup.sh.
#
# One line: `<owner> <ISO since> [<session>]`, <session> being the holder's
# CLAUDE_CODE_SESSION_ID. The platform runtime says whether that session still runs a
# turn: running → the lock holds whatever its age; not running → it is free at once. A
# line without a session (older versions, a harness without the variable) or a runtime
# that does not answer falls back to age: free once older than lock_ttl_min.
# A hold (`env.sh hold`, docs/stepping-through.md) adds a fourth field, `until=<ISO>`: until then
# the lock holds whether its session runs a turn or not — a person works on the product between
# the turns; after it, the rules above decide.

# session_running <id>: 0 running a turn · 1 not running, or unknown to the runtime (an
# empty list) · 2 no runtime to ask, it did not answer, or it listed only other sessions.
# Only the entry whose id is <id> counts — never the first entry of the list.
session_running() {
  local out
  case "${1:-}" in (''|-|*[!A-Za-z0-9_-]*) return 2;; esac
  [ -n "${PLATFORM_RUNTIME_URL:-}" ] || return 2
  out="$(curl -fsS --max-time 5 --get --data-urlencode "input={\"sessionId\":\"$1\"}" \
    "$PLATFORM_RUNTIME_URL/api/trpc/sessions.list" 2>/dev/null)" || return 2
  case "$(printf '%s' "$out" | jq -r --arg id "$1" '.result.data.sessions
      | if type != "array" then "unknown"
        elif length == 0 then false
        else (map(select((.id // .sessionId) == $id)) | if length == 0 then "unknown" else (first | .running == true) end)
        end' 2>/dev/null)" in
    (true) return 0;; (false) return 1;; (*) return 2;;
  esac
}

_lock_epoch() { date -u -d "$1" +%s 2>/dev/null || date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$1" +%s 2>/dev/null || echo 0; }

# lock_state <lock file> <ttl-min> → `<state> <owner> <since> <session>` ("-" for a missing
# field). state: free (no lock) · live (its session runs a turn) · dead (its session does
# not) · held (liveness unknown, younger than the TTL) · stale (liveness unknown, older).
lock_state() {
  local held="" ts="" sess="" hold="" age
  [ -f "$1" ] && read -r held ts sess hold _ < "$1" 2>/dev/null
  [ -n "$held" ] || { echo "free - - -"; return 0; }
  case "$hold" in
    (until=????-??-??T??:??:??Z) [ "$(date -u +%s)" -lt "$(_lock_epoch "${hold#until=}")" ] && { echo "held $held ${ts:--} ${sess:--}"; return 0; };;
  esac
  session_running "$sess"
  case $? in
    (0) echo "live $held ${ts:--} $sess"; return 0;;
    (1) echo "dead $held ${ts:--} $sess"; return 0;;
  esac
  age=$(( ($(date -u +%s) - $(_lock_epoch "${ts:-x}")) / 60 ))
  [ "$age" -lt "$2" ] && echo "held $held ${ts:--} ${sess:--}" || echo "stale $held ${ts:--} ${sess:--}"
}

# lock_take <file>: create <file> only when nothing is there. bash's noclobber opens it with
# O_EXCL, so of two callers at once exactly one wins — with any coreutils. Never mkdir as a
# lock: the uutils mkdir (Ubuntu 26.04) lets several concurrent callers succeed on one path.
lock_take() { ( set -C; printf '%s\n' "$$" > "$1" ) 2>/dev/null; }

# lock_mutex <file> [<tries>]: a short critical section around read-judge-write, so two runs
# never both judge a lock free; it waits <tries> × 0.1 s (50). A mutex older than a minute is a
# crash's leftover — also the directory an older version took — and is removed.
lock_mutex() {
  local i
  for i in $(seq 1 "${2:-50}"); do
    lock_take "$1" && return 0
    [ -n "$(find "$1" -maxdepth 0 -mmin +1 2>/dev/null)" ] && rm -rf "$1" 2>/dev/null
    sleep 0.1
  done
  return 1
}
