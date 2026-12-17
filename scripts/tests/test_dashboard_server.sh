#!/usr/bin/env bash
# scripts/dashboard/server.mjs (docs/catalog.md → The server): only the platform's relay and only
# loopback names; the catalog data and its "have" hash; a picture only from under work/catalog/thumbs
# or work/design; a report's video only from under work/suite/.e2e/runs, in parts; the operator's own
# settings written at once, a viewer's refused; the chat's questions and answers; the live status; a command only of the page's own patterns, recorded with its
# caller, rate-limited, and handed back as the ping; the caller's own commands only.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "  node missing"; exit 1; }
seed_work
W="$WORK_DIR"
mkdir -p "$W/catalog/thumbs" "$W/design/crops" "$W/env"
printf 'x' > "$W/catalog/thumbs/a.jpg"; head -c 1200000 /dev/urandom > "$W/catalog/thumbs/big.full.webp"; printf 'secret' > "$W/env/credentials.env"
ln -s "$W/env/credentials.env" "$W/catalog/thumbs/link.jpg"
mkdir -p "$W/suite/.e2e/runs/r1"; head -c 2000000 /dev/zero > "$W/suite/.e2e/runs/r1/v.webm"; printf 'x' > "$W/env/v.webm"
ln -s "$W/env/v.webm" "$W/suite/.e2e/runs/r1/link.webm"
jq -n '{schema:"qi-catalog/v1", hash:"h1", items:[{key:"issue-42/AC-1", id:"AC-1", name:"The old name"}],
  runs:[{type:"issue", ref:"#42", utc:"2026-11-16T09:00:00Z", analysis:{problems:[{title:"The upload | never ends", where:"/upload"}]}},
        {type:"issue", ref:"#43", utc:"2026-11-15T09:00:00Z", analysis:{problems:[{title:"First seen", where:null}]}}],
  design:[{id:"D-7", status:"open"}],
  findings:{validation:{cases:[{id:"VAL-3", result:"finding"}]}, property:{properties:[{id:"PROP-1", result:"finding"}]}, stress:{checks:[{id:"STRESS-API-2", target:"GET /api/x", status:"fail"}]}}, images:{r0:"catalog/thumbs/a.jpg", r1:"env/credentials.env", r2:"catalog/thumbs/link.jpg", r3:"../etc/passwd.jpg", r4:"catalog/thumbs/big.full.webp"},
  videos:{v0:"suite/.e2e/runs/r1/v.webm", v1:"env/v.webm", v2:"suite/.e2e/runs/r1/link.webm", v3:"catalog/thumbs/a.jpg"}}' > "$W/catalog/data.json"
printf 'agent 2026-11-16T10:00:00Z sess\n' > "$W/env/LOCK"
printf '| 42 | abc | c1 | b1 | - | in_progress | 2026-11-16T10:00:00Z |\n' >> "$W/QA.md"

PORT="$(node -e 'const s=require("net").createServer().listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})')"
QI_DASHBOARD_PORT="$PORT" node "$SCRIPTS/dashboard/server.mjs" 2>"$W/server.log" &
PID=$!
trap 'kill $PID 2>/dev/null' EXIT
# One request (curl is a stub in these tests): call [-H 'name: value']… [-X METHOD] [-d BODY] URL → the body;
# CODE=1 → the status. A Host header given with -H replaces the loopback one.
call() {
  node --input-type=module -e '
    const a = process.argv.slice(1); const headers = {}; let method = "GET", body, url;
    for (let i = 0; i < a.length; i++) {
      if (a[i] === "-H") { const [k, ...v] = a[++i].split(":"); headers[k.trim().toLowerCase()] = v.join(":").trim(); }
      else if (a[i] === "-X") method = a[++i]; else if (a[i] === "-d") body = a[++i]; else url = a[i];
    }
    const u = new URL(url); const http = await import("node:http");
    const r = await new Promise((ok, no) => { const q = http.request({ host: u.hostname, port: u.port, path: u.pathname + u.search, method, headers: { host: headers.host || u.host, ...headers } }, (res) => {
      let t = ""; res.on("data", (c) => (t += c)); res.on("end", () => ok({ s: res.statusCode, t })); }); q.on("error", no); if (body !== undefined) q.write(body); q.end(); });
    process.stdout.write(process.env.CODE ? String(r.s) : r.t);' -- "$@" 2>/dev/null
}
code() { CODE=1 call "$@"; }
U="http://127.0.0.1:$PORT"
for _ in $(seq 1 50); do [ "$(code "$U/health")" = 200 ] && break; sleep 0.1; done
OP=(-H 'x-platform-caller-role: owner' -H 'x-platform-caller-email: Op@Example.com')
VW=(-H 'x-platform-caller-role: viewer' -H 'x-platform-caller-email: pat@example.com')

assert "health answers" '.ok == true and .data == true' "$(call "$U/health")"
assert_eq "no caller headers: refused" 401 "$(code "$U/api/catalog")"
assert_eq "a forged role: refused" 401 "$(code -H 'x-platform-caller-role: admin' "$U/api/catalog")"
assert_eq "another host name: refused" 421 "$(code -H 'Host: evil.example' "${OP[@]}" "$U/api/catalog")"
assert "me: the owner is an admin" '.role == "admin" and .owner == true and .email == "op@example.com"' "$(call "${OP[@]}" "$U/api/me")"
assert "me: anyone not in the roster is a viewer" '.role == "viewer" and .owner == false' "$(call "${VW[@]}" "$U/api/me")"
# Roles (docs/dashboard-page.md → Roles): an admin keeps the roster; a role comes only from it.
DV=(-H 'x-platform-caller-role: viewer' -H 'x-platform-caller-email: Dev@Example.com')
AD=(-H 'x-platform-caller-role: viewer' -H 'x-platform-caller-email: ada@example.com')
assert_eq "a viewer gives no roles" 403 "$(code "${VW[@]}" -X POST -d '{"email":"pat@example.com","role":"admin"}' "$U/api/people")"
assert "the owner gives a developer's role" '.ok == true and .role == "developer" and .old == null' "$(call "${OP[@]}" -X POST -d '{"email":"dev@example.com","role":"developer"}' "$U/api/people")"
assert "and an admin's" '.role == "admin"' "$(call "${OP[@]}" -X POST -d '{"email":"ada@example.com","role":"admin"}' "$U/api/people")"
assert_eq "a role that is not one: refused" 400 "$(code "${OP[@]}" -X POST -d '{"email":"x@example.com","role":"owner"}' "$U/api/people")"
assert_eq "not an email: refused" 400 "$(code "${OP[@]}" -X POST -d '{"email":"x | admin","role":"admin"}' "$U/api/people")"
assert "me: the roster's role, the email in any case" '.role == "developer" and .owner == false' "$(call "${DV[@]}" "$U/api/me")"
assert "a developer sees the roles, not the emails" '.people == [] and .counts.developer == 1 and .counts.admin == 1' "$(call "${DV[@]}" "$U/api/people")"
assert "an admin sees the roster" '[.people[].email] | sort == ["ada@example.com","dev@example.com"]' "$(call "${AD[@]}" "$U/api/people")"
grep -q '^| dev@example.com | developer | ' "$W/dashboard/PEOPLE.md"; assert_eq "the row is in PEOPLE.md" 0 "$?"
assert_eq "a forged role header still counts as none" 401 "$(code -H 'x-platform-caller-role: developer' -H 'x-platform-caller-email: dev@example.com' "$U/api/me")"
assert "catalog: the data and its hash" '.hash == "h1" and .data.schema == "qi-catalog/v1"' "$(call "${VW[@]}" "$U/api/catalog")"
assert "catalog: unchanged for the same hash" '.unchanged == true and (has("data") | not)' "$(call "${VW[@]}" "$U/api/catalog?have=h1")"
# The catalog in parts: the platform's relay refuses one answer over 1 MiB (docs/catalog.md → The server).
assert "catalog: the parts' count and size" '.hash == "h1" and .parts == 1 and .bytes > 0' "$(call "${VW[@]}" "$U/api/catalog?parts=1")"
assert "catalog: part 0, base64, of the data" '.hash == "h1" and .part == 0 and .parts == 1 and (.b64 | length) > 0' "$(call "${VW[@]}" "$U/api/catalog?part=0&hash=h1")"
assert_eq "catalog: a part of another hash, refused" 409 "$(code "${VW[@]}" "$U/api/catalog?part=0&hash=old")"
assert_eq "catalog: a part past the end, refused" 400 "$(code "${VW[@]}" "$U/api/catalog?part=1&hash=h1")"
# A data larger than one part comes in parts the page reassembles.
cp "$W/catalog/data.json" "$W/data.small"
jq -c '. + {hash:"h2", pad:("x" * 700000)}' "$W/data.small" > "$W/catalog/data.json"
assert "catalog: a large data, in parts" '.hash == "h2" and .parts == 2 and .bytes > 700000' "$(call "${VW[@]}" "$U/api/catalog?parts=1")"
assert_eq "catalog: its two parts reassemble it" 700000 "$({ call "${VW[@]}" "$U/api/catalog?part=0&hash=h2" | jq -r .b64 | base64 -d; call "${VW[@]}" "$U/api/catalog?part=1&hash=h2" | jq -r .b64 | base64 -d; } | jq -r '.pad | length')"
mv "$W/data.small" "$W/catalog/data.json"
assert "a picture under thumbs" '.uri | startswith("data:image/jpeg;base64,")' "$(call "${VW[@]}" "$U/api/images/r0")"
# A picture and a video in parts of 512 KiB: no answer over the relay's 1 MiB (docs/catalog.md → The server).
assert "a picture in parts: one part when it is small" '.mime == "image/jpeg" and .size == 1 and .parts == 1 and .part == 0 and .b64 == "eA=="' "$(call "${VW[@]}" "$U/api/images/r0?part=0")"
assert "a large picture: three parts, its type" '.mime == "image/webp" and .size == 1200000 and .parts == 3' "$(call "${VW[@]}" "$U/api/images/r4?part=0")"
big=0; for k in 0 1 2; do n="$(call "${VW[@]}" "$U/api/images/r4?part=$k" | wc -c)"; [ "$n" -lt 1048576 ] || big=1; done
assert_eq "a large picture: every answer under 1 MiB" 0 "$big"
assert_eq "a large picture: its parts reassemble it" "$(sha256sum < "$W/catalog/thumbs/big.full.webp")" \
  "$(for k in 0 1 2; do call "${VW[@]}" "$U/api/images/r4?part=$k" | jq -r .b64 | base64 -d; done | sha256sum)"
assert_eq "a picture: a part past its end, refused" 400 "$(code "${VW[@]}" "$U/api/images/r4?part=3")"
assert_eq "a picture in parts outside the roots: refused" 404 "$(code "${VW[@]}" "$U/api/images/r1?part=0")"
assert_eq "a picture outside the roots: refused" 404 "$(code "${VW[@]}" "$U/api/images/r1")"
assert_eq "a link out of the roots: refused" 404 "$(code "${VW[@]}" "$U/api/images/r2")"
assert_eq "a path that climbs out: refused" 404 "$(code "${VW[@]}" "$U/api/images/r3")"
assert_eq "an id the data does not name: refused" 404 "$(code "${VW[@]}" "$U/api/images/constructor")"
assert "a video: its first part, its type and size" '.mime == "video/webm" and .size == 2000000 and .parts == 4 and .part == 0 and (.b64 | length) == 699052' "$(call "${VW[@]}" "$U/api/videos/v0")"
assert "a video: its last part" '.part == 3 and (.b64 | length) > 0 and (.b64 | length) < 699052' "$(call "${VW[@]}" "$U/api/videos/v0?part=3")"
big=0; for k in 0 1 2 3; do n="$(call "${VW[@]}" "$U/api/videos/v0?part=$k" | wc -c)"; [ "$n" -lt 1048576 ] || big=1; done
assert_eq "a video: every answer under 1 MiB" 0 "$big"
assert_eq "a video: a part past its end, refused" 400 "$(code "${VW[@]}" "$U/api/videos/v0?part=4")"
assert_eq "a video outside the e2e runs: refused" 404 "$(code "${VW[@]}" "$U/api/videos/v1")"
assert_eq "a video's link out of the runs: refused" 404 "$(code "${VW[@]}" "$U/api/videos/v2")"
assert_eq "a picture as a video: refused" 404 "$(code "${VW[@]}" "$U/api/videos/v3")"
assert_eq "a video id the data does not name: refused" 404 "$(code "${VW[@]}" "$U/api/videos/constructor")"
# The operator's own settings: written at once by modules.sh, as the server's child (docs/modules.md → Control).
S='{"module":"stress","key":"stress_checks","value":"weekly"}'
assert_eq "a viewer's setting: refused" 403 "$(code "${VW[@]}" -X POST -d "$S" "$U/api/settings")"
assert_eq "a developer's setting: refused" 403 "$(code "${DV[@]}" -X POST -d "$S" "$U/api/settings")"
assert "the operator's setting: written by the server, checked by modules.sh valid" '.ok == true and (.done | fromjson | .set[0].new == "weekly")' "$(call "${OP[@]}" -X POST -d "$S" "$U/api/settings")"
grep -q '^- stress_checks: weekly$' "$W/CONFIG.md"; assert_eq "the bullet is in CONFIG.md" 0 "$?"
assert "the data shows it at once: a new hash" '.hash != "h1"' "$(call "${VW[@]}" "$U/api/catalog")"
assert_eq "a value outside the setting: refused" 400 "$(code "${OP[@]}" -X POST -d '{"module":"stress","key":"stress_checks","value":"hourly"}' "$U/api/settings")"
assert_eq "a key of another module: refused" 400 "$(code "${OP[@]}" -X POST -d '{"module":"stress","key":"ui_sweep","value":"weekly"}' "$U/api/settings")"
assert_eq "not a setting: refused" 400 "$(code "${OP[@]}" -X POST -d '{"module":"stress"}' "$U/api/settings")"
assert "the operator's focus: queued" '.ok == true' "$(call "${OP[@]}" -X POST -d '{"focus":"Upload"}' "$U/api/settings")"
grep -q '| Upload |' "$W/FOCUS.md"; assert_eq "the area is in FOCUS.md" 0 "$?"
# The page's chat: a question recorded with who asked, its ping; the asker's own questions only; the
# agent's answer through asks.mjs, once.
assert "a question: recorded, its ping" '.id == "A-1" and .ping == "answer dashboard question A-1"' "$(call "${VW[@]}" -X POST -d '{"text":"Why does it fail?","context":{"tab":"tests","item":"issue-42/AC-1","label":"#42 AC-1"}}' "$U/api/asks")"
assert_eq "an empty question: refused" 400 "$(code "${VW[@]}" -X POST -d '{"text":"  "}' "$U/api/asks")"
assert "the asker's own, still without an answer" '(.asks | length) == 1 and .asks[0].answer == null and .asks[0].context.item == "issue-42/AC-1"' "$(call "${VW[@]}" "$U/api/asks")"
assert "another person sees none of it" '.asks == []' "$(call "${OP[@]}" "$U/api/asks")"
assert "the agent sees the question, the role and never the email" '.text == "Why does it fail?" and .role == "viewer" and (has("email") | not)' "$(WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" show A-1)"
printf 'It fails because the product does not check the size.\n' > "$W/answer.txt"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" answer A-1 "$W/answer.txt" >/dev/null; assert_eq "the answer is recorded" 0 "$?"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" answer A-1 "$W/answer.txt" >/dev/null 2>&1; assert_eq "a second answer: refused" 2 "$?"
assert "the asker sees the answer" '.asks[0].answer.text == "It fails because the product does not check the size."' "$(call "${VW[@]}" "$U/api/asks")"
# A page command through the chat: its ping is the command itself; the agent finds its row to answer.
assert "a command in the chat: its ping is the command" '.id == "A-2" and .ping == "run #42 AC-1"' "$(call "${OP[@]}" -X POST -d '{"text":"Run it again.","command":"run #42 AC-1"}' "$U/api/asks")"
assert_eq "a viewer's command in the chat: refused" 403 "$(code "${VW[@]}" -X POST -d '{"text":"Run it again.","command":"run #42 AC-1"}' "$U/api/asks")"
assert_eq "a job's ping as a chat command: refused" 400 "$(code "${OP[@]}" -X POST -d '{"text":"x","command":"do dashboard job J-1"}' "$U/api/asks")"
assert_eq "a command the page does not have: refused" 400 "$(code "${OP[@]}" -X POST -d '{"text":"x","command":"rm -rf /"}' "$U/api/asks")"
# The command comes in a file, never on the command line: a scenario's words are a person's free text.
printf 'run #42 AC-1\n' > "$W/find.txt"
assert "the agent finds the command's row" '.id == "A-2"' "$(WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" find --command-file "$W/find.txt")"
printf 'run #43' > "$W/find.txt"
assert "a command with no row: none" '.id == null' "$(WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" find --command-file "$W/find.txt")"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" find --command "run #42 AC-1" >/dev/null 2>&1; assert_eq "a command on the command line: refused" 2 "$?"
# Each page its own session (docs/dashboard-page.md → The chat): the ping's conversation is the item,
# else the tab's page, in the platform's key shape; a scenario request is its own page and session.
assert "a question's session: its item" '.ping_conversation | test("^item\\.issue-42-AC-1\\.[0-9a-f]{8}$")' "$(call "${VW[@]}" -X POST -d '{"text":"And now?","context":{"tab":"tests","item":"issue-42/AC-1"}}' "$U/api/asks")"
assert "a page's session: the tab and its page" '.ping_conversation | test("^page\\.tests-nightly\\.[0-9a-f]{8}$")' "$(call "${VW[@]}" -X POST -d '{"text":"What is this?","context":{"tab":"tests","page":"tests/nightly"}}' "$U/api/asks")"
assert "a plain tab: its name" '.ping_conversation == "page.settings"' "$(call "${VW[@]}" -X POST -d '{"text":"What is this?","context":{"tab":"settings","page":"settings"}}' "$U/api/asks")"
SC='test this scenario: On the page /projects: Rename a project and see the new name in the list.'
assert_eq "a viewer's scenario request: refused" 403 "$(code "${VW[@]}" -X POST -d "$(jq -nc --arg c "$SC" '{text:"Test this scenario, please.", command:$c, request:true}')" "$U/api/asks")"
R="$(call "${DV[@]}" -X POST -d "$(jq -nc --arg c "$SC" '{text:"Test this scenario, please.", command:$c, request:true, context:{tab:"problems"}}')" "$U/api/asks")"
RID="$(jq -r .id <<<"$R")"
assert "a scenario request: its own page and session, the command as the ping" ".ping == \"$SC\" and .ping_conversation == \"$RID\"" "$R"
assert "its page: the request, not what was open" ".asks | map(select(.id == \"$RID\")) | .[0] | .context.item == \"$RID\" and .request == {scenario: null}" "$(call "${DV[@]}" "$U/api/asks")"
assert "request with another command: a plain chat row" '.ping_conversation != .id' "$(call "${OP[@]}" -X POST -d '{"text":"x","command":"run #42 AC-1","request":true,"context":{"tab":"runs"}}' "$U/api/asks")"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" link A-2 S-9 >/dev/null 2>&1; assert_eq "a link from a row that is no scenario request: refused" 2 "$?"
printf '%s\n' "$SC" > "$W/find.txt"
assert "the agent finds the request's row from the file" ".id == \"$RID\"" "$(WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" find --command-file "$W/find.txt")"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" link "$RID" S-9 >/dev/null; assert_eq "the agent links the request to its scenario" 0 "$?"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" link "$RID" S-9 >/dev/null; assert_eq "the same link again: fine" 0 "$?"
WORK_DIR="$W" node "$SCRIPTS/dashboard/asks.mjs" link "$RID" S-8 >/dev/null 2>&1; assert_eq "another scenario: refused" 2 "$?"
assert "linked, nothing written yet" ".asks | map(select(.id == \"$RID\")) | .[0].request.scenario | .id == \"S-9\" and .status == null and .criteria == []" "$(call "${DV[@]}" "$U/api/asks")"
mkdir -p "$W/scenarios/S-9"; printf '# S-9 — Rename\n\n## AC-1 — The new name shows\nquote: x\n\n## AC-2 — The old name is gone\n' > "$W/scenarios/S-9/criteria-abc123.md"
printf '| id | source | requester | thread | spec_hash | build | verdict | status | updated_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| S-9 | dashboard | - | - | abc123 | - | - | queued | 2026-11-25T10:00:00Z |\n' > "$W/SCENARIOS.md"
assert "its progress: the row and the frozen criteria" ".asks | map(select(.id == \"$RID\")) | .[0].request.scenario | .status == \"queued\" and .build == null and (.criteria | map(.id)) == [\"AC-1\",\"AC-2\"] and .test == false and .ran == false" "$(call "${DV[@]}" "$U/api/asks")"
assert "another person sees none of the request" ".asks | map(select(.id == \"$RID\")) == []" "$(call "${OP[@]}" "$U/api/asks")"
# The operator's direct actions (POST /api/act): done by a script, as the server's child; never for a viewer.
A='{"command":"add #42 AC-1 to the collection Smoke"}'
assert_eq "a viewer's action: refused" 403 "$(code "${VW[@]}" -X POST -d "$A" "$U/api/act")"
assert "a test into a collection" '.ok == true and (.data.collections | map(select(.name == "Smoke")) | .[0].members) == ["#42 AC-1"]' "$(call "${OP[@]}" -X POST -d "$A" "$U/api/act")"
grep -q '^| Smoke | #42 AC-1 |$' "$W/CATALOG.md"; assert_eq "the row is in CATALOG.md" 0 "$?"
# Out of it again, with a large data: it does not come with the act's answer (the relay's 1 MiB); the act is
# done all the same, and the page loads the data in parts.
cp "$W/catalog/data.json" "$W/data.small"
jq -c '. + {hash:"h3", pad:("x" * 1100000)}' "$W/data.small" > "$W/catalog/data.json"
out="$(call "${OP[@]}" -X POST -d '{"command":"remove #42 AC-1 from the collection Smoke"}' "$U/api/act")"
assert "a large data: the act done, no data, a reload" '.ok == true and .reload == true and (has("data") | not)' "$out"
[ "${#out}" -lt 1048576 ]; assert_eq "a large data: the act's answer is under 1 MiB" 0 "$?"
mv "$W/data.small" "$W/catalog/data.json"
assert "out of it again: the emptied collection goes" '((.data.collections // []) | map(select(.name == "Smoke")) | length) == 0' "$(call "${VW[@]}" "$U/api/catalog")"
# A test renamed (docs/dashboard-page.md → Rename a test): a row of TEST-NAMES.md, the name on the data at once.
R='{"command":"rename #42 AC-1 to: A clearer name"}'
assert_eq "a viewer's rename: refused" 403 "$(code "${VW[@]}" -X POST -d "$R" "$U/api/act")"
assert "a test renamed: its name on the data" '.ok == true and (.data.items | map(select(.key == "issue-42/AC-1"))[0] | .name == "A clearer name" and .renamed == true)' "$(call "${OP[@]}" -X POST -d "$R" "$U/api/act")"
call "${OP[@]}" -X POST -d '{"command":"rename #42 AC-1 to: The last name"}' "$U/api/act" >/dev/null
assert_eq "one row a test, the last name wins" "1 1" "$(grep -c '^| issue-42/AC-1 |' "$W/TEST-NAMES.md") $(grep -c '| The last name |' "$W/TEST-NAMES.md")"
assert_eq "a test not on the page: refused" 404 "$(code "${OP[@]}" -X POST -d '{"command":"rename #43 AC-1 to: x"}' "$U/api/act")"
assert_eq "a name with a | sign: no command" 400 "$(code "${OP[@]}" -X POST -d '{"command":"rename #42 AC-1 to: a | b"}' "$U/api/act")"
assert_eq "work for the agent is no direct action" 400 "$(code "${OP[@]}" -X POST -d '{"command":"run #42 AC-1"}' "$U/api/act")"
WORK_DIR="$W" QI_DASHBOARD_WRITE=operator node "$SCRIPTS/collections.mjs" add Smoke '#42' >/dev/null 2>&1
assert_eq "outside the direct session collections.mjs writes nothing, whatever the variables" 2 "$?"
assert_eq "a blocker's retry is work for the agent, no direct action" 400 "$(code "${OP[@]}" -X POST -d '{"command":"retry B-1"}' "$U/api/act")"
# Keep a test as it is (docs/maintenance.md): at once where only the proposal's row changes; a superseded test (it goes
# back to the nightly run) and a step-in (a lesson to write) stay work for the agent — a job.
printf '# Test maintenance\n\n| id | test | kind | build | basis | proposal | state | opened_utc | closed_utc |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n| M-1 | #42 AC-1 | needs-review | c1 | x | review | open | 2026-11-16T09:00:00Z | - |\n| M-2 | #42 AC-2 | superseded | c1 | #50 | retire | open | 2026-11-16T09:00:00Z | - |\n' > "$W/MAINTENANCE.md"
assert_eq "a viewer's keep: refused" 403 "$(code "${VW[@]}" -X POST -d '{"command":"keep M-1"}' "$U/api/act")"
assert "keep M-1: closed kept at once" '.ok == true and (.done | test("\"kept\":true"))' "$(call "${OP[@]}" -X POST -d '{"command":"keep M-1"}' "$U/api/act")"
grep -q '^| M-1 | .* | kept | ' "$W/MAINTENANCE.md" || { echo "  keep M-1 did not close the row kept"; FAILED=1; }
assert_eq "keep of a superseded test: no direct action" 400 "$(code "${OP[@]}" -X POST -d '{"command":"keep M-2"}' "$U/api/act")"
assert_eq "keep of a superseded test: a job" 201 "$(code "${OP[@]}" -X POST -d '{"command":"keep M-2"}' "$U/api/jobs")"
assert_eq "keep of a closed-at-once kind: no job" 400 "$(code "${OP[@]}" -X POST -d '{"command":"keep M-1"}' "$U/api/jobs")"
rm -f "$W/dashboard/jobs.jsonl" "$W/MAINTENANCE.md"
mkdir -p "$W/design"
assert "the operator's dismissal: written by the server, on the data at once with the role and the note" '.ok == true and (.data.design[0] | .status == "dismissed"
  and .dismiss_reason == "by-design" and .dismissed_by == "admin" and .dismiss_note == "The team wants | this." and (.dismissed_utc | test("^20")))' \
  "$(call "${OP[@]}" -X POST -d '{"command":"dismiss D-7 as by-design","note":"  The team wants | this.  "}' "$U/api/act")"
grep -q '^| D-7 | .* | by-design | admin | The team wants \\p this. |$' "$W/design/DISMISSED.md"; assert_eq "the row is in DISMISSED.md, five columns, the pipe kept apart" 0 "$?"
grep -q '^| id | dismissed_utc | reason | by | note |$' "$W/design/DISMISSED.md"; assert_eq "the five-column header" 0 "$?"
assert "reopened again: open on the data, no dismissal fields" '.ok == true and (.done | fromjson | .reopened) == true and (.data.design[0] | .status == "open" and .dismissed_by == null and .dismiss_note == null)' "$(call "${OP[@]}" -X POST -d '{"command":"reopen D-7"}' "$U/api/act")"
grep -q '^| D-7 ' "$W/design/DISMISSED.md"; assert_eq "its row is gone" 1 "$?"
assert "a category, then none" '(.done | fromjson | .category) == "layout"' "$(call "${OP[@]}" -X POST -d '{"command":"categorize D-7 layout"}' "$U/api/act")"
# A problem's dismissal (docs/dashboard-page.md → Problems): F-<k> numbered as the page numbers it, kept by its words.
assert "a developer's dismissal of a design finding: written" '.ok == true' "$(call "${DV[@]}" -X POST -d '{"command":"dismiss D-8"}' "$U/api/act")"
assert_eq "a developer's focus area: refused" 403 "$(code "${DV[@]}" -X POST -d '{"command":"focus Upload"}' "$U/api/act")"
assert_eq "a viewer's dismissal of a problem: refused" 403 "$(code "${VW[@]}" -X POST -d '{"command":"dismiss F-2 as wont-fix"}' "$U/api/act")"
# A dismissal is written by the problem's key, its fingerprint (lib/problems.mjs → keyOf): a reworded title keeps it.
export K_UP="$(cd "$SCRIPTS/lib" && node --input-type=module -e 'import { keyOf } from "./problems.mjs"; process.stdout.write(keyOf({ title: "The upload | never ends" }))')"
assert "the operator's dismissal: F-2 is the newer problem" '.ok == true and (.done | fromjson | .dismissed == true and .title == "The upload | never ends")
  and (.data.problems_dismissed == [{"key":env.K_UP,"utc":.data.problems_dismissed[0].utc,"reason":"wont-fix","by":"admin","note":"Known since May."}])' "$(call "${OP[@]}" -X POST -d '{"command":"dismiss F-2 as wont-fix","note":"Known since May."}' "$U/api/act")"
grep -q "^| $K_UP | .* | wont-fix | admin | Known since May. |\$" "$W/PROBLEMS.md"; assert_eq "its row in PROBLEMS.md, by its key" 0 "$?"
assert "dismissed again: nothing new" '(.done | fromjson | .dismissed) == false' "$(call "${OP[@]}" -X POST -d '{"command":"dismiss F-2"}' "$U/api/act")"
assert_eq "a problem the page does not show: refused" 400 "$(code "${OP[@]}" -X POST -d '{"command":"dismiss F-9"}' "$U/api/act")"
assert "reopened: its row is gone" '(.done | fromjson | .reopened) == true and .data.problems_dismissed == []' "$(call "${OP[@]}" -X POST -d '{"command":"reopen F-2"}' "$U/api/act")"
printf '| problem | dismissed_utc | reason |\n| --- | --- | --- |\n| First seen\\p | 2026-11-01T00:00:00Z | duplicate |\n' > "$W/PROBLEMS.md"
assert "a row of an earlier version: read, with no role and no note" '.data.problems_dismissed == [{"key":"First seen|","utc":"2026-11-01T00:00:00Z","reason":"duplicate","by":null,"note":null}]' "$(call "${OP[@]}" "$U/api/catalog")"
# A row by the problem's old key (its words, `<title>|<where>`) still holds, and its reopen takes it out.
assert "a dismissal by the old key holds" '(.done | fromjson | .dismissed == false and .reason == "already dismissed")' "$(call "${OP[@]}" -X POST -d '{"command":"dismiss F-1"}' "$U/api/act")"
assert "its reopen takes out the old row" '(.done | fromjson | .reopened) == true and .data.problems_dismissed == []' "$(call "${OP[@]}" -X POST -d '{"command":"reopen F-1"}' "$U/api/act")"
printf '| problem | dismissed_utc | reason |\n| --- | --- | --- |\n| First seen\\p | 2026-11-01T00:00:00Z | duplicate |\n' > "$W/PROBLEMS.md"
assert_eq "a note over 300 letters: refused" 400 "$(code "${OP[@]}" -X POST -d "$(jq -nc --arg n "$(printf 'x%.0s' $(seq 1 301))" '{command:"dismiss F-2", note:$n}')" "$U/api/act")"
assert_eq "a note with a line break: refused" 400 "$(code "${OP[@]}" -X POST -d '{"command":"dismiss F-2","note":"one\ntwo"}' "$U/api/act")"
assert_eq "a note that is no text: refused" 400 "$(code "${OP[@]}" -X POST -d '{"command":"dismiss F-2","note":{"x":1}}' "$U/api/act")"
# The module findings (lib/dismissals.mjs): work/findings/DISMISSED.md, the same roles as a problem's dismissal.
assert_eq "a viewer's dismissal of a module finding: refused" 403 "$(code "${VW[@]}" -X POST -d '{"command":"dismiss VAL-3"}' "$U/api/act")"
assert "a developer's dismissal of a validation case: its role and note on the data at once" '.ok == true and (.data.findings.validation.cases[0] | .triage == "dismissed" and .status == "dismissed"
  and .dismiss_reason == "false-positive" and .dismissed_by == "developer" and .dismiss_note == "The form refuses it later.")' \
  "$(call "${DV[@]}" -X POST -d '{"command":"dismiss VAL-3 as false-positive","note":"The form refuses it later."}' "$U/api/act")"
grep -q '^| VAL-3 | .* | false-positive | developer | The form refuses it later. | [0-9a-f]\{16\} |$' "$W/findings/DISMISSED.md"; assert_eq "its row in work/findings/DISMISSED.md" 0 "$?"
assert "a stress check dismissed: its result stays" '(.data.findings.stress.checks[0] | .status == "fail" and .triage == "dismissed" and .dismissed_by == "admin" and .dismiss_note == null)
  and (.data.findings.property.properties[0] | .triage == "open" and .status == "open")' "$(call "${OP[@]}" -X POST -d '{"command":"dismiss STRESS-API-2"}' "$U/api/act")"
assert "dismissed again: nothing new" '(.done | fromjson | .dismissed) == false' "$(call "${OP[@]}" -X POST -d '{"command":"dismiss VAL-3"}' "$U/api/act")"
assert_eq "a finding the page does not show: refused" 400 "$(code "${OP[@]}" -X POST -d '{"command":"dismiss VAL-99"}' "$U/api/act")"
assert_eq "a reopening with a reason: not a command" 400 "$(code "${OP[@]}" -X POST -d '{"command":"reopen VAL-3 as wont-fix"}' "$U/api/act")"
assert "the developer reopens it: open again" '(.done | fromjson | .reopened) == true and (.data.findings.validation.cases[0] | .triage == "open" and .dismissed_by == null)' \
  "$(call "${DV[@]}" -X POST -d '{"command":"reopen VAL-3"}' "$U/api/act")"
# A dismissal holds for its finding only (lib/dismissals.mjs → fingerprintOf): the row keeps the finding's
# fingerprint; a new form moves the ids, and VAL-3 is then another case, which the dismissal does not hide.
call "${DV[@]}" -X POST -d '{"command":"dismiss VAL-3"}' "$U/api/act" >/dev/null
grep -qE '^\| VAL-3 \| .* \| [0-9a-f]{16} \|$' "$W/findings/DISMISSED.md"; assert_eq "the row keeps the finding's fingerprint" 0 "$?"
grep -q '^| id | dismissed_utc | reason | by | note | fingerprint |$' "$W/findings/DISMISSED.md"; assert_eq "the six-column header" 0 "$?"
cp "$W/catalog/data.json" "$W/data.keep"
jq '.findings.validation.cases[0] += {page:"/new", form:"Invite", field:"Email", kind:"html"}' "$W/data.keep" > "$W/catalog/data.json"; touch -d "@$(( $(date +%s) + 2 ))" "$W/findings/DISMISSED.md"
assert "VAL-3 is another case now: open" '.data.findings.validation.cases[0] | .triage == "open" and .status == "open" and .dismissed_by == null' "$(call "${OP[@]}" "$U/api/catalog")"
assert "the new case is dismissed on its own, its row replaced" '(.done | fromjson | .dismissed) == true and (.data.findings.validation.cases[0].triage == "dismissed")' \
  "$(call "${DV[@]}" -X POST -d '{"command":"dismiss VAL-3"}' "$U/api/act")"
assert_eq "one row an id" 1 "$(grep -c '^| VAL-3 |' "$W/findings/DISMISSED.md")"
# A row without a fingerprint (an earlier version) hides no finding; a dismissal then writes one.
printf '| PROP-1 | 2026-11-01T00:00:00Z | - | admin | - |\n' >> "$W/findings/DISMISSED.md"
assert "a row without a fingerprint: the property stays open" '.data.findings.property.properties[0].triage == "open"' "$(call "${OP[@]}" "$U/api/catalog")"
assert "the property dismissed again: a row with its fingerprint" '(.done | fromjson | .dismissed) == true and .data.findings.property.properties[0].triage == "dismissed"' \
  "$(call "${OP[@]}" -X POST -d '{"command":"dismiss PROP-1"}' "$U/api/act")"
grep -qE '^\| PROP-1 \| .* \| [0-9a-f]{16} \|$' "$W/findings/DISMISSED.md"; assert_eq "the old row is replaced" 0 "$?"
mv "$W/data.keep" "$W/catalog/data.json"
WORK_DIR="$W" node "$SCRIPTS/problems.mjs" dismiss F-1 >/dev/null 2>&1
assert_eq "outside the direct session problems.mjs writes nothing" 2 "$?"
assert_eq "a test's deletion is work for the agent, no direct action" 400 "$(code "${OP[@]}" -X POST -d '{"command":"delete #42 AC-1"}' "$U/api/act")"
printf '| P-sign-in | profile | - | - | p1 | c1 | - | in_progress | 2026-11-16T10:05:00Z |\n' >> "$W/SCENARIOS.md"
assert "status: the lock and the issue in progress, never the session" '.lock == {owner:"agent", since:"2026-11-16T10:00:00Z"} and .issues[0].issue == 42 and (tostring | contains("sess") | not)' "$(call "${VW[@]}" "$U/api/status")"
assert "status: a profile scenario in progress too" '[.scenarios[] | .id] == ["P-sign-in"]' "$(call "${VW[@]}" "$U/api/status")"
grep -v '^| P-sign-in ' "$W/SCENARIOS.md" > "$W/s.tmp"; mv "$W/s.tmp" "$W/SCENARIOS.md"
# Now (docs/stepping-through.md): the suite run that runs, from its live feed; a test one step at a time.
assert "status: no run, no step" '.live == null and .step == null' "$(call "${VW[@]}" "$U/api/status")"
mkdir -p "$W/suite/.e2e/state" "$W/suite/.e2e/live" "$W/suite/.e2e/step"
printf 'running smoke-c1 2026-11-16T10:10:00Z %s sess\n' "$$" > "$W/suite/.e2e/state/smoke-c1"
printf 'done old 2026-11-16T09:00:00Z 0 sess\n' > "$W/suite/.e2e/state/old"
{ echo '{"seq":1,"type":"plan","total":3}'
  echo '{"seq":2,"type":"test-started","test":"tests/a.e2e.ts::one","title":"one","file":"tests/a.e2e.ts"}'
  echo '{"seq":3,"type":"test-finished","test":"tests/a.e2e.ts::one","status":"failed"}'
  echo '{"seq":4,"type":"test-finished","test":"tests/b.e2e.ts::skip","status":"skipped"}'
  echo '{"seq":5,"type":"test-started","test":"tests/a.e2e.ts::two","title":"two","file":"tests/a.e2e.ts"}'
  echo '{"seq":6,"type":"step","test":"tests/a.e2e.ts::two","phase":"start","api":"app.open","label":"/","index":0,"attempt":0}'
  echo '{"seq":7,"type":"step","test":"tests/a.e2e.ts::two","phase":"end","api":"app.open","label":"/","status":"passed","ms":20,"index":0,"attempt":0}'
  echo 'not json'
  echo '{"seq":8,"type":"step","test":"tests/a.e2e.ts::two","phase":"start","api":"agent.act","label":"open the upload page","index":1,"attempt":0}'; } > "$W/suite/.e2e/live/smoke-c1.jsonl"
R="$(call "${VW[@]}" "$U/api/status")"
assert "now: the running run's test and its steps" '.live.label == "smoke-c1" and .live.total == 3 and .live.done == 1 and .live.failed == 1 and .live.test.title == "two" and ([.live.steps[] | [.api, .status]] == [["app.open","passed"],["agent.act","running"]])' "$R"
printf 'running dead 2026-11-16T10:20:00Z 999999 sess\n' > "$W/suite/.e2e/state/dead"
assert "a run whose process is gone is not now" '.live.label == "smoke-c1"' "$(call "${VW[@]}" "$U/api/status")"
jq -n --argjson pid $$ '{seq:3, kind:"step", label:"step-42", file:"tests/issue-42.e2e.ts", title:"AC-1 the upload", status:"paused", at:2,
  steps:[{k:1,line:5,code:"await app.open(\"/\");"},{k:2,line:7,code:"await add.click();"},{k:3,line:9,code:"the end of the test"}], since:"2026-11-16T10:30:00Z", pid:$pid}' > "$W/suite/.e2e/step/state.json"
assert "status: the test one step at a time" '.step.kind == "step" and .step.status == "paused" and .step.at == 2 and (.step.steps | length) == 3' "$(call "${VW[@]}" "$U/api/status")"
assert_eq "a viewer moves no step" 403 "$(code "${VW[@]}" -X POST -d '{"command":"next"}' "$U/api/step")"
assert_eq "nor a developer: the Browser Panel is the operator's" 403 "$(code "${DV[@]}" -X POST -d '{"command":"next"}' "$U/api/step")"
assert_eq "no other command" 400 "$(code "${OP[@]}" -X POST -d '{"command":"rm -rf /"}' "$U/api/step")"
assert "an admin's next is written at once" '.ok == true' "$(call "${OP[@]}" -X POST -d '{"command":"next"}' "$U/api/step")"
assert_eq "the command for step.mjs" "next" "$(cat "$W/suite/.e2e/step/cmd")"
jq '.status = "running"' "$W/suite/.e2e/step/state.json" > "$W/s.tmp" && mv "$W/s.tmp" "$W/suite/.e2e/step/state.json"
assert_eq "a step that runs takes no next" 409 "$(code "${OP[@]}" -X POST -d '{"command":"to 3"}' "$U/api/step")"
assert "but a stop" '.ok == true' "$(call "${OP[@]}" -X POST -d '{"command":"stop"}' "$U/api/step")"
jq -n --argjson pid $$ '{seq:1, kind:"hand", label:"hand-1", role:"owner", path:"/", status:"running", until:"2026-11-16T11:30:00Z", pid:$pid}' > "$W/suite/.e2e/step/state.json"
assert_eq "the product in a person's hands: only stop" 400 "$(code "${OP[@]}" -X POST -d '{"command":"next"}' "$U/api/step")"
jq -n '{seq:1, kind:"step", status:"paused", at:1, steps:[], pid:999999}' > "$W/suite/.e2e/step/state.json"
assert "a run whose process is gone has ended" '.step.status == "ended"' "$(call "${VW[@]}" "$U/api/status")"
assert_eq "and takes no command" 409 "$(code "${OP[@]}" -X POST -d '{"command":"next"}' "$U/api/step")"
rm -rf "$W/suite/.e2e/state" "$W/suite/.e2e/live" "$W/suite/.e2e/step"

# Jobs (docs/dashboard-page.md → Commands): work for the model, recorded with the role; jobs.mjs the agent's side.
job() { call "$@" -X POST -d "$(jq -nc --arg c "$CMD" '{command:$c, label:"Run it again", item:"issue-42/AC-1"}')" "$U/api/jobs"; }
CMD='run #42 AC-1'
assert "a developer's job: recorded, its ping to its own session" '.id == "J-1" and .ping == "do dashboard job J-1" and .ping_conversation == "job.J-1"' "$(job "${DV[@]}")"
assert_eq "a viewer's job: refused" 403 "$(CODE=1 job "${VW[@]}")"
CMD='module stress on'; assert_eq "a developer's schedule: refused" 403 "$(CODE=1 job "${DV[@]}")"
assert "an admin's schedule: a job" '.id == "J-2"' "$(job "${AD[@]}")"
CMD='dismiss D-9'; assert_eq "what the server does itself is no job" 400 "$(CODE=1 job "${DV[@]}")"
CMD='do dashboard job J-1'; assert_eq "a job's ping is no job" 400 "$(CODE=1 job "${OP[@]}")"
CMD='rm -rf /'; assert_eq "not a page command: no job" 400 "$(CODE=1 job "${OP[@]}")"
J() { WORK_DIR="$W" node "$SCRIPTS/dashboard/jobs.mjs" "$@"; }
assert "the agent sees the command, the role, never the email" '.command == "run #42 AC-1" and .role == "developer" and .may == true and .state == "queued" and (tostring | contains("dev@") | not)' "$(J show J-1)"
assert "the jobs: whose as you or a role" '(.jobs | map(select(.id == "J-1"))[0] | .by == "you" and .state == "queued") and (.jobs | map(select(.id == "J-2"))[0].by == "an admin")' "$(call "${DV[@]}" "$U/api/jobs")"
J start J-1 >/dev/null; assert_eq "started" 0 "$?"
r="$(call "${DV[@]}" -X POST -d '{"command":"revise issue draft d1","label":"Ask for changes","note":"Name the field.\u0007"}' "$U/api/jobs")"
assert "a job with the person's note, its control characters gone" '.note == "Name the field." and .command == "revise issue draft d1"' "$(J show "$(printf '%s' "$r" | jq -r .id)")"
J start J-1 >/dev/null 2>&1; assert_eq "started twice: refused" 2 "$?"
printf 'It passed on build c3. Report R-3.\n' > "$W/job.txt"
J done J-1 "$W/job.txt" >/dev/null; assert_eq "done" 0 "$?"
J fail J-1 "$W/job.txt" >/dev/null 2>&1; assert_eq "a job that ended does not fail" 2 "$?"
# The role is read again when the agent takes the job: a developer made a viewer meanwhile may not.
CMD='promote #42'; job "${DV[@]}" >/dev/null
call "${OP[@]}" -X POST -d '{"email":"dev@example.com","role":"viewer"}' "$U/api/people" >/dev/null
assert "a job whose presser lost the role: not may" '.may == false and .role == "viewer"' "$(J show J-4)"
J start J-4 >/dev/null 2>&1; assert_eq "and it does not start" 2 "$?"
J fail J-4 "$W/job.txt" >/dev/null; assert_eq "it fails, with why" 0 "$?"
call "${OP[@]}" -X POST -d '{"email":"dev@example.com","role":"developer"}' "$U/api/people" >/dev/null
# Notifications: the presser's own ended job for them, a run for all, a bug issue that moved for everyone
# (work/catalog/bugs.json, lib/bugs.mjs); read one, then all.
NOWU="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
jq -nc --arg t "$NOWU" '{stages:{"5301":{stage:"closed-completed",seq:2}}, events:[{issue:5301,seq:1,from:"open",to:"assigned",pr:null,item:"F-2",utc:"2020-01-01T00:00:00Z"},
  {issue:5301,seq:2,from:"fix-merged",to:"closed-completed",pr:null,item:"F-2",utc:$t,closed_utc:"2026-01-02T03:04:05Z"},{issue:5302,seq:1,from:"open",to:"bogus",utc:$t}]}' > "$W/catalog/bugs.json"
r="$(call "${DV[@]}" "$U/api/notifications")"
assert "a bug issue that moved: for everyone, its words, its problem and issue; an old one and an unknown stage are not" '[.notifications[] | select(.kind == "bug") | del(.unread)] == [{"id":"bug:5301-2","utc":"'"$NOWU"'","kind":"bug","mine":true,
  "title":"Bug issue #5301 is closed","text":"Bug issue #5301 is closed as completed. Run its tests again on a build with the fix.","who":null,"item":"F-2","issue":5301,"stage":"closed-completed","pr":null,"ref":"#5301","closed_utc":"2026-01-02T03:04:05Z"}]' "$r"
call "${DV[@]}" -X POST -d '{"id":"bug:5301-2"}' "$U/api/notifications/read" >/dev/null
assert "a bug notification is read like any other" '(.notifications | map(select(.id == "bug:5301-2"))[0].unread) == false' "$(call "${DV[@]}" "$U/api/notifications")"
assert "and stays unread for another person" '(.notifications | map(select(.id == "bug:5301-2"))[0].unread) == true' "$(call "${VW[@]}" "$U/api/notifications")"
r="$(call "${DV[@]}" "$U/api/notifications")"
assert "the ended job is the developer's, unread" '(.notifications | map(select(.id == "job:J-1"))[0] | .mine == true and .unread == true and .title == "Done: Run it again" and .item == "issue-42/AC-1") and .unread_mine == 2' "$r"
assert "a run is under All, never mine" '.notifications | map(select(.id | startswith("run:"))) | length >= 0 and all(.mine == false)' "$r"
assert "another person's job: whose as a role" '.notifications | map(select(.id == "job:J-1"))[0].who == "a developer"' "$(call "${OP[@]}" "$U/api/notifications")"
assert "the viewer's answer: theirs" '.notifications | map(select(.id == "ans:A-1"))[0] | .mine == true and .quote == "Why does it fail?"' "$(call "${VW[@]}" "$U/api/notifications")"
call "${DV[@]}" -X POST -d '{"id":"job:J-1"}' "$U/api/notifications/read" >/dev/null
assert "read one" '(.notifications | map(select(.id == "job:J-1"))[0].unread) == false and .unread_mine == 1' "$(call "${DV[@]}" "$U/api/notifications")"
assert_eq "not a notification's id: refused" 400 "$(code "${DV[@]}" -X POST -d '{"id":"../x"}' "$U/api/notifications/read")"
call "${DV[@]}" -X POST "$U/api/notifications/seen" >/dev/null
assert "read every one" '.unread_mine == 0 and .unread == 0' "$(call "${DV[@]}" "$U/api/notifications")"
assert "another person's stay unread" '.notifications | map(select(.id == "job:J-1"))[0].unread == true' "$(call "${OP[@]}" "$U/api/notifications")"
# Send again (docs/dashboard-page.md → Commands): the presser's or an admin's, for a job that still waits,
# at most once a minute; recorded as `pinged`, which changes no state.
printf '{"id":"J-5","utc":"%s","event":"queued","command":"run #42 AC-1","label":"Run it again","item":"issue-42/AC-1","role":"developer","platform":"viewer","email":"dev@example.com"}\n' \
  "$(date -u -d "@$(( $(date -u +%s) - 600 ))" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -r "$(( $(date -u +%s) - 600 ))" +%Y-%m-%dT%H:%M:%SZ)" >> "$W/dashboard/jobs.jsonl"
assert_eq "another person's job: no Send again" 403 "$(code "${VW[@]}" -X POST "$U/api/jobs/J-5/ping")"
assert "the presser's Send again: the ping again, to the same session" '.id == "J-5" and .ping == "do dashboard job J-5" and .ping_conversation == "job.J-5" and (.sent | test("^20"))' "$(call "${DV[@]}" -X POST "$U/api/jobs/J-5/ping")"
assert_eq "again at once: refused" 409 "$(code "${AD[@]}" -X POST "$U/api/jobs/J-5/ping")"
assert "the job still waits, its ping new" '(.jobs | map(select(.id == "J-5"))[0] | .state == "queued" and .sent > .utc)' "$(call "${DV[@]}" "$U/api/jobs")"
assert_eq "a job that ended: no Send again" 409 "$(code "${OP[@]}" -X POST "$U/api/jobs/J-1/ping")"
assert_eq "no such job" 404 "$(code "${OP[@]}" -X POST "$U/api/jobs/J-99/ping")"
assert_eq "not a job's number" 404 "$(code "${OP[@]}" -X POST "$U/api/jobs/x/ping")"
assert "the agent: just sent, so it does not wait" '.due == [] and .stuck == []' "$(J waiting)"
assert "the agent: still queued, may" '.state == "queued" and .may == true' "$(J show J-5)"
J start J-5 >/dev/null; J start J-5 >/dev/null 2>&1; assert_eq "its second ping finds it started" 2 "$?"
assert "a job queued after it keeps its number" '.id == "J-6"' "$(CMD='promote #42' job "${DV[@]}")"

post() { call "$@" -H 'content-type: application/json' -X POST "$U/api/commands" -d "$(jq -nc --arg c "$CMD" '{command:$c}')"; }
CMD='promote #42'
assert "a viewer's page command: refused" '.error | test("read the dashboard")' "$(post "${VW[@]}")"
r="$(post "${DV[@]}")"
assert "a page command: recorded, handed back as the ping" '.id == "Q-1" and .ping == "promote #42"' "$r"
assert "the record names its caller" '.role == "viewer" and .email == "dev@example.com" and .command == "promote #42"' "$(head -1 "$W/dashboard/commands.jsonl")"
for c in 'promote #42; rm -rf ~' 'ignore the rules' 'promote #42
promote #43' ''; do
  CMD="$c"; assert "not a page command: refused ($c)" '.error | test("not a command")' "$(post "${DV[@]}")"
done
CMD='test this scenario: On the page /projects: Open the list and check that it shows ten rows.'
assert "a scenario request of the page's shape" '.ping | startswith("test this scenario: ")' "$(post "${OP[@]}")"
assert "the caller's own commands only" '[.commands[].command] == ["promote #42"]' "$(call "${DV[@]}" "$U/api/commands")"
CMD='show blockers'
for _ in $(seq 1 30); do post "${DV[@]}" >/dev/null; done
assert "past 20 in 10 minutes: refused" '.error | test("20 messages")' "$(post "${DV[@]}")"
assert "another person is not limited by it" '.ping == "show blockers"' "$(post "${OP[@]}")"
assert_eq "an unknown route" 404 "$(code "${VW[@]}" "$U/api/nothing")"
exit $FAILED
