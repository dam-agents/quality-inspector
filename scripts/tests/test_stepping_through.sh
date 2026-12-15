#!/usr/bin/env bash
# A test one step at a time and the product by hand (docs/stepping-through.md): scripts/step.mjs finds a
# test's steps and maps them through a source map, takes only its four commands; env.sh hold keeps the
# lock until its time whatever the session does, `touched` and the reset before the next up; suite.sh
# step, hand, go and where refuse what they must. With a Node that has a WebSocket (22+), a real run
# under the inspector stops where it is told (a stub e2e: the test file run as it is).
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
seed_work
STEP="$SCRIPTS/step.mjs"

# ---- the steps of a test
mkdir -p "$SANDBOX/t"
cat > "$SANDBOX/t/two.e2e.ts" <<'TS'
import { test } from '@e2e-dev/web';
import { expect } from 'e2e';

test.setup('signs in', { sessions: ['owner'] }, async ({ app }) => {
  await app.open('/login');
});

test('AC-1 the upload "works"', { session: 'owner', tags: ['ac-1'] }, async ({ app, agent, screen }) => {
  await app.open('/upload'); // a comment with a } brace
  const box = screen.getByRole('button', { name: 'Upload' });
  await box.click();
  const name = await agent.act('choose the file {file}', { params: { file: 'a.txt' } });
  await criterion('AC-1', { agent, app }, async () => {
    await expect(screen.getByText('Uploaded')).toBeVisible();
  });
});

test(`another`, async ({ app }) => {
  return await app.open('/');
});
TS
s="$(node "$STEP" steps "$SANDBOX/t/two.e2e.ts" 'AC-1 the upload "works"')"
assert "the awaited lines of its body, nested ones too, then its end" \
  '[.[] | .line] == [9, 11, 12, 13, 14, 16] and .[0].k == 1 and .[5].code == "the end of the test" and .[1].code == "await box.click();"' "$s"
assert "another test by its title" '[.[] | .line] == [19, 20]' "$(node "$STEP" steps "$SANDBOX/t/two.e2e.ts" another)"
node "$STEP" steps "$SANDBOX/t/two.e2e.ts" >/dev/null 2>&1; assert_eq "two tests and no title: none" 1 "$?"
node "$STEP" steps "$SANDBOX/t/two.e2e.ts" 'signs in' >/dev/null 2>&1; assert_eq "a setup is no test to step through" 1 "$?"

# ---- source maps: a step's line to the compiled line (mappings: gen 0→0, gen 1→1, gen 2→3, gen 3 col 4→3)
r="$(node --input-type=module -e '
  const m = await import(process.argv[2]);
  const segs = m.segments({ mappings: "AAAA;AACA;AAEA;IAAA" });
  const url = "data:application/json;base64," + Buffer.from(JSON.stringify({ mappings: "AAAA" })).toString("base64");
  console.log(JSON.stringify({ two: m.compiledAt(segs, 2), four: m.compiledAt(segs, 4), three: m.compiledAt(segs, 3), map: m.inlineMap(url), bad: m.inlineMap("x.map") }));' _ "$STEP")"
assert "a source line to its first compiled place; a line without code has none" \
  '.two == {lineNumber:1, columnNumber:0} and .four == {lineNumber:2, columnNumber:0} and .three == null and .map.mappings == "AAAA" and .bad == null' "$r"

# ---- commands
mkdir -p "$SANDBOX/d"
node "$STEP" send "$SANDBOX/d" 'to 3'; assert_eq "a command is written" "to 3" "$(cat "$SANDBOX/d/cmd")"
for bad in 'to 0' 'rm -rf /' 'next; stop' 'to 99999'; do
  node "$STEP" send "$SANDBOX/d" "$bad" 2>/dev/null; assert_eq "no command: $bad" 2 "$?"
done

# ---- env.sh hold: the lock until its time, whatever its session does
mkdir -p "$SANDBOX/bin" "$WORK_DIR/env"
cat > "$SANDBOX/bin/curl" <<'S'
#!/usr/bin/env bash
case "$*" in (*/api/trpc/sessions.list*) printf '{"result":{"data":{"sessions":[]}}}';; (*/json/version*) [ "${STUB_CDP:-0}" = 1 ] || exit 7;; (*) exit 22;; esac
S
chmod +x "$SANDBOX/bin/curl"
export PATH="$SANDBOX/bin:$PATH" PLATFORM_RUNTIME_URL="http://runtime.test"
L="$WORK_DIR/env/LOCK"
until="$(CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/env.sh" hold operator 30 2>/dev/null)"
assert_eq "hold prints its end" 0 "$?"
read -r o _ se u < "$L"
assert_eq "the line holds owner, session and its end" "operator sess-op until=$until" "$o $se $u"
CLAUDE_CODE_SESSION_ID=sess-x bash "$SCRIPTS/env.sh" lock issues >/dev/null 2>&1
assert_eq "its session runs no turn, and the hold still holds" 1 "$?"
CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/env.sh" hold operator 45 >/dev/null 2>&1; assert_eq "its holder holds it again" 0 "$?"
CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/env.sh" hold operator 999 >/dev/null 2>&1; assert_eq "at most 240 minutes" 2 "$?"
echo "operator $(iso_ago 90) sess-op until=$(iso_ago 30)" > "$L"
CLAUDE_CODE_SESSION_ID=sess-x bash "$SCRIPTS/env.sh" lock issues >/dev/null 2>&1
assert_eq "past its end, a dead session's lock is free" 0 "$?"
rm -f "$L"

# ---- touched: the next up resets first; a reset removes the mark
cat > "$SANDBOX/bin/df" <<'S'
#!/usr/bin/env bash
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/x 104857600 1 52428800 50%% /home\n'
S
chmod +x "$SANDBOX/bin/df"
cat > "$SANDBOX/profile/bin/env" <<'S'
#!/usr/bin/env bash
echo "$1 ${2:-}" >> "$STUB_DIR/env-calls"
case "$1" in (status) echo '{"running":true,"build":"b1","ui_http":"200"}';; (reset) if [ "${STUB_RESET_FAIL:-0}" = 1 ]; then echo "wipe refused"; exit 1; fi;; esac
S
chmod +x "$SANDBOX/profile/bin/env"
bash "$SCRIPTS/env.sh" touched >/dev/null; assert_eq "not touched" 1 "$?"
printf '2026-12-15T10:00:00Z hand owner /\n' > "$WORK_DIR/env/TOUCHED"
assert_eq "touched says what" "2026-12-15T10:00:00Z hand owner /" "$(bash "$SCRIPTS/env.sh" touched)"
bash "$SCRIPTS/env.sh" up b1 >/dev/null 2>&1
assert_eq "up resets first, then installs" "reset |up b1" "$(grep -E '^(reset|up)' "$STUB_DIR/env-calls" | paste -sd'|' -)"
[ -f "$WORK_DIR/env/TOUCHED" ] && { echo "  the mark stayed after the reset"; FAILED=1; }
: > "$STUB_DIR/env-calls"
bash "$SCRIPTS/env.sh" up b1 >/dev/null 2>&1
assert_eq "the next up resets no more" "up b1" "$(grep -E '^(reset|up)' "$STUB_DIR/env-calls" | paste -sd'|' -)"
printf '2026-12-15T10:00:00Z step tests/a.e2e.ts\n' > "$WORK_DIR/env/TOUCHED"; : > "$STUB_DIR/env-calls"
STUB_RESET_FAIL=1 bash "$SCRIPTS/env.sh" up b1 >/dev/null 2>&1; assert_eq "a reset that fails stops the up" 1 "$?"
assert_eq "no install after it" "reset " "$(grep -E '^(reset|up)' "$STUB_DIR/env-calls" | paste -sd'|' -)"
[ -f "$WORK_DIR/env/TOUCHED" ] || { echo "  a failed reset removed the mark"; FAILED=1; }
grep -q 'wipe refused' "$WORK_DIR/env/last-reset.log" || { echo "  the reset's output is not in last-reset.log"; FAILED=1; }
assert_eq "its failure is logged" 1 "$(cat "$WORK_DIR"/logs/events-*.jsonl | jq -s '[.[] | select(.event == "env_failed" and (.msg | test("reset before up")))] | length')"
read -r ust _ _ urc _ < "$WORK_DIR/env/UP"
assert_eq "and the up says done with its failure" "done 1" "$ust $urc"
bash "$SCRIPTS/env.sh" reset >/dev/null 2>&1
[ -f "$WORK_DIR/env/TOUCHED" ] && { echo "  a reset left the mark"; FAILED=1; }

# ---- suite.sh step, hand, go, where: what they refuse
export HOME="$SANDBOX/home"; mkdir -p "$HOME" "$WORK_DIR/suite/node_modules/e2e" "$WORK_DIR/suite/tests"
printf 'E2E_USER_OWNER_USERNAME=owner-name\nE2E_USER_OWNER_PASSWORD=owner-pass-1\n' > "$WORK_DIR/env/credentials.env"
cp "$SANDBOX/t/two.e2e.ts" "$WORK_DIR/suite/tests/issue-42.e2e.ts"
SU() { CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/suite.sh" "$@"; }
e="$(SU step s1 tests/issue-42.e2e.ts --title 'AC-1 the upload "works"' 2>&1)"; assert_eq "no hold: refused" 1 "$?"
case "$e" in (*"env.sh hold operator"*) ;; (*) echo "  no hold: the reason is missing: $e"; FAILED=1;; esac
SU step s1 ../etc/passwd 2>/dev/null; assert_eq "a file outside the tests: refused" 1 "$?"
SU step s1 tests/issue-42.e2e.ts 2>/dev/null; assert_eq "two tests and no title: refused" 1 "$?"
SU step s1 tests/issue-42.e2e.ts --title 'nope' 2>/dev/null; assert_eq "no such title: refused" 1 "$?"
SU hand h1 --role root 2>/dev/null; assert_eq "no such role" 1 "$?"
SU hand h1 --path 'x;y' 2>/dev/null; assert_eq "a page is a path" 1 "$?"
CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/env.sh" hold operator 30 >/dev/null 2>&1
e="$(SU step s1 tests/issue-42.e2e.ts --title another 2>&1)"; assert_eq "held, but no live browser: refused" 1 "$?"
case "$e" in (*"live browser"*) ;; (*) echo "  no live browser: the reason is missing: $e"; FAILED=1;; esac
[ -f "$WORK_DIR/env/TOUCHED" ] && { echo "  a refused step marked the product touched"; FAILED=1; }
rm -f "$WORK_DIR/env/LOCK"
SU where >/dev/null 2>&1; assert_eq "nothing ran: where says so" 1 "$?"
SU go next >/dev/null 2>&1; assert_eq "nothing to move" 1 "$?"
SU go 'rm -rf' >/dev/null 2>&1; assert_eq "no such command" 2 "$?"
mkdir -p "$WORK_DIR/suite/.e2e/step"
jq -n '{seq:1, kind:"hand", label:"h1", role:"owner", path:"/", status:"running", pid:1}' > "$WORK_DIR/suite/.e2e/step/state.json"
SU go next >/dev/null 2>&1; assert_eq "the product in a person's hands takes only stop" 1 "$?"
jq -n '{seq:4, kind:"step", label:"s1", file:"tests/issue-42.e2e.ts", status:"paused", at:2, steps:[{k:1,line:9,code:"a"},{k:2,line:11,code:"b"}]}' > "$WORK_DIR/suite/.e2e/step/state.json"
assert "where: the step it stopped before" '.status == "paused" and .at == 2 and .step.code == "b" and .steps == 2' "$(SU where)"
# (bash -c, not a subshell: a subshell would run this file's EXIT trap, which removes the sandbox)
bash -c 'sleep 1; jq ".seq = 5 | .status = \"ended\" | .ended = {status:\"passed\", code:0}" "$1" > "$1.tmp" && mv "$1.tmp" "$1"' _ "$WORK_DIR/suite/.e2e/step/state.json" &
assert "go waits for the next stop or the end" '.status == "ended" and .ended.status == "passed"' "$(SU go on)"
assert_eq "and left its command for step.mjs" "on" "$(cat "$WORK_DIR/suite/.e2e/step/cmd")"
wait
# One at a time: a step or a product by hand while another lives is refused, its state untouched.
export CLAUDE_CONFIG_DIR="$SANDBOX/claude"; mkdir -p "$CLAUDE_CONFIG_DIR/projects/p"
printf '{"type":"user","message":{"content":"take over the product"}}\n' > "$CLAUDE_CONFIG_DIR/projects/p/sess-op.jsonl"
echo "- live_browser: http://127.0.0.1:9222" >> "$WORK_DIR/CONFIG.md"
export STUB_CDP=1
CLAUDE_CODE_SESSION_ID=sess-op bash "$SCRIPTS/env.sh" hold operator 30 >/dev/null 2>&1
jq -n --argjson pid $$ '{seq:7, kind:"step", label:"s1", file:"tests/issue-42.e2e.ts", status:"paused", at:1, since:"2026-12-15T10:00:00Z", steps:[{k:1,line:9,code:"a"}], pid:$pid}' > "$WORK_DIR/suite/.e2e/step/state.json"
e="$(SU hand h2 2>&1)"; assert_eq "a product by hand while a test runs one step at a time: refused" 1 "$?"
case "$e" in (*"already"*"go stop"*) ;; (*) echo "  the refusal does not say why: $e"; FAILED=1;; esac
e="$(SU step s2 tests/issue-42.e2e.ts --title another 2>&1)"; assert_eq "a second step-through: refused" 1 "$?"
assert_eq "the live run's state is untouched" "7 s1" "$(jq -r '"\(.seq) \(.label)"' "$WORK_DIR/suite/.e2e/step/state.json")"
[ -f "$WORK_DIR/env/TOUCHED" ] && { echo "  a refused hand marked the product touched"; FAILED=1; }
jq '.pid = 999999' "$WORK_DIR/suite/.e2e/step/state.json" > "$WORK_DIR/s.tmp" && mv "$WORK_DIR/s.tmp" "$WORK_DIR/suite/.e2e/step/state.json"
e="$(SU hand h3 2>&1)"
case "$e" in (*already*) echo "  a run whose process is gone still blocks: $e"; FAILED=1;; esac
rm -f "$WORK_DIR/env/LOCK" "$WORK_DIR/env/TOUCHED"; unset STUB_CDP

# ---- a real run under the inspector (Node 22+): the stub e2e runs the test file as it is
if node -e 'process.exit(typeof WebSocket === "function" && +process.versions.node.split(".")[0] >= 22 ? 0 : 1)'; then
  P="$SANDBOX/proj"; mkdir -p "$P/node_modules/e2e" "$P/tests" "$P/st"
  printf '{"name":"e2e","type":"module","bin":{"e2e":"cli.js"},"exports":"./index.js"}\n' > "$P/node_modules/e2e/package.json"
  printf 'export const test = (title, ...a) => { (globalThis.__tests ??= []).push([title, a.at(-1)]); };\n' > "$P/node_modules/e2e/index.js"
  cat > "$P/node_modules/e2e/cli.js" <<'JS'
import { pathToFileURL } from 'node:url';
import { appendFileSync } from 'node:fs';
const file = process.argv.slice(3).find((a) => a.endsWith('.e2e.js'));
await import(pathToFileURL(file).href);
const log = (s) => appendFileSync(process.env.STUB_LOG, `${s}\n`);
const app = { open: async (p) => log(`open ${p}`), click: async (n) => log(`click ${n}`) };
for (const [, body] of globalThis.__tests) await body({ app });
JS
  cat > "$P/tests/c.e2e.js" <<'JS'
import { test } from 'e2e';
test('counts', async ({ app }) => {
  await app.open('/');
  await app.click(1);
  await app.click(2);
});
JS
  # As e2e's compiled .ts: an inline source map (line for line here).
  printf '//# sourceMappingURL=data:application/json;base64,%s\n' "$(printf '{"version":3,"mappings":"AAAA;AACA;AACA;AACA;AACA;AACA"}' | base64 | tr -d '\n')" >> "$P/tests/c.e2e.js"
  export STUB_LOG="$P/log"; : > "$STUB_LOG"
  node "$STEP" run --dir "$P/st" --suite "$P" --file tests/c.e2e.js --to 2 -- tests/c.e2e.js >"$SANDBOX/step.out" 2>&1 &
  wt() { for _ in $(seq 1 100); do [ "$(jq -r '"\(.status) \(.at)"' "$P/st/state.json" 2>/dev/null)" = "$1" ] && return 0; sleep 0.1; done; return 1; }
  wt "paused 2"; assert_eq "it stops before the step it was told" 0 "$?"
  assert_eq "the steps before it ran, that one not" "open /" "$(paste -sd'|' - < "$STUB_LOG")"
  node "$STEP" send "$P/st" next; wt "paused 3"; assert_eq "next: one step on" 0 "$?"
  assert_eq "that step ran" "open /|click 1" "$(paste -sd'|' - < "$STUB_LOG")"
  node "$STEP" send "$P/st" on
  for _ in $(seq 1 100); do [ "$(jq -r .status "$P/st/state.json")" = ended ] && break; sleep 0.1; done
  assert "on: to the end" '.status == "ended" and .ended.code == 0' "$(cat "$P/st/state.json")"
  assert_eq "every step ran once" "open /|click 1|click 2" "$(paste -sd'|' - < "$STUB_LOG")"
  wait
fi
exit $FAILED
