#!/usr/bin/env bash
# check-asserts.sh — guard the frozen assertions of the suite.
#
# Every test file marks the assertions derived from an acceptance criterion with
#   // AC-<k> begin
#   ...expect / agent.assert lines...
#   // AC-<k> end
# The hash of those blocks is recorded in work/SUITE.md when a test is promoted. An intent test's
# `// IN-<k> begin|end` blocks (docs/intent.md) are frozen the same way: the hash covers AC and IN
# blocks in file order, so a file without IN blocks keeps the hash it had.
# A repair may change navigation, locators and agent.act steps freely; a changed
# AC (or IN) block is drift until the operator re-promotes (docs/test-authoring.md).
# `// EX-<k> begin|end` blocks (docs/explorations.md) are hashed apart and never count
# toward the AC hash, so explorations may evolve without drifting a promoted test.
#
#   check-asserts.sh --hash <test-file>          -> prints the file's AC and IN assert hash (none without such blocks)
#   check-asserts.sh --ex-hash <test-file>       -> prints the file's EX block hash (none without EX blocks)
#   check-asserts.sh --json                      -> {"drift":[...], "unmarked":[...]} for regression rows
#                                                   (exploratory, promotable, retired, quarantined: never)
#   check-asserts.sh --agent-asserts <test-file> -> the AC and IN ids whose block calls agent.assert, one per
#                                                   line; empty = promotable (docs/regression.md → Tiers)
#   check-asserts.sh --lint <test-file>          -> {"unique_ids":[...], "no_unique_ref":["AC-2",...],
#                                                   "ex_with_issue_tag":["EX-1",...]}: AC and IN blocks naming no
#                                                   identifier the file declares with unique( — informational
#                                                   (docs/test-authoring.md); EX blocks whose test carries an
#                                                   exact issue-<n> tag, so AC runs select them — fix before
#                                                   red-green (docs/explorations.md → Tests)
#   check-asserts.sh --heal-check <old-file> <new-file> [<criteria-file>…]
#                                                -> {"ok", "changes":[{block, old, new}], "refused":[reason]}: the
#                                                   guard of a heal (docs/triage.md → Healing rules). The AC and IN
#                                                   blocks of both files, compared token by token (whitespace and
#                                                   comments aside), may differ only inside locator calls — a chain
#                                                   of getByRole, getByText, getByLabel, getByPlaceholder,
#                                                   getByAltText, getByTitle, getByTestId, locator, filter, first,
#                                                   last, nth, and, or and their arguments; a matcher, its
#                                                   arguments, a criterion() argument or anything else that differs
#                                                   is refused, and so is a changed chain that drops an identifier
#                                                   it used (test data, a unique() name) or whose changed string
#                                                   stands, as whole words and in any case, in the criterion's Then
#                                                   (criterion()'s own argument) or, from <criteria-file>, its
#                                                   section's `quote:`, `Then` or `Goal` line: that string is the
#                                                   expected value. Exit 1 when refused.
#
# Read-only. Exit 0 unless the arguments are wrong (2) or a heal is refused (1).

set -u
export LC_ALL=C

HOME_DIR="${HOME:-/home/agent}"
WORK="${WORK_DIR:-$HOME_DIR/work}"
SUITE="$WORK/suite"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib/state.sh" || { echo "cannot source lib/state.sh" >&2; exit 2; }

# Concatenated, whitespace-normalized <kind> blocks (AC or EX) in file order, each
# prefixed with its id.
blocks() { # <AC|EX|(AC|IN)> <file> — <kind> is an awk regex
  awk -v k="$1" '
    $0 ~ "//[ \t]*" k "-[0-9]+[ \t]+begin" { id=$0; sub(/.*\/\/[ \t]*/, "", id); sub(/[ \t]+begin.*/, "", id); on=1; print "#" id; next }
    $0 ~ "//[ \t]*" k "-[0-9]+[ \t]+end"   { on=0; next }
    on { gsub(/[ \t]+/, " "); sub(/^ /, ""); sub(/ $/, ""); if (length($0)) print }
  ' "$2"
}

file_hash() { # <file> [EX] — default the frozen blocks, AC and IN
  local b; b="$(blocks "${2:-(AC|IN)}" "$1")"
  [ -n "$b" ] || { echo none; return; }
  text_hash "$b"
}

# Identifiers declared as `const|let|var <id> = [await] unique(`, one per line.
unique_ids() {
  grep -oE '(const|let|var)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=[[:space:]]*(await[[:space:]]+)?unique\(' "$1" \
    | sed -E 's/^(const|let|var)[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\2/' | sort -u
}

# AC and IN ids, one per line, whose block mentions none of the identifiers (space-separated) —
# an object key (`{ name: … }`) or a property (`x.name`) is not a mention.
lint_blocks() { # <file> <ids>
  awk -v ids="$2" '
    BEGIN { n = split(ids, I, " ") }
    match($0, /\/\/[ \t]*(AC|IN)-[0-9]+[ \t]+begin/) { id=$0; sub(/.*\/\/[ \t]*/, "", id); sub(/[ \t]+begin.*/, "", id); on=1; hit=0; next }
    match($0, /\/\/[ \t]*(AC|IN)-[0-9]+[ \t]+end/)   { if (on && !hit) print id; on=0; next }
    on { l=$0; gsub(/[A-Za-z_][A-Za-z0-9_]*[ \t]*:/, "", l); gsub(/\.[A-Za-z_][A-Za-z0-9_]*/, "", l)  # object keys, .props
         for (i = 1; i <= n; i++) if (I[i] != "" && match(l, "(^|[^A-Za-z0-9_])" I[i] "([^A-Za-z0-9_]|$)")) hit=1 }
  ' "$1"
}

# EX ids, one per line, whose test — the nearest `tags:` line above the block — carries an
# exact `issue-<n>` tag (an exploration's tag is `issue-<n>-ex`).
ex_with_issue_tag() { # <file>
  awk -v q="'" '
    /tags[ \t]*:/ { t = $0 }
    match($0, /\/\/[ \t]*EX-[0-9]+[ \t]+begin/) { id=$0; sub(/.*\/\/[ \t]*/, "", id); sub(/[ \t]+begin.*/, "", id)
      if (t ~ ("[\"`" q "]issue-[0-9]+[\"`" q "]")) print id }
  ' "$1"
}

case "${1:-}" in
  --lint)
    [ -f "${2:-}" ] || { echo "usage: $0 --lint <test-file>" >&2; exit 2; }
    ids="$(unique_ids "$2")"
    jq -nc --arg ids "$ids" --arg bad "$(lint_blocks "$2" "$(printf '%s' "$ids" | tr '\n' ' ')")" --arg ex "$(ex_with_issue_tag "$2")" \
      '{unique_ids: ($ids | split("\n") | map(select(length > 0))), no_unique_ref: ($bad | split("\n") | map(select(length > 0))),
        ex_with_issue_tag: ($ex | split("\n") | map(select(length > 0)))}' ;;
  --hash)
    [ -f "${2:-}" ] || { echo "usage: $0 --hash <test-file>" >&2; exit 2; }
    file_hash "$2" ;;
  --ex-hash)
    [ -f "${2:-}" ] || { echo "usage: $0 --ex-hash <test-file>" >&2; exit 2; }
    file_hash "$2" EX ;;
  --agent-asserts)
    [ -f "${2:-}" ] || { echo "usage: $0 --agent-asserts <test-file>" >&2; exit 2; }
    blocks "(AC|IN)" "$2" | awk '/^#(AC|IN)-[0-9]/ {id=substr($0, 2); next} /agent\.assert/ && !seen[id]++ {print id}' ;;
  --json)
    drift='[]'; unmarked='[]'
    while IFS= read -r row; do
      [ -n "$row" ] || continue
      t="$(cell "$row" 1)"; tier="$(cell "$row" 3)"; want="$(cell "$row" 4)"
      [ "$tier" = regression ] || continue
      f="$SUITE/$t"
      if [ ! -f "$f" ]; then
        drift="$(printf '%s' "$drift" | jq -c --arg t "$t" '. + [{test:$t, problem:"file missing"}]')"; continue
      fi
      got="$(file_hash "$f")"
      if [ "$got" = none ]; then
        unmarked="$(printf '%s' "$unmarked" | jq -c --arg t "$t" '. + [$t]')"
      elif [ "$got" != "$want" ]; then
        drift="$(printf '%s' "$drift" | jq -c --arg t "$t" --arg w "$want" --arg g "$got" '. + [{test:$t, expected:$w, actual:$g}]')"
      fi
    done < <(table_rows "$WORK/SUITE.md")
    jq -nc --argjson d "$drift" --argjson u "$unmarked" '{drift:$d, unmarked:$u}' ;;
  --heal-check)
    [ -f "${2:-}" ] && [ -f "${3:-}" ] || { echo "usage: $0 --heal-check <old-file> <new-file> [<criteria-file>…]" >&2; exit 2; }
    command -v node >/dev/null || { echo "--heal-check needs node" >&2; exit 2; }
    shift; node - "$@" <<'JS'
const fs = require('fs');
const [oldPath, newPath, ...critPaths] = process.argv.slice(2);
const LOC = new Set(['getByRole', 'getByText', 'getByLabel', 'getByPlaceholder', 'getByAltText', 'getByTitle', 'getByTestId',
  'locator', 'filter', 'first', 'last', 'nth', 'and', 'or']);
const BEGIN = /\/\/[ \t]*((?:AC|IN)-\d+)[ \t]+begin/; const END = /\/\/[ \t]*(?:AC|IN)-\d+[ \t]+end/;
const blocks = (text) => { const out = []; let cur = null;
  for (const l of text.split('\n')) { const m = BEGIN.exec(l); if (m) { cur = { id: m[1], src: [] }; out.push(cur); } else if (END.test(l)) cur = null; else if (cur) cur.src.push(l); }
  return out.map((b) => ({ id: b.id, toks: tokens(b.src.join('\n')) })); };
// Strings, templates and regular expressions are one token (k 's'); comments and whitespace none.
function tokens(src) {
  const t = []; let i = 0; const n = src.length;
  const regexOk = () => { const p = t[t.length - 1]; return !p || (p.k === 'p' && !')]}'.includes(p.v)) || (p.k === 'id' && ['return', 'await', 'typeof', 'case'].includes(p.v)); };
  while (i < n) {
    const c = src[i]; let j = i + 1;
    if (/\s/.test(c)) { i++; continue; }
    if (src.startsWith('//', i)) { j = src.indexOf('\n', i); i = j < 0 ? n : j; continue; }
    if (src.startsWith('/*', i)) { j = src.indexOf('*/', i + 2); i = j < 0 ? n : j + 2; continue; }
    if (c === '"' || c === "'") { while (j < n && src[j] !== c && src[j] !== '\n') j += src[j] === '\\' ? 2 : 1; t.push({ k: 's', v: src.slice(i, j + 1) }); i = j + 1; continue; }
    if (c === '`') { let d = 0; while (j < n && !(d === 0 && src[j] === '`')) { if (src[j] === '\\') { j += 2; continue; } if (src.startsWith('${', j)) { d++; j += 2; continue; } if (d && src[j] === '{') d++; if (d && src[j] === '}') d--; j++; }
      t.push({ k: 's', v: src.slice(i, j + 1) }); i = j + 1; continue; }
    if (c === '/' && regexOk()) { let cls = false; while (j < n && src[j] !== '\n') { if (src[j] === '\\') { j += 2; continue; } if (src[j] === '[') cls = true; else if (src[j] === ']') cls = false; else if (src[j] === '/' && !cls) break; j++; }
      j++; while (j < n && /[a-z]/i.test(src[j])) j++; t.push({ k: 's', v: src.slice(i, j) }); i = j; continue; }
    if (/[A-Za-z_$]/.test(c)) { while (j < n && /[\w$]/.test(src[j])) j++; t.push({ k: 'id', v: src.slice(i, j) }); i = j; continue; }
    if (/[0-9]/.test(c)) { while (j < n && /[\w.]/.test(src[j])) j++; t.push({ k: 'n', v: src.slice(i, j) }); i = j; continue; }
    t.push({ k: 'p', v: c }); i++;
  }
  return t;
}
// The block with each locator chain as one placeholder, and the chains themselves.
const locAt = (t, i) => (t[i]?.v === '.' && t[i + 1]?.k === 'id' && LOC.has(t[i + 1].v) && t[i + 2]?.v === '(') ? i + 2
  : (t[i]?.k === 'id' && LOC.has(t[i].v) && t[i + 1]?.v === '(' && t[i - 1]?.v !== '.') ? i + 1 : -1;
function shape(t) {
  const skel = []; const chains = []; let i = 0;
  while (i < t.length) {
    if (locAt(t, i) < 0) { skel.push(`${t[i].k}:${t[i].v}`); i++; continue; }
    const start = i; let p;
    while ((p = locAt(t, i)) >= 0) { let d = 0; i = p; do { if (t[i].v === '(') d++; else if (t[i].v === ')') d--; i++; } while (d > 0 && i < t.length); }
    chains.push(t.slice(start, i)); skel.push('LOC');
  }
  return { skel, chains };
}
const text = (ts) => ts.reduce((s, x, k) => s + (k && /\w$/.test(s) && /^\w/.test(x.v) ? ' ' : '') + x.v, '');
const strings = (ts) => ts.filter((x) => x.k === 's').map((x) => x.v);
// Identifiers a chain uses as data: not a locator name, an object key or a property; ${…} of its templates too.
const refs = (ts) => new Set([
  ...ts.filter((x, k) => x.k === 'id' && !LOC.has(x.v) && ts[k + 1]?.v !== ':' && ts[k - 1]?.v !== '.' && !['true', 'false', 'null', 'undefined'].includes(x.v)).map((x) => x.v),
  ...strings(ts).flatMap((s) => [...s.matchAll(/\$\{([^}]*)\}/g)].flatMap((m) => m[1].match(/[A-Za-z_$][\w$]*/g) ?? []))]);
const norm = (s) => s.toLowerCase().replace(/\s+/g, ' ').trim();
const literal = (s) => (s[0] === '/' ? s.replace(/^\/|\/[a-z]*$/gi, '') : s.slice(1, -1));
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const contains = (hay, s) => { const x = norm(literal(s)); return /[\p{L}\p{N}]/u.test(x) && !s.includes('${')
  && new RegExp(`(^|[^\\p{L}\\p{N}])${esc(x)}($|[^\\p{L}\\p{N}])`, 'u').test(hay); };
// The criterion's words from a criteria or intent file: its section's quote, Then and Goal lines (every
// such line of the file when it has no section of that id).
const crit = critPaths.map((p) => fs.readFileSync(p, 'utf8').split('\n'));
function words(id) {
  const keep = (ls) => ls.filter((l) => /^(quote:|Then |Goal )/.test(l.trim())).map((l) => l.trim().replace(/^quote:\s*/, ''));
  return crit.flatMap((ls) => { const a = ls.findIndex((l) => new RegExp(`^##\\s+${id}\\b`).test(l));
    if (a < 0) return keep(ls); const b = ls.findIndex((l, k) => k > a && /^## /.test(l)); return keep(ls.slice(a, b < 0 ? undefined : b)); });
}
const oldB = blocks(fs.readFileSync(oldPath, 'utf8')); const newB = blocks(fs.readFileSync(newPath, 'utf8'));
const changes = []; const refused = [];
if (!oldB.length) refused.push('no AC or IN block in the old file');
if (oldB.map((b) => b.id).join() !== newB.map((b) => b.id).join()) refused.push(`the blocks differ: ${oldB.map((b) => b.id).join(', ') || 'none'} → ${newB.map((b) => b.id).join(', ') || 'none'}`);
else oldB.forEach((ob, k) => {
  const a = shape(ob.toks); const b = shape(newB[k].toks);
  if (a.skel.join('\u0000') !== b.skel.join('\u0000')) {
    let i = 0; while (a.skel[i] === b.skel[i]) i++;
    const at = (s) => s.slice(Math.max(0, i - 2), i + 3).map((x) => (x === 'LOC' ? '<locator>' : x.replace(/^\w+:/, ''))).join(' ');
    refused.push(`${ob.id}: a change outside a locator call: "${at(a.skel)}" → "${at(b.skel)}"`); return;
  }
  const said = norm([...criterionThen(ob.toks), ...words(ob.id)].join(' \n '));
  a.chains.forEach((oc, j) => {
    const nc = b.chains[j]; if (text(oc) === text(nc)) return;
    changes.push({ block: ob.id, old: text(oc), new: text(nc) });
    const nr = refs(nc); const lost = [...refs(oc)].filter((r) => !nr.has(r));
    if (lost.length) refused.push(`${ob.id}: the locator no longer uses ${lost.join(', ')} (test data): ${text(oc)} → ${text(nc)}`);
    const os = strings(oc); const ns = strings(nc);
    for (const s of [...os.filter((x) => !ns.includes(x)), ...ns.filter((x) => !os.includes(x))])
      if (contains(said, s)) refused.push(`${ob.id}: ${s} is in the criterion's Then or quote — the expected value, not a locator`);
  });
});
function criterionThen(ts) { const out = []; ts.forEach((x, k) => { if (x.v === 'criterion' && ts[k + 1]?.v === '(') for (let j = k + 2; j < ts.length && ts[j].v !== '{' && ts[j].v !== ')'; j++) if (ts[j].k === 's') out.push(literal(ts[j].v)); }); return out; }
console.log(JSON.stringify({ ok: !refused.length, changes, refused }));
process.exit(refused.length ? 1 : 0);
JS
    exit $? ;;
  *) echo "usage: $0 --hash <test-file> | --ex-hash <test-file> | --agent-asserts <test-file> | --json | --lint <test-file> | --heal-check <old> <new> [<criteria>…]" >&2; exit 2 ;;
esac
