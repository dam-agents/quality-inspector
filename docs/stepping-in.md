# Stepping in — a test stopped on a screen it did not expect

A test that stops before its criterion is no answer: the check never ran. Often the product only
waits for something a person does once — a model provider to connect, a first-run wizard, a tour
to close — or the test's way to the check is out of date. Then you **step in**: you do what the
screen needs through the product's own UI, the test goes on to its check, the result says that you
stepped in, and a proposal asks a person whether the test does it without help next time.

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
   its sandbox accounts, the lent model's placeholder (`QI_MODEL_KEY`, `QI_MODEL_BASE_URL`,
   `lend_model` — [profile-contract.md](profile-contract.md)), values its `SKILL.md` names. Never a
   credential you make up, never a real key, never a value that decides what a criterion checks.
   No such value → no step-in: the test stays `blocked`, and the blocker names what the profile must give.
2. Run each stopped test **again, unchanged**. Its result is a normal result: it can be `verified`.
3. Write the set-up as a step of the preparation (**The preparation**, below) in a copy of
   `work/suite/lib/prepare.ts` (`mktemp /tmp/quality-inspector-stepin.XXXXXX`), `diff -u` it to
   another `mktemp` file, and put the file back. The diff waits in the proposal (**Record and propose**).

The installation keeps the set-up until a reset. A red-green run resets before the baseline: do the
same set-up on the baseline before its run, and note it there too.

## A `flow` step-in — a copy of the test

Copy the test file to `mktemp /tmp/quality-inspector-stepin.XXXXXX`, add the missing step before the
block (an `agent.act` in words, or a locator by role and name — [test-authoring.md](test-authoring.md)),
keep every frozen block byte-identical (`check-asserts.sh --hash` the same as for the copy), and run it
(`--strict` in an issue run). Then `diff -u` to another `mktemp` file and put the original back — also
when the run failed. In an issue run, the baseline runs the same copy.

## Each obstacle once

A screen you stepped over that stops the same test again is not stepped over a second time in that
run: the entry stays `blocked`, with what you tried. There is no other limit.

## Record and propose

- **The entry** of each test that went on after the step-in gets `intervened`
  ([reporting.md](reporting.md) → Verdicts file): `{"kind": "setup" | "flow", "at": <the step number
  that stopped>, "saw": "<what the screen showed, one sentence>", "did": "<what you did, one sentence>"}`,
  in ASD-STE100. The run's `analysis` names each step-in.
- **The result.** A `setup` step-in and the unchanged re-run decide as always. A `flow` step-in ran a
  test the operator has not accepted: its pass is never `verified` (an issue run: `inconclusive`, the
  note says the test passes with the step; a night: `needs-review`, `cause` `test`). Its fail inside the
  block is a real result: the check ran (`failed`, `regression`).
- **The proposal**: one per obstacle. `maintenance.mjs open <first stopped test> --kind intervention
  --proposal prepare` (a `setup`) or `--proposal rewrite` (a `flow`), basis `<class>: <what the screen
  asks>`; the diff becomes `work/maintenance/M-<k>.diff`. Write `M-<k>.json` with the file tool:

  ```json
  {"step_in": "setup", "saw": "The page shows “Connect an LLM provider first”.",
   "did": "Connected the lent model in Settings → Providers.",
   "step": "If the page asks to connect a model provider: connect the lent model in Settings → Providers.",
   "stopped": ["#117 AC-1", "#117 AC-2", "#120 AC-1"]}
  ```

  A screen that `work/LESSONS.md` already names as one-time (**The person decides**, "keep") opens no new proposal: step
  in the same way and record it.

## The person decides

[maintenance.md](maintenance.md) → **The operator decides**, and the dashboard's buttons:

| Words | What happens | `close` state |
| --- | --- | --- |
| "accept M-<k>" (*Add it to the preparation*) | apply the diff to `work/suite/lib/prepare.ts`; run the stopped tests once (`--strict`) | `accepted` |
| "accept M-<k>" (*Add the step to the test*) | apply the diff to the test file; `--strict` pass; the blocks did not change, so the `assert_hash` stays; a `HEALS.md` row with basis `operator M-<k>` | `accepted` |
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

`params` come only from the closed list in the file (the lent model: `model_key`, `model_base_url`,
`model_kind`, which `scripts/suite.sh` exports); a step never holds a value of its own. Only an
accepted proposal changes the file.
