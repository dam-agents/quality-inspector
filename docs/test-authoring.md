# Writing and repairing tests

Tests live in `work/suite/` (created by `scripts/suite.sh init` from
`scripts/suite-skeleton/`), run with `scripts/suite.sh run`, and use the `e2e` framework.
Its own docs ship offline in `work/suite/node_modules/e2e/docs/` and its skill via
`npx e2e guide` — read them there; this file holds only this agent's conventions.

## File and test shape

One file per issue, `tests/issue-<n>.e2e.ts` (a scenario: `tests/scenario-<k>.e2e.ts`, titles
`S-<k> AC-<j>: …`, tag `scenario-<k>` where an issue's test has `issue-<n>`); one test per
testable AC, or one test for several ACs that one walk checks (**One walk, several checks** below):

```ts
import { test } from '@e2e-dev/web';
import { unique } from 'e2e';
import { criterion, expect } from '../lib/criterion.js';

test('#42 AC-1: a renamed project keeps its tasks', { session: 'owner', tags: ['issue-42', 'ac-1'] },
  async ({ app, agent, screen }) => {
    const name = unique(`qa-${Date.now()}`);
    await app.open('/');
    await agent.act('create a project named {name} with one task', { params: { name } });
    await agent.act('rename the project {name} to {name}-2', { params: { name } });
    await app.screenshot('AC-1: the renamed project and its tasks');
    // AC-1 begin
    await criterion('AC-1', 'the renamed project is shown under its new name with its earlier task', { agent, app }, async () => {
      await expect(screen.getByRole('heading', { name: `${name}-2` })).toBeVisible();
      await expect(screen.getByRole('listitem').filter({ hasText: 'task' })).toHaveCount(1);
    });
    // AC-1 end
  });
```

- **Open each file with a doc comment** — `/** @qi-summary <one sentence: what the file proves,
  in English ([acceptance-criteria.md](acceptance-criteria.md) → Language)> @qi-area <the top-level navigation section it exercises> */`
  — the test catalog's description ([catalog.md](catalog.md)). It is outside every AC block, so
  rewording it never drifts a promoted test.
- **Then `@qi-scenario`: the test in plain words**, on its own lines in that comment — 3 to 8 lines
  of `- `, each one thing a user does or sees, in the order the test does it, simple and explaining
  ([reporting.md](reporting.md) → **Artifact text is simple and explaining**): the screens, controls and messages by
  their names on the screen, never a selector, a URL pattern, a variable or a check's code
  (`- The owner opens Projects and sees the project "Alpha".`, `- The list shows the new name, with the
  earlier task.`). A line of a person's action starts with the person's role and its verb, then `; ` and
  what the product does in answer (`- The owner sends a prompt; the message appears in the chat.`); a line
  of the product alone starts with what changes. The dashboard shows it under **About this test**
  ([dashboard-page.md](dashboard-page.md)): the role once over its steps, each action as an order, the
  answer after an arrow.
  A file without it gets it the next time a run writes or repairs the file; a changed walk changes it too.
- **Right before each AC block, `app.screenshot('AC-<k>: <what the Then line looks at>')`.**
  It is the still a reader checks the verdict against; the report captions it with that
  label. `agent.assert` adds its own screenshot. Never screenshot inside the setup test.
- **Import `expect` from `../lib/criterion.js`, not from `e2e`** (**The mark of a failed check** below).
- **Every AC block — an `IN-<k>` block too, which follows every AC-block rule here
  ([intent.md](intent.md)) — is one `criterion(id, then, ctx, check)` call**
  (`work/suite/lib/criterion.ts`): `then` is the criterion's Then sentence verbatim, the
  callback holds the exact checks. When the UI moves under a check, the sentence is judged
  on screen instead and the run's triage repairs the check ([triage.md](triage.md)).
- **Authoring runs that decide anything run `--strict`**: the judged fallback hides a locator that
  never matched. A name, text or value the criterion quotes is the expected value: never relocate it
  to another element. An edit inside an `// AC-<k>` or `// IN-<k>` block after the first red-green
  makes both sides run again ([issue-qa.md](issue-qa.md)).
- **Write for the redesign you cannot see yet.** Navigate with `agent.act` or by URL,
  never by clicking through layout; locate by role and the user-visible name the issue
  uses; no CSS selectors, DOM structure, `nth()`, or test ids the issue does not name; one
  fact per `expect`. A check that only passes in today's layout is a future false alarm.
- **The `// AC-<k> begin` / `end` block holds only the checks**, written from the
  criteria file's *Then* line before the first run. Everything before it — navigation,
  setup, `agent.act` — is free to change.
- **Every AC block discriminates**: at least one `expect` on data the test itself created
  (a `unique()` name) or on state the test itself changed — never only on a static page
  element, which passes on a build without the feature. `check-asserts.sh --lint <file>`
  lists the blocks that name no `unique()` identifier; each one listed checks changed
  state, or gets such a check.
- After the first candidate run, an edit inside an AC block may only repair *how* the
  same thing is located (a locator that never matched), keeping the matcher and the
  expected value. Name every such edit in the report. Promoted tests: never, without the
  operator (`scripts/check-asserts.sh` flags it).
- Prefer `expect` with role/label locators; use `agent.assert` only for what has no
  stable locator. `agent.assert` runs live on every run (it is not cached) — it costs
  tokens nightly.
- Every `agent.act` is followed by a check of its outcome (an `expect`, `waitFor` or
  `agent.assert`) — that verification is what lets the replay cache record it.
- Keep each `act` to one goal; wrap generated names in `unique()` so replays survive.
- Tags: `issue-<n>` and `ac-<k>` on every AC test; `smoke` only on the skeleton's smoke and
  injection canary tests (never edit the canary's judgement; [nested-env.md](nested-env.md) → Failures).
- Sign-in comes from the `owner` setup session; never type credentials in a test. The one-time
  set-up the product needs (a provider to connect, a wizard) is the setup's **preparation**
  (`lib/prepare.ts`), never a test's steps ([stepping-in.md](stepping-in.md) → **The preparation**).
- **Clean up only after a pass.** What a test leaves in a sandbox account (a pull request,
  a branch, an issue, a channel post) and what it made in the nested product for that flow
  (a record the flow needed) it removes as the last step of its last AC test, after the last
  `criterion`, through the profile's `suite/` helpers — so a failed criterion stops before it
  and the evidence stays where a reader can open it. The verdicts file's `notes` name each
  leftover of a failed run ([reporting.md](reporting.md) → Verdicts file). The next nested
  reset removes the product's; the next pass of the same test also removes older runs'
  sandbox leftovers, found by their `unique()` id (the profile's helpers name where it stands).

**Explorations** live in the same file by the rules above, `EX` for `AC`, tagged and hashed
apart ([explorations.md](explorations.md) → **Tests**); a role session other than `owner` comes
from the setup test too (→ **Identities**).

## One walk, several checks

A test is a **test case**: one walk through the product. When several criteria are checked on the
same walk — the same setup and the same steps, each check a little further on — one test checks
them all, in the order the walk reaches them, instead of one test per AC that repeats the walk:

```ts
test('#42 AC-1, AC-3: a renamed project keeps its tasks and its link', { session: 'owner', tags: ['issue-42', 'ac-1', 'ac-3'] },
  async ({ app, agent, screen }) => {
    // … the walk …
    await app.screenshot('AC-1: the renamed project and its tasks');
    // AC-1 begin
    await criterion('AC-1', '…', { agent, app }, async () => { /* … */ });
    // AC-1 end
    await agent.act('open the project from its old link');
    await app.screenshot('AC-3: the project the old link opens');
    // AC-3 begin
    await criterion('AC-3', '…', { agent, app }, async () => { /* … */ });
    // AC-3 end
  });
```

- **Its title names every id it checks** (`#42 AC-1, AC-3: <what the walk does>`), its tags carry an
  `ac-<k>` (`in-<k>`) for each, and each check keeps every AC-block rule above: its own
  `criterion` block and its own still `<id>: …` right before it. That still is how a report knows
  where the check is on the walk ([scripts/lib/walk.mjs](../scripts/lib/walk.mjs)); a check
  without it counts as the last one.
- **A walk stops at the first check that fails.** That check gets the test's result; each check
  before it passed; each check after it is **not reached** — not judged by this run. A step that
  fails between two checks (an action, a page that does not open) stops no check: the checks before
  it passed, the rest are not reached. A check before it passed only when a check step of it
  (`expect…`, `agent.assert`) ran after its still: a still `<id>: …` taken earlier on the walk, before
  the actions that lead to its block, does not make the check reached. Take a check's own still right
  before its block, and other pictures of the walk without its id. Its verdict
  is `blocked` ([reporting.md](reporting.md) → Verdicts: "could not reach the AC block"), never a
  pass or a fail; a walk that stops before its first check reaches none. A wait or an `expect` of
  the walk on the way (a reply it waits for before the check) is not the check: a test that takes
  its check's still and stopped before it did not reach the check, also a test of one check — the
  readers take the stills from the test file as it is now (`stillsOf`). `scripts/suite.sh`'s
  summary gives each result its `checks` (`[{id, status}]`, `status` `passed`, `failed`,
  `timed-out` or `not-reached`); the reports, the reruns, the features and the dashboard read
  them the same way.
- **Join only what shares the walk.** Criteria with their own setup, session or data stay apart: a
  check that a failure before it must not hide gets its own test. An exploration (`EX`) is never in
  a walk with an AC: they are hashed and run apart.
- A promoted test is never split or joined without the operator: its AC blocks move only by a heal
  ([triage.md](triage.md)).

## The mark of a failed check

The `expect` of `../lib/criterion.js` is e2e's own `expect`; it also keeps the locator of each
check. When a check fails, `criterion()` frames that locator's matches on the screen in one more
still, `<id>: the failing check [mark x,y,w,h;…]`. The report, the dashboard and a found issue draw
the box as a red frame and show that still first (`scripts/lib/shot-mark.mjs`).

- A check that finds nothing on the screen (the control is absent) has no box: its still is
  `<id>: the failing check`, the screen at the failure without a frame. Every failure inside a block
  takes that still; it is how a walk knows which check stopped it.
- A negative check (`not.toBeVisible`, `toHaveCount(0)`) frames the control that must not be there.
- A pass, or a Then sentence that the fallback judged true, has no mark.
- Where the test left no mark, the agent can add one ([reporting.md](reporting.md) → **The mark**).

## Tested once

A check one test already makes is not made again by another. Before freezing a scenario's
criteria or an issue's explorations, look where each check may already be made:

- a `regression`-tier row of `work/SUITE.md` — a promoted issue test, a saved scenario, an
  adopted profile scenario —, by the `## AC-<k> — <name>` lines of its criteria file. A row
  of the same id as the test being frozen (`#<n>`, `S-<k>`, `P-<slug>`) never counts: it is
  that test's own earlier version, not another test;
- the security run's check catalogue ([security.md](security.md)), while `security_checks`
  is not `disabled`, and the checks of a testing module that is switched on
  ([modules.md](modules.md));
- the `## Tested elsewhere` section of the profile's `SKILL.md`: the flows the product's own
  test suite keeps true, in a user's words ([profile-contract.md](profile-contract.md) →
  `SKILL.md`).

What is tested there may be a test's **Given** — the state it starts from, reached as setup
the way a user would — but it is not asserted again: no `criterion` block and no `AC-` or
`EX-` screenshot for it. A criterion that would only repeat it is frozen `testable: no —
tested by <where>` (`P-<slug> AC-<k>`, `#<n> AC-<k>`, `S-<k> AC-<k>`, a `SEC-` id, the
module, or the quoted `SKILL.md` line), and the report and the reply name where. An
exploration that would repeat it is not written and does not count toward its cap.

**An issue's ACs are exempt.** The issue run tests every AC it froze, red-green, even one
that another test also asserts: its verdict is about this issue's change. The rule binds
scenarios — a request, a discovery proposal, a profile scenario — and explorations.

## Long waits

A criterion that waits for time to pass — an agent falling asleep after being idle, a task
scheduled minutes ahead — gives its own test the time: `test(title, { session, tags, timeout:
<ms> }, …)`, the wait its words name plus their "within" margin plus five minutes for the
steps. The config's `timeout` (five minutes) stays for every other test, and the file's
timeouts together stay under two hours, the background task's limit ([nested-env.md](nested-env.md)
→ **Shape**), and under `max_wallclock_min_per_issue` (→ **Budgets**). Wait on a locator (`expect(…).toBeVisible({ timeout })`) or a profile helper's
own polling, never a long `agent.waitFor`, which judges the screen once per interval — a
model call each. While a criterion says nobody uses the product, the test only waits: no
`agent.act`, no page the profile's `SKILL.md` says would count as use.

## Finding the steps

Explore the running candidate with `npx e2e mcp` (registered for this harness at
onboarding): open a session, look at the screen, use its `locate` tool to turn a
`screen.*` locator into test code. Explore only what the criterion needs.

## Watching live

The platform's shared browser starts on a random port that changes at every restart, so
`live_cdp` finds it itself: the first line of `~/.local/share/platform/browser/DevToolsActivePort`,
used when `/json/version` answers there. Nothing needs setting. `live_browser: http://127.0.0.1:<port>`
is an explicit override, tried first and replaced by the detection when it does not answer;
`live_browser: disabled` turns live off. `npx e2e mcp` and every `--evidence failures` run
(smoke, authoring iterations) attach to that browser, so the operator watches you explore in the
Browser Panel — only in a direct session and while it answers (`scripts/lib/config.sh` →
`live_cdp`; no port file or no answer: headless, one log line). Scheduled and Slack turns, a
session whose transcript the shell cannot find (`CLAUDE_CODE_SESSION_ID`), and every
`--evidence full` run stay headless, so evidence never depends on it. When you start exploring live, paste the
line `bash "$HOME/scripts/env.sh" watch` prints into your reply, once and unchanged: the
chat shows it as a button that opens the panel on the product.
A test one step at a time and the product by hand use the same browser:
[stepping-through.md](stepping-through.md). Every run's live feed (`qi.config.ts`) shows its test and
steps on the dashboard, a headless run's too.

## Model access

Agent steps call the agent's own model connection through the gateway. The gateway
injects a credential only into a request that carries the connection's placeholder
(`platform:conn:<id>`; kit.yaml → `requireConnectionAddress`), so the suite sends the
variables the platform gives this harness, never a literal key: `scripts/suite.sh` and
`scripts/e2e-mcp.sh` export them (`scripts/lib/profile.sh` → `model_auth`), and
`work/suite/e2e.config.ts` picks the header from which one is set —
`ANTHROPIC_AUTH_TOKEN` as `Authorization: Bearer` (a LiteLLM-style proxy at
`ANTHROPIC_BASE_URL`), else `ANTHROPIC_API_KEY` as `x-api-key`, else
`CLAUDE_CODE_OAUTH_TOKEN` as `Authorization: Bearer`. `ANTHROPIC_BASE_URL` is a base
without `/v1`, as Claude Code reads it. `verify-onboarding.sh --live` sends one step the
same way (`model_provider`; a 429 is the provider's rate limit or quota, never egress), and
`--models` probes every model the connection lists, to pick an `e2e_model` that answers.
Never set a credential variable yourself: a value that is not
the placeholder goes out unchanged and the provider refuses it.

## CLI and API criteria

Same file, same AC blocks; there is no browser video for these, so print the command
and its output into the test's log and keep the evidence textual. Which CLI and API the
product publishes, and how a test gets a token for them, is in the profile's `SKILL.md`.
For a CLI: install the published package once into `work/suite`, run it with `execa`
against `app.baseUrl` and a token the test's setup mints through the UI; assert on
machine-readable output and exit codes. API: `fetch` against `app.baseUrl` with the same token. **Run it,
never read it**: the installed CLI's files are product code ([black-box.md](black-box.md)).

## Repairing a failing test

A regression or retest failure is first judged ([reporting.md](reporting.md) →
Verdicts). Only a *test* defect — the product does what the criterion says, the test
cannot get there — is repaired, outside the AC blocks; the replay cache re-records on the
next verified pass.

## Upgrading `e2e`

`e2e_version` and `e2e_web_version` move together, by the operator, to releases at least
seven days old. A default pin that is younger is an exception, and the `CHANGELOG.md` entry
that sets it gives the reason. `@e2e-dev/web` pins its own `playwright-core`; when it no longer matches
the image's Playwright, `suite.sh init` downloads the matching Chromium into the home
([black-box.md](black-box.md) → **Egress rules** lists the hosts). The trace is a markdown page
per test (`results/<test>/trace.md`, `e2e` ≥ 0.19) or a Playwright zip; the report renders either.
`e2e mcp` (≥ 0.20) is headless by default and has no `--headless` flag. The setup test's
sign-in is a secret fill, which the saved session carries to every test that restores it: from
`e2e` 0.21.3 only the model gets no pixels there (an `agent.assert` with `vision` judges the
tree) while screenshots, evidence and video stay on; below it `app.screenshot()` fails with
`POLICY_DENIED` and the video has no frames.
