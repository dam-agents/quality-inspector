# Stepping in — a test stopped on a screen it did not expect

A test that stops before its criterion is no answer: the check never ran. Often the product only
waits for something a person does once — a model provider to connect, a first-run wizard, a tour
to close — or the test's way to the check is out of date. Then you **step in**: you do what the
screen needs through the product's own UI, the test goes on to its check, and the result says that you
stepped in. A one-time set-up that worked goes into the preparation at once, so the next run does it
without you; a new step in a test waits for a person's word.

## When

A test stopped **before its frozen block** (`// AC-<k> begin`, `// IN-<k> begin`): a step failed, a
wait timed out, or its session's setup failed (`setup-failed`). In an issue run's step 7
([issue-qa.md](issue-qa.md)), a scenario run's judging ([scenarios.md](scenarios.md)) and a night's
triage ([triage.md](triage.md) → **Order of work**, before **Reworking the steps before a block**).

Never inside a frozen block: there the screen is the result. Never for the sign-in itself: a
sign-in that fails is `environment` ([autonomy.md](autonomy.md) → **Diagnosis**).

## Look and classify

Read the still at the stop, the step that stopped and the page address. Say in one sentence what the
screen shows **instead of** what the step expected. Then one class:

| Class | The screen shows | What you do |
| --- | --- | --- |
| `setup` | the product waits for its one-time set-up: connect a provider or a model, a first-run or welcome wizard, terms to accept, a tour or a what's-new overlay, an empty workspace that asks for a first item. The same screen stops the other tests of the run, and no criterion is about it | step in on the installation (**A `setup` step-in**) |
| `flow` | the product works, the test's way is out of date: a dialog or a step that is new in its path, a control with a new name or place | step in on a copy of the test (**A `flow` step-in**) |
| `product` | an error page or message, a crash, an empty screen where content belongs, a spinner that does not end, a screen a criterion is about | **no step-in**: the usual result and its cause ([reporting.md](reporting.md)) |

In doubt, `product`: a hidden defect costs users, a blocked test costs one look.

## A `setup` step-in — prepare the installation

1. In `npx e2e mcp` ([test-authoring.md](test-authoring.md) → **Finding the steps**) as the role the
   test uses, do the set-up through the product's UI, with what the profile gives and nothing else:
   - the values its `SKILL.md` names for this set-up, first;
   - the operator credentials the profile declares (`operator_credentials`, each `E2E_<NAME>` of
     `work/env/credentials.env` — [profile-contract.md](profile-contract.md)): the operator put them
     there for the product to use;
   - the lent model's placeholder (`QI_MODEL_KEY`, `QI_MODEL_BASE_URL`, `lend_model`);
   - its sandbox accounts.

   Type a credential only as an `e2e` param, never into the prompt, a note or a file. Never a credential
   you make up, never one from another place, never a value that decides what a criterion checks.
   No such value → no step-in: the test stays `blocked`, and the blocker names what the profile must give.
2. **The product refuses the value** (401 or 403, "invalid key", "connection failed"): do not stop at
   the first one. Work it as a failure of your own ([autonomy.md](autonomy.md) → **Diagnosis**), at
   most three repairs, each from another hypothesis:
   - **Another value the profile gives** fits the same screen (the operator's key where the lent
     model was refused, or the other way): use it.
   - **The installation holds an old value**: the profile puts the credential in at install
     (`{{cred:<NAME>}}`, a `@cred:<NAME>` overlay — [engines/helm-k3s](../engines/helm-k3s/README.md)
     → Placeholders) and the operator changed `credentials.env` after the install. `env.sh up
     <the build that is up>` renders the values again and upgrades in place when they changed; then
     step in again. `env.sh reset`, then `up`, only when the upgrade did not take the new value and
     the run resets anyway, or nothing waits on the data ([nested-env.md](nested-env.md) → **One
     running product**).
   - **The way out is closed**: the egress log denies the provider's host, or the gateway did not swap
     the lent placeholder — not yours: `blocked`, owner `platform` or `profile`.

   Every value refused → `blocked`, and the blocker names the value by its name (`E2E_<NAME>`, the
   lent model), the answer the product gave (`HTTP 401`, never the value) and the one action: a valid
   key in that line. When the operator fills it, the next run does the step-in again by itself.
3. Run each stopped test **again, unchanged**. Its result is a normal result: it can be `verified`.
4. **Add the set-up to the preparation yourself** (**The preparation**, below), so that a reset does
   not bring the screen back: write the step in a copy of `work/suite/lib/prepare.ts`
   (`mktemp /tmp/quality-inspector-stepin.XXXXXX`) — the value only as a param by its name —, `diff -u`
   it to `work/maintenance/M-<k>.diff`, and copy it over the file once the re-run of step 3 passed the
   point where the test stopped. A re-run that stops there again: put the file back, no step. Then
   `maintenance.mjs close M-<k> applied` (**Record and tell**).

The installation keeps the set-up until a reset; the preparation does it again after one. A red-green
run resets before the baseline: the preparation does the set-up there too.

## A `flow` step-in — a copy of the test

Copy the test file to `mktemp /tmp/quality-inspector-stepin.XXXXXX`, add the missing step before the
block (an `agent.act` in words, or a locator by role and name — [test-authoring.md](test-authoring.md)),
keep every frozen block byte-identical (`check-asserts.sh --hash` the same as for the copy), and run it
(`--strict` in an issue run). Then `diff -u` to another `mktemp` file and put the original back — also
when the run failed. In an issue run, the baseline runs the same copy.

## Each obstacle once

A screen you stepped over that stops the same test again is not stepped over a second time in that
run: the entry stays `blocked`, with what you tried. There is no other limit.

## Record and tell

- **The entry** of each test that went on after the step-in gets `intervened`
  ([reporting.md](reporting.md) → Verdicts file): `{"kind": "setup" | "flow", "at": <the step number
  that stopped>, "saw": "<what the screen showed, one sentence>", "did": "<what you did, one sentence>"}`,
  simple and explaining. The run's `analysis` names each step-in.
- **The result.** A `setup` step-in and the unchanged re-run decide as always. A `flow` step-in ran a
  test the operator has not accepted: its pass is never `verified` (an issue run: `inconclusive`, the
  note says the test passes with the step; a night: `needs-review`, `cause` `test`). Its fail inside the
  block is a real result: the check ran (`failed`, `regression`).
- **The row**: one per obstacle. `maintenance.mjs open <first stopped test> --kind intervention
  --proposal prepare` (a `setup`) or `--proposal rewrite` (a `flow`), basis `<class>: <what the screen
  asks>`; the diff becomes `work/maintenance/M-<k>.diff`. A `setup` whose step you added closes at once,
  `applied`: the run's summary says it in one line (`M-<k>: every run now <the step>`), and the
  dashboard shows it under Settings → **The preparation** with **Remove it**. A `flow` stays open: a
  proposal for a person. Write `M-<k>.json` with the file tool:

  ```json
  {"step_in": "setup", "saw": "The page shows “Connect an LLM provider first”.",
   "did": "Connected CurveBender with the operator's key in Settings → Providers.",
   "step": "If the page asks to connect a model provider: connect CurveBender with {LITELLM_CURVE_BENDER_TOKEN} in Settings → Providers.",
   "stopped": ["#117 AC-1", "#117 AC-2", "#120 AC-1"]}
  ```

  A screen that `work/LESSONS.md` already names as one-time (**The person decides**, "keep") opens no new proposal: step
  in the same way and record it. A screen whose step the operator removed (`LESSONS.md`, "remove") gets
  the step-in and an open `prepare` proposal: you do not add that step again yourself.

## The person decides

[maintenance.md](maintenance.md) → **The operator decides**, and the dashboard's buttons:

| Words | What happens | `close` state |
| --- | --- | --- |
| "accept M-<k>" (*Add it to the preparation*) | apply the diff to `work/suite/lib/prepare.ts`; run the stopped tests once (`--strict`) | `accepted` |
| "accept M-<k>" (*Add the step to the test*) | apply the diff to the test file; `--strict` pass; the blocks did not change, so the `assert_hash` stays; a `HEALS.md` row with basis `operator M-<k>` | `accepted` |
| "remove M-<k>" (*Remove it*, Settings → The preparation) | take the step out of `work/suite/lib/prepare.ts`; one dated line in `work/LESSONS.md`: `step-in setup removed: <the screen> (M-<k>)` | `removed` (from `applied` or `accepted`) |
| "keep M-<k>" (*Leave it: it was one time*) | nothing changes; one dated line in `work/LESSONS.md`: `step-in <class>: <the screen> → <what you did> (M-<k>)`. The next time the screen shows, step in the same way and ask nothing | `kept` |
| "rewrite M-<k>", "retire M-<k>" | as for any proposal | `rewritten`, `retired` |

A passing night never closes it: a reset brings the screen back (`maintenance.mjs sweep` leaves it open).

## The preparation

`work/suite/lib/prepare.ts` — steps the operator accepted, each one idempotent: *If <when>: <then>.
Otherwise do nothing.* `tests/auth.setup.e2e.ts` runs the role's steps right after the sign-in, before
it saves the session, so every run does them once, on the baseline and the candidate alike. A step:

```ts
{ id: 'M-9', role: 'owner', page: '/settings/providers',
  when: 'the page asks to connect a model provider',
  then: 'connect the provider with the key {model_key}', params: ['model_key'] }
```

`params` come only from the closed list in the file: the lent model (`model_key`, `model_base_url`,
`model_kind`) and the operator credentials the profile declares, by name (`LITELLM_CURVE_BENDER_TOKEN`
is the value of `E2E_LITELLM_CURVE_BENDER_TOKEN`), which `scripts/suite.sh` exports
(`QI_OPERATOR_CREDENTIALS`); another name throws. A step never holds a value of its own. The file
changes only by a `setup` step-in that worked (`applied`), an accepted proposal, or the operator's
"remove M-<k>".
