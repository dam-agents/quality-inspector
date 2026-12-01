#!/usr/bin/env bash
# Stepping in (docs/stepping-in.md): the preparation runs inside the sign-in setup, before the
# session is saved, from accepted steps only; its params come from the lent model alone.
. "$(dirname "$0")/lib.sh"
SK="$SCRIPTS/suite-skeleton"
setup="$(cat "$SK/tests/auth.setup.e2e.ts")"
prep="$(cat "$SK/lib/prepare.ts")"
case "$setup" in (*"import { prepare } from '../lib/prepare.js'"*) ;; (*) echo "  auth.setup does not import the preparation"; FAILED=1;; esac
# The order: sign-in check, then the preparation, then the session.
order="$(grep -nE "agent\.assert\('the application is shown|await prepare\(role|session\.save\(role\)" "$SK/tests/auth.setup.e2e.ts" | cut -d: -f1 | tr '\n' ' ')"
set -- $order
[ "$#" -eq 3 ] && [ "$1" -lt "$2" ] && [ "$2" -lt "$3" ] || { echo "  the preparation is not between the sign-in check and session.save ($order)"; FAILED=1; }
# The skeleton ships no step: only an accepted proposal adds one.
steps="$(awk '/^export const STEPS: Step\[\] = \[/{f=1; next} f && /^\];/{exit} f && NF' "$SK/lib/prepare.ts")"
assert_eq "the skeleton's preparation has no step" "" "$steps"
# Each step acts only when its screen shows.
case "$prep" in (*'`If ${step.when}: ${step.then}. Otherwise do nothing.`'*) ;; (*) echo "  a preparation step is not conditional"; FAILED=1;; esac
# Its params: the closed list of the lent model, nothing else.
params="$(sed -n "s/^type Param = \(.*\);$/\1/p" "$SK/lib/prepare.ts")"
assert_eq "the params a step may use" "'model_key' | 'model_base_url' | 'model_kind'" "$params"
grep -q 'export QI_MODEL_KEY QI_MODEL_KIND QI_MODEL_BASE_URL' "$SCRIPTS/suite.sh" || { echo "  suite.sh does not export the lent model to the suite"; FAILED=1; }
exit $FAILED
