#!/usr/bin/env bash
# check-asserts.sh: only AC and IN (intent) blocks count, whitespace does not; EX blocks hash apart; agent.assert inside an AC block is named; --lint names blocks without unique() data and EX blocks an AC run selects; --heal-check lets a heal change locators only, never a matcher, test data or an expected value.
. "$(dirname "$0")/lib.sh"
f="$SANDBOX/t.e2e.ts"
printf 'await agent.act("a");\n// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n' > "$f"
h1="$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
printf 'await agent.act("something else entirely");\n  // AC-1 begin\n    await   expect(x).toBeVisible();\n// AC-1 end\n' > "$f"
h2="$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
assert_eq "steps and indentation do not change the hash" "$h1" "$h2"
printf '// AC-1 begin\nawait expect(x).toHaveText("b");\n// AC-1 end\n' > "$f"
h3="$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
[ "$h1" != "$h3" ] || { echo "  a changed assertion must change the hash"; FAILED=1; }
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\nawait agent.assert("setup");\n// AC-2 begin\nawait agent.assert("y");\nawait agent.assert("z");\n// AC-2 end\n' > "$f"
assert_eq "agent.assert only counts inside AC blocks, once per AC" AC-2 "$(bash "$SCRIPTS/check-asserts.sh" --agent-asserts "$f")"
printf 'no blocks\n' > "$f"
assert_eq "a file without blocks hashes to none" none "$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
# EX blocks (docs/explorations.md) never change the AC hash, and hash on their own.
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n' > "$f"
assert_eq "a file with only AC blocks has no EX hash" none "$(bash "$SCRIPTS/check-asserts.sh" --ex-hash "$f")"
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n// EX-1 begin\nawait expect(y).toHaveCount(1);\n// EX-1 end\n' > "$f"
assert_eq "an EX block does not change the AC hash" "$h1" "$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
e1="$(bash "$SCRIPTS/check-asserts.sh" --ex-hash "$f")"
[ "$e1" != none ] && [ "$e1" != "$h1" ] || { echo "  the EX hash must be its own value"; FAILED=1; }
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n// EX-1 begin\nawait expect(y).toHaveCount(2);\n// EX-1 end\n' > "$f"
e2="$(bash "$SCRIPTS/check-asserts.sh" --ex-hash "$f")"
[ "$e1" != "$e2" ] || { echo "  a changed EX check must change the EX hash"; FAILED=1; }
assert_eq "a changed EX check leaves the AC hash alone" "$h1" "$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
# A promoted file whose EX blocks changed is not drift.
mkdir -p "$WORK_DIR/suite/tests"; cp "$f" "$WORK_DIR/suite/tests/issue-42.e2e.ts"
printf '| test | issue | tier | assert_hash | promoted_utc |\n| --- | --- | --- | --- | --- |\n| tests/issue-42.e2e.ts | 42 | regression | %s | 2026-10-03T08:12:40Z |\n' "$h1" > "$WORK_DIR/SUITE.md"
assert "EX edits are not drift" '.drift == [] and .unmarked == []' "$(bash "$SCRIPTS/check-asserts.sh" --json)"
cat > "$f" <<'T'
const name = unique(`qa-${Date.now()}`);
let other_id = await unique('x');
// AC-1 begin
await expect(screen.getByRole('heading', { name: `${name}-2` })).toBeVisible();
// AC-1 end
// AC-2 begin
await expect(screen.getByRole('heading', { name: 'Settings' })).toBeVisible();
// AC-2 end
// AC-3 begin
await expect(screen.getByText(other_idx)).toBeVisible();
// AC-3 end
T
l="$(bash "$SCRIPTS/check-asserts.sh" --lint "$f")"
assert "lint finds the unique() identifiers" '.unique_ids == ["name","other_id"]' "$l"
assert "lint lists static-only and near-miss blocks" '.no_unique_ref == ["AC-2","AC-3"]' "$l"
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n' > "$f"
assert "no unique() at all lists every block" '.no_unique_ref == ["AC-1"] and .unique_ids == []' "$(bash "$SCRIPTS/check-asserts.sh" --lint "$f")"
# An EX test tagged issue-<n> would run in red-green and nightly (docs/explorations.md → Tests).
cat > "$f" <<'T'
test('#42 AC-1: x', { session: 'owner', tags: ['issue-42', 'ac-1'] }, async () => {
  // AC-1 begin
  await expect(x).toBeVisible();
  // AC-1 end
});
test('#42 EX-1: y', { session: 'viewer', tags: ['issue-42-ex', 'ex-1', 'from-ac-1'] }, async () => {
  // EX-1 begin
  await expect(y).toHaveCount(0);
  // EX-1 end
});
test('#42 EX-2: z', { tags: ["issue-42", 'ex-2', 'from-ac-1'] }, async () => {
  // EX-2 begin
  await expect(z).toBeVisible();
  // EX-2 end
});
T
assert "lint names only the EX block whose test carries issue-<n>" '.ex_with_issue_tag == ["EX-2"]' "$(bash "$SCRIPTS/check-asserts.sh" --lint "$f")"

# Intent tests (docs/intent.md): IN blocks are frozen like AC blocks — in the hash, the lint and the
# agent.assert list — and a file without them keeps its hash.
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n' > "$f"
assert_eq "no IN block: the hash stays the AC hash" "$h1" "$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n// IN-1 begin\nawait expect(y).toHaveText("Fast");\nawait agent.assert("the answer names Fast");\n// IN-1 end\n' > "$f"
i1="$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")"
[ "$i1" != "$h1" ] && [ "$i1" != none ] || { echo "  an IN block must count in the hash"; FAILED=1; }
printf '// AC-1 begin\nawait expect(x).toBeVisible();\n// AC-1 end\n// IN-1 begin\nawait expect(y).toHaveText("Slow");\nawait agent.assert("the answer names Fast");\n// IN-1 end\n' > "$f"
[ "$(bash "$SCRIPTS/check-asserts.sh" --hash "$f")" != "$i1" ] || { echo "  a changed IN check must change the hash (drift)"; FAILED=1; }
assert_eq "agent.assert inside an IN block is named" IN-1 "$(bash "$SCRIPTS/check-asserts.sh" --agent-asserts "$f")"
assert "lint lists an IN block without unique() data" '.no_unique_ref == ["AC-1","IN-1"]' "$(bash "$SCRIPTS/check-asserts.sh" --lint "$f")"

# --heal-check (docs/triage.md → Healing rules): only locator calls may change inside a frozen block.
H() { bash "$SCRIPTS/check-asserts.sh" --heal-check "$@"; }
old="$SANDBOX/old.e2e.ts"; new="$SANDBOX/new.e2e.ts"; crit="$SANDBOX/criteria.md"
cat > "$old" <<'T'
await app.open('/settings');
// AC-1 begin
await criterion('AC-1', 'the key list shows the new key', { agent, app }, async () => {
  await expect(screen.getByRole('tab', { name: 'Secrets' })).toBeVisible();
  await expect(screen.getByRole('row').filter({ hasText: name })).toHaveCount(1);
});
// AC-1 end
T
cat > "$crit" <<'T'
## AC-1 — the new key is listed
quote: The API keys page lists every key.
Then the key list shows the new key
## AC-2 — other
quote: The Settings page has a Danger zone.
T
cat > "$new" <<'T'
await app.open('/settings/tokens');
// AC-1 begin
await criterion('AC-1', 'the key list shows the new key', { agent, app }, async () => {
  // the tab moved into the side bar
  await expect(screen.getByRole('navigation').getByRole('link', { name: 'Secrets' })).toBeVisible();
  await expect(screen.getByRole('table').getByRole('row').filter({ hasText: name })).toHaveCount(1);
});
// AC-1 end
T
r="$(H "$old" "$new" "$crit")"; rc=$?
assert "a locator-only change is ok, each change named" '.ok and .refused == [] and (.changes | length == 2) and .changes[1].new == ".getByRole('"'"'table'"'"').getByRole('"'"'row'"'"').filter({hasText:name})"' "$r"
assert_eq "ok: exit 0" 0 "$rc"
sed 's/toBeVisible()/toBeAttached()/' "$new" > "$new.2"
r="$(H "$old" "$new.2" "$crit")"; rc=$?
assert "a changed matcher is refused" '(.ok | not) and (.refused[0] | test("outside a locator call.*toBeAttached"))' "$r"
assert_eq "refused: exit 1" 1 "$rc"
sed 's/toHaveCount(1)/toHaveCount(2)/' "$old" > "$new.2"
assert "a changed matcher argument is refused" '(.ok | not) and (.refused[0] | test("outside a locator call"))' "$(H "$old" "$new.2" "$crit")"
sed "s/'the key list shows the new key'/'a key is shown'/" "$old" > "$new.2"
assert "a changed criterion() Then is refused" '(.ok | not) and (.refused[0] | test("outside a locator call"))' "$(H "$old" "$new.2" "$crit")"
sed "s/hasText: name/hasText: 'qa-1'/" "$old" > "$new.2"
assert "a locator that drops its unique() data is refused" '(.ok | not) and (.refused[0] | test("no longer uses name"))' "$(H "$old" "$new.2" "$crit")"
sed "s/name: 'Secrets'/name: 'API keys'/" "$old" > "$new.2"
assert "a name the quote holds is the expected value" '(.ok | not) and (.refused[0] | test("API keys.*expected value"))' "$(H "$old" "$new.2" "$crit")"
sed "s/name: 'Secrets'/name: 'Danger zone'/" "$old" > "$new.2"
assert "another criterion's quote does not count" '.ok' "$(H "$old" "$new.2" "$crit")"
sed "s/'tab', { name: 'Secrets' }/'tab', { name: 'Tokens' }/" "$old" > "$new.2"
assert "without the criteria file the Then still counts: the old name is not in it" '.ok' "$(H "$old" "$new.2")"
sed "s/'row'/'listitem'/; s/name: 'Secrets'/name: 'the new key'/" "$old" > "$new.2"
assert "a name the criterion() Then holds is refused" '(.ok | not) and (.refused | map(select(test("new key.*expected value"))) | length == 1)' "$(H "$old" "$new.2")"
printf '// AC-2 begin\nawait expect(x).toBeVisible();\n// AC-2 end\n' > "$new.2"
assert "other blocks are refused" '(.ok | not) and (.refused[0] | test("the blocks differ: AC-1 → AC-2"))' "$(H "$old" "$new.2")"
H "$old" 2>/dev/null; assert_eq "usage: exit 2" 2 "$?"
exit $FAILED
