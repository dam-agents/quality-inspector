# Test maintenance — proposals for recurring tests

A recurring test outlives the product it was written against: a page moves, a control is
renamed, a behaviour changes on purpose, a feature goes away. What the triage
([triage.md](triage.md)) may not absorb alone becomes **one proposal for the operator** — what
changed, the evidence, what to do with the test — that outlives the night's report; the change
context predicts some before the test replays (below).
Scope: the tests of `work/SUITE.md` tiers `regression`, `promotable`, `quarantined` and `retired`.

## The queue — `work/MAINTENANCE.md`

```
| id | test | kind | build | basis | proposal | state | opened_utc | closed_utc |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| M-3 | #42 AC-1 | needs-review | 0.0.0-main.5951 | ui-map: tab "API keys" → "Access tokens" | heal | open | 2026-10-13T03:41:07Z | - |
```

Written only through `node "$HOME/scripts/maintenance.mjs" …` (its header lists the commands):
one **open** row per (test, kind) — opening it again updates its build, basis and proposal (a predicted kind keeps its basis, below);
a `kept` row of the same test, kind and basis opens nothing (**A kept proposal** below). The
`basis` is a short evidence pointer (a UI-map change, `#<n>` and its quoted sentence, a build),
at most 160 characters — never a triage explanation (the night's entry carries that) or a credential.

**Words never go on a command line** — a basis here, a query, name or alias in
[features.md](features.md): it may quote an issue or a person, and a quote would end a shell
argument. Per call, `kind=<kind>; mktemp "/tmp/quality-inspector-$kind.XXXXXX"` (`kind=basis`
here) prints a path of its own under `/tmp` — never `-t`: it follows `$TMPDIR`, where the policy
hook lets no file be written; write the words there with the file tool and pass the path as the
script's file option (`--basis-file` here). The script refuses any other name or folder, and
removes the file once read — also when it then refuses the call.

The details go to `work/maintenance/M-<k>.md`: what changed, the before and
after screenshots (`work/inventory/<previous>/shots/`, the run's), and a `heal` or `rewrite`
proposal's change as a diff of the test file in `work/maintenance/M-<k>.diff` — prepared, never
applied before the operator's word.

**The proposal's details — `M-<k>.json`.** A `rework` proposal `rewrite` also writes, with the file
tool, what the dashboard shows the person who decides (simple and explaining):

```json
{"spec": true, "because": [{"issue": 4552, "quote": "The export button becomes a share link."}],
 "before": ["Open /projects", "Click Export"], "after": ["Open /projects", "Click Share", "Click Copy link"],
 "found": "The share menu on the project page; the profile's guide names it."}
```

- `spec` — `true` when an issue or a merged pull request states the new flow; `false` when none does
  (the page warns: no specification for this change, it may be a regression).
- `because` — up to 3: `{"issue": <n>}` or `{"pr": <n>}`, each with its `quote`; empty when `spec` is false.
- `before`, `after` — the steps before the frozen block in words, the old way and the new one, up to 20
  each, one short sentence a step; the frozen blocks are not in them.
- `found` — one sentence: where the agent found the new way.

The catalog passes them to the page, each text cut and checked like a basis; a file that is not this
shape is left out, and the page shows the basis and the diff only.

## What opens a proposal

| kind | opened by | proposal |
| --- | --- | --- |
| `needs-review` | the triage's `needs-review` ([triage.md](triage.md)): a healing rule failed | `heal` with the repair ready in the diff; `review` when none is (it fails on the previous build too) |
| `rework` | a step before a frozen block no longer works ([triage.md](triage.md) → **Reworking the steps before a block**), or the operator's "repair" | `rewrite` with the new way ready in the diff and `M-<k>.json`; `review` when none was found (its basis names what is missing) |
| `superseded` | the triage retired the test for a completed issue | `retire` — already done; accept confirms it, keep restores it |
| `intervention` | the agent stepped in where the test stopped ([stepping-in.md](stepping-in.md)) | `prepare` — a step of the suite's preparation, in the diff of `lib/prepare.ts`: a `setup` step-in that worked adds it itself and closes the row `applied`; the operator's "remove M-<k>" takes it out (`removed`) — or `rewrite` — the step in the test file; keep = it was one time. Its words and its own rows: [stepping-in.md](stepping-in.md) → **The person decides** |
| `drift` | the worklist's `assert_drift` ([regression.md](regression.md) step 4) | `re-promote`, or `rewrite` when the changed block no longer matches the criterion |
| `quarantined` | the triage moved it to `quarantined` | `re-promote` once its cause is fixed, else `retire` |
| `fighting` | the third heal of one test inside a month | `rewrite` |
| `obsolete` | predicted: a page, control, command, flag, endpoint or field the test needs is gone | `retire` when every block of the test is hit, else `rewrite` |
| `moved`, `renamed` | predicted: a control a frozen block names is on another page, or has another label | `heal` with the repair ready in the diff; `review` for a likely rename (same place, unlike text) |
| `predicted` | the Change radar ([radar.md](radar.md)): a pull request's text names the test, before a build carries it; basis `PR #<n>: <title>` | `review` |
| `outdated` | the product knowledge ([knowledge.md](knowledge.md)): the test checks a rule a newer requirement superseded; basis `K-<old> → K-<new> (<source>)`; it resolves itself once the test checks a current rule | `rewrite`, `retire` when the new rule removes the behaviour, `review` when it is not clear |

```bash
kind=basis; mktemp "/tmp/quality-inspector-$kind.XXXXXX"   # <f>; write the basis there with the file tool
node "$HOME/scripts/maintenance.mjs" open "#42 AC-1" --kind needs-review --build <candidate> --proposal heal --basis-file <f>
```

## Predicted from the change context

Step 3 of the regression run ([regression.md](regression.md)), after `impact.mjs`
([change-awareness.md](change-awareness.md)), before the replay:

```bash
node "$HOME/scripts/maintenance.mjs" predict --build <candidate> --impact <ctx>/impact.json
```

`<ctx>/impact.json` is the file that step wrote, never another run's. Exit 1 (locked, no
`work/SUITE.md`) or 2 (no impact file, or not its JSON): log it in the run's notes, open nothing,
go on with the replay.

It opens the `obsolete`, `moved` and `renamed` rows, basis the diff's line; which test and which
proposal: `scripts/lib/staleness.mjs` (its header). Only recurring tests, and a control only where a
frozen block names it: a navigation step outside the blocks is the replay cache's to relearn. A test
with an open triage row (`needs-review`, `rework`, `superseded`, `quarantined`, `fighting`), or a `kept` row of
the same change, is skipped. Each of
these rows, and each triage row, resolves the open `predicted` rows of its test (`replaced`).
For each opened `heal`, prepare `M-<k>.diff` (the block's locator only, as a heal under
[triage.md](triage.md) → Healing rules); when it would touch a matcher, an expected value or a Then
sentence, open the row again with `--proposal review` (the row keeps its basis, whatever the basis file
says: `predict` knows the change by it). A later `predict` of the same change refreshes
the row's build and keeps its proposal; another change of the same test and kind resolves the row
(`replaced`) and opens a new one, with its own diff. The night decides each: the triage's own row
of the test resolves it (`replaced`), the sweep closes a prediction that did not come true.

## The operator decides

Only in the direct session — the dashboard's buttons send the same words as a job of a role that may
(an admin, a developer or a tester; "do dashboard job J-<n>", [on-demand.md](on-demand.md)), each in
a session of its own, by the viewer's handoff ([persistence.md](persistence.md) → **Handoff**); a Slack request to
decide one is declined. Show `M-<k>.md` (and the diff) first.

| Words | What happens | `close` state |
| --- | --- | --- |
| "accept M-<k>" | the proposal: `heal` → apply the diff, `rewrite` with a diff ready (a `rework`) → the same, `suite.sh run heal-<candidate>-<tag>-<HHMM> --strict` ([triage.md](triage.md) → Run labels), new `assert_hash`, a `work/HEALS.md` row with basis `operator M-<k>` and its diff in `work/heals/` ([triage.md](triage.md) → Healing rules), then "run <refs>" ([on-demand.md](on-demand.md)) of the test's checks that an open problem names, so the problem's page gets that result with its screenshots and video at once ([autonomy.md](autonomy.md) → Revisit the problems); `retire` → tier `retired`; `re-promote` → "promote #N" ([on-demand.md](on-demand.md)). `review` has nothing to accept: ask for rewrite, retire or keep | `accepted` |
| "rewrite M-<k>" | rewrite the test against the build that is up ([test-authoring.md](test-authoring.md)); an AC block that checks something new is shown beside its frozen criterion and needs the operator's yes; `--strict` pass, new `assert_hash`, a `HEALS.md` row with basis `operator M-<k> rewrite` and its diff | `rewritten` |
| "retire M-<k>" | tier `retired`; the file stays | `retired` |
| "keep M-<k>" | the test stays as it is; a superseded one goes back to `regression` (**A kept proposal** below). A press of *Keep it as it is* on the dashboard closes it at once, without the model, but for a `superseded` or `intervention` row ([catalog.md](catalog.md) → The server) | `kept` |

`node "$HOME/scripts/maintenance.mjs" close M-<k> <state>`, then the catalog
([catalog.md](catalog.md) → Build and publish). "accept the review of #N" is "accept M-<k>" of
that test's open `needs-review` row; "reject the review of #N" is "keep M-<k>".

**A kept proposal** is remembered: `open` and `predict` open no row of the same test, kind and basis
again (`kept_by`, `skipped`). The triage passes `open --reopen` only when the build behaves otherwise than
on the kept row's build — another failing step or `wrong` than that night's
`work/regression/<build>/verdicts.json` holds — and a new basis opens a new row anyway. Until then, per kind:

- `needs-review`, `rework`, `superseded`: the test as it is is the truth. A frozen check that still fails is
  `regression` (`cause` `product`, `pre_existing` true, explanation `kept M-<k>`); the confirmation on the
  previous build ([triage.md](triage.md) step 5) does not run for it and does not make it `needs-review`. The
  issue a kept `superseded` row named never supersedes the test again.
- `drift` (basis the `assert_drift` hashes `<expected> → <actual>`, [regression.md](regression.md) step 4): the test stays out of
  the replay (`not_run`, `drift`, note `kept M-<k>`) until its blocks match the promoted hash again, the
  operator promotes or retires it, or another edit gives another basis.
- `quarantined`: it stays out of the replay (`not_run`, `quarantined`) until "promote #N" or retirement.
- `fighting`: the test stays; the three-heals count starts again ([triage.md](triage.md) → Healing rules).
- `obsolete`, `moved`, `renamed`, `predicted`, `outdated`: the same change opens no row again; the night's
  results are triaged as usual.
- `intervention`: asked again each time ([stepping-in.md](stepping-in.md)).

## Closing by itself

At the end of each regression run (step 7) and after each promote or demote:
`node "$HOME/scripts/maintenance.mjs" sweep --unchanged <test> … --absorbed <test> …`, one
`--unchanged` per test the night replayed plain `unchanged` (`#N` when all its criteria did, else
`#N AC-k`), one `--absorbed` per test the triage found `relearned` or `healed`, and `--built
<to.utc>` (the candidate's build time, `changes.sh`'s `.to.utc`): a `predicted` row closes only when
its pull request merged at or before it ([radar.md](radar.md)). It resolves the rows
whose cause is gone — a drift no longer measured, a quarantine or a retirement the operator undid, a
test no longer in `work/SUITE.md`, a `needs-review`, `rework`, `fighting` or predicted test that passed
unchanged, a predicted or `rework` test the triage absorbed — and changes no test.

## Where it shows

The nightly summary names the open proposals, newest first ([regression.md](regression.md)
step 9); the dashboard lists them under Tests → **Needs a decision**, with a count on the Tests tab,
and links each from its test's page: the basis, a rework's old and new steps side by side, the issue or
pull request that explains it or the warning that none does, the diff folded, and the buttons
([catalog.md](catalog.md)); the
audit warns about any left open over 14 days ([audit.md](audit.md)).
