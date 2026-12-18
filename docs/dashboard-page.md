# The new dashboard page — how it behaves, how it looks, how it speaks

`scripts/dashboard/page.html` is the test catalog's new, simpler page. Read this before you change
it. Its skeleton, its controls, its look and its rules are Design Desk's **Desk**
(`github.com/xjacka/design-desk`, `desk/page.html` and `docs/desk-page.md` at 1.102.0, full mode —
the Desk's simple mode is not taken over): one product, one family of pages. Only the product's
colour differs (The look). The page's `<style>` is the Desk's stylesheet as it is; a rule both pages
share changes in both.

**Where it stands.** This page is the interactive dashboard: `scripts/catalog.mjs` copies it to
`work/catalog/live.html`, which the agent publishes when `page_changed` ([catalog.md](catalog.md) →
**Build and publish**). It asks the dashboard server for all it shows, so it does not work without
the server. The static dashboard (`dashboard_interactive: disabled`), and the stand-in while the
server does not answer, stay the old page `scripts/catalog/viewer.html` with its data
(`work/catalog/index.html`); its command list (`CMD_RE` and the others) is still the one the server
and `lib/channel.sh` read, and the two pages keep it the same. Open it in development:

```bash
WORK_DIR=<work> node scripts/catalog.mjs
WORK_DIR=<work> node scripts/dashboard/dev/harness.mjs 5600 5599   # then http://localhost:5600/ (the old page: ?page=old)
```

## The menu

**A number is a link.** Wherever the page names another item by its number — a test (`#42 AC-1`), a run
(`R-n`), a build, a problem (`F-n`), a design finding (`D-n`), a proposal (`M-n`), an issue (`#N`) — the number
is a link that opens it, and on hover or focus shows its preview: what it is and how it stands now
(`peekItem`; an issue's `peekIssue`). An item's own number in its title and a row's number in a list are
the item itself, not a link. A menu (⋯) opens to the left or up where it would run out of the window.
A profile scenario's ref is its slug (`P-sign-in-and-out`), too long beside a title: the page shows it as
`P-1`, `P-2` … (by when its first result came, then by slug), and the slug on its page and in its preview.
Commands, the chat's context and the data keep the slug: `P-<n>` is only what a person reads. A number
that is still too long is cut with … and never pushes its title into a narrow column.

One row, the same on every tab: **Problems** leads (the page opens on it), then **Tests** and **Runs**, then **Product**,
each group behind a thin separator; **+ Ask for a test** follows behind one more. At the right: the
search, the person's menu (their role, **Settings**, **People**, **How it works**, day or night), then at the far right the bell (**Notifications**): Settings and People are pages of that menu, not tabs in the row. Only the open tab is marked; every
count is grey and counts only what still needs someone; Problems' count is amber while a problem is
still in the product.

| Tab | The question it answers | Pages (tabs on the list) | Filter (segmented, with counts) | An item's page |
| --- | --- | --- | --- | --- |
| **Problems** | What is wrong in the product now? | — | **To do** (default: still there, and nobody took it), **In hand** (still there, and somebody took it: a bug issue that is open or being fixed, or a job that creates or opens its bug issue, repairs or corrects its test; or *Repaired*: its cause was repaired and the test that shows it is still to come), **Not seen now**, **Dismissed**, All — the Problems tab counts **To do** only | a row: *Seen*, the *Test* that found it — the issue's or the scenario's test, not its checks (`#42`, `S-22`, `+1` for more; the checks in the tooltip and on its page), its *Issue* as a link, who *implemented* it, and its *Bug* (an opened bug issue's link, or *Draft*); where it is, in words, only on its page. The page, top to bottom: the title with its cause in words (*Defect in the product*, *Problem of the test*, *Setup problem*); **the state with its proof** — a word that follows the cause (*Broken*, *With the developers*, *The test needs a repair*, *Could not test*, *Repaired*, *Passes now* only when its newest result passes, *Fails for another reason* when its check fails as another problem says, *Not seen now*; *Waits for a change of the test*, else *Not checked now*, when its checks stop before the check on every run since it was shown — `stopped`, [autonomy.md](autonomy.md) → Revisit the problems: it says when it was seen, since when the test stops and that nobody knows now whether it is still there; its row's dot is not red, and its next step is the proposal `M-<k>` that changes the test (**Use the new way**), else **Repair the test…** — never a bug issue on old evidence, never a run again) and beside it when it was tested last, on which build, with what result and a link to that run, and when Quality Inspector looked at it last; **three lines** — *What is wrong* (*What was wrong* and when it was seen last, once it is not open; at most two sentences), *How it should be* (the source's own words; *not checked yet* while the test stops before the check), *Why* (the cause in a sentence and how sure Quality Inspector is: *sure*, *likely*, *a guess*; *Not known yet* and when it looks again), *How it should be* (the check's expectation), *Asked for in* (the issue, its part or the comment and its date, who wrote it — *author not recorded* when the data has none — and how old it is, the request and who asked where and when, the product team's file, or *nobody* when no source stands behind it; the source's own words under it); **What to do next** (below); Quality Inspector's newest note; **What the test saw** — the screenshot of the failure for every open problem, whatever the cause, with where to look (*Look at the red box drawn on the picture* only when a box is drawn, else *Look at:* and the place in words), the video, how it should look where the run reached the check; its caption does not repeat *What is wrong*; the bug issue; **What happened so far** — the state in the status's own word and the newest three events (runs, presses, Quality Inspector's revisions and results, a draft written), the rest folded; then, folded: *How the run went*, *Why Quality Inspector thinks so*, *Where the test comes from, in full*, *People*. **A person decides** is the state, and the next step, when the run says the product may do it on purpose (a decision, not a repair): two buttons, the product is right (correct the scenario, or repair the test) or the product is wrong (a bug issue). The status row has only a menu (⋯: run again, repair, dismiss with a reason); the one primary button is the next step's. **Where the expectation comes from**, always: why Quality Inspector calls the result wrong — what states the behaviour the check expects, and who wrote it, so a person knows whom to ask whether the test found a real defect. Per issue or scenario of the checks that still show it (else of every check that found it): for an issue, its link and title, who wrote it, who implemented it (the pull requests that close it), when it was opened, when Quality Inspector froze its criteria, whether it is open now, and per check the issue's own words (`quote:`, where they stand) beside the Given, When and Then they became; for a scenario whose criteria name their sources ([acceptance-criteria.md](acceptance-criteria.md) → A scenario's sources), each issue they quote with its author, the profile or the operator's word, and a word for each check whose only source is the request; for an older scenario with a basis, the issue it names (a link, its words and its author) or the screen it names; who proposed or asked for it and when; for a profile scenario, its file and its owner, its text open; for a scenario that only a person's request states, that no issue or document states the behaviour and the request is its only source, with who asked (the run's `trigger`) and when. Then per check its Given, When and Then — under **Evidence** already for a scenario's text the judge turned down — and last the request or the proposal as received (`spec_texts`), folded: the request names a test, the behaviour comes from its source. A problem no check names (a night's word) says that the run's analysis is the expectation, with its report. What changed since is under **What may change it**; **What to do next**, under the status, always while it is open — the same box on each of its checks' pages, where the other buttons wait in the ⋯ menu so none competes with it: one step said plainly with its button, and under it what the step involves and what the reader sees after it (a dialog, a draft to read before anything is sent, a run of minutes, a test that changes only when accepted) — work that runs on it now (nothing to do), a proposal `M-<k>` for its test (decide it first: a repair or a run stops at the same place until then; **Repair the test…** is not offered while one waits), a repaired cause (the next run tests it), a bug issue to create or open, a test to repair, the operator's repair and then a new run — and why the other buttons would not help yet; **Create a bug issue…** (only for a product cause), **Repair the test…** first for a test cause, **Run the tests again**, **Report R-n** (the newest run that found it), **Dismiss…** with a reason (`dismiss F-<k> as <reason>`); the header names the builds it was seen on first and last (one day and build when they are the same), *First seen* in **Evidence** only when an older report names it before its first run here, **Assessment** names its run only when it is not the run of **Evidence**, and its certainty: a cause is what the evidence shows from outside the product, and **What happened so far** gives each run's `R-n` and build; a problem that names a whole test (`#42`) takes its bug issue for the checks of that test; a dismissed problem's **Open it again** (`reopen F-<k>`). A dismissal is a row of `work/PROBLEMS.md` by the problem's key — its fingerprint, the cause and the checks it is about; a row by its old words (title and where) still holds — not its number: `lib/problems.mjs` builds the problems for both pages at the catalog build (data `problems`, [catalog.md](catalog.md) → A problem's number), the dashboard server writes the press of an admin, a developer or a tester at once, `scripts/problems.mjs` the operator's word in the direct session, and Quality Inspector's own close of a problem it proved was never true (`false-positive` with its evidence, never a product cause; its status says so, **Open it again** undoes it — [autonomy.md](autonomy.md) → Revisit the problems). A dismissed problem is out of **Still there**, of the tab's count and of an issue's preview. **Still there** follows the newest results, not the kind of run: while a check the problem names (its `about`; a whole test `#42` names its checks but explorations) still fails on its newest result — from any run, a run by hand (**Run the tests again**) included — and not for another cause (a judged result with no cause of its own takes it from its verdict: a failure is the product's, a result to look at the test's; a run by hand's raw result takes the cause of the check's last judged failure, never of a stop before the check, else none; *Not run* and a blocked result without a cause say nothing, so the check's result before them counts; an `environment` problem — the product as a whole did not work — is not shown by a failure of no known cause, and a newer result that reached any check of it, a pass or a failure not of the environment, ends it); **Replaced** when each check it names was retired or superseded — it counts with **Not seen now**; **Repaired** (`repaired`, [autonomy.md](autonomy.md) → **Revisit the problems**) when its cause was repaired after the newest result that shows it — Quality Inspector's revision (`problems.mjs repaired`: what was repaired and how it verified it) or a blocker resolved since that names a test of it (a start failure: an `env` blocker), never for a product cause: it is in **In hand**, never red, its status *Repaired, waits for a test* with the repair's words and date, the retest — the next run tests it (`due`), a run that did not reach the check (`tried`), a proposal `M-<k>` to decide first (`waits`, with its link), the next run of its kind (`next-run`) —, and **Recommended fix** says the fix is done; a newer result that shows it makes it **Still there** again, one that passes ends it; Quality Inspector's newer words about it (`news`, `problems.mjs noted`) show under its status, newest first, until a newer result; a problem that names no check (a night's, a run that could not start) while the newest run of its kind, for the same issue or scenario, still names it. The page shows the problem as it is now: the newest run's words in **Evidence**, **Assessment** and **Recommended fix**; in **What the test saw** and **Tests that still fail** only the checks that still show it, with the steps, the screenshots and the video of the newest run that found it — the words and the pictures always of one run; a newer result of the check from a run that did not judge it (a run by hand) is one line apart, *Newest result*, with its report; a check that passes now is one line, *Passing now, so not shown here*; **Run the tests again** runs the checks that still fail. A problem not seen now keeps the steps of when it was found, folded (**When it was found**). A problem that no check reached (a night's word, no test of it) says so in **Evidence** — no screenshot and no video, the words are the run's, with its report. **A problem about a scenario's text** (data `scenario`: the judge turned the text of `S-<k>` or `P-<slug>` down, so no test was written) is no defect of the product, and its page says so first: where the text is (a profile scenario's file `scenarios/<slug>.md` in the product profile), what the judge checks, that nothing was tested on the product (so no picture), the run's words and the judge's reason, then each criterion the judge turned down — its Given, When and Then, *What is wrong* and *The change the judge asks for* — and the others folded; **Recommended fix** names who changes which file (the scenario's `owner:`) and that the next night reads it again; it has no tests list; **Still there** while the judge's word stands; once a changed text is accepted, its checks decide, as for any problem |
| **Tests** | What do we test, where did it come from, who answers for it, and does it pass? | **All**, **From issues**, **Product scenarios**, **Requested**, **Proposed by QI** — where the test came from, nothing else | **Failing** (default; failing or needing a person), **Regression** (a check that fails on its newest run and passed on the run before it: what the new build broke — a run's *Newly failing*, per check), Passing, Not decided, **Needs a decision** (a proposal `M-n` waits, or the test is ready to keep: the proposals' rows and **Keep all … ready** above the tests), All | a row is a **test**: what is written as a test — an issue's or a scenario's test file (`catalog.mjs` → `suites`), never a criterion alone. Its line: *From* (on All: *Issue*, *Product scenario*, *Request* or *Proposal*), *Last run*, *Implemented by* for an issue's test, else *By* (who answers for the test). How many checks pass, how it is kept and the criteria with no test are on its page. Its dot is its worst check (an exploration never decides it); with no check result, a scenario's own last result. **Requested** also lists the scenario requests not yet answered (`A-n`). The test's page (**A test's page**, below): its state, **About this test**, its newest screenshot, its checks, the criteria it does not check, its runs, the screens it opens; **Create a bug issue…** first while checks fail for the product (one draft for all of them: `create issue for #42 AC-1, #42 AC-3`; only checks whose cause is the product's — a judged failure with no cause of its own is the product's; a test, environment or not-known cause never gets one, `issue-draft.mjs` refuses it), **Run it again** (`run <ref>`), **Keep it each night** (`promote <ref>`), **Report R-n**, ⋯ **Stop running it each night**, **Its criteria**, **Delete the test…** (`delete <ref>`, through the chat: Quality Inspector shows what goes and waits for a yes — [on-demand.md](on-demand.md)). Its row says *Bug* (the bug issue and where it stands on GitHub, or *Draft to read*) and *In hand* or *Job* (a job about it that waits or works). A **check** (one criterion of a test, `#42 AC-1`) opens its own page from the test; its header links its issue and its open problem (`Problem F-n`), whose dismissal its ⋯ also gives: what it checks (Given / When / Then and the issue's own words), the test it belongs to, **People**, its newest screenshot, its state in the status box, **Runs**: its last 10 runs, newest first, one line each — the date and time, the build, the result and, for a run that did not pass, what was wrong in one line (the entry's `wrong`, else the step that failed in words), the run's number as a link to the run's page, where the failure itself is shown, the screens it opens, the features and collections it is in; the first button follows the cause (a judged failure with no cause of its own is the product's; a run by hand's takes the check's last judged cause; a test the night did not run shows *Not run* with why, never a pass) — **Create a bug issue…**, **Repair the test…**, **Keep it each night**, else **Run it again** — then **Report R-n**; a scenario's check that *Needs a look* (`needs-review`: the judge did not accept the result, or the scenario's words do not match the product) gets **Correct the scenario…** first and **Create a bug issue…** beside it — the person decides whether the words or the product are wrong (**Correct the scenario**, below); the same two head the test's page of that scenario; ⋯ **Stop running it each night**, **Add to a collection…**, **Change these steps…**, **Delete the test…**. A proposal `M-n` (what changed, what Quality Inspector proposes; **Accept**, **Keep it as it is**, ⋯ **Rewrite**, **Retire**): the Tests tab counts the proposals (✎ n, a click opens **Needs a decision**), and a test's page and its result in a report link its open proposal. A rework's new way (docs/maintenance.md → The proposal's details) shows the old and the new steps side by side, the issue or pull request behind it, or a large warning that none asks for the change, and the diff folded; its **Use the new way** is `accept M-n` |
| **Runs** | When was the product tested, and how did it go? Each run is its report, `R-n` | All, Nightly, Issues, Scenarios | All, With problems | the report (below): the result, the agent's summary, **since the run before** (tests newly failing, fixed, still failing and new; how the product's screens changed; new errors in the browser console), the counts in their states' inks, why it could not start, the problems, each test's result, the issues in the build as links. The list at the left is the only way from one report to another: a report has no Previous or Next. A row says how many tests fail newly |
| **Product** | What does the product have, what do the tests reach, how does it look? | **Map**, **Coverage**, **Criteria**, **Features**, **Knowledge**, **Screenshots**, **Design**, **Findings**, **Builds** | Design: **Open** (default), Fixed, Dismissed, All; Knowledge: **All** (default), **With a warning** | a screen (Map and Coverage): its picture with each control outlined in its coverage's ink (each night green, once amber, none grey and dashed); a click on a control shows its kind and name, where it leads and its tests, **+ Ask about it**; the tests that open the screen, what looks wrong there; **Build a test from here**, **+ Ask for a test**. Coverage lists the screens worst first, with a bar of their controls; nothing open shows the counts of screens and controls and the menu items no nightly test goes through. A design finding (`D-n`): its picture, where, the screen size, who found it, first and last seen; **Send to design**, **Check it again**, **Create a bug issue…**, **Dismiss…**; a dismissed one **Open it again**. **Criteria** (**Criteria**, below): each issue and scenario with its criteria, which test checks each one or why none does; **Write its tests**, **Make a scenario from the chosen…**. **Features**: each feature and collection — its tests and their states, **Run them all** (`run feature <id>`, or the tests of a collection), **Copy as Gherkin**, a collection's ✕ per test. **Knowledge** ([knowledge.md](knowledge.md)): a topic a row, its dot red while the product does not do what was last asked; its page like a wiki — the warnings first (the product does not do what was last asked, a test checks an old version, the product still does what an older requirement asked, nobody asked for this), **How it works now** (each rule: why, asked by with the issue's or pull request's link, since, checked by, last seen, its versions folded; **Check it now** `check K-n`, an admin's **It is on purpose** `confirm K-n` and **It no longer holds** `retire K-n`), **How it changed** newest first; a test that checks an old version says so on its page. **Screenshots**: every check's newest picture as a gallery, a click opens the check. A build (**A build**, below): what it is and how it did |
| **Settings** | What does Quality Inspector do beside the issues, and when? | — (one page, the whole width, no list) | — | **The week at a glance:** each check that is on, Mon–Sun, its days in the product's colour and its time; one a week or a month says so in words; a name opens its row. **The checks, grouped by when they run** (With each issue, Each night, During the day, Each week or month, When you ask): a row is its name, when it runs and its last run, and at the right its switch — a schedule's on and off, a module's own on-off, or its cadence as a segmented control. A click on the name opens the row in place: what it does, each other setting in words (a choice segmented, a number or sizes with **Change**, the range and the default), **Run now**, Feature focus's area. **Limits**: the settings for all. **People** last (**Roles**). **An admin's change of a value applies at once** — the server writes it ([catalog.md](catalog.md) → The server), a toast says what was saved, the page shows it; a schedule's on and off and **Run now** are an admin's jobs. Anyone else sees the same page, its values without a way to change them |

Not in the menu yet, and where it goes when it comes: the whole page as of an earlier build. A
new place is a page or a filter of these four tabs before it is a tab of its own.

- **Product → Findings**: the newest validation (`VAL-n`), property (`PROP-n`) and stress (`STRESS-…`)
  results, one row a check — a stress check is one row for every target it tried, a finding when one
  fails. **Open** (default: a finding, or flaky), **Holds**, **Dismissed**, All. Its page: what the run
  found, on which build and when (*What the product did in the newest … run*), where, the severity, the
  rule, the smallest input that breaks a property, each target of a stress check; **Create a bug
  issue…**, **Check it again** (a validation case: `recheck VAL-n`), **Dismiss…** (`dismiss VAL-n as
  <reason>`, written at once by the server, like a design finding's); a dismissed one **Open it again**.
- **One home for each kind of item.** A build opens under Product → Builds from every link, a screen under
  Product → Map, a check under Tests. The way back names the list it goes to (*← Product · Design*).
- **Words.** A list of checks (`#42 AC-1`) says *checks*, never *tests*: on a screen's page (**Checks that
  open it**), a feature's, a run's and in the Screenshots tooltip. The Product tab counts the open design
  findings, the open validation, property and stress findings, and the knowledge's conflicts.
- **A dismissal asks first.** **Dismiss…** (a problem, a design finding, a validation, property or stress
  finding) opens a dialog: the reason, and a few optional words for the others (for a duplicate: which
  item has it). The server writes it at once with the reason, the role of who pressed and the words
  (`POST /api/act` `{command, note}`); the item shows them (*Dismissed: it is on purpose · by developer ·
  “…”*). A problem keeps its number (`F-n`, data `problem_ids`) when old runs leave the page.
- **Bug issues that move** come to the bell for everybody (`kind: "bug"`): an issue assigned, a pull
  request that fixes it opened or merged, closed or opened again; a click opens the problem or the check.
- **Where a screen comes from**: its page names the build and the day of the map it shows.
- **What waits for a person**, on the Problems overview: the bug issue drafts to read, each with a link to
  the item it is about.
- **A design finding's way to the Design Desk.** **Send to design…** asks first (it posts to Slack, once);
  then the finding says *Sent to design · <day>*, its page lists the Design Desk's sends and holds, and its
  row says *Design desk: Sent*. A dismissal shows its reason, who and when.
- **A scenario request's ways on** are its test's: **Correct the scenario…** for a result that needs a
  person or criteria the judge turned down, **Create a bug issue…** for its failing checks, **Run it
  again**, **Report R-n**; its result is in the words of every other result.
- **A test's page** shows the step-in boxes of its checks, and each open proposal with its buttons. A
  proposal's page shows its test's state now, the run that opened it and the problem the test found.

## A test's page, Criteria and People

- **A test** is what is written as a test: an issue's test file or a scenario's (`catalog.mjs` → `suites`:
  its `group`, `checks`, `criteria`, `first_run`, `last_run`, `asked` — the first run's `trigger`). A
  criterion that no test checks is not a test: it is on **Product → Criteria**. The Tests tab's pages
  are where a test came from — **From issues** (an issue with the QA label), **Product scenarios** (the
  profile's `scenarios/`), **Requested** (a person: Slack, this page, the operator's chat), **Proposed by
  QI** (a discovery run) — and **All**, always the first page and the one Tests and Runs open on (a page
  is not kept from an earlier visit; the filters are). How it is kept is a fact of its row.
- **About this test**, on its page: first **the test in plain words** — the file's `@qi-scenario` bullets
  ([test-authoring.md](test-authoring.md) → File and test shape), else its steps in words, marked *From the
  test's steps*. The bullets read as action and result: who acts once, over the steps (*As the owner*),
  and again only when another person acts; each action as an order (*Send a prompt*), and what the product
  does after an arrow in green (*→ the message appears in the chat*): the part after `; `, or the next line
  when it starts with no person. Lines with no person at all stay a plain list; then the issue (a link and its title; how it came in the tooltip) or the scenario (a link
  to its criteria); **Test owner**; for an issue's test, **Issue author** and **Implemented by** (the pull
  request's author and `PR #n` as a link); *First run*; *Last run* (date, build, `R-n`; for a scenario
  whose run files are gone, its row's last result, *the result of each check is no longer kept*);
  *Next run*; *Kept*. Each value is short; its explanation is the value's tooltip (a dotted underline).
  Where the section is 760 px wide or more, the plain words and the facts stand side by side.
  Beside it, the newest screenshot of its checks, a failing check's first.
- **Its checks**: a row a check, with its last runs as marks, the oldest first: the newest, at the right,
  is larger and says *now*. A click on the row opens its criterion in place (Given / When / Then,
  **Source**), for a check that does not pass the first buttons of its page (**Create a bug issue…**,
  **Repair the test…** or **Run it again**), and **Open the check**: the check's page in a dialog over the page that opened it.
  The page and its place stay; **Close** or Escape comes back to them. A link in the dialog to another
  item (a report, a build, the test) closes it and goes there; **Open as a page** goes to the check's
  own page; **Copy link** copies the check's link; a job pressed in it belongs to the check.
- **In hand.** A command somebody gave and Quality Inspector has not finished stands in place of its
  button, for every viewer, as *<button>: asked for* or *: in progress* (its job, who and when in the
  tooltip), so nobody gives it twice. A job shows on the page of every item its command names (`repair
  #42 AC-3` on the check's page, the test's page and the problem's page), wherever it was pressed.
- **A problem's history**, on a problem's page (**History**), newest first under a *Now* line (its state now):
  each run that found it (`R-n`, its build), each later run that said its title, severity, owner or certainty
  in another way (`changes`), each result of its checks since from a run that did not name it (a pass, a run
  by hand: each change of result once), each dismissal and reopen (`problems_history`: who — a role — why and
  their note), each revision by Quality Inspector (`repaired`, `noted`: its words, the blocker or
  proposal it names), each job about it (`jobs`, and the server's newer ones: who asked, what, and when it ended, done
  or not, with Quality Inspector's words), its bug issue's opening and moves (`bug_events`). Who is a role,
  *You*, *Quality Inspector*, the kind of run or *GitHub* — never an email. Twelve events show; older ones fold.
- **What may change it**, on a check's, a test's and a problem's page: what else touches what it checks
  — an open proposal for the test (`M-n`: a pull request that may change it, a newer issue that replaced
  it, with the issue or pull request), a rule of the product knowledge it checks (`K-n`, its words, on
  whose word, and whether the product does it), a rule a newer one replaced, and a line of the product
  map's difference of a build after its last pass that names a screen it opens. With none: *Nothing known*.
- **A proposal in its place.** A test's or a check's page shows an open proposal (`M-n`) with its buttons:
  **Accept** says what it does for each kind — **Repair the test**, **Rewrite the test**, **Check the
  test against this change** (a `review`: it runs the test and compares it with the issue or pull request,
  then proposes a repair or closes the proposal), **Retire the test** — and **Keep it as it is**.
- **An older result.** A run's page says, at a result that is not the check's newest, *This is an older
  result. Now: <state> in R-n, build, day*.
- **In the background.** A word in the header on every tab — *Working* (a pulsing dot), *<n> jobs wait*
  or *Idle* — opens a panel of what Quality Inspector does for the person in the background, in plain
  words, each row a link: **Now** (the run that uses the product and since when, the issue or scenario
  it tests, the test and the step it runs now, a test one step at a time or the product in the operator's
  hands, a report on its way), **Asked on this page** (the jobs that wait or run, who asked and when, and
  those that ended in the last day with Quality Inspector's words), **Waits for a test** (a repaired
  problem and what its retest waits for, an issue not on the newest build yet, a queued scenario),
  **Waits for a person** (a bug issue draft, a proposal `M-<k>`, a blocker only the operator repairs) and
  **Next** (the next three scheduled runs). It reads `/api/status`, `/api/jobs` and the data, and
  updates with them.
- **Blockers in the page.** A blocker shows in the page while it lasts, never as a band above it: at the
  top of each tab's overview (on Problems, in the overview's first line), and at the top of the page of a
  test it stops (a check's page shows the blockers of its test): what it stops, its build, since when, how often, who repairs it and what to do (to a
  viewer who is not an admin, the operator's part is the operator's), the tests it stops, **Try again**,
  **Details**.
- **Now runs, step by step** ([stepping-through.md](stepping-through.md)). With nothing open, under what
  Quality Inspector does now, a run that runs shows its test, which test of how many, and its last steps
  in words (**A step in words**), the step that runs in bold — `live` of `GET /api/status`, asked every 2 s
  while it runs. A test **one step at a time** or the product **in the operator's hands** shows as a bar
  above every page while it lasts and 10 minutes after (`step`): the step it stopped before, its code
  line, and **The steps** folded; an admin's buttons **Next step**, **Run to the end**, **Stop**, and
  **Stop here** at each step to come — or **Give it back** — go to `POST /api/step` and take effect at
  once. A test's page has **Step through it** (`step <ref>`), Product → Map **Use the product yourself**
  (`take over the product`): an admin's, as jobs.
- **Knowledge warnings with their ways on.** A conflict: **Create a bug issue…** for the tests of the
  rule, **Check it now**, **It no longer holds**; an outdated test: **Repair the test…**; an old behaviour
  still there: **Create a bug issue…**, **Check it now**; nobody asked for it: **It is on purpose**, **It
  no longer holds**.
- **Not tested is grey.** A screen or control no test reaches is grey and dashed, never red: red is a failure.
- **Where each part comes from.** A section that says how the product behaves says, in its first line,
  whose words these are: *Expected* — what the issue or the scenario asks for (**What it checks**); the
  test's plan — what its file does, on the screens of the product map (**The test, step by step**); or
  *what the product did* — a run, named with its report, build and day (**What happened**, the runs).
  **What is wrong** sets them side by side: *Expected* (the criterion), *Instead* (what the run saw),
  *Why* (the agent's note), *Failed at* (the step of the run that failed, *Step 8 of 8 · …*).
- **What happened**, on a check's page whose newest result is not a pass, above **What it checks**:
  that result from its report — the report, the kind of run, the build and the day, **▶ Play the
  video**, the screen at the failure with **What is wrong** and *How it should look*, and all its steps,
  open. The page then shows no second copy of those steps under **The test, step by step**.
- **Its runs**: a row a run, newest first, with **Report R-n** at its end. A click on the row opens it
  in place: what ran (the kind, who, the build, the last release, how long), each check of the test with
  its result and, for one that did not pass, what was wrong in one line (a check's name opens it in the
  report), and **Report R-n** again.
- **Stepped in** ([stepping-in.md](stepping-in.md)): a result whose entry has `intervened` carries the
  chip *Stepped in* — in a report's result, a check's runs and the test's checks — and the check's page
  and the report's result a box: at which step, what Quality Inspector saw and what it did, with a link
  to its proposal; the walk marks that step. The proposal's page (`intervention`): what it saw, what it
  did, the step it proposes and where it goes, the tests the same screen stopped, the diff folded;
  **Add it to the preparation** or **Add the step to the test** (`accept M-n`), **Leave it: it was one
  time** (`keep M-n`), ⋯ **Rewrite**, **Retire**. A `setup` step-in that worked opens no decision: its
  step is in the preparation at once. Settings → **The preparation** lists each step every run does
  after the sign-in (the catalog's `preparation`: an `applied` or `accepted` `prepare` row) — what
  Quality Inspector saw and did, who added it — with **Remove it** (`remove M-n`).
- **A report's way back**: a run's page names its test above the title (`← <test>`) — an issue's or a
  scenario's run its own test; a nightly run the test or check whose page opened it.
- **Next run**, in words: a kept test with the nightly regression's next time (UTC), or *Not now: the
  nightly regression is switched off*; a retired one *Never*; a set-aside one *Not until a person
  decides*; a failing product scenario *With the next new build*; a test ready to keep *Not again until
  you keep it*; any other *Not again by itself: keep it to run it each night, or run it again*.
- **People** ([catalog.md](catalog.md) → **People**). *Test owner*: a product scenario's
  `owner:` line, else *The product team*; a requested scenario's requester (the first run's
  `trigger.who`: the Slack name, the dashboard viewer, *The operator*); a proposed scenario and an
  issue's test *Quality Inspector* (with who wrote the issue). *Issue author*: the issue's author.
  *Implemented by*: the author of each pull request that closes the issue and `PR #n` as a link (its assignees in the tooltip),
  else the issue's assignees, else *Not known* with why. Names are GitHub logins and the names the runs
  recorded; never an email of a person who is not the viewer.
- **Criteria** (Product): a row per issue and scenario — its criteria's count, where it came from, the
  issue's author and implementer or the scenario's owner; its dot *All tested*, *n of m tested*, *No test*,
  or *Turned down* (the judge rejected the scenario's text: the judge's reason, and who corrects it).
  Its page: each criterion with Given / When / Then, **Source** — where in the issue its words stand (the
  criteria file's `from:`, else its `source:`: the title, the Done when section, the text, a comment of a
  date), the scenario's file, the request and who asked, or a discovery run — and the source's words, a box to choose it, and
  *Checked by* its test's check with its state, else *No test:* why (turned down, not testable, found not
  testable, none yet). **Write its tests** (`test #N`, `test scenario <slug>`, `test S-<n>`; *Test it again*
  once a test exists); **Make a scenario from the chosen…** opens **A scenario in your words** with the
  chosen criteria as numbered steps under `Name: <title> (<ref> AC-…)`, the criteria with no test chosen
  first — the person changes the words and sends them as a scenario request (`test this scenario: …`).

## The page

- **List and item.** The list on the left, the item open on the right, as on the Desk. Each row is its
  title, its number in grey (`#42 AC-1`, `S-7 AC-1`, `F-3`, a run's build, a screen's address) and its
  state's dot at the right end; one line under it with its facts, each a grey label and its value
  (*Last run:* Today, *Build:* c3, *From:* Issue). Newest first. 20 rows, then 20 more as the end
  scrolls into view. Pointing at a dot unfolds it into its word.
- **A value filters, as on the Desk.** A value with its label in a row's line stays in ink and
  underlines on hover; a click filters the list to the rows with the same value, under a **Filtered
  by** bar whose **×** shows every row again. A link in the value (an issue) still opens. The filter
  holds on the tab's page it was set on, looks through every row, and the open item stays shown.
- **A state's word in its ink.** Wherever a result's word stands — a report's test, a side's status,
  the counts, a history — it reads in its state's ink: *Passed* and *Passing* green, *Failed* and
  *Regression* red, *Flaky* and *Needs a look* amber, *Not testable*, *Blocked* and *Timed out*
  slate, *No test* and *No result* grey.
- **The title's link.** Every item's title has the link icon beside its number, and the bar above it
  **🔗 Copy link**, as on the Desk: both copy a link that opens the item — the dashboard's share
  link (`/api/me` → `link`, from `work/catalog/artifact.url`) with the item's place, else the page's
  own address.
- **An issue is a link, and previews.** An issue's number anywhere (a problem's row, a report's
  issues in its build, a bug issue) opens the issue on GitHub in a new tab; pointing at it for half a
  second shows, as on the Desk, what Quality Inspector knows of it: its title, its tests and how they
  do, the open problems they found, the bug issues opened from them.
- **A problem in words.** A problem's page tells it first as a person would, in three short paragraphs:
  under **Evidence** what the run saw (the analysis's `what`), what was tested on which build, the
  criterion's words, and the tester's last action before the failure — where its control is — with what the
  product did not do; under **Recommended fix** what repairs it, whose task it is and the first action;
  under **Assessment**, after the walk and the source, the cause, why and how certain, and whether this
  build brought it in (the last release passes, fails the same way, or did not run). The sentences are made of the run's own words and steps only,
  never a guess. The facts as rows stay under them, folded (**All the facts**, **The judgement as facts**).
- **The walk.** A problem's page, a failing test's page and a failing result in a report show the
  picture first: the screen at the failure, large and in a red frame — the still with the error
  marked when there is one (the test's own red frame, or Quality Inspector's amber one; docs/reporting.md →
  The mark) — and under it **What is wrong** in two lines: *Expected* (the entry's `expected`, else the
  criterion's Then) and *Instead* (the mark's `saw`, else the entry's `wrong` — docs/reporting.md → What
  is wrong —, else the run's problem about that check — the analysis's `what`, by its `about`, or the
  run's one problem when only that check did not pass —, else the step that failed in words), *Failed at* (the
  step: a failed check says what the product did not do, with where its control is), *Right after* (for a
  failed check: the tester's last action before it, which made the product answer) and *In the test* (its
  line of the test's code, below). *Expected* is left out where it is the criterion's Then, which the box
  **Expected** under it says. With no picture of the failure the
  picture is the last one before it, and says so: *The run kept no picture of step 16, where it failed*.
  With no picture at all, the place of the picture says why: the run's screenshots and video are no longer
  kept (with the run's report, which keeps them), no test of the criterion ran, or they do not fit on the
  page.
  Beside it **How it should look**: where the test passes — the last release, else the newest earlier
  run — the first picture at the step that failed or after it, which is the screen that step should have
  reached; the step is the one after the last step before it with the same words in both runs. It says
  its step, and a run on the same build says *the result changes from run to run*. A picture from before
  that step shows a moment both runs share, so it is never shown — but for a failed check (`expect…`,
  `agent.assert`), which judges the screen as it is: there it is the passing run's picture right before
  the check, with only checks between. With no such picture the failure stands alone, and a line under
  **What is wrong** says why: the passing run kept no picture of that step or after it; the newest pass
  (its build and day) has no pictures on the page; or *no run in its history passed this check* — a
  check that never passed has nothing to show as how it should look. A walk that stopped before its
  check (*Not reached*, lib/walk.mjs) says so: *The step expected* (what the failed step waited for; an
  action that failed has none) beside *Instead*, a line *The test stopped before its check: this run did
  not check “…”*, and the Given, When and Then under them as **The check it did not reach** — never the
  criterion's Then beside a step on the way. Under the picture **▶ Play the video from step k**, when the
  server has the video: it plays from a little before the step that failed. Under them **Expected**
  (Given, When, Then). The steps are
  folded (**All N steps · step k failed**; the report they come from only when it is not the one the
  page names already; no fold when the run's steps are no longer kept): the agent's full note when it
  says more than **What the run saw**, then every step in order, each with
  the screenshot taken at it, the failed one red. In a report the two sides fold the same way. A click
  shows a picture at its full size. A picture or a video at its full size closes with **Close**, Escape, the × in its top
  right corner or a click beside it; the video is never taller than the window, so **Close** stays in view. The steps' screenshots are catalog.mjs's `rep` (each with its step,
  `at`); a report built before that shows its pictures and steps apart.
- **The test's code.** Under the steps of a problem's page and of a check's **What happened**, folded
  (**The test's code · tests/<file>, from line N · step k is line M**): the walk's own `test(…)` as
  Quality Inspector wrote it in `work/suite/`, with line numbers, and the line of the step that failed
  in red. The line is found by the step's words: the steps before it go down the code, each to the next
  line that names its words (a helper's step names none and is passed over); the failed step is the
  next line that names its words and does what it did, else names its words, else does what it did
  (`.waitFor(`). Not found: the fold says so.
  catalog.mjs gives each item `code` (`<file>:<line>`) and the server's copy the map `code` (at most
  250 lines a walk; the secrets scan reads it with the data); the static page has none. It is the
  test's code only, never the product's.
- **A step in words.** Each step of the walk says who did it and what, in plain words: a chip
  **Tester** for what the test did (opens a page, clicks, types, takes a picture) and a chip with the
  product's name (`profile.json` → `product`, else *The product*) for what the product showed or
  answered (a check, a wait for its text). The words come from the step's locator
  (`getByRole("button", name: "Save")` → *Clicks the button “Save”*; a name written as a pattern reads as
  its words; `→ visible` → *<product> shows …*; a count check, whose label has no count, *<product> shows …
  as many times as the test expects*). A locator chain (`a >> b >> c`) reads as its last part, the
  control, and where it is — the parts before it, innermost first, a `filter({ hasText })` naming its part,
  a test id as its words (*Taps the button “More actions” · in the session row, in the item “qa-1”, in
  the area “Agents”*); a click's position (` at (23, 23)`) says where in the control it went (*at 23 × 23
  px from its top-left corner*). A failed check says what the product did not do. The technical form (`api · label`) is only the step's
  tooltip. The failed step's **What is wrong** says it the same way (*The tester could not click the
  button “Allow once”: <product> did not show it (step 24, 15.0 s)*).
- **Where the time went.** Above a walk's steps (a report's side, a test's or a problem's folded
  steps), one bar of the run: each step as long as it took (the step's `ms`), grey for what the tester
  did, the product's slate for what the product showed, red for the step that failed; the bar's total
  beside it (*1 min 12 s*). Under it the steps that took a tenth of the time or more, slowest first, at
  most three, each with its length and its share. A click on a part of the bar or on a step's number goes
  to the step in the list below: its fold opens, it comes into view and flashes. In a report both sides
  draw on one scale — the longer side's time — so a slower new build shows as a longer bar. Fewer than
  3 steps, or under a second in all: no bar.
- **The video, step by step.** **▶ Play the video** shows the side's steps beside the video and a tick
  for each on a rail under it (the failed one red), each at about the time it started: the steps'
  lengths added up from the video's start, squeezed to the video's length when they add up to more —
  the report keeps each step's length, not when it started, so the time is near, not exact. The step on
  screen is marked as the video plays; a click on a step or a tick goes there and plays. A button that
  names a step (**▶ Play the video from step k**, **The walk**) starts 2 s before that step.
- **The check in pictures.** A check's page, under **What it checks**: its Given, When and Then side by
  side (one under another on a phone), each with the screen of its moment in the newest run whose
  pictures are on the page — Given the run's first screenshot, When the last one before the check, Then
  the check's own still, else, when it failed, the screen at the failure — the step each was taken at
  under it, and the report and build it comes from. Then is framed green when the check passed and red
  when it failed, with *Instead:* what was wrong (the walk's **What is wrong**). No screenshot between
  the first and the check: When says so and names the last thing the tester did. No still of the check,
  or no screenshot before it: the section is not drawn, and the newest screenshot shows as before.
- **The frame on a picture, at any size.** A report's screenshot carries its mark as `frame`
  (catalog.mjs: `{by: test|agent, boxes: [[x, y, w, h]…], saw}`, each box a part of the picture's
  width): the test's `[mark …]` on its still, else the agent's `mark` on the shot it names, else on the
  criterion's still, else on the screen at the failure. The page draws it over the picture — red for the
  test's, orange for the agent's — on the thumbnail and at full size. **At full size** a failing or
  framed picture has a panel beside it: **What is wrong**, what the frame marks, **Where to look** (the
  problem's *where*) and **The step**. A failure with no frame, at a step that looked for a control,
  says so: what the test looked for is not on this screen.
- **A test case and its checks.** A test can be one walk that checks several criteria
  ([test-authoring.md](test-authoring.md) → One walk, several checks). catalog.mjs gives each item its
  `case` (`{id, title, checks}`: the walk's first criterion, the test's title, every criterion it
  checks in order) and each report side its own state — a check the walk did not reach is
  `not-reached`, shown as *Not reached* — and, for a walk of several checks, `walk` (`[[id, at,
  status]…]`, `at` the step of the check's still). One reading for all: `scripts/lib/walk.mjs`.
  The page of each check of such a walk shows the case in **One walk, N checks**. It shows the
  newest run's walk, with its steps as dots and its checks as diamonds at their stills. After the
  check that stopped the walk, the line is dashed. A diamond opens that check's page. Under the
  walk is each check with its newest state and its last 10 runs. **Runs** has one diamond for
  each check of each run. A check that the walk did not reach is an empty, dashed diamond, and
  its line says which check stopped the walk. This page's check has a ring.
- **A run in a list of runs** (a test's and a check's **Runs**): one line, its parts centred — when,
  the build on one line, the state's pill (white on a tinted row, so it reads as a pill). The whole line
  opens the run. On a test's page, a state that is not a pass says how many of the test's checks have it
  in that run (*Failing · 4 of 5*). One "run <ref>, <ref>…" by hand is one run, not one per check
  (catalog.mjs joins its records of one test, [on-demand.md](on-demand.md)).
- **A build.** Its page (a build's number anywhere opens it): **About this build** — *Version*, *Commit*
  (its first 12 characters, a link to the commit on GitHub for people), *Published*, *First tested*,
  *Compared with* (the release its runs compared with), *Build before* and *Build after*, *Kept to look
  at* (an Environment kept with it, until when) — then **Its tests** (each check's newest result on it,
  counted by state), **Issues tested on it**, **Issues new in this build**, **Problems seen on it** (*New
  here* where it was first seen), **Its screens changed**, and **Runs on it**. Without the profile's
  `bin/build-info` the version and commit are *not known*.
- **Rename a test, as Design Desk renames a request.** The pen beside a test's title (on hover; always
  on a touch screen) asks for a name of at most 80 letters: `rename <ref> to: <name>`. The dashboard
  server writes it at once for an admin, a developer or a tester, a row of `work/TEST-NAMES.md`
  (`| key | name | renamed_utc |`, one row a test, the last one wins); catalog.mjs takes the name from
  there before the criterion's own. The test file and its criterion do not change.
- **The walk on the map.** A test's page shows **The test, step by step**: its steps as the test file
  has them (catalog.mjs's `steps`: Given, each Open, Do and Check, the Then), each on its screen of the
  product map, the control the step uses or checks marked — a control's name in quotes first, else a
  control's name in the step's words. ◀ Back, ▶ Play the steps, Next ▶ and a strip of the steps. Nothing
  runs: it needs only the product map, so a test shows its walk before its first run. A step on a page
  that is not on the map says so; a step that names no control on the map marks nothing. A test whose
  file names no page (its helpers open the pages, its code does the steps) has no walk on the map: the
  section shows the steps of its newest run with a report on the page instead, with their screenshots,
  as the run's page does.
- **A bug issue, as Design Desk sends a design.** **Create a bug issue…** asks first, in a dialog, and
  says what follows: Quality Inspector checks, always in the same way, whether an issue for it exists on
  GitHub, open or closed, whether somebody fixes it already, whether a newer issue, pull request or rule
  changed the behaviour on purpose, and whether the screens changed, and runs the test again; then it
  writes a draft ([skills/create-issue](../skills/create-issue/SKILL.md)); nothing goes to GitHub yet.
  The draft box shows **Checked before writing** (the draft's `research`): what the checks decided, how
  many issues were read, the issues about the same problem and the related ones with their state, a fix
  in progress, a reason the behaviour can be on purpose (`K-n`, `M-n`, an issue), the screens that
  changed, and the runs again. When the checks did not clear it (a duplicate, a fix in progress, on
  purpose, not seen again, or GitHub could not be read completely: `unsearched`), **Discard the draft** comes first and **Open it anyway** opens it on the
  person's word. The draft
  shows on the problem's, the test's or the finding's page under **Bug issue draft**: its stages
  (**Draft** → **Opened** → **With developers**), *Draft — read it, then open it*, when and on which
  build it was written, its labels, and its whole text. The ways on: **Open the issue** (`send issue
  draft <id>`), **Send to developers to fix** (`send issue draft <id> for the architect`: also
  `fix_label`; without that key the box says the operator sets it), **Ask for changes…** (`revise issue
  draft <id>` with the person's note), ⋯ **Discard the draft** (`discard issue draft <id>`). While a
  press waits for its answer the box says *Opening it on GitHub…*. Once opened, the box links the issue,
  its labels and its stage; the item's button becomes **Bug issue #N · <where it stands> ↗**. Where it
  stands comes from GitHub, read at each catalog build (`found[]`: `state`, `state_reason`, `closed_utc`,
  `assignees`, `labels_now`, `closers`): **Opened** (open, nobody works on it), **With developers**
  (`fix_label`, an assignee, or an open pull request that closes it, named), **Fixed** (closed as completed,
  or a pull request that closes it merged: run the tests again on a build with the fix), or *Closed: not
  planned*. Every bug issue of the item shows, and a newer draft shows beside an older bug issue.
- **An item's state.** The box under the title says where the item stands, in one word in its state's
  ink, and what happened last (*Nightly regression on build c3 · 2 days ago*); its buttons stand at
  the right. Pointing at the word says what it means. One primary button per view, the next step.
- **Nothing open.** The pane shows what Quality Inspector does now (*Now: Testing issue #57 on build
  c4*), a tile per state with its count (a click filters the list), then the tab's intro. On
  **Problems** — where the page opens — the first line is the overview, quiet and short: each blocker
  in one line (what stops, its cause, who repairs it; **Try again** when it is the operator's or the
  platform's, **Details**), then one row of three — **Now** (what it tests, the build, the minutes of
  its budget; or Idle and the last run), **Waiting** (how many issues, retests and scenarios wait, the
  first of them, reports on their way), **Next** (the soonest scheduled run and the one after, in the
  schedules' UTC clock).
- **Numbers and history** stand in the pane of the tab they belong to, before an item is open, as
  quiet charts in the state inks: **Tests** — **Look into what needs a look**, the tests build by
  build (with a result, kept each night) and the kept tests' history on the last 12 builds, a square
  per result that opens its report; **Runs** — each night's results as a bar (a click opens the
  night) and every run of the last 14 days, a dot per run on its lane; **Product** — Map the coverage
  counts, Screenshots the gallery.
- **Tab intros** explain the process, never the screen: first its **flow** — the steps as boxes left to
  right (top to bottom on a phone), each box in the colour of who acts, an arrow between them, and where
  the flow returns under it; on Tests and Runs then **The states of a result** (below); then its steps in
  order, each saying who acts, its number in the colour of who acts (the product's colour Quality Inspector, amber you, green done),
  and under **You can** the buttons a person presses there. A short tip ends it. Folding one folds
  every tab's, and the browser keeps it. **How it works** shows them all, the states once at the top.
- **The states of a result** — a diagram: a run tests the check on the new build, and the result is one
  of five states, each a card in its ink with the words the page uses for it, what it means and what a
  person does next: *Passing* (Passing, Passing, repaired, Passing, relearned), *Failing* (Failing,
  Regression, Partly failing), *Needs a look* (Needs a look, Flaky, Changed since promoted), *Blocked*
  (Blocked, Could not start, Inconclusive, Not testable), *Not run yet* (Not run yet, No result). Under
  them: the next run gives the check a new result.
- **Commands.** A button does its work at once, as on Design Desk; the chat is for questions. One of two ways:
  - **At once, without the model** — what a script does: a setting, Feature focus's area, a design
    finding's dismissal, reopening or category, a problem's dismissal, a test into or out of a
    collection. The press goes to the server (`POST /api/act`, `POST /api/settings`;
    [catalog.md](catalog.md) → The server); a toast says what was done and the page shows it.
  - **A job for Quality Inspector** — run, repair, keep each night, a bug issue's draft and its opening,
    an upkeep decision, delete, a new test from an issue's number, a schedule on or off, Run now. The press
    sends it at once (`POST /api/jobs`): the server records `J-<n>` with who pressed and their role, and the
    page sends its ping `do dashboard job J-<n>` ([on-demand.md](on-demand.md)) to the job's own platform
    session (`sendPrompt(ping, {conversation: "job.J-<n>"})`; the server's `ping_conversation`), with a chat
    beside the page or none ([modules.md](modules.md) → From the dashboard). The page cannot know if
    the ping came (the platform can refuse it — a spend limit, an agent it cannot reach — and says so in
    its own toast), so the toast never says *Sent*: it names the job, and says that Quality Inspector starts
    it in a session of its own, else the next hourly run (**Send again** says the same, to the same session); the
    item shows it above its title — *Waiting for Quality Inspector*, *Quality Inspector works on it*, then
    *Done* or *Did not work* with Quality Inspector's two or three sentences, an hour after it ended — and
    the bell tells the person when it ends. The ping goes once and can be lost: a job that still waits two
    minutes after its last ping shows *Quality Inspector did not start it.* **Send again** to its presser and
    to an admin (`POST /api/jobs/J-<n>/ping`, at most once a minute), and the issues run hands on one that
    waits 15 minutes ([persistence.md](persistence.md) → A job that waits). Quality Inspector never asks again: what cannot be taken back
    or writes outside asks first, on the page, in one dialog that says what happens — **Delete the
    test…**, **Open the issue** (on GitHub), **Discard the draft**, **Retire**, **Stop running it each
    night**, **Keep all … ready**, a schedule off. A scenario in words or steps opens its own page instead
    (**A request's page**).
- **What to do, where the result is.** A run's page (a report) gives a result that is not a pass the
  buttons of its check's page while that result is the check's newest: in the status box when it is
  the run's only such result, else under each result. An older result has only **Open the test**.
  Such a result shows **What is wrong**: *Expected*, *Instead* and, when the agent wrote a note on the
  result (its `why`), *Why* — no note in a fold of its own. With no step that failed, its picture is
  *the last screen of the run*, not the screen at a failure. **▶ Play the video** stands beside **Open
  the test**, above the folded steps of the two sides.
- **Repair the test…** (`repair <ref>`, a job) asks first, in a dialog: Quality Inspector runs the
  test again, finds the step where it stops before its check, looks for the change that explains it
  (an issue done since the test last passed, or the person's words), and writes new steps up to the
  check; the check itself does not change, and nothing changes before the person accepts the proposal
  (`M-n`, the old and the new steps side by side). The dialog takes the person's words on what is wrong
  with the test, optional; they are the job's `note`.
- **Correct the scenario.** **Correct the scenario…** (`correct S-<k>`, a job) opens a dialog for the
  person's words — what the scenario should expect — filled with the run's problem said as the
  product's right way ("The product is right: …"), to change or send. The words are the job's `note`;
  Quality Inspector adds them to the scenario's request as a correction, writes its criteria again and
  runs it on the newest build ([scenarios.md](scenarios.md) → `correct`). Only an `S-<k>`: an issue's
  words change on the issue, a profile scenario's in its file.
- **Roles.** Each person has one, from the roster an admin keeps on **People**, a page of the person's menu of its own (not part of Settings)
  (`work/dashboard/PEOPLE.md`, `scripts/lib/people.mjs`); the dashboard's owner on the platform is always
  an admin, anyone not in the roster a viewer. The person's menu says their role.

  | Role | Does |
  | --- | --- |
  | **Admin** | everything: the settings, the schedules, Run now, the focus area, a blocker's **Try again**, **Do the steps live**, **Step through it**, **Use the product yourself** and the step bar's buttons, and the people |
  | **Developer** | the work of the page: run, repair, keep, upkeep decisions, bug issues, delete, dismiss and reopen, collections, Ask for a test |
  | **Tester** | the same as a developer, for now |
  | **Viewer** | reads every page and asks questions in the chat; no button that changes anything shows |

  A button the role may not press is not drawn; Settings shows its values without a way to change
  them. The server checks the role again on every press (403), and `jobs.mjs` again before the work.
  **People** lists each person with a role to change at once, **Remove** (they read only), and a row to
  add an email with its role; anyone else sees what each role does. A change applies on the person's
  next press.
- **Notifications.** The bell at the right of the header, as Design Desk's: what happened in the last
  30 days, newest first, at most 50 (`GET /api/notifications`). Nothing new is logged: each row is read
  from what the server keeps. A row is a job that ended (*Done: Run it again* · you, its text), an
  answer to the person's question (*Quality Inspector answered your question*, the question's words), or
  a run (*Nightly regression finished: 2 problems*, its summary). **For you** (the bell opens on it): the
  person's own jobs and questions; **All** adds the runs and everyone's jobs, whose as a role, never an
  email. The red count is the unread rows For you. A click reads the row and goes to what it is about,
  as on Design Desk: the item's tab, its part of the tab and its page open, and the item flashes (a ring
  and a tint, 3 seconds; with reduced motion only a ring). A check opens in its dialog over its test, a
  run's result opens in its run. An answer opens the place where the person asked, with the chat open at
  that answer. A job with no item goes to Settings for a setting, else to Runs. An item that is gone
  shows a message. **Mark as read** reads every one, for that person alone (`work/dashboard/notes.json`). A row is at most three
  lines: what and who with how long ago, then what was said, cut with ….
- **Ask for a test** — the header's button, and a screen's on Product — opens one dialog with three
  kinds; the kind last used opens next time, a screen's button opens the second with its address:
  - **An issue or pull request** — its number → `test #N`. A pull request stands for the issues
    it closes ([on-demand.md](on-demand.md) → "test #N").
  - **A scenario in your words** — what to try and see, and, if the person wants, the page it starts
    on (the product's screens offered as you type) → `test this scenario: On the page <address>:
    <words>`; no page is `/`, which the agent reads as any page ([scenarios.md](scenarios.md) → A
    request from the dashboard).
  - **Step by step** — the Test builder of the old page ([catalog.md](catalog.md) → Test builder),
    whole: the dialog widens, the steps at the left, the preview at the right.
    - **Steps**: a name, then Given, Open, Do and Check, as **Blocks** (a kind and its words; drag
      by the grip or ↑ ↓, ✕ removes, **+ Given / Open / Do / Check** after the current step) or as
      **Text** (one a line, `Open: /projects`; a bare line is a Do). At most 30. **Start from a
      test…** copies a test's Given, pages, actions and Then; **Copy as text**, **New draft**,
      **Restore the draft before**. The draft stays in this browser.
    - **Preview**: each step on its screen's picture from the product map, a Do's control marked
      (its name in quotes first), a Check written over it; a control that leads to another page
      moves the next step there. **Play the steps**, ◀ ▶, a strip of all steps. **Add steps with
      clicks** shows every control of the page as a button: a click writes its Do step.
    - It needs an Open or a Do and a Check, an Open step being an address. → `test this scenario:
      On the page <first Open>: Name: …` and the numbered steps, one a line. The operator also has
      **Do the steps live** → `walk these steps live: …`.

    A test's ⋯ **Change these steps…** and a screen's **Build a test from here** open it with that
    test's steps or that screen; the draft before stays for Restore.

  What is missing is said in amber under the fields; nothing goes until it is right. Send sends it
  (Commands): an issue's number as a job, a scenario as its own page. A viewer has no **Ask for a test**.
- **A request's page.** A scenario in your words, steps, or **Do the steps live** sent from Ask for
  a test opens a page of its own at once — `A-<n>`, the chat row's number, on Tests → **Requested**
  (`#tests/A-12`), above the tests while it runs and three days after. Its work goes to a session of
  its own (`POST /api/asks` with `request: true`; its conversation is `A-<n>`), never to the chat of
  the page the person had open. The page shows: the state in the box under the title (Sent,
  Preparing, Waiting for the product, Testing, then the result, or Turned down), **How it goes** —
  Sent, Recorded (`S-<k>`), What the test checks, Waiting for the product, Testing (the test written,
  run), Result — each done, now (moving) or to come, read from what the pipeline writes
  (`work/SCENARIOS.md`, the frozen criteria, the test file, the runs, the report; the agent links the
  row to its scenario with `asks.mjs link`, [scenarios.md](scenarios.md) step 2); then the criteria,
  its tests, the report's **Report R-n**, Quality Inspector's answer, and the words or steps sent.
  It looks again every 5 s while it runs. Only the person who sent it sees it.
- **Reports on the page.** Every run is its report, numbered `R-1`, `R-2` … in the order the
  catalog first saw it, and opens in Runs at its own address (`#runs/R-12`). A test's **Report R-n** and
  each result in its history open that report at the test's own result (`#runs/R-12@issue-42/AC-1`).
  Under the summary, each test of the run, folded when it passed: the agent's sentence, then its
  test on the **New build** and on the **Last release** — the status and length, the error in red,
  the screenshots (a click shows one at its full size: its sharp copy, `img_sharp`) and the steps (a failed one red, open when
  one failed). The data is catalog.mjs's `rep` ([catalog.md](catalog.md) → The report on the page).
  Each side's **▶ Play the video** plays it on the page, in a dialog, with its steps beside it (**The video, step by step**): the server sends it in parts
  ([catalog.md](catalog.md) → The server), the page joins them. A run whose videos are no longer kept
  here (the evidence's retention) links its report instead: **The report with the videos ↗**. The number is the
  run's `id` in the data ([catalog.md](catalog.md) → The report on the page): it never moves, and
  a link keeps its target, when older runs leave the page.
- **The chat.** **Ask Quality Inspector** waits in the bottom-right corner, as Design Desk's private
  ask: a question about what is open (its label shows *About: …*), with three starters that fit it.
  **Each page has its own chat and its own session**, as on Design Desk: an open item (a test, a
  run, a problem, a request `A-<n>`), else the tab and its page (Tests · From issues, Product · Map). The
  chat shows only that page's questions, and the page sends their ping with the page's conversation
  (`sendPrompt(ping, {conversation})`; the server's `ping_conversation`), so the platform keeps one
  session per page and person, which remembers that page's earlier questions.
  Only the asker and Quality Inspector see it. The server records it and the page sends its ping
  (`answer dashboard question A-<n>`); the answer comes into the chat within seconds of being written
  ([on-demand.md](on-demand.md)). Quality Inspector explains; it changes nothing from a question. The
  chat's corner drags it bigger, and the browser keeps the size.
- **Search** finds words in every title, an issue's number, a scenario's, a problem's, a report's
  (`R-12`), a screen's address. Hits show as you type; ↑ ↓ pick, Enter opens, Escape closes.
- **Links.** The address follows the page (`#tests/issue-42%2FAC-1`, `#problems/F-3`, `#runs/R-12`,
  `#product/screen%3A%2Fprojects`), so a link opens the same place.
- **Tooltips.** Every button, label and dot says on hover what it does or means, in the page's own
  box half a second after the pointer rests; a button that opens a dialog starts with *[Opens a
  dialog]*.
- **Dialogs** close with Cancel and Escape; one with something typed asks before Escape closes it.
- **Redraws keep your place.** The page asks the server every 16 s; what did not change is not
  redrawn, and keyboard focus stays where it was. New data never takes away your work on the open
  item: while a field there has focus or holds typed text, a video plays or text is selected, the
  item waits for the next redraw; else the folds you opened stay open and the scroll stays.
- **Not reached.** No answer within 15 s (60 s for each part of the catalog data) shows *Can't reach
  Quality Inspector right now. Retrying…* with **Reload the page**, and the page asks every 4 s. The page
  never loads itself anew: when the server answers again, the new data comes in place. A first load
  that fails tries again every 4 s in place.
- **The list folds** with the arrow on its edge, and its edge drags 30 px wider or narrower (arrow
  keys 10 px, double click back); the browser keeps both.

## Writing on the page

The words follow Design Desk's rules (its `explain` skill and `docs/desk.md` → Writing on the
Desk) and the kit's one rule for artifact text ([reporting.md](reporting.md) → **Artifact text is simple
and explaining**): short sentences in the manner of Simplified Technical English, explaining for a reader
who does not know Quality Inspector; when the two clash, readability wins.

- **The reader** is a person on the product team — a PM, a designer, a developer — smart and busy,
  who does not read test code. They read to decide: is it broken, is it mine, what do I do.
- **The answer first.** The first sentence is the gist; a reader who stops there is not misled.
  Then only the layers that help: what you see, why, what to do.
- **Every sentence earns its place.** A sentence that only says nothing was found is cut; a section
  with nothing to tell is not drawn, and has no heading.
- **The product's words**, exactly as the product shows them. **No code words**: not selector,
  assertion, fixture, endpoint, exit code, null — say what it means for a person ("the Save button
  did not answer"). No ids or status names the page does not show (`in_progress`, `needs-review`):
  the page's own words instead (*Running*, *Needs a look*). A number only as the page shows it
  (`#42 AC-1`, `F-3`).
- **Short sentences**, one idea each; digits with units; concrete over abstract.
- **Never invent a reason.** A "why" comes from a run, a report or an issue; with none, say it is not
  known.
- **Labels** before a value are sentence case and grey (*Last run:*, *Build:*); capitals with spacing
  only head a group (*Step by step*).
- **Language.** Everything on the page is in English; product copy and quotes stay as written.
  A reply to a person (chat, Slack) is in the language they write in.
- **Explain, do not report.** Write as a colleague who tells a person what happened while they were
  away: what happened, what it means for the people who use the product, what happens next, and what
  the reader can do. A pattern the test accepts (`a|b|c`) reads as words (*a, b or c*); a name keeps
  its capitals (*DAM*, *GitHub*).
- **No ids without words.** An id the page shows (`M-10`, `AC-2`, `F-16`, `R-50`, `B-7`) comes with
  what it is the first time: *M-10, the proposal to sign in on the page*, *the second criterion (AC-2):
  the GitHub connection shows in the settings*. Never Quality Inspector's own terms — blocker, rework,
  red-green, verdict, frozen block, worklist, environment cause, egress gateway, step-in — but what they
  mean (*a network rule refused the page*, *the test needs a change before it can check*).
- **One next step, always.** Every problem, answer and job result ends with the one thing that moves it
  now — the button's name and where it is (*on this page, Use the new way under What to do next*) —
  or says plainly that nothing is to do and when Quality Inspector acts by itself. Say why the other
  buttons would not help yet when a person may press them (*Repair the test is done: its result is M-10*).
- **Nothing stale.** Every sentence and button rests on a fact, and goes when the fact does: a fix
  that was done, a repair that ran, a proposal decided, a job ended, a newer result. A state always
  says when it was true (the time, the build, the run); the panel *In the background* says when its
  data was built. A section with nothing to tell is not drawn.
- **These rules hold for the agent's own words too**: the run's analysis (`what`, `why`, `fix`, `next`),
  an answer in the page's chat, a job's result, a problem's `repaired` or `noted` note, the chat summary.

## The look

Every change keeps to one scale — the Desk's ("The look" in its `docs/desk-page.md`):

- **Text:** only the `--fs-*` tokens: `title` 26 (an item's name), `head` 17 (a section, a dialog's
  name), `ui` 14 (text, controls, lists), `meta` 12.5 (dates, who, counts), `micro` 11 (badges).
  Weights 400, 500 (a control's label), 600 (names, emphasis); nothing bolder. One family: `--font`,
  `--mono` for code and numbers of items.
- **Corners:** `--r-xs` 4 (tags), `--r-sm` 6, `--r-md` 8 (buttons, fields, menus), `--radius` 10
  (cards, panels), `--r-lg` 12 (dialogs); `999px` a pill, `50%` a dot.
- **Space:** multiples of 4 (4, 8, 12, 16, 24, 32); 1 or 2 px only as a hairline.
- **Buttons:** `.btn` 32 px high, `.btn.small` 26 px; one `.primary` (ink) per view.
- **Colours:** only the tokens on `:root`, each in light and dark; never a near copy. An ink means a
  state, never decoration. Text on a coloured fill is `--bg` or `--accent-ink`, never `#fff`.
- **The product's colour** is petrol: `--accent` `#0a6e8c` (night `#6cc9e3`), `--info-soft`
  `#e1f0f5` (night `#14303a`), `--accent-ink` `#ffffff` (night `#072029`). Design Desk's is blue;
  every other token is the Desk's.
- **State inks:** passing `--approved` (green), failing `--closed` (red), needs a look `--waiting`
  (amber), blocked or could not start `--decided` (slate), running `--accent` (pulsing), not run
  `--muted`. A test's dot, its box on its page and its results read in the same ink.
- **One line:** the header holds one row down to about 1024 px; a list's page tabs never wrap: they
  scroll, faded at the cut.
- **Exempt from the scale:** glyphs (✕, ‹ ›, arrows), pictures of the product, a tile's numeral.
