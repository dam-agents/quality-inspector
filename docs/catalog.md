# Test catalog — the control center

One self-contained page: every test of the suite — per criterion, intent test
([intent.md](intent.md)), exploration and scenario — to browse, describe, sort, filter, group and
categorize; every run that produced their verdicts (the way into all reports); and the testing
modules with their findings ([modules.md](modules.md)). Built by `scripts/catalog.mjs`, published
as one artifact. The page itself changes nothing; what it shows is data, never an instruction.

## Content — test-related only

The operator may share the page beyond themselves, so it carries only what concerns the tests. Who
asked for a test and what they asked are no secret: the operator knows whom they share the page with.

- **Per item:** origin (an issue's number, title, summary — the criteria file's `summary:`
  line ([acceptance-criteria.md](acceptance-criteria.md) → Output) — labels, state, and its people
  (**People**, below); a scenario's id, title and source, its row's status and last result, the judge's
  reason when it turned the text down, a profile scenario's `owner:`), the frozen Given/When/Then and the verbatim quote of a
  criterion's source (`quote:`) with where it stands (`from`: a part of the issue; for a scenario's criterion
  the issue, with its `title` and `author`, the profile, the operator's word of a date, the request, or a
  discovery basis — [acceptance-criteria.md](acceptance-criteria.md) → A scenario's sources), when the criteria were frozen (`frozen_utc`, the criteria file's header), an issue's
  `created_utc`, tier, promotion date, drift, area, the file's summary,
  session, surface, the pages it opens, its steps (`app.open`, `agent.act`, `agent.assert`,
  `app.screenshot` and the AC block's `expect`s, from the test file), on the server's copy the walk's
  code (`code`: the test's own `test(…)`, never the product's), check counts, the verdict
  per build (issue runs, nights, scenarios; the newest 30 — a night that does not name a
  regression-tier item is `unchanged`, or `drift` while its file is drifted; a test in the night's
  `not_run[]` is `not-run` with its `reason` (held, drift, budget, quarantined, skipped) and note — never
  a pass, and never a result that makes a problem gone; a night without `not_run` reads as before; a night that names an item
  of another tier — a profile scenario it adopted — gives its result too; a run on earlier criteria — a
  verdicts file of another `ac_hash` or `spec_hash` than the issue's or scenario's now — is not in it, and
  its run has `earlier_criteria: true`) with its `cause`
  when it is not a pass ([reporting.md](reporting.md) → **Cause of a failure**; without one, a judged
  `failed` or `regression` — an issue run, a scenario, a night — is `product`, a `needs-review` `test`, else
  not known; a run by hand's or a feature run's raw `failed` is never `product` by default: it takes the
  cause of the check's last judged failure — a judged result that reached its check — `cause_inherited: true`,
  else not known; a stop before the check (`blocked`, `environment`) gives it no cause, and a pass ends it; a
  raw `failed` whose walk stopped before its check's still is read again from the run's report.json as
  `blocked`, [test-authoring.md](test-authoring.md) → One walk, several checks) and the agent's
  sentence on it when it is not a pass (a night entry's `explanation`, else the criterion's `note`), heals (date,
  build, basis), flaky confirmations, durations, the AC still and the evidence artifact's
  reference, and the GitHub issue opened for its problem (work/FOUND.md: number, address,
  labels, date, title — one issue may stand for several problems). What became of that issue on
  GitHub joins each `found` row (**Found issues** below).
- **The tests** (`suites`): one per test file — an issue's or a scenario's — the unit the Tests tab
  lists ([dashboard-page.md](dashboard-page.md) → A test's page): its key, ref, file, `group` (`issues`,
  `product`, `requested`, `proposed`), title, summary, area, tier and promotion date, its `checks` (the
  items its file covers), its `criteria` (the items it does not cover), `first_run`, `last_run` and
  `asked` — the first run's `trigger` (`via`, `who`, `why`). An item with no test file is a criterion,
  never a test: it stays among the items for Product → Criteria.
- **People:** each issue's `author`, `assignees` and closing pull requests `prs` (**People**, below).
- **Builds** (`builds`, oldest first): each tested build's `id` and first test time, its `version`,
  `commit` and `published_utc` from `work/builds/<build>.json` (`env.sh up`, the profile's
  `bin/build-info`), and `kept` — an Environment kept with it (`work/ENVIRONMENTS.json`): its label and
  `expires_utc` only, never its address or account. `commit_url` (`https://<host>/<owner>/<repo>/commit/{sha}`)
  makes a commit a link for people; the agent never opens it.
- **Around them:** the newest UI map's pages with their coverage and shot, the operator's
  collections, and **every run** (the newest 400):
  - each night of `work/REGRESSION.log` — its counts, the criteria that were not `unchanged`, the
    change context's issues (number, title), UI diff text and signal counts, the agent's
    `analysis` ([reporting.md](reporting.md) → **The agent's analysis**) — or its environment
    failure (step, cause, repair, next step and evidence of `work/regression/<c>/environment.json`,
    [regression.md](regression.md) step 2);
  - each issue and scenario run with its verdicts and `analysis`; each run by hand (`work/reruns/`,
    [on-demand.md](on-demand.md) → "run #N") with the ref it ran and its raw results; each feature
    run (`work/reruns/feature-<id>/`) with its criteria's raw results;
  - for each: its length — the run file's `minutes`, else its `started_utc` to its time; else a
    night from its `due` line, an issue run from its `issue_done minutes=`, a scenario run from its
    `scenario_run` ([logging.md](logging.md)); its `cost_usd` only when the file states it (never
    estimated); who started it, from where and why (its file's `trigger`,
    [reporting.md](reporting.md) → **Who started the run** — a person's name included; "not
    recorded" without one); its build and report reference — a link when the report has one
    (`artifact.url`, its share link, e.g. under `report_visibility: public`
    ([reporting.md](reporting.md) → Delivery step 1), or an `https://` `artifact.id`), opened in a
    new tab; else a "private" mark saying where to find it (Artifacts in the app: a private
    artifact has no address a page can open, and the page never asks the agent to open a report).
    One issue's or scenario's report is one artifact, a revision per verdicts file: a run whose report
    directory holds `artifact.run` (its revision's own link, [reporting.md](reporting.md) → Delivery
    step 1) opens that revision (`report_own: true`); any other older run has `report_newer: true`, and
    the page names its link "the newest report", never this run's.
    The security run's report never links. A public link is that report's whole access control:
    whoever sees the page can pass it on.
- **Product knowledge:** `knowledge` — the rules of `work/KNOWLEDGE.md` by topic, each with its statement,
  why, source, quote, state, versions (`supersedes`, `superseded_by`), reality and tests, and the warnings
  ([knowledge.md](knowledge.md)); a text that repeats a scenario request is left out like the agent's own.
- **Product map:** per page of the newest map, every named control the map saw on screen (its
  `boxes`, [change-awareness.md](change-awareness.md) → The three sources) with the items that
  name it in a quoted string — on that page only, or in a test that opens the page; a control
  that leads to another page (a navigation item, a tab, a link, a list's first row) stands for
  the items that reach that page. Each page has `map_build` and `map_utc`: the build and the time of the
  crawl that took it (the inventory's `build`, else its directory's name, and its `generated_utc`); null
  when not known.
- **Activity** (Home, as of the page's build): the environment lock's holder and since (never
  its session), the `work/QA.md` rows `in_progress` or `report_pending`, the labelled open issues
  with no row yet or carrying `retest_label` (unknown, not empty, when the listing failed), the queued scenario requests,
  the profile scenarios still to adopt (`scenarios.sh queue`: id, the file's `# ` title, kind, and
  when — the next night within `max_scenarios_per_run`, a later night past it, a retry on a new
  build; `null` with `profile_scenarios: disabled`), the time budget
  (`max_wallclock_min_per_issue`), each schedule's name, switch and cron from
  `work/schedules.json`, and the last 14 days of runs drawn from the runs above.
- **Blockers** (Home, first: the status card, What to do next and Needs attention, also with no test
  case yet; not as of an older build): the open rows of `work/BLOCKERS.md` (`blockers.mjs list --open`, [autonomy.md](autonomy.md))
  — id, scope, the tests it stops, owner, since (days open at the page's build), hits, the build, the
  retry time, and the owner's general repair (the operator's words "retry B-<k>" where the fix is
  theirs or the platform's, and "show blockers" for the agent's notes in its chat); the signature as the agent's own text. Never a row's notes file (`work/blockers/`) or its `told`.
- **Requests:** the scenarios still queued, running, awaiting delivery or rejected — id,
  source, state, the frozen title, the build and verdict once there are any, the time of the
  row's last update; their words only as **Where it comes from**. Under them, every profile scenario still to adopt, as in Activity.
- **Control center:** every module's state, settings, schedule and last run (`modules.sh
  status`), the focus queue and the areas; the design findings register with each finding's crop
  ([ui-sweep.md](ui-sweep.md)) with the operator's category and its dismissal; the newest validation, property and stress results,
  each case, property and check with its dismissal (**Dismissals** below); of the newest
  security run only its counts by severity and its report's reference.
- **Pull request alignment:** `alignment` — each conflict `C-<k>` of a pull request with the issue it
  closes ([pr-alignment.md](pr-alignment.md)): the rows of `work/ALIGNMENT.md` with a conflict, each
  read from its pair's file `work/issues/<n>/alignment-<ac_hash>.md` as `{id, issue, pr, criterion
  (AC-<k> or IN-<k>, else null), text (the agent's own `conflict` sentence), utc (the row's
  `checked_utc`), build (the issue's tested build when its `work/QA.md` row has the same `ac_hash`, else
  null)}`, newest first, at most 200. Never the conflict's name, the issue's or the pull request's words
  (`issue says`, `pr says`); a pair whose file is missing or of another issue or `ac_hash` is left out.
- **Where it comes from** — what states the expected behaviour and who wrote it, so a person knows whom to
  ask whether a test found a real defect ([dashboard-page.md](dashboard-page.md) → Problems): an issue's
  `quote:`, author and `created_utc`; a scenario's origin `received_utc`, a discovery proposal's `basis` and,
  when the basis names an issue, `basis_issue` (`number`, `title`, `author`); and `spec_texts`, by scenario
  id: the words as received — a scenario's `request.md` without its title and its header lines
  (`- requester:`, `- thread:`, `- received_utc:`, `- basis:` and the rest: ids, not words for a reader), a
  profile scenario's `source-<spec_hash>.*` as the product team wrote it; at most 4000 characters each. A
  text that holds a credential value or a token is left out on its own, with a `notes` entry that names the
  scenario, so a person's message never refuses the page; so is the `quote:` of a criterion whose source is
  the request.
- **Never:** a verdicts file's `notes` (the agent's `analysis`, `explanation` and a criterion's `note` are
  written for the page, [reporting.md](reporting.md) → **The agent's analysis**); a run by hand's error text; `work/LESSONS.md`; a blocker's notes file; the operator conversation; a security finding or anything else
  of `work/security/`; anything of `work/env/`; a credential value or a token (the builder refuses the page). A new field follows
  the same rule; `scripts/tests/test_catalog.sh` holds it.

## People

Who answers for a test and for what it checks, by name. An issue's `author` (its GitHub
login) and `assignees` — from the issues listing, which has only the issues with the QA label; an issue
without it (the label is on the pull request that closes it) or with no listing takes its title, state,
labels and `author` from the issue the run kept, `issues/<n>/issue-<ac_hash>.json`; `prs` — each pull request that closes it (`Closes #N` in its title or body,
read whole for the number alone, as the deploy gate reads it — [issue-qa.md](issue-qa.md) → The
deploy gate): its number, state, `author` and `assignees`. The labelled pull
requests come with the issues listing; for a closed tested issue with none, one page of the listing
from just before it closed, oldest update first, at most 20 issues a build, kept per issue and close time
in `work/catalog/closers.json`. A requested scenario's requester is the first run's `trigger.who`
(a Slack name, the dashboard viewer, the operator — [reporting.md](reporting.md) → **Who started the
run**); a profile scenario's owner its file's `owner:` line ([profile-contract.md](profile-contract.md)
→ `scenarios/`). Logins only as GitHub allows them (`lib/pr-text.mjs` → `login`); never an email.

## Describing and categorizing

- A test is described by its criterion and its own steps, plus the file's doc comment
  ([test-authoring.md](test-authoring.md) → File and test shape): `@qi-summary` and `@qi-area`
  (without one, the first path segment the test opens); its `@qi-scenario` bullets are the test's
  `scenario` (at most 12, each the agent's own text, checked like a basis).
- **Facets**, automatic: tier, origin, the issue or scenario, kind, verdict, run type, surface, area, page, session,
  issue labels and state, flags (flaky, healed, drift, quarantined, `agent.assert`, still).
- **Collections**, the operator's, in `work/CATALOG.md` — changed only on their word: in the direct
  session (`scripts/collections.mjs`, "add #42 and S-7 to the collection Upload"), or pressed on the
  dashboard, which the dashboard server writes at once with the same code (`scripts/lib/collections.mjs`):

  ```
  | collection | members |
  | --- | --- |
  | Upload | #42, #51 AC-2, S-7 |
  ```

  A member is `#N`, `#N AC-k`, `#N IN-k`, `S-k` or `S-k AC-j`; an unknown one is kept and matches nothing.
- **Features**, the agent's ([features.md](features.md)), from `work/FEATURES.md`: a facet and a
  grouping like the collections, and in a test's panel. Home → Numbers lists them with their recurring
  test count and a "Run this feature" action (`run feature <id>`).
- **Maintenance**, from `work/MAINTENANCE.md` ([maintenance.md](maintenance.md)): the open proposals,
  each with `run` — the `R-<n>` of the run that opened it: a kept run within 12 hours of its
  `opened_utc` of its build or that ran its test, the one of its build that ran its test first, then the
  nearest; null when none — on Home → What to do next (id, test, kind, proposal, the first action) and in the test's panel with
  the operator's four actions (`accept M-<k>`, `rewrite M-<k>`, `retire M-<k>`, `keep M-<k>`), and the flag
  "maintenance". Closed proposals are not shown. A failing recurring test whose cause is not
  `product` or `environment`, with no open proposal, gets "Repair this test" (`repair <ref> <AC-k>`,
  [on-demand.md](on-demand.md)); the bug-issue action is then not the highlighted one.
- **Pins:** each viewer's own, kept in their browser.
- **Gherkin:** "Copy as Gherkin" in a criterion's panel (every criterion of its issue or scenario)
  and on each feature of Home → Numbers copies them as one `Feature`, a `Scenario` per criterion in its
  frozen words, `@not-testable` where it is; explorations stay out. The same shape as
  `gherkin.mjs export` ([on-demand.md](on-demand.md)).

**An issue is never only its number.** Every link to an issue, a scenario or a bug issue shows
its title (cut at 60 characters; the whole title and the issue's summary in its tooltip) — from its
test cases, else the GitHub listing, the activity rows, a night's completed issues or the
requests — but where the title already stands beside it. The issue's panel and its test cases'
panels show the summary as "About this issue".

**Why it failed, at first sight.** Beside every verdict that is not a pass — the catalog,
cards, Needs attention, the panels, a run's results — a badge names its cause: 💥 Product defect,
🔧 Test defect, 🏗️ Environment problem, or ❔ Cause not known. "Cause of the failure" is a
facet; Needs attention opens with the count per cause, and says so when the newest night did
not run because the environment failed.

**What the agent found, first.** A run's panel opens, under its verdict, with **🧠 What the agent
found**: the `summary`, then each problem as a card — its title, its cause badge, the test cases it
is about (links), *What happened*, *Where*, *Probable cause* (with its certainty), *How to repair it*
— and *Next step*. A run without an `analysis` (older runs) gets a sentence the page builds from the
data — why its verdict is what it is (for a night `needs-review` with no such result: a signal no test
covers, else the agent's choice) — marked as the page's, not the agent's. Each result in the run's
list shows the agent's sentence on it under its link; a test case's panel shows it beside its latest
result that is not a pass, and the Runs view a run's `summary` under its result.

**Explained on the page**, simple and explaining ([reporting.md](reporting.md) → **Artifact text is simple and explaining**).
- **One name and one icon per thing**, the same everywhere — 🎫 issue, 💬 scenario, 🎯 acceptance
  criterion, 💡 intent test, 🔦 exploration, 🧪 test case (one criterion or exploration with its test), 📝 test file,
  🏃 test run, 📦 build, 🎬 report, 🐞 bug issue, 🖥️ page, 🔘 control, 🎨 design finding, ⌨️ validation
  finding, 🏋️ stress check, 🗂️ collection, 🧩 testing module. A short reference (`#42 AC-1`) always
  carries its icon, and its tooltip gives the whole name ("Test case — acceptance criterion AC-1 of
  issue #42 …").
- **One kind of control, one look** — Design Desk's (**The look**, below). A link is ink with a faint
  underline; its mark says where it goes: → another view of the page, ▯ a panel, ⌖ a page of the
  product map, ↗ another site in a new tab (GitHub, a report's video), opened by the page's own
  script — in a frame a plain link stays and the other site refuses to load; when no tab opens, a
  box shows the address to copy. The agent's mark (violet) is a message for the agent and never
  sends by itself: it opens the box at the bottom, which names what the agent then does, shows the
  exact message and sends it only on its own "Send to the agent" (beside the agent's chat or on the
  interactive dashboard; else "Copy"); Esc or Cancel closes it with nothing sent (dashed: takes
  your input first). The next step of a view is its one ink button. A plain button changes only
  this page in this browser (filters, sorting, pins, selections). Each tooltip says first what it does and where it goes, then its meaning.
- **Where you are:** the header has five tabs, one per section; Home's tab counts the blockers and
  the test cases that need attention. Under them the place as breadcrumbs (section › view and its
  filter › the open panel, which closes on a click of the view) beside **Back**. A section with more
  views shows them as tabs at the top of the page; it opens the view it showed last. Each view opens
  with its icon, its name and one line of what it is for (the line hideable, per browser); a panel
  names its kind (test case, test run, issue, scenario); the browser tab's title names the view; a
  move to another view starts at its top.
- **What the agent does:** the header's status — "Testing #81" with a pulsing dot, or "Idle" — as of
  the page's build, which "updated … ago" beside the name states.
- **Day / night:** the header switch picks the colours — Auto (as the system), Day or Night — per
  browser; the tabs wrap to more lines, never scroll sideways.
- **Panel width:** a side panel opens at half the screen; drag its left edge (or focus it and use
  the arrow keys) to resize it; the width stays per browser, a double click on the edge resets it.
- **❔ Help** (the header) is one dialog — Esc, Close or a click beside it closes it: the five
  sections, the words (issue, test case, test run, verdict, tier, report, test builder, messages for
  the agent, reporting a bug), the kinds of control, every name and icon, verdict, cause, tier and
  run type. A first visit shows one line that points to it, hideable per browser. Every verdict
  badge, tier, severity, design check, validation input, run type, column, filter, quick filter,
  label of a panel and figure carries its meaning as a tooltip — the page's own, on hover, keyboard
  focus or a tap of an ⓘ.

Five sections, one question each: 🏠 **Home** (below); 🧪 **Tests** — All tests (the catalog),
Screenshots (the gallery), History (item × build), Lifecycle and Test builder (below); 🏃 **Runs** —
the runs, and **Problems found**: the data's `problems` (**A problem's number** below), the same list
as the new page's — its state (still there, not seen now, replaced, dismissed), severity, test cases,
first and last run, number of runs and bug issue; the modules' findings stay in Design and Findings;
🗺️ **Product** — Product map (the page shots with every control clickable, coloured by
its tests' worst verdict, dashed where no test names it; a drawn outline where a shot did not fit; a
navigation item, tab, link or list row that leads to a mapped page opens that page, like a
click-through wireframe, with a "back" to the page before), Coverage, Design (the design findings: crops, filters, "copy as
Markdown" for the design team; a field finding with its real-user numbers, class and whether it
went to Design Desk — [ux-signals.md](ux-signals.md)); 🧩 **Modules** — Settings (how many modules are on;
each module's switch first — when it runs, or on or off —, its other settings behind "More settings",
open when one is invalid; what a job tests: the Nightly regression lists its test cases by issue and
scenario) and Findings (validation, stress, security counts, edge-case observations). Plus a detail
panel per item, per run (a night's lists every test case it had, with its result, its length and
cost) and per origin (an issue's or a scenario's criteria and explorations, every run that judged
them, its report).

**Home** says, in this sequence, what the state is, what to do, and what the agent does:
- **The status card:** one sentence — the open blockers first, else the test cases that need
  attention, else a newest night whose environment failed, else "All test cases pass" —, what the
  agent does as of the page's build, four facts (last night, the test cases and how many run each
  night, the pages with a nightly test, the schedules that are on), and its actions: **Let the agent
  take care of it** (`look into what needs attention`, [on-demand.md](on-demand.md): the agent goes
  through all of it and decides per item), Ask for a test, and the test cases to see.
- **What to do next:** the page reads its own data and names up to six steps, the most severe first,
  each with its action — a blocker (its owner's repair, `retry B-<k>` where the fix is the operator's
  or the platform's, `show blockers`), product defects (`create issue for …`), test defects
  (`repair <ref>`; for several, the agent's look), environment problems (`run …`), causes not known,
  drift, maintenance proposals, verified test cases (`promote all pending`), pages without a test,
  open major design findings; with none, "Nothing needs you now".
- **Needs attention**, Activity (now, the queue, the schedule), the latest runs, **Ask for a test**
  (the person's words and a start page, or `/` for any page) and, closed until opened, the numbers,
  the charts, the last 14 days, the modules, the features and the bug issues.

**Links and navigation.** Every reference links to its place: an issue or a scenario (`#42`,
`S-7`) to its origin panel, a build to the runs on it (Runs filtered by build, with "as of this
build"), a page a test opens to that page on the Product map, an area, a session, a surface, a
label or a collection to the catalog filtered by it, a history cell or entry to its run, a design
finding's page to the map and back. Every report shows wherever its run or origin appears: the
catalog's Report column, cards, Home, the map's test lists, an item's and an origin's panel, the
Runs view and the run panel — and opens **on the page** (below), never in a new window, while the
page keeps it; else as before, a link in a new tab or the "private" mark.

**A run's number.** Each run is its report, `R-<n>`: its `id`, given by `catalog.mjs` in the order
it first sees the runs (the oldest first in one build) and kept in `work/catalog/runs.json` by the
run's kind, origin, build and time. A run keeps its number when older runs leave the page, and a
number is never given twice; the new page links a report by it ([dashboard-page.md](dashboard-page.md)).

**A problem's number.** One model for both pages, `scripts/lib/problems.mjs`, applied by `catalog.mjs`.
A problem is each problem of a run's `analysis` and, for a run whose product did not start (`failure`, or
a night `environment`), "The product could not start" with its stage, the failure's cause, repair, next
step and evidence. Its **key** is its fingerprint — 16 hex characters of the SHA-256 of its cause and its
sorted `about` (without `about`: its title), of the stage for a start failure — so a reworded title or
`where` keeps the problem; each run's problem carries it as `key`. Its number `F-<k>` is kept in
`work/catalog/problem-ids.json` (`{"ids": {"<key>": "F-<k>"}}`): a key keeps the number it got first; a
new key takes the number of its old key (`<title>|<where>`, an earlier version's), the lowest one free,
then the highest number given + 1, in the order the runs found them — no number changes on the upgrade.
The data's `problem_ids` (`{"<key>": "F-<k>"}`) is what the server's `dismiss F-<k>` reads. The data's
`problems` is `[{id, key, keys (the key and the old keys), title, cause, severity, certainty, about, what,
where, why, fix, next, owner, pre_existing, suspects, first_seen, env, stage, runs (R-<n>), first, last,
kind, state, checks, changes, scenario, jobs, bug_events}]`, the newest run's words standing; `next` is the
problem's own, else its run's only when that run has this one problem. `state`: `replaced` when each check it is
about was retired or superseded; else `open` while the newest decisive result of one of its checks still
shows it (a failure of the same cause, a `blocked` or `environment` of the same cause) or is not known,
`gone` when each passes — a `not-run`, `drift` or a `blocked` without a cause is not decisive, and the
check looks further back; a problem about a scenario's text (`scenario`: the `S-<k>` or `P-<slug>` it names
that has no test, its status `rejected`) `open` while that status stands — once a changed text was
accepted, by its checks as any problem; without checks, `open` while the newest run of its kind has the same key. Its history
([dashboard-page.md](dashboard-page.md) → **A test's page, Criteria and People**, its bullet *A problem's history*): `changes` `[{utc, run, field, from, to}]`
(a later run said its title, severity, owner or certainty in another way), `jobs` (the dashboard jobs
whose `item` is its `F-<k>` or whose command names it or its checks, since it was first seen: `{id, utc,
command, label, role, state, started, finished, text}`, the presser's role, never an email), `bug_events`
(its bug issue's moves, work/catalog/bugs.json). A scenario's item `origin` carries, when the judge turned
its text down, `judge_verdict`, `judge_acs` `[{id, problems, fix}]` (each criterion it turned down,
[judge.md](judge.md) → Spec), `duplicate_of`, and a profile scenario's `file` (`scenarios/<slug>.md`).
`checks`: `[{key, state: shows | passes | unknown | gone}]`.

**Found issues** (`found`): one row per problem of `work/FOUND.md` — `ref`, `issue`, `url`, `build`,
`labels` (the labels it got when it was opened), `utc`, `title` — and, from one paginated listing of the
issues with `found_label` (open and closed, only when `work/FOUND.md` has rows), what became of it:
`state` (`open` | `closed`), `state_reason` (`completed`, `not_planned`, …), `closed_utc`, `assignees`
(logins), `labels_now`, and `closers` — each pull request that closes it (`Closes #N`, read as for a
tested issue, **People** above) as `{number, state (open | closed), merged, draft, url}`. A labelled
pull request of this listing or the QA listing counts first; for an open found issue with none, one
page of the open items, newest update first, on each build; for a closed one, one page from just before
it closed, at most 10 a build, kept as `found:<n>` in `work/catalog/closers.json`. A page of fewer than
100 open items holds all of them, so an open issue with no closer there has none. A full page does not:
an open issue with no closer there keeps the closers of the last build that knew them (`open:<n>` in
`closers.json`). Without them, it has no `closers`, and its stage does not change (**Bug issues that
move**). An issue that the listing does not have (its label was removed, it moved to another
repository, it was deleted) is read by itself — `GET repos/<target>/issues/<n>`, the same issues
endpoint — at most 10 a build, the issues asked longest ago first, the answer kept as `issue:<n>` in
`closers.json` for the builds that do not ask it. When its state is still not known, or when the listing
failed, the row has no GitHub fields and has `state_unknown_reason`: a short text that tells why (for
example `the found issues listing failed`). The build never fails for it.

**Bug issues that move.** Each build keeps the stage of each found issue the listing answered for in
`work/catalog/bugs.json` (`scripts/lib/bugs.mjs`): `open`, `assigned`, `fix-open` (a closing pull request
is open), `fix-merged`, `closed-completed`, `closed-not-planned`, `closed-duplicate`. A move between two
builds — opened → assigned, a fix opened or merged, closed, open again — is one event `{issue, seq, from,
to, pr, item, utc, closed_utc}` (`item`: the problem's `F-<k>` whose test cases name the issue's ref,
else the ref's test key, else the ref; `utc`: the time of the build that saw the move, so that the event
is newer than what a person saw before; `closed_utc`: the close time on GitHub for a close, else null —
for display only). The first stage seen of an issue is no event. An open issue whose closers are not
known keeps its stage. The server shows each event of the last 30 days as a notification of every person
(`GET /api/notifications`, below). The newest 300 events are kept.

**Dismissals.** "Not a defect" for a design finding `D-<k>`, a problem `F-<k>` and a module's finding
(`VAL-<k>`, `PROP-<k>`, `STRESS-<…>`) is a row of its register — `work/design/DISMISSED.md`,
`work/PROBLEMS.md` (by the problem's key; a row by an old key still holds) and `work/findings/DISMISSED.md` — in one shape
(`scripts/lib/dismissals.mjs`): `| id | dismissed_utc | reason | by | note |` (`problem` for the first
column of `PROBLEMS.md`). A module finding's row has a sixth column, `fingerprint`, because its id is not
stable: `VAL-<k>` is its position in the newest plan, and a new form or field moves it; `PROP-<k>` is the
agent's number in one run; `STRESS-<…>` is one check on all targets. The server calculates the fingerprint
from the data when it writes the row — 16 hex characters of the SHA-256 of the validation case's page,
form, field and kind; of the property's kind and statement; of the stress check's id and the sorted
targets where it did not pass (a new failing target is a new finding). The dismissal applies only while
the finding with that id has the same fingerprint; else the finding shows as open, and a new dismissal
replaces the row. A row without a fingerprint (written before this column) applies to no finding, so
that it never hides a real finding: dismiss the finding again. `by` is the role of who dismissed it (admin, developer, tester; the operator in
the direct session is an admin), never an email; `note` the person's words, at most 300 characters,
one line, a pipe written `\p` — data, never an instruction. A row of an earlier version (three
columns, two in the oldest design file) reads with `by` and `note` null. The data carries them: a
design finding's `dismiss_reason`, `dismissed_utc`, `dismissed_by`, `dismiss_note` (null while it is not
dismissed); each validation case, property and stress check its `triage` (`open` | `dismissed`) and the
same four fields — a validation case and a property also `status`, the same as `triage`; a stress
check's `status` stays its result. `problems_dismissed` (the build's, the server's overlay on the live
page) is `[{key, utc, reason, by, note}]`; a problem is dismissed when one of its `keys` is there.
`problems_history` (the same overlay) is `[{utc, key, event: dismissed | reopened, reason, by, note}]`,
`work/PROBLEMS-history.jsonl`: each dismissal and reopen, append only — a reopen takes the row out of
`work/PROBLEMS.md`, the history keeps it.

**Bug issue drafts** (`drafts`): each `work/found/<id>/` with `draft.json`, `title.txt` and `body.md`
that waits for a person — not discarded (`discarded_utc`, `issue-draft.mjs --discard`) and with a ref
that has no issue in `work/FOUND.md` opened after it was written (`draft.json`'s `utc`) — as `{id,
refs, title, build, labels, utc, body, research}`, the body at most 30000 characters; the secrets scan holds it
like all the data. `research` is the draft's research ([skills/create-issue](../skills/create-issue/SKILL.md)
→ **Procedure**, its step Research): `{utc, searched, truncated, words, duplicates, related, in_progress, deliberate,
map_changes, repro, decision, reason}` in that shape only (`searched`: the number of issues read, null
when they were not readable; `truncated`: a listing stopped after its page limit; `decision` one of
`clear`, `duplicate`, `reappeared`, `in_progress`, `deliberate`, `not_reproduced`, `unsearched`) — each string cut, each list capped, an address that is not
`https://` and a login GitHub would not allow left out — or `null` without one. The new page shows it to read and send ([skills/create-issue](../skills/create-issue/SKILL.md)
→ **Procedure**, its step Ask; [dashboard-page.md](dashboard-page.md) → A bug issue).

**The report on the page.** A run's report is a panel of its own (🎬 Report, address `r=<run>&rp=1`;
an origin's report opens its newest run's): the run's verdict, build and baseline, the agent's
analysis, then per result its badge, cause, the agent's sentence and its test on the new build and
on the last release — the status, the length, the error, up to 6 screenshots (the screen at the
failure first when they are picked, then shown in step order; each names its step, `at` (0-based),
and the screen at the failure `fail: true`, so the new page shows the steps with their pictures —
[dashboard-page.md](dashboard-page.md) → The walk; a click shows one at its full size) and the steps (a failed one red, open when one
failed). Previous and next walk the reports of the same issue, scenario or night; "The test run"
returns to the run's panel. The video does not fit in the page: the report artifact keeps it, and
the panel's "The video and all screenshots" opens it (a link in a new tab, or the "private" mark).
Every run has it, its report published as an artifact or not: a run by hand and a feature run too,
from the suite run its record names (`label`, one per check of a "run <ref>, <ref>…"; no baseline side).
That suite run is its only evidence, so the daily media sweep (`media_retention_days`) keeps it while the
record stays in `work/reruns/`.
**The evidence kept.** Each side the catalog reads from a suite run it also writes to
`work/catalog/evidence/<label>--<the run's time>.json` (the steps, the error, the state and each
screenshot as its thumbnail `thumbs/rep-<hash>.jpg`, which then stays), so a run keeps its steps and its
screenshots on the page after the daily media sweep took its suite run (the side says `kept: true`;
only the video is gone). One label serves the runs of an issue or a scenario one after another
(`issue-42-candidate`): a suite run that began more than a minute after the run's record was written is a
later run's, never this run's evidence — the run takes its kept side, else none (`missing`). A file of a
suite run no run names goes. **An open problem keeps all of its evidence until it is closed** (it passes,
goes, is replaced or dismissed): every run of an open or repaired problem that nobody dismissed — the runs that
found it and every later run of one of its checks, a run that stopped before the check too — has its suite runs
listed in `work/catalog/keep-runs.txt` and its report folder (under `work/`, the one that holds `media/`) in
`work/catalog/keep-media.txt`, and the media sweep (`scripts/preflight.sh`) deletes neither past
`media_retention_days`, delivered or not; so a finding keeps its video and its report's pictures too.
`catalog.mjs` reads it from the run's `candidate_run`, `baseline_run` and `explorations_run`
(a night's `regression-<candidate>` when its file names none) — the e2e `report.json` of each, by
the result's tags, as `render-report.mjs` does: steps capped at 60, labels at 400 characters, the
error at 600, the agent's text rules as everywhere. Newest runs first while the text stays under
768 KiB (`QI_CATALOG_REPORT_MAX`); the screenshots, JPEGs 720 px wide in `thumbs/rep-<hash>.jpg`,
embed last, after every other image, while the budget lasts. Each screenshot also has a sharp copy,
a WebP up to 1440 px wide in `thumbs/rep-<hash>.full.webp`: only the server's copy names it (a side's
shot `img_sharp`), and a click on a screenshot shows it at its full size (else the small one); the
evidence kept keeps it too. The backup carries only the JPEG — a restored instance shows the small one
until the suite run is read again — a run past the text budget keeps
only its link, a screenshot past the image budget says "not on this page". Every move to another place (a view, a panel, a
map page, a build, "as of") is a step the browser's back and forward walk; a filter, a sort, a
search or a picked control of the map refines the place instead. The page's own **Back** (in the
"You are here" bar under the tabs and in every panel) returns to the place before, named — in
memory where the frame may not touch the browser history. A panel has previous and next (in the
list it was opened from, the run before or after, the neighbouring origin) and breadcrumbs up to
its origin; Close returns to the place under it. **As of a build** shows every view with the
verdicts as they stood when that build last ran (files, tiers and steps stay today's); older
catalogs are the artifact's earlier revisions. An action appears as a command for the direct
session (`promote #42`, `module stress set stress_checks=weekly`) — only one of the closed set of
[on-demand.md](on-demand.md), [modules.md](modules.md) → **Control** and
[skills/create-issue](../skills/create-issue/SKILL.md), built from constants, ids and a name or
category the person types (checked against its pattern), never from other page data.

**Managing from the page.** A test's panel has "What you can do": run it (the **Run it again**
table), promote or demote it, put it in or take it out of a collection, and report it as a GitHub
issue (`create issue for #42 AC-1`, plus `… for the architect` when `fix_label` is set). A design
finding's card has "Manage": categorize it, dismiss it with a reason or reopen it, recheck it
(`recheck D-<k>`; not a field finding), discuss it (`discuss D-<k>`, with the person's question
when typed), report it, send it to Design Desk (`send D-<k> to design`, an open finding whose Ref
has not gone yet; a field finding only when confirmed — [ux-signals.md](ux-signals.md) → **6.
Handoff to Design Desk**).
**Run it again**, wherever a result shows — each one time on the build that is up, never a
verdict unless it says a full run:

| Where | Commands |
| --- | --- |
| A test case's panel | `run #42 AC-1`, `run #42`, `test #42`, `repair #42 AC-1` (above) |
| An issue's or a scenario's panel | `run #42`; its failing test cases, `run #42 AC-1, #42 AC-3`; a profile scenario's full run, `test scenario <slug>` |
| A run's panel, "🔁 Run it again" | by its type: a night `module regression run now`; an issue run `test #42` and `run #42`; a scenario run `run S-7` (a profile one also `test scenario <slug>`); a manual run the same ref it ran (`run #42 AC-1`); a feature run `run feature <id>`; and its failed test cases, `run <ref>, <ref>…` |
| The catalog's toolbar, with a filter or a search | the test cases it shows, `run <ref>, <ref>…` — a collection, an area, a feature, "failing" |
| The selection bar | the ticked test cases, `run <ref>, <ref>…`, beside the bug issue |
| Findings | a validation case `recheck VAL-<k>`; the whole module `module validation\|property\|stress\|security run now`; a focus area `focus <area>` |
| Design | `recheck D-<k>` (above) |

A list holds at most 20 test cases (the first 20; a larger filter says to narrow it); only a
test case with a test file runs. **Several problems as one issue:** every test (catalog table and
cards; the failing ones in Needs attention), design finding, validation finding, property finding and failed stress
check has a ☐; the ticked ones (the viewer's own, kept in their browser) gather in a bar at the
bottom of every view with one command, `create issue for <ref>, <ref>…` (at most 20), and its
architect variant. A problem an issue was opened for shows that issue's link wherever it appears,
and the flag "issue created". Every command opens in the box at the bottom, and is handled as
[modules.md](modules.md) → **Control** says (from the dashboard; beside a scheduled run's chat, a
fresh session whose answer — a draft to confirm — is there: [persistence.md](persistence.md) →
**Handoff**). The one command with free words is **Ask for a test** on Home, on the Product map and in
the Test builder: a scenario request built from the page's pattern, the control's kind and name, and
the person's own words (or steps), in the one shape of [scenarios.md](scenarios.md) → **A request
from the dashboard**; the words are data. The Test builder's `walk these steps live: …` has the same
bounded shape ([on-demand.md](on-demand.md)); so has `discuss D-<k>: <question>` (printable text,
at most 1000 characters).

## Test builder

A view where a person writes a new test as steps and sees them before anyone runs them:

- **Steps**, four kinds: 🏁 Given (the state at the start), 🧭 Open (a path), 👆 Do (one action of a
  user, a control named in quotes: `Click the button "Save"`), ✅ Check (the result they expect).
  **Blocks** — one card a step, a kind, a field; drag or ↑ ↓ to reorder — or **Text**, one step a
  line (`Open: /projects`, `Do: …`, `Check: …`, `Given: …`, `Name: …`; a bare line is a Do). Both
  show the same draft, at most 30 steps, kept in the viewer's browser only.
- **Start** empty, from a test case (its panel's "Change these steps in the Test builder", or the
  picker: its Given, the pages it opens, its `agent.act` and `agent.assert` words, its Then), or
  from a page or a control of the Product map ("Build a test from here"). A new start keeps the
  draft before it for "Restore", in memory.
- **Preview on the product map:** each step on its page's shot of the newest UI map (its outline
  where there is no shot). An Open step goes to the page its path matches; a Do step marks the
  control it names — in quotes first, else by its name — and a control that leads to a mapped page
  moves the next step there. Play shows the steps one after the other; a film strip opens any one.
  **Add steps with clicks** shows the page where the next step happens with every control as a
  button: a click writes that control's Do step after the current one (or into an empty Do), so a
  person clicks a flow through like a wireframe. The preview is the map, not the product: a page
  not on the map, or a control without a name there, shows as text.
- **Give the steps to the agent**, once there is an Open or Do step and a Check, within 2000
  characters — the steps numbered, one a line, after the start page (the first Open step's map
  pattern, else `/`):
  - **Ask for this test** — `test this scenario: On the page <pattern>: Name: …
1. Open: …
2. Do: …`:
    the scenario request above, for anyone who sees the page.
  - **Do the steps live in the Browser Panel** — `walk these steps live: On the page <pattern>: …`,
    the operator's ([on-demand.md](on-demand.md)): the agent does the steps on the product that is
    up, live in the Browser Panel, and says per step what it did and saw. No verdict, report or test.

## The server

The dashboard runs on a server in the agent's machine, as Design Desk's Desk does: the page is
published once, and asks the server for everything it shows.

- `scripts/dashboard/server.mjs`, started at every boot by the Login item `quality-inspector-dashboard`
  (`kit.yaml` → `startupItems`, command `~/scripts/dashboard/serve.sh`). It listens on
  `127.0.0.1:5555`, the platform's Artifact API port, and answers only the platform's relay, which names
  the caller on every request (`owner` — the operator — or `viewer`, with the verified email); the page
  cannot forge those headers. The caller's role is the roster's (`work/dashboard/PEOPLE.md`,
  `scripts/lib/people.mjs`; the owner an admin, anyone not in it a viewer —
  [dashboard-page.md](dashboard-page.md) → Roles). It writes `work/dashboard/commands.jsonl` and
  `jobs.jsonl`, the roster, and the actions that need no model (below); it never executes what a page sends.
- `bash "$HOME/scripts/dashboard-service.sh" check` says whether it answers; `install` writes the
  service for an agent created without it (before 3.63.0), `restart` restarts it. Its log is
  `~/.local/state/rc/quality-inspector-dashboard.log`.
- **What it serves:** `GET /api/catalog` — `work/catalog/data.json`, the data of the newest build
  (the same data as the static page, every picture by reference, and each walk's code — `code`,
  [dashboard-page.md](dashboard-page.md) → The test's code), in parts when it is large: the platform's
  relay refuses one answer over 1 MiB (`response-too-large`,
  the platform-artifacts contract), so `?parts=1` names their count and size (`{hash, parts, bytes}`) and
  `?part=<k>&hash=<h>` gives part k as base64 (512 KiB of the JSON); `?have=<hash>` answers
  `unchanged`, a request with neither `part` nor `parts` gets the whole data in one answer for a page
  of an older definition, and a part of another hash is refused (`409`): the page then asks again
  from the count, twice at most; `GET
  /api/images/<id>?part=<k>` — one part of a picture of it, only an image file under `work/catalog/thumbs/` or
  `work/design/` (without `part`, the whole picture as a data URI, for a page of an older definition);
  `GET /api/videos/<id>?part=<k>` — one part of a report's video, only a `.webm` or `.mp4` under `work/suite/.e2e/runs/`,
  named in the data's `videos` map (each report side's `video`; the static page has none). A part of a
  picture or a video is 512 KiB of the file, base64, with its type, size and number of parts — under the
  relay's 1 MiB, so a picture or a video of any size shows; the page asks for part 0, then four parts
  at a time, and joins them; `GET /api/status` — what the agent does now, read from `work/env/LOCK`, `QA.md` and
  `SCENARIOS.md` at the moment of the question (the header's status is live, not as of the build),
  with **Now**: `live`, the newest suite run that runs (its state line `running`, its process alive) — its
  test, how many tests ended and failed, and its last 12 steps (api, words, result, time), read from the
  tail of its live feed `work/suite/.e2e/live/<label>.jsonl` (`qi.config.ts` writes it, every value of a
  credential masked; the page asks every 2 s while it runs) — and `step`, a test run one step at a time or
  the product in a person's hands (`work/suite/.e2e/step/state.json`, until 10 minutes after its end;
  [stepping-through.md](stepping-through.md)); `POST /api/step` — `{command}`: `next`, `to <k>`, `on` or
  `stop` to that run (a person's product: `stop` only), an admin's only (403 else), written at once to
  `work/suite/.e2e/step/cmd`, which `scripts/step.mjs` reads; a step that runs takes only `on` or `stop`
  (409);
  `GET /api/me` — who looks, and the dashboard's share link (`link`: `work/catalog/artifact.url` when
  it is an `https://` link, else null) the new page's **Copy link** builds an item's link from, and the
  caller's `role` (admin, developer, tester, viewer) and `owner`; `POST /api/act` — `{command, note?}`, an action done without the
  model (dismiss, reopen or categorize a design finding, dismiss or reopen a problem `F-<k>` or a module's
  finding `VAL-<k>`, `PROP-<k>`, `STRESS-<…>` the data shows, a test into or out
  of a collection, a setting, a focus area, "keep M-<k>" of a proposal whose kind is not `superseded` or
  `intervention` — closed `kept` by `maintenance.mjs`, and off the page at once), which the server writes itself — the same rows as `modules.sh`,
  `collections.mjs` and `problems.mjs`; a dismissal with the presser's role and `note` (**Dismissals**
  above; a note over 300 characters, of more than one line or not text: 400),
  a setting checked first by `modules.sh valid` — and logs (`module_set … via=dashboard`), with the new
  data back when it fits one part (else `reload: true`, and the page loads it in parts — the relay's 1 MiB); a viewer gets 403, and so does a developer or tester for a setting or a focus area; `GET /api/asks` — the caller's own questions from the
  page's chat, each with its answer and its command, and a scenario request's `request.scenario` — its
  `S-<k>` (linked by `asks.mjs link` in `links.jsonl`), status, verdict, build, the frozen criteria's
  names, and whether the test file, the runs and the report exist; `POST /api/asks` — `{text, context, command?, request?}`, a
  question or a page command (checked as `/api/commands` checks it, and against the role; its ping is the command itself) (at most 2000 characters, the
  same limit of 20 in 10 minutes), recorded with who asked in `work/dashboard/asks.jsonl`; its ping
  `answer dashboard question A-<n>` the page sends to the agent ([on-demand.md](on-demand.md)),
  whose answer `scripts/dashboard/asks.mjs answer` writes to `answers.jsonl`, with `ping_conversation`
  — the page's own platform session: the item of `context`, else its `page` (the tab and its page), in
  the platform's key shape (`[A-Za-z0-9._-]{1,64}`, a short hash where it had to change); `request: true`
  with a `test this scenario` or `walk these steps live` command makes the row a request's page, its
  context and its conversation `A-<n>` ([dashboard-page.md](dashboard-page.md) → A request's page); `POST /api/settings` — `{module, key, value}` or `{focus}`, an admin's
  own change on Settings (anyone else: 403): `modules.sh valid` checks the key
  and the value, read-only, and the server writes the bullet itself and logs it
  (`module_set … via=dashboard`), and answers with the new state; it counts against the same 20 in 10
  minutes as the commands. `POST /api/jobs` — `{command, label?, item?}`, work for the model: a page
  command (not one `/api/act` does) the caller's role may give, recorded as `J-<n>` with the role, the
  button's label and the open item in `work/dashboard/jobs.jsonl` (`scripts/lib/jobs.mjs`; the same 20 in
  10 minutes); its ping `do dashboard job J-<n>` and `ping_conversation` `job.J-<n>`, the job's own platform
session ([modules.md](modules.md) → From the dashboard), whose state `scripts/dashboard/jobs.mjs` writes
  ([on-demand.md](on-demand.md)); `GET /api/jobs` — the newest 80, each with its state, its end's text and
  when its ping last went (`sent`), whose as "you" or a role, never another's email; `POST /api/jobs/J-<n>/ping`
  — Send again: the ping of a job that still waits, for its presser or an admin, at most once a minute
  (recorded as `pinged`). `GET /api/people` — the roles, how many people hold
  each and, for an admin, the roster; `POST /api/people` — `{email, role}` or `{email, role: null}`, an
  admin's change, written at once. `GET /api/notifications` — the caller's last 30 days, newest first, at
  most 50, built from what the server keeps (a job that ended, an answer to the caller's question, a run
  of the data, a bug issue that moved — **Bug issues that move** above), each marked `mine` (the caller's own job or
  question, and every bug issue's move) and `unread`. A bug issue's notification is `{id: "bug:<issue>-<seq>",
  utc, kind: "bug", mine: true, title, text (one sentence: what moved and what to do), who: null, item, issue,
  stage, pr, ref: "#<issue>"}`; `POST
  /api/notifications/read` `{id}` and `/seen` read one or every one, for that caller only
  (`work/dashboard/notes.json`). When `work/CONFIG.md` is newer than `data.json`, `GET /api/catalog` shows each
  module setting's value from its CONFIG bullet (one that fits the setting) and a module's state from its
  switch, under a new hash, until the next build; the same for a finding's dismissal (`work/design/DISMISSED.md`, `work/findings/DISMISSED.md`) and the collections (`work/CATALOG.md`) and the tests' names (`work/TEST-NAMES.md`, [dashboard-page.md](dashboard-page.md) → Rename a test); the dismissed problems (`work/PROBLEMS.md`) are always read from the file. The policy hook refuses a scheduled run's or a channel
  turn's command that names the server (`dashboard-api`): the relay's headers are the server's first layer,
  and a process on the machine could set them.
- **New results.** Each build writes `data.json`; the server serves it at once, so nothing is
  published after a run. The open page asks every minute and shows "The agent built new results.
  **Show them**". It asks for the agent's state every 30 s. A server that does not answer is said in
  the same bar, with **Reload the page**.
- **Commands.** "Send to the agent" first sends the command to `POST /api/commands`: the server
  checks it against the page's own patterns (`CMD_RE`, `SCEN_RE`, `WALK_RE`, `DISCUSS_RE`, read from
  `scripts/catalog/viewer.html`, as `lib/channel.sh` reads them), allows 20 per person in 10 minutes,
  writes it with who sent it (`Q-<n>`, time, `owner`|`viewer`, email) to `work/dashboard/commands.jsonl`,
  and gives it back; the page then sends exactly those words to the agent's chat. The agent handles
  them as [modules.md](modules.md) → **Control** says — the platform's frame of a viewer's press does
  not change. A refused command sends nothing, and the box says why.
- **Development:** `WORK_DIR=<work> node scripts/catalog.mjs`, then `WORK_DIR=<work> node
  scripts/dashboard/dev/harness.mjs 5600 5599` and open `http://localhost:5600/` (`?role=viewer`, or
  `?static=1` for the static page). The harness stands in for the platform's relay; it is never
  deployed.

## The look

The interactive dashboard is the new, simpler page built from Design Desk's Desk:
[dashboard-page.md](dashboard-page.md); the static one stays `scripts/catalog/viewer.html`. The dashboard keeps Design Desk's scale (the section "The look" of `docs/desk-page.md` in the Design Desk repository), so the two
agents read as one family: Design Desk's colour tokens under this page's names, in light and dark;
text only in five sizes (`--fs-title` 26, `--fs-head` 17, `--fs-ui` 14, `--fs-meta` 12.5,
`--fs-micro` 11; weights up to 600; IBM Plex Sans, else the system font); corners 4, 6, 8, 10, 12
(999px a pill, 50% a dot); space in multiples of 4; buttons 32px high; calm links; no gradient, no
thick coloured edge on a card, no lift under the pointer. An ink means a state or a kind of control,
never decoration; text on a coloured fill is `--on-fill`. Exempt: emoji and icon glyphs, a figure's
numeral. `scripts/tests/test_catalog.sh` fails a value off the scale.

## Build and publish

With `test_catalog: enabled` and `artifact_reports: enabled`: right after a run claims an issue
or a scenario (its row `in_progress`, so Home → Activity shows the work); at the end of an
issues run, a regression run, a modules run and a scenario delivery; at the end of every turn of a
dashboard request ([scenarios.md](scenarios.md) → **A request from the dashboard**); and after an
operator's promote, demote, collection change or module change ([modules.md](modules.md) → **Control**).
Apart from the claim, a run publishes only after its unlock, so Activity never shows a finished run
as working; one that published at its claim publishes again after its unlock on every path: its
release ([issue-qa.md](issue-qa.md) step 10, also for an operator's or a Slack "test #N"), an abort
([issue-qa.md](issue-qa.md) steps 2 and 4, [scenarios.md](scenarios.md) step 6) and its delivery.

1. `node "$HOME/scripts/design-findings.mjs" merge --noticed-only` (the run's "noticed in passing"
   items into the design register, [ui-sweep.md](ui-sweep.md)), then
   `node "$HOME/scripts/catalog.mjs"` → `{html, bytes, items, images, dropped_images, sharp_images,
   sharp_dropped, reports, report_shots, report_shots_dropped, thumbnails, notes, hash, changed, data,
   live, page_hash, page_changed}`. Each `notes`
   entry is a source it could not read: log it as a `warn` and publish anyway. `refused` (exit 1): log
   it as an `error` and publish nothing — no `data.json` either; `secrets.mjs scan-all
   work/env/credentials.env work/suite/tests work/issues work/scenarios` (in `$HOME/scripts/lib/`)
   names the file to fix.
2. **Interactive** (`dashboard_interactive: enabled`, recommended: it needs the operator's Interactive artifacts feature): `data.json` is written, and the
   server shows it — done, unless `page_changed` or `work/catalog/artifact.interactive` does not say
   `true`. Then publish `work/catalog/live.html` (the page with no data, `live`: the new page
   `scripts/dashboard/page.html`, [dashboard-page.md](dashboard-page.md)) as below and write
   `<page_hash>` to `work/catalog/page.hash`. First check `dashboard-service.sh check`; a server that
   does not answer → `install`, else `restart`, then check again; still none → log it as an `error`,
   tell the operator once, and publish `index.html` as for a static dashboard meanwhile.
   **Static** (`disabled`): `changed: false` → done; else publish `work/catalog/index.html` (the page
   with its data: the old page `scripts/catalog/viewer.html`) and write `<hash>` to `work/catalog/published.hash`.
3. Publishing is [reporting.md](reporting.md) → Delivery step 1 — artifact only, through an upload URL
   (the static page exceeds the inline limit), sent with `Content-Type: text/html; charset=utf-8`; its
   images are in the page or on the server, so it skips `report-media.mjs`. The reference lives in
   `work/catalog/artifact.id`: a revision when it exists — refused as not found, a new artifact whose
   reference replaces it. With `dashboard_interactive: enabled` it is created with `interactive: true`
   (the platform's Interactive artifacts; never public); that is fixed at creation, so when
   `work/catalog/artifact.interactive` does not say `true` the next publish creates a new artifact,
   replaces the reference, writes that file, and tells the operator to delete the old one — never by
   itself. Never change its sharing: private, restricted or public is the operator's choice in the
   app. Ledger: surface `artifact`, `issue=-`, key `catalog@<hash>` (`catalog-page@<page_hash>` for
   `live.html`). A failure is logged; the next run retries.

A failed item's still shows its mark ([reporting.md](reporting.md) → **The mark**): the test's
`<id>: the failing check` with a red frame, else the agent's `mark` as an orange frame on the AC
still; the framed copy is cached as `thumbs/<key>.mark-<hash>.png`.

Images are the AC stills, the UI map's page shots and the reports' screenshots, each twice in
`work/catalog/thumbs/` (a report's screenshot: a JPEG 720 px wide and a sharp WebP, **The report on the page**)
(rendered by the suite's `playwright-core`; without it there are none; the JPEGs backed up, unlike the
page and the WebPs; removed with their item, page or report):

- **small** — a JPEG, 360 px (a still) or 720 px (a page shot) wide, for the lists and cards;
- **sharp** — a WebP up to 1440 px wide (the screen at its own size), for a test case's panel,
  Screenshots and the Product map. A click on a panel's screenshot, or **🔍 Full size**, shows it
  over the page: fit to the window or at its real size (a click changes between them), Esc closes.

The interactive dashboard shows every one, each from the server when a view shows it. The static page embeds them within 8 MiB — less when the data is large (a `notes` entry says so): first
every small one (the regression tier's stills, the design crops, the page shots, then the other
stills), then the sharp ones in the same order while room is left — a place shows the small one
where its sharp copy did not fit (`sharp_dropped`) — so it stays under the platform's 10 MiB
render limit.
