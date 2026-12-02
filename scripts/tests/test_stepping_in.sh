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
# Its params: the lent model and the operator credentials the profile declares, nothing else.
params="$(sed -n "s/^type Param = \(.*\);$/\1/p" "$SK/lib/prepare.ts")"
assert_eq "the params a step may use" "'model_key' | 'model_base_url' | 'model_kind' | OperatorCredential" "$params"
grep -q 'export QI_MODEL_KEY QI_MODEL_KIND QI_MODEL_BASE_URL' "$SCRIPTS/suite.sh" || { echo "  suite.sh does not export the lent model to the suite"; FAILED=1; }
grep -q 'export QI_OPERATOR_CREDENTIALS' "$SCRIPTS/suite.sh" || { echo "  suite.sh does not export the declared operator credentials to the suite"; FAILED=1; }
# A declared operator credential resolves from its E2E_<NAME>; an undeclared name is refused; a lent
# param still comes from the lent model. The preparation runs as compiled JavaScript here (types off).
{
  P="$SANDBOX/prep"; mkdir -p "$P"
  sed -e '/^type [A-Za-z]* = {$/,/^};/d' -e '/^type /d' -e '/^export type Step = {/,/^};/d' -e 's/: Record<string, string | undefined>//' \
      -e 's/(p: Param): string | undefined/(p)/' -e 's/(role: string, ctx: Ctx): Promise<void>/(role, ctx)/' \
      -e 's/: Record<string, string> = {}/ = {}/' -e 's/export const STEPS: Step\[\] = \[/export const STEPS = [/' \
      "$SK/lib/prepare.ts" > "$P/prepare.mjs"
  sed -i.bak 's/^export const STEPS = \[$/export const STEPS = [{ id: "M-1", role: "owner", when: "w", then: "connect {CB_KEY} {model_key}", params: ["CB_KEY", "model_key"] }, { id: "M-2", role: "member", when: "w", then: "t {OTHER_KEY}", params: ["OTHER_KEY"] }/' "$P/prepare.mjs"
  cat > "$P/run.mjs" <<'JS'
const { prepare } = await import(process.argv[2]);
const seen = [];
const ctx = { app: { open: async () => {} }, agent: { act: async (t, o) => { seen.push(o?.params ?? null); } } };
await prepare('owner', ctx);
let refused = '';
try { await prepare('member', ctx); } catch (e) { refused = e.message; }
console.log(JSON.stringify({ seen, refused }));
JS
  out="$(QI_OPERATOR_CREDENTIALS=CB_KEY E2E_CB_KEY=sk-1 E2E_OTHER_KEY=sk-2 QI_MODEL_KEY=platform:conn:p1 node "$P/run.mjs" "$P/prepare.mjs" 2>&1)"
  assert "a declared operator credential and the lent model fill a step" '.seen[0] == {"CB_KEY":"sk-1","model_key":"platform:conn:p1"}' "$out"
  assert "an undeclared credential is refused" '.refused | test("may not use OTHER_KEY")' "$out"
}
exit $FAILED
