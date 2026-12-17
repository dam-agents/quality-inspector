# Verdicts and reports

Step 7–8 of [issue-qa.md](issue-qa.md), and every `reports_due` entry.

## Verdicts

Per AC, from the candidate and baseline summaries (`scripts/suite.sh summary <label>`)
and the failing traces:

| Candidate | Baseline | AC verdict |
| --- | --- | --- |
| passed, but the screen at the check shows an error (**Error at the check**) | any | `blocked`, with `error_at_check` |
| passed | failed — assertion ran and was false | `verified` |
| passed | blocked, `baseline_blocked_reason: absent` | `verified` |
| passed | blocked for `environment`, `model` or `setup` | `blocked` — no red-green was possible; `cause: environment` for `environment`, else `test` |
| passed | passed | `inconclusive` — the behaviour predates the change, or the test does not discriminate |
| passed | not run (`baseline_channel: none`) | `inconclusive` |
| failed — assertion ran and was false | any | `failed` |
| could not reach the AC block (step failed, timeout, missing dependency) | any | `blocked` |
| mixed passes and failures on the confirmation re-run, either side | any | `flaky` |
| — (criterion `testable: no`) | — | `not-testable` |

**Error at the check.** Examine the candidate's `AC-<k>` still of every AC that passed. An error
message the criterion does not expect — an error toast or banner, an error page, a dialog that
says something failed — voids the pass, also when it is about a different area: the check ran on
a product in a broken state. The AC is `blocked`,
`error_at_check` quotes the message as written, and `cause` is what the message shows
(`environment` for the nested platform or the VM, for example a runner that cannot start;
`product` for a function of the product). An error that the criterion itself expects (the
error text that the issue asks for) is not an error at the check. The same message on the
baseline's still makes its red not count: `baseline_blocked_reason: environment`.

Issue verdict: `failed` if any AC failed; else `not-testable` when no AC was testable; else
`verified` if every testable AC is verified; else `partial` if at least one is verified; else
`inconclusive` when more testable ACs are `inconclusive` than `blocked` (a `flaky` AC counts as
blocked), else `blocked` — a tie is `blocked`.

**Baseline blocked.** On the baseline the usual red is a test that ends before its AC
block because the control the issue introduces does not exist yet. Every AC whose baseline
run did not reach its AC block gets one `baseline_blocked_reason`:

- `absent` — counts as red. The failing step acts on or waits for a control or page the
  issue introduces (named in its criteria), the step's screenshot shows the screen without
  it, and the failure text (the agent's, or a locator's timeout) says nothing matched.
- `environment` (the product did not answer), `model` (the agent step failed on its own: a
  model error, a limit, a wrong turn on a screen that has the control), `setup` (the test
  failed before the issue's area) — not red: the AC is `blocked` (the table above), to test
  again when the cause is repaired.
- `null` — the baseline reached the AC block, or did not run.

Doubt between `absent` and the others is not `absent`: a `verified` needs the proof.

A `failed` verdict claims a product defect. Before you write it, read the candidate
trace and confirm the assertion evaluated a screen that got there the way a user would.

**Cause of a failure.** Every AC, intent test or exploration whose verdict is `failed`,
`blocked` or `flaky` gets one `cause`, shown beside the verdict on the dashboard ([catalog.md](catalog.md)):

- `product` — the function under test does not do what the criterion says; the test and the
  environment worked. The only cause a `failed` may have.
- `test` — the test itself is wrong: a step, a control name, a wait, a check, or the agent
  step (`model`) that went wrong on a screen that has the control.
- `environment` — the product as a whole did not work in this VM, not the function under test:
  its install, its deployment configuration, a service it needs, the nested platform, the VM
  (the product did not answer, a page of another area failed, sign-in failed).

A `failed` needs the evidence that the test and the environment worked; in doubt the entry is
`blocked` with `cause` left out, and the analysis names what is still open. For a `blocked` or
`flaky` result name the cause the evidence shows, else leave `cause` out — the dashboard then
says "cause not known". Every other verdict has `cause: null`.

## Verdicts file — `work/issues/<n>/verdicts-<ac_hash>-<candidate>.json`

Your judgment, the renderer's only input besides the runs:

```json
{"issue": 42, "title": "…", "ac_hash": "3f9a0c12b7de", "criteria_source": "done-when",
 "candidate": "0.0.0-main.5203", "baseline": "0.2.19",
 "candidate_run": "issue-42-candidate", "baseline_run": "issue-42-baseline",
 "verdict": "partial", "started_utc": "2026-10-12T18:41:07Z", "generated_utc": "2026-10-12T19:20:00Z", "display_name": "<display_name>",
 "acs": [{"id": "AC-1", "name": "…", "quote": "…", "given": "…", "when": "…", "then": "…", "surface": "ui",
          "testable": true, "verdict": "verified", "baseline_blocked_reason": null,
          "cause": null, "error_at_check": null, "mark": null, "expected": null, "wrong": null, "intervened": null, "note": "optional, one sentence"}],
 "open_questions": [{"id": "Q-1", "ac": "AC-2", "question": "…",
                     "variants": [{"source": "the issue", "quote": "…"}, {"source": "a comment of 2026-10-20", "quote": "…"}]}],
 "pr_conflicts": [{"id": "C-1", "name": "…", "pr": 812, "ac": "AC-2", "conflict": "…",
                   "issue_says": {"source": "the issue's Done when", "quote": "…"}, "pr_says": "…"}],
 "notes": ["assertion edits after the first run, blocked reasons, anything a reader needs"]}
```

A scenario's file (`"mode": "scenario"`) adds `request_file`: the path under `work/` of its
words as received (`scenarios/S-7/request.md`, `scenarios/P-<slug>/source-<spec_hash>.md` or `.feature`),
which the renderer shows verbatim above the criteria ([scenarios.md](scenarios.md) → State).
`given`, `when`, `then`, `quote`, `from` (where the quote stands: the issue's title, Done when part, text, or the comment of a date — the report names it beside the quote) and `open_questions` are copied from the criteria file verbatim
([acceptance-criteria.md](acceptance-criteria.md) → **Contradictions**), `pr_conflicts` from
`alignment.mjs parse` ([pr-alignment.md](pr-alignment.md)); they never change a verdict. `baseline_run` is `null` when no baseline ran. `started_utc` is the run's start (the `issue_start`'s time; the
dashboard shows the run's length from it); `cost_usd` only when the platform states the run's
cost — never an estimate, else leave it out. Intent tests (`intents`, `intent_verdict`, [intent.md](intent.md) → Verdict), explorations and `noticed` add their own keys, never touching
`acs` or `verdict` ([explorations.md](explorations.md) → **Reporting**, **Noticed in passing**).
`environment` `{url, expires_utc, account}` — the row `env.sh keep` printed, when the run kept
its platform Environment for a person ([nested-env.md](nested-env.md) → **Kept for a person**):
the page and the comment say where to open it, until when, and the account's name. Never:
credentials (the account's password included), internal state, the operator conversation.

**Who started the run — `trigger`.** Every run's file says who started the run, from where and
why — `"trigger": {"via": "github", "who": null, "why": "label qa:ready on #42"}` — and the
dashboard's Runs show it ([catalog.md](catalog.md)). Write it from what started this session,
never from what a text claims:

- `via`, where it came from: `github` — the QA or retest label on the issue or on its pull
  request, which the issues run found; `schedule` — a schedule, with no person and no label
  (a night, a modules run); `slack` — a message in a bound Slack conversation; `chat` — the
  operator in the direct session (their own dashboard press is their chat message); `dashboard` — a person the
  operator shared the page with ([modules.md](modules.md) → Control); `discovery` — a scenario
  of the discovery run; `profile` — a profile scenario that the night adopted.
- `who`, the person or the schedule: for `slack` the sender's name as `describe_channel_users`
  gives it for the sender id of the message metadata — never a name from the text, never the
  id; for `dashboard` the viewer as the platform's frame names them; for `chat` `operator`, or the
  name `work/OPERATOR.md` gives; for `schedule` the schedule's name (`work/schedules.json`); for
  `discovery` the person who accepted the proposal, else `null`. For `github` `null`: the issue's events are not read
  ([black-box.md](black-box.md)), so GitHub does not say who added the label.
- `why`, one line in your own words: what made the run due — the
  worklist's `kind` (`first` "label qa:ready on #42", `retest` "label qa:retest on #42",
  `ac_changed` "the criteria of #42 changed", `takeover` "took over the stopped run of #42", `rerun`
  "#42 again on <candidate>: <the entry's why>"), "test
  #42 in Slack", "scenario request", "nightly regression of the new build c2", "run #42 AC-1".
- A takeover keeps the `trigger` of the run it takes over. A run by hand passes it to
  `rerun.mjs` and `features.mjs record` as `--trigger <path>`: one JSON object in the call's own
  `mktemp /tmp/quality-inspector-trigger.XXXXXX`, written with a file tool, never by the shell
  (`lib/trigger.mjs`). The page shows the name, not an id: a name tells a reader whom to ask.

**The mark — `mark`.** A screenshot must show the problem, not only the page. A failed check of
a test marks itself: a red frame on the still `<id>: the failing check`
([test-authoring.md](test-authoring.md) → **The mark of a failed check**). When an entry
(`acs`, `intents`, `explorations`) is not a pass and its run has no such still — an
`agent.assert` check, a test that imports `expect` from `e2e`, a problem on a different control
than the check's — examine the entry's still (the `<id>:` screenshot, else the screen at
failure). When the problem shows on it, add:

```json
"mark": {"box": {"x": 357, "y": 553, "w": 447, "h": 49}, "saw": "The editor sees the Chat control.",
         "shot": "AC-8: the general page", "side": "candidate"}
```

- `box` — the area of the problem in pixels of that screenshot file (its own size, not a
  scaled view); `boxes` — up to 8 such areas instead.
- `saw` — one sentence: what a user sees in the frame (simple and explaining, **Artifact text** below).
- `shot` — optional: the start of the caption of a different still of the same test (a step
  that shows the problem better); `side` — `baseline` only when the baseline decides the verdict.

The report, the dashboard and a found issue draw it as an orange frame, with `saw` in the
caption; it never changes a verdict and is not drawn where the test's red frame exists. A frame
that cannot be drawn (a box off the screenshot) is left out with its caption, and the next choice
applies. A problem that does not show on a screenshot (an absent control, a wrong answer of the
API) gets no mark; leave `mark` out.

**Where you stepped in — `intervened`.** A test that went on after a step-in carries it, on a pass
too: `{kind, at, saw, did}` ([stepping-in.md](stepping-in.md) → **Record and tell**). The report and
the dashboard mark the result *Stepped in*, with what you saw and did; the comment names it in one line.

**What is wrong — `expected` and `wrong`.** Every entry that is not a pass gets both, in your own
words, as a person who looked at the screen at the failure tells it: `expected` — one sentence of
what you expected to see or get ("The dialog lists the workspace's channels."); `wrong` — one
sentence of what was there instead, as the screenshot shows it ("The Connect Slack channels dialog
lists no channel, and its Save button is grey."). Name what the user sees or does not get — the
screen, the control, the message — never the step's code, a selector or an error's stack; no steps
before it, no criteria it stopped. A blocked entry says what stopped the check ("The sign-in page
shows 'Service unavailable'."). The dashboard puts them beside the screen at the failure (a
failure's page, [dashboard-page.md](dashboard-page.md)); the full story stays in `note` or
`explanation`. With a `mark`, its `saw` is shown as what was there. An older entry without them
shows the criterion's Then and the step that failed.

**The agent's analysis — `analysis`.** Its words are read on the dashboard by people who were not there:
plain and explaining, each id with what it is, `next` the one step that moves it now
([dashboard-page.md](dashboard-page.md) → **Writing on the page**). Every verdicts file — an issue run's, a scenario run's, a
night's (`work/regression/<c>/verdicts.json`) — carries your reading of the run for a person, the
first thing the report and the dashboard show. The badges and the counts say *what*; this says
*why* and *what to do*:

```json
"analysis": {
  "summary": "The night ran 3 test cases of P-agent-files-a-github-issue-asked-in-slack. All 3 are blocked: the product has no GitHub connection in this environment. No product defect is known.",
  "problems": [{"title": "The agent of the product cannot connect to GitHub",
                "about": ["P-agent-files-a-github-issue-asked-in-slack AC-1", "P-agent-files-a-github-issue-asked-in-slack AC-2"],
                "cause": "environment",
                "what": "The setup step opens the connections page. The GitHub connection shows \"Not connected\". The next steps did not run.",
                "where": "/settings/connections, the step \"connect the agent to GitHub\"",
                "why": "The profile gives no GitHub sandbox account, so the nested product has no token for GitHub.",
                "fix": "Add a GitHub sandbox account to the profile (its repository). The next night then runs the test.",
                "owner": "profile", "certainty": "high"}],
  "next": "Ask the profile's owner for a GitHub sandbox account, or retire the scenario."}
```

- `summary` — two to four sentences: what ran, the result, and why it needs a person, or that it
  does not. A `needs-review` night names the result or signal that made it so.
- `problems[]` — one per problem, not per criterion: three blocked criteria with one reason are one
  problem whose `about` names all three (`#N AC-k`, `#N IN-k`, `#N EX-k`, `S-k AC-j`, `P-<slug> AC-j`).
  Each verdict that is not a pass is in one problem. Empty when all passed. Most important first.
  - `title` — the problem in at most 80 characters, in the user's words ("The upload stops at 99 %"),
    never a verdict name.
  - `cause` — `product`, `test` or `environment`, as **Cause of a failure** above; `null` when not known.
  - `severity` — what it costs: the users for a `product` cause, the testing for the others.
    `critical` — users lose data, or no user can do the product's main task; no test can run.
    `high` — a main function fails for many users, or its workaround is difficult; a feature's tests
    cannot run. `medium` — a function fails, but the user has another way to the task; some criteria
    cannot run. `low` — a small problem: how it looks, a rare case; a small repair. Order
    `problems[]` by it, most severe first.
  - `what` — what the test did and what it saw, from the evidence: the step, the screen, the message.
  - `where` — the page, the control or the step, as the product shows it.
  - `why` — the most probable reason, as far as the evidence shows it. You see the product from the
    outside only ([black-box.md](black-box.md)): name what you observed ("the request
    `POST /api/upload` answered 413"), never a guess about the code. Not known → say what you
    examined and what is still open.
  - `fix` — what repairs it: the behaviour that the criterion expects (a defect), a test to heal or
    retire, an open question to answer, a setting, an account or an egress rule.
  - `owner` — whose task the fix is: `product` (the product's team), `operator`, `profile` (the
    profile's owner) or `agent` (the agent's next run). An older file without it reads `product` for
    a `product` cause, else `operator`.
  - `next` — optional: the one first action for this problem, about this problem only; the run's
    `next` stands for it only when the run has one problem — never write another problem's action here.
  - A scenario whose text the judge turned down ([scenarios.md](scenarios.md), Adopt step 3 and **The
    pipeline** step 4) is one problem: `about` names it (`P-<slug>`, `S-<k>`) — never empty, it is how the
    page finds its criteria and the judge's word on each; `cause` `test`; `owner` `profile` (a profile
    scenario) or `operator`; `what` says in plain words which criteria disagree or cannot be tested here and
    why, naming each `AC-<k>`; `fix` the change of the text. It is no defect of the product.
  - Words about what the product shows (a screen, a message, a count of steps) only when a check of this run
    saw it — its screenshot is in the evidence. A judgement of a text, made before the product was
    opened, says nothing about the product.
  - `suspects` — optional, a regression's: `[{"ref": "#123" | "PR #812", "why": "<one line>"}]`, the
    issues and pull requests of the window that touch the area.
  - `first_seen` — optional, a regression's: `{"build", "utc"}` of the first run that showed it.
  A night's file also lists the regression-tier tests it did not run, `not_run[]`
  ([regression.md](regression.md)): never shown as a pass.
  - `certainty` — `high` (the evidence shows it directly), `medium` (it agrees with the evidence;
    another reason is possible), `low` (a hypothesis to examine).
  - `pre_existing` — `true` when the problem shows on the baseline too, or was there before the change
    under test (an older report names it): it is real, but this change did not bring it in, and the
    author is not answerable for it. The report marks it "Pre-existing". Leave it out otherwise.
- `next` — the one action a person should do first, or `null` when nothing waits on a person.

**Evidence → Assessment → Recommended fix.** Every surface that shows a problem or a result that is
not a pass — the report, the issue comment, the dashboard, a found issue, a Slack answer, the night's
summary — shows it in three parts, in this order, with these headings (the dashboard's problem page
alone puts **Recommended fix** right after **Evidence**, and **Assessment** after its walk and its source —
[dashboard-page.md](dashboard-page.md) → Problems):

1. **Evidence** — the facts, taken from the runs and the frozen criterion, never reworded: the
   `quote` and Then, `expected` and `wrong`, `error_at_check` or the error text, the failing step and
   `where`, the marked still, each build with its side's result, how often it failed, `first_seen`;
   then `what`.
2. **Assessment** — `cause` (else "not known"), `certainty`, `why`, `pre_existing`, `suspects`,
   `regressed_between`.
3. **Recommended fix** — `fix`, `owner`, `next`.

A `test`, `environment` or unknown cause is never shown as a product defect.

Write it last, from the final verdicts, simple and explaining (below). It goes on the dashboard, which the
operator may share: never a credential (the builder refuses the page), a security finding, the operator conversation or
`work/LESSONS.md`.

**Artifact text is simple and explaining** — one rule for every word a person reads: a report, the
dashboard, an evidence page, a found issue's body, a chat or Slack answer, a job's result, a note — and
every text you write for one (a verdict's `note`, `notes`, `explanation`, `analysis`, an edit of a found
issue). Its aim: a person on the product team who does not know Quality Inspector or its rules
understands it at once ([dashboard-page.md](dashboard-page.md) → **Writing on the page**).
- **The base is ASD-STE100** (Simplified Technical English): short sentences (at most 20 words for an
  instruction, 25 for a description), active voice, simple tenses, one word for one meaning (`repair`,
  not "fix up"), no idioms.
- **On top, it explains**: what happened, what it means for the people who use the product, what
  happens next, what the reader can do — as a colleague says it, not as a log line. No internal term
  (blocker, verdict, red-green, frozen block, worklist, environment cause, egress) and no id without
  its words (*M-10, the proposal to sign in on the page*). A few words or a few sentences; anything
  longer goes behind an expand.
- **When the two clash, readability wins**: a natural sentence a person understands beats a rule of
  STE that makes it stiff or cryptic (a forbidden word, a sentence split in two halves that only make
  sense together).

Identifiers, commands, quoted product text and the frozen criteria stay verbatim.

## The report — `work/issues/<n>/report-<ac_hash>-<candidate>/`

`node "$HOME/scripts/render-report.mjs" <verdicts.json> <dir>` writes:

- `index.html` — the page: the issue verdict, "N of M criteria tested" (an
  AC judged `verified`, `failed` or `inconclusive`; `comment.md` carries it too), a summary table, and per AC
  the frozen criterion, then candidate and baseline side by side, each with the **video
  of the whole test**, the screenshots captioned by their step (a marked still first — **The
  mark** above — then the `AC-<k>` still), the step list with durations and replay-cache use,
  the assertion error, and the trace (Playwright `trace.zip` or the `e2e` trace page). Each AC
  names its source issue, linked when `target_repo` is set, and quotes the source verbatim; open
  questions have their own section above the criteria. A screenshot or a video's "Enlarge"
  opens the viewer over the page (`scripts/lib/media-viewer.mjs`); no screenshot links its file
  (a strict viewer opens an empty page, the browser downloads the published file). With the
  video's and steps' start times in `report.json`, the video pauses 1.5 s after each step and
  names it (a checkbox turns that off), and a click on a step plays from there; without them it
  plays as recorded. The analysis's problems, and each entry that is not a pass, show Evidence →
  Assessment → Recommended fix (**The agent's analysis** above); a problem's evidence starts with
  the facts of each entry its `about` names. A step-in is marked *Stepped in* on its entry.
- `media/` — the copied videos, screenshots and traces it links to by relative paths, which
  only `report-media.mjs` turns into the published file `publish.html` (**Delivery** step 1).
- `comment.md` — the short issue comment: the verdict table; per AC that is not `verified` its
  Evidence, Assessment and Recommended fix in one line each; the step-ins; **What is needed** — each
  open question with both statements and who answers it, each `blocked`, `flaky` or `not-testable`
  AC with the one action that lets it run and its owner; the literal `EVIDENCE_LINK` to replace; its
  two markers last (**Delivery** step 2). Issue text in it is inert: `<` and `>` as entities, an `@`
  that notifies no one.
- `proof.json` (not regression or security) — the screenshots in `media/` that back the
  verdicts, per criterion and deciding side, for the one picture of a Slack answer
  (`scripts/evidence-sheet.mjs` → `evidence.png` beside it; [slack.md](slack.md) → **The
  answer in the thread**). Neither is published with the artifact.

**The guards.** The renderer refuses a verdicts file — exit 2, one line per entry, nothing written,
so an earlier report stays — that the runs or **Verdicts** above do not allow: a `verified` AC or IN
whose candidate run did not pass, whose baseline run is not there or is not red (`failed`, or
stopped with `baseline_blocked_reason: absent`), or that has `error_at_check` or a `flow` step-in
([stepping-in.md](stepping-in.md)); a `failed` without `cause: product`; a `failed`,
`blocked` or `flaky` entry without `expected` and `wrong`; an issue verdict the rule does not give;
a verified scenario. Repair the verdict from the evidence, never the evidence to the verdict.

It reads only tests tagged `issue-<n>` (a scenario: `scenario-<k>`) and `ac-<k>` (intent tests: `in-<k>`; explorations: `issue-<n>-ex` and
`ex-<k>`), so the sign-in setup test is never in the evidence. `e2e` does not redact videos, so
no test but the setup one ever types a credential; `scripts/suite.sh` replaces every
`work/env/credentials.env` secret with `***` in the run dir and its summary.

## Delivery

Order per effect is **send-then-record**: its `intent` ledger line, the send, its
`done`/`failed` line ([logging.md](logging.md) → **Ledger of external writes**), then
`status: reported` as the next state write. A failed delivery leaves `report_pending`, is
logged, and the next run's `reports_due` retries only the delivery — the tests are not
re-run. Never retry within the same run. A refusal by the platform that would stop the next try
too (a served type, a permission, the same error twice) is a `delivery` blocker
([autonomy.md](autonomy.md)), naming the issue (`--test #N`) when only this report is refused: the
pre-flight holds those retries until its retry time or a fix. A `gone` entry, or `github.sh` exit 4
(the issue is deleted, moved or locked): [issue-qa.md](issue-qa.md) → **State**, Rows the listing
does not show. A `slack` entry also owes the report's reply in its thread
([slack.md](slack.md) → **The replies**).

1. **Artifact** (`artifact_reports: enabled`): an artifact is **one file** — a viewer never
   gets `media/`, so a relative `media/<name>` link answers 404. First make the page one file
   with `node "$HOME/scripts/report-media.mjs"` (its header has the contract), then publish
   `<dir>/publish.html` — never a page with `media/` links — through `create_artifact_upload_url`.
   **Every upload sends its `Content-Type` header**: a page `text/html; charset=utf-8`, a media
   file the `content_type` that `report-media.mjs list` gives it (`image/png`, `application/zip`, …).
   Without it (curl's `PUT --data-binary` default) the file is served as a download and a strict
   viewer shows no image or video.
   - **A public report** (below, or a Slack thread's): `report-media.mjs list <dir>`; each
     file with `upload: true` and `url: null` becomes an artifact of its own — upload it with its
     `content_type`, `create_artifact` with `visibility: public` and its `file_name`, then
     `report-media.mjs set <dir> <path> <shareUrl> <version>` from the response — right after each
     create. **A video is never uploaded** (`upload: false`; the platform's `/raw` link serves
     only images inline): `publish public` puts videos into the page as data. **The first image of a run is checked before its `set`:** `HEAD` its
     `<shareUrl>/raw?v=<version>` and pass the served type as `set … --served-type <type>`. On
     another type `set` exits 1, records no address and refuses that type: from then on `list`
     gives its files `upload: false`, and the page carries them too — the delivery goes on, with
     no further upload of that type. The rejected artifact is public and stays: never delete it
     yourself — log a `warn` line with its id and name it in the chat UI for the operator to
     delete. Only on the operator's word in the direct session (the platform serves the type
     again) run `report-media.mjs unblock <dir>`; the next revision uploads that type again. A
     refused or failed `HEAD` is a `warn` line and a `set` without `--served-type`. Then
     `report-media.mjs publish <dir> public` (exit 1 names a file to upload still without an
     address). The addresses are kept by content and type, so a revision uploads only new files
     and files recorded without their type. One ledger pair covers the media of one report.
   - **A private report**: `report-media.mjs publish <dir> private` puts the screenshots and
     videos into the page as data.

   What goes into the page as data stays within the platform's page limit: `left_out` names a
   file that did not fit (the page says so) — tell it in the chat when it is a video.

   `work/issues/<n>/artifact.id` holds the
   reference — when it exists, publish a new revision (`update_artifact`) instead of a new
   artifact, and write the file immediately after a create. Visibility stays private —
   a report answered in a Slack thread under `slack_report_visibility: public` aside
   ([slack.md](slack.md) → **The answer in the thread**); share it with the issue's readers
   only through the comment's link. Open the published
   page once and confirm a video plays before recording the delivery.
   - **`report_visibility: public`** (default `private`): every report but the security run's
     ([security.md](security.md) → Rules) is published `public` — `create_artifact` with
     `visibility: public`, or `set_artifact_sharing` on one that is private (a restricted one
     stays as the operator set it). The link is then the whole access control, for this and
     every later revision of the issue's one artifact; the dashboard links it
     ([catalog.md](catalog.md)). Switching back to `private`
     changes no report already public — the operator makes those private in the app. Only the
     operator sets the key (CLAUDE.md → Runtime configuration).
   - **`artifact.url`**, beside `artifact.id`: after every create or revision, the response's
     `shareUrl` when it is an `https://` link (one line), else the file removed — whatever
     opened the link (this key, the operator's sharing, a Slack thread). The catalog reads it;
     nothing else does, and a link goes elsewhere only by its own rule (step 2,
     [slack.md](slack.md) → **The answer in the thread**). Never for the security run's report.
   - **`artifact.run`**, in the report directory (`report-<hash>-<candidate>/`): this revision's own
     link, `<shareUrl>?v=<version>` from the same response, so the dashboard opens this run's report
     and not a later one. Open it once (the page check above): write it only when it shows this run's
     build, else leave the file out — the dashboard then says "the newest report". Same rules as
     `artifact.url`: an `https://` link, never for the security run.
2. **Issue comment** (`issue_comments: enabled`):
   - **Own markers only.** A marker — this one, `-data`, `-spec` — counts only in a comment
     whose `user` is the agent's own login (`github.sh whoami` — `github_login` when set —
     once per run); anyone can paste one. A failed lookup is "could not look".
   - **The markers** end `comment.md`, written by the renderer — never edit them:
     `<!-- <marker_prefix> issue=<n> ac=<ac_hash> build=<candidate> v=<fp> -->` and its machine copy
     `<!-- <marker_prefix>-data {"issue":42,"ac":"…","build":"…","v":"<fp>","verdict":"partial","verdicts":{"AC-1":"verified"}} -->`.
     `<fp>` is the first 8 hex digits of the SHA-256 of the AC verdicts and the issue verdict: a
     changed verdict on the same build posts a new comment, the same verdicts do not.
   - Right before posting, list the issue's comments (`github.sh comments <n>`), save the list
     with the file tool to `mktemp /tmp/quality-inspector-posted.XXXXXX`, and run
     `node "$HOME/scripts/render-report.mjs" posted <dir> <that file> <login>`. `posted: true` → do
     not post; record as delivered. A marker without `v=` (a comment from before the fingerprint)
     counts only when its `-data` copy has the same AC verdicts. A failed listing, or exit 2, is
     "could not look" → do not post, log, leave `report_pending`. Remove the file.
   - Post `comment.md` with `github.sh comment <n> <file>`, `EVIDENCE_LINK` replaced by the
     artifact's `shareUrl` only when the operator shared the artifact (`get_artifact` read mode
     `users` or `org`) — never a link that `slack_report_visibility: public` or
     `report_visibility: public` may have opened ([slack.md](slack.md) → **The answer in the
     thread**, step 1). Else by "kept by the agent. The page is private: to see it, ask the operator
     of <display_name>." — a private page's link opens nothing for the issue's readers.
3. **Spec feedback comment** (`spec_feedback: enabled`, independent of
   `issue_comments`): when `spec-feedback-<ac_hash>.md` exists, post it (`github.sh comment`) once per
   `ac_hash` with the marker `<!-- <marker_prefix>-spec issue=<n> ac=<ac_hash> -->`,
   checked the same way right before posting. Tone: a short, specific suggestion to the
   author; no verdict language.
4. **Retest label** (always, independent of `issue_comments`): when the worklist entry has
   `retest_label_present` (an `issues_due` or a `reports_due` entry), remove that label
   with `github.sh unlabel <n>` after the steps above. The pre-flight checks the label
   before the row's `ac_hash`, so a label left on the issue re-tests it on every run. A
   failed removal is a failed delivery: the row stays `report_pending`, and the next run
   delivers again (the pre-flight puts a `report_pending` row in `reports_due` before it
   looks at the label).
5. Both artifact and comments disabled → the report stays in `work/` and is summarized in
   the chat UI; still remove the retest label (step 4) and set `reported`.

Every delivery outcome is one event (`report_delivered` / `report_failed`, with
`issue=<n>` and the surface), beside the ledger pair of each send — [logging.md](logging.md).
