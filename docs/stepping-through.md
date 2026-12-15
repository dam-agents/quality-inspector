# Stepping through — a test one step at a time, and the product by hand

The operator can look at the product while a test runs, step through a test, and use the product
themselves. Three tools serve that, none of them a verdict:

- **Now runs** — every suite run writes what it does into a live feed; the dashboard shows the
  test and its steps as they run, for every run, a scheduled one included ([catalog.md](catalog.md) →
  The server → Now). Read-only: it changes nothing in the run and nothing in its evidence.
- **One step at a time** — `step <ref>`: the real test, live in the Browser Panel, stops before each
  step; the operator goes on step by step, and between two steps uses the product as they like.
- **The product for you** — `take over the product`: the product, signed in, live in the Browser
  Panel, until the operator gives it back.

The two last ones are the operator's (an admin's on the dashboard: the Browser Panel is theirs), in the
direct session only: they need the live browser ([test-authoring.md](test-authoring.md) → **Watching
live**). In a scheduled run, a Slack turn or another session that is not shown direct they are refused,
with the reason.

## Hold the environment

A person works on the product between the agent's turns, and the lock holds only while its session
runs a turn ([nested-env.md](nested-env.md) → **Shape**). So both start with
`bash "$HOME/scripts/env.sh" hold operator <minutes>` — the lock until a time, whether a turn runs or
not (`lib/lock.sh`, the field `until=`); a scheduled run sees the environment busy and waits for its
next occurrence. Busy → say who holds it and since when, and end. Default 60 minutes, at most 120
(`suite.sh` caps the run at that, and a hold at 240): ask for more only when the operator says so. The
end of the run gives it back (`env.sh unlock operator`, by `suite.sh` itself).

No product up (`env.sh status`) → say so and end: neither installs a build ("reset the environment"
brings one up).

One at a time: both use the same commands and the same state (`work/suite/.e2e/step/`), so while a test
runs one step at a time or a person has the product, `suite.sh step` and `hand` refuse — say so;
"stop" or "give it back" ends the one that runs.

## One step at a time

**"step <ref>[ from step <k>]"** — `<ref>` is one check of a test (`#42 AC-1`, `S-7 AC-2`, `P-checkout
AC-1`, `#42 EX-1`); its test file and its test's title come from the suite as for a run by hand
([on-demand.md](on-demand.md) → "run <ref>").

1. Hold the environment (above).
2. `bash "$HOME/scripts/suite.sh" step step-<n>-<ac> tests/<file>.e2e.ts --title '<the test's title>'
   [--to <k>] [--minutes <m>]` as a background task (`timeout` 7200000). It runs the test with
   `scripts/step.mjs`: e2e's own run, the suite's config, the sign-in and the preparation, in the live
   browser. Its worker runs under the Node inspector; `step.mjs` puts a stop before each step — each
   line of the test's body that starts with `await` — and one at the end of the body, through the
   compiled file's source map. e2e never stops a worker a debugger holds, and the run's time limit is
   the hold's.
3. Paste the `env.sh watch` line once ([test-authoring.md](test-authoring.md) → **Watching live**), and
   say where the test stopped: `suite.sh where` → `{status, at, step: {k, line, code}, steps}` — the step
   by its number and its code line, never more than that line.
4. The operator's words move it — in any language, in the chat or by the dashboard's buttons:

   | They say | `suite.sh go …` | What happens |
   | --- | --- | --- |
   | "next", "další", "go on one step" | `next` | it does that step and stops before the next one |
   | "to step 7", "stop before the check" | `to <k>` | it goes on and stops before step k |
   | "run to the end", "pokračuj do konce" | `on` | it goes on without a stop |
   | "stop", "stačí" | `stop` | it ends now; the product stays as it is |

   `go` waits for the next stop (at most 540 s) and prints where it is: say it in one line. A step that
   failed ends the test: say which step and its error line from `suite.sh where`.
5. Between two steps the operator may use the product in the Browser Panel ("I take over", "převezmu
   to") — no command: the test goes on from the screen they leave, so a step after it may fail. Say so
   once, when they say they take over.
6. When it ended (`where` says `ended`), say how in one line. Nothing else is written: no verdict, no
   report, no comment, no catalog build, no row of `QA.md` or `SCENARIOS.md`.

Never inside the test: a step-through runs the file as it is. It never edits the test, never writes
the replay cache (read-only for this run), records no video and no trace. What the operator learns from
it reaches a test only through the usual ways — "repair <ref>", a step-in's proposal
([stepping-in.md](stepping-in.md)), the Test builder.

## The product for you

**"take over the product[ as <role>][ on the page /<path>]"** — "dej mi produkt", "I want to click
around". `<role>` one the profile provides (`suite.sh roles`; default `owner`).

1. Hold the environment (above).
2. `bash "$HOME/scripts/suite.sh" hand hand-<utc compact> [--role <role>] [--path /<path>]
   [--minutes <m>]` as a background task (`timeout` 7200000). It runs `qi/hand.e2e.ts`, a test of the
   definition that only signs in (the setup's saved session) and opens the page — no step, no check, no
   recording — then waits.
3. Paste the `env.sh watch` line once, and say: the product is yours in the Browser Panel, signed in
   as <role>, until <until>; "give it back" ends it. Never type or show the role's password: the session
   is the sign-in setup's.
4. **"give it back"**, "vracím", or the dashboard's **Give it back** → `suite.sh go stop`. The hold's end
   gives it back too.

## After it

What a person did by hand must not reach a result. `suite.sh step` and `hand` write
`work/env/TOUCHED`; the next `env.sh up` resets the product first (its data wiped, the build installed
again — minutes longer), and a `reset` removes the mark. `env.sh touched` says whether it is there.
A run by hand on the same product ("run <ref>") does not reset: it is no verdict either.

Log the start and the end (`suite_step`, `suite_step_end`, `suite_hand`, `suite_hand_end`, `env_hold` —
the scripts write them).
