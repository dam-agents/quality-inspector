# Changelog

**Migration instructions, not a change log.** Per version, the idempotent **Upgrade**
steps a deployed instance applies when crossing it — what to run, update, or change
(schedules, config keys, state formats). Most versions need nothing. What changed and
why lives in the PR and commit history, not here. Consumed by the version check
([docs/persistence.md](docs/persistence.md) → **Definition version & upgrade**);
authoring rules: [docs/self-modification.md](docs/self-modification.md) §12.

## 4.7.0 — 2026-12-18

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Behaviour change — an open problem keeps all of its evidence until it is closed**: the catalog now
   lists every run of an open problem — the runs that found it and every later run of its checks — and
   writes `work/catalog/keep-media.txt` beside `keep-runs.txt`; the daily media sweep keeps their raw runs
   and their reports' `media/` past `media_retention_days`, delivered or not. Evidence the sweep deleted
   before this version does not come back: the report artifact keeps it, when one was published.
   **New — a problem whose test stops before the check** (`stopped`, [autonomy.md](docs/autonomy.md) →
   Revisit the problems): when its checks stop before the check on every run since it was shown, its page
   says *Waits for a change of the test* (or *Not checked now*), when it was seen and that nobody knows now
   whether it is still there; its next step is the proposal `M-<k>` that changes the test, else *Repair the
   test…* — no longer *Broken* with *Create a bug issue…*. `problems_due[]` has a new `why`, `stopped`:
   the revisit repairs the test instead of running it again, and a problem whose proposal is open is not
   revisited until a person decides it. "accept M-<k>" now also runs the test's checks that an open problem
   names, so its page gets the new result with screenshots and video at once. No new configuration.

## 4.6.0 — 2026-12-17

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **New — Quality Inspector revisits its problems** ([autonomy.md](docs/autonomy.md) → Revisit the problems):
   a problem that is no longer true is worse than one not found yet. The issues worklist carries
   `problems_due[]` — a problem whose cause was repaired and not tested since, one found once and not looked
   at since, one whose cause is not the product, one not looked at since the newest build or for a day — and
   it wakes the hourly run on its own. The agent tests it again, or writes what it found:
   `scripts/problems.mjs repaired|noted F-<k> --note …` (lines of `work/PROBLEMS-history.jsonl`).
   **New — Repaired** ([dashboard-page.md](docs/dashboard-page.md) → Problems): a problem whose cause was
   repaired after the newest result that shows it — the agent's `repaired`, or a blocker resolved since that
   names a test of it, never for a product cause — is no longer *Still there* and not *To do*: it shows in
   *In hand* as *Repaired, waits for a test*, with the repair, what its retest waits for, and the agent's newer
   words; the next result that reaches its check decides. **New — What to do next** on a problem's page: one
   step in plain words with its button (decide a proposal `M-<k>` first when one stops the test, create a bug
   issue, repair the test, run the tests again …) and why the other buttons would not help yet. **New — In the
   background**: a word in the header (*Working*, *<n> jobs wait*, *Idle*) opens what Quality Inspector does
   now, the jobs asked on the page, what waits for a test or a person, and the next runs. **Plain words**: the
   agent and the page explain instead of report — an id always with what it is, no internal terms, one next
   step ([dashboard-page.md](docs/dashboard-page.md) → Writing on the page); one rule for every text a person reads — ASD-STE100 as the base, explaining on top, readability wins on a clash ([reporting.md](docs/reporting.md) → **Artifact text is simple and explaining**). The problem's page starts with a few lines — its state and the last test as proof, what is wrong, how it should be, who asked for it where and when — then one next step; the rest is folded. **I did it, check it** (`recheck F-<k>`): a person says the repair is done, and Quality Inspector verifies it and tests again. The page tells the truth of the newest result: *Passes now* only when it passes, *Fails for another reason*, *Not seen now*; every problem has a next step (a scenario's text too), and a repair that ran or a proposal that waits takes **Repair the test…** away on the check's page as well. A problem is revisited at once after a job about it ends (`acted`), and after six hours for a test or environment cause. Blockers read as a sentence with the hour of the next try, their raw cause under Details; *In the background* says when its data is from, shows only what is there, and says when a job did not start; a failed press says which one and that it may be done anyway; the report names where a quote stands. The agent's job results and blocker notices: two plain sentences and the one next step. A fresh review of the problem and check pages: each now says *Why* with how sure Quality Inspector is, who wrote the expected behaviour (or that it is not recorded), the expectation the check tested with the source's own words under it, the screenshot of the failure for every open problem with where to look in words, what happened so far (newest three events, no job numbers, a draft written counts), and under the next step what it involves and what happens after. When the product may do it on purpose, the state is *A person decides* with two buttons. A check's page leads with its problem's next step, its other buttons in the menu, and offers no repair while a proposal for it waits. The next step stands right under the state, in a tinted box. The agent revisits up to five problems a run (was three), and closes by itself a problem it proved was never true (`problems.mjs dismiss F-<k> false-positive --note <evidence>`): never a product defect, and a person's Open it again undoes it. New optional key
   `max_problem_revisits_per_run` (`5`, 1–10); nothing to add to `work/CONFIG.md`.

## 4.5.1 — 2026-12-17

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Fix:** a job's button (Run, Repair, Open the issue, Run now …) with no chat beside the page got the
   platform's "Open a chat before using this artifact's buttons." and the job waited for the hourly run.
   A job's ping now goes to a platform session of its own (`job.J-<n>`), chat or no chat
   ([modules.md](docs/modules.md) → From the dashboard). **Fix:** the viewer's handoff read only a frame of
   one line before `Message: `, and the platform's frame has more lines, so no shared person's job was handed
   on; it now reads the platform's frames as they come, the owner's own from a session of its own too
   ([persistence.md](docs/persistence.md) → The viewer's handoff). No new configuration.

## 4.5.0 — 2026-12-16

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **New — where a problem's expectation comes from** ([dashboard-page.md](docs/dashboard-page.md) → Problems):
   a problem's page reads Evidence, Recommended fix, What happened, **Where the expectation comes from**,
   Assessment, What may change it. The new section shows, for each check, what states the expected
   behaviour and who wrote it — the issue's quote, author, implementers, opening and freeze time; a
   scenario's basis and the author of the issue it names; or that a person's request is the only source.
   **Behaviour change:** the rule that kept a scenario's request and its requester off the page is gone
   ([catalog.md](docs/catalog.md) → Content): who asked and what they asked are no secret. The request as
   received reaches the page (`spec_texts`, folded); a text with a credential or a token is left out on its
   own. The builder no longer drops the agent's own text that names a requester or repeats a request: a
   run's `analysis`, a result's `explanation` and `note`, a run's `trigger` (`who`, `why`), a knowledge
   rule's `statement`, `why` and `quote`, a blocker's signature, a maintenance proposal's basis. No new
   configuration.
2. Nothing to run. **Behaviour change — a scenario's expected outcome comes from a source**
   ([acceptance-criteria.md](docs/acceptance-criteria.md) → A scenario's sources): the request names the flow
   to test. Before the agent drafts a scenario's criteria, it searches the knowledge register, the target's
   issues, the profile and the operator's recorded word. Each criterion has `quote:` and `from:` (`issue #<n>`,
   `profile`, `operator <date>`, `request`, or a discovery basis). The request is the source only where none
   of them states the outcome, and the reply says so. The judge checks each quote against the saved issue
   text (`work/scenarios/S-<k>/sources/`). A knowledge rule of a scenario's criterion takes its source and
   quote from `from:`, and `knowledge.mjs learn --source S-<k>` now takes `--quote-file`. The policy hook
   allows the read `github.sh issues-all` in a channel turn (rule `channel-write`). Criteria frozen before stay
   as they are.

## 4.4.1 — 2026-12-15

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Fix:** a press done at once on the page (dismiss, reopen, a collection, a rename) said "Something went
   wrong" while the server did it — its answer carried the whole data, over the relay's 1 MiB. The answer now
   carries the data only when it fits one part; else the page loads it in parts. No new configuration.

## 4.4.0 — 2026-12-15

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **New — a test one step at a time, the product by hand, and what runs now**
   ([docs/stepping-through.md](docs/stepping-through.md)): "step <ref>[ from step <k>]" runs that check's
   test live in the Browser Panel and stops before each step ("next", "to step <k>", "run to the end",
   "stop"); "take over the product[ as <role>][ on the page /<path>]" gives the operator the product signed
   in until "give it back". Both hold the environment with `env.sh hold operator <minutes>` (a new field
   `until=` in `work/env/LOCK`, which a scheduled run respects between the operator's turns), and leave
   `work/env/TOUCHED`: the next `env.sh up` resets the product first. The dashboard shows the run that runs
   and its steps (**Now runs**), the step bar with its buttons (an admin's, `POST /api/step`), **Step through
   it** and **Use the product yourself**. **Behaviour change — the suite's config:** every suite run now
   runs with `--config qi.config.ts`, a wrapper of `work/suite/e2e.config.ts` that `suite.sh` copies from
   the definition itself (with `qi/hand.e2e.ts`) and that writes the live feed
   `work/suite/.e2e/live/<label>.jsonl`, every credential masked; the replay cache may record a test once
   more. No new configuration.

## 4.3.0 — 2026-12-15

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Behaviour change — a problem about a scenario's text:** when the judge turns a scenario's text down, the
   night's problem names the scenario in `about` (`P-<slug>`, [reporting.md](docs/reporting.md) →
   `problems[]`). Its page says first that this is no defect of the product, where the text is, why there is
   no picture, and the judge's word on each criterion with the change it asks for (the catalog now keeps the
   judge's `acs[]`); it stays open while the text is unchanged. A problem of an earlier night with no
   `about` keeps the old page until the scenario is judged again. **A problem's history:** each problem page
   has **History** in place of *Runs that found it* — the runs, changes of its words, its checks' results,
   dismissals and reopens (new file `work/PROBLEMS-history.jsonl`, append only; earlier reopens are not in
   it), the jobs about it with their result, and its bug issue's moves. A run's `next` is now a problem's
   only when the run has that one problem. A problem that no check reached says why it has no picture.
   No new configuration.

## 4.2.3 — 2026-12-15

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Fix:** the dashboard played no video over about 750 KB and could lose a large picture — each answer
   was over the platform relay's 1 MiB; a picture and a video now come in parts of 512 KiB. A report's
   screenshot now has a sharp copy (`thumbs/rep-<hash>.full.webp`, up to 1440 px wide) that a click shows
   at its full size; the catalog renders it for the suite runs it still reads, so an older run whose suite
   run is gone keeps its 720 px picture. No new configuration.

## 4.2.2 — 2026-12-15

**Upgrade:**
Nothing — `scripts/egress-rules.sh` reads the profile's `egress` each time it runs. A profile may now
list `GET` and `POST /settings/two_factor_checkup` on GitHub's web host for its sandbox user's sign-in
([black-box.md](docs/black-box.md) → **Sandbox accounts**). They are profile rules, so they land like the
other sign-in rules: **operator-only**, by hand, from `bash scripts/egress-rules.sh`.

## 4.2.1 — 2026-12-15

**Upgrade:**
1. Rebuild and republish the catalog page ([catalog.md](docs/catalog.md) → Build and publish):
   `node scripts/catalog.mjs`, and when `page_changed` publish `work/catalog/live.html` as a revision of
   `work/catalog/artifact.id` and write `page.hash`. **Behaviour change:** a blocker is no longer a band
   above every page; it shows in the page — at the top of each tab's overview, and at the top of the page
   of a test it stops. A press of a job's button no longer says *Sent*: the page cannot know if its ping
   came (the platform refuses it when no chat is open beside the page), so the toast names the job and
   says that an open chat starts it now, else the next hourly run.

## 4.2.0 — 2026-12-14

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/catalog.mjs`, and when `page_changed`
   publish `work/catalog/live.html` as a revision of `work/catalog/artifact.id` and write `page.hash`.
   **Behaviour change — the evidence stays:** the catalog now keeps each run's steps and screenshots in
   `work/catalog/evidence/` (with their thumbnails), so a problem keeps its pictures after the daily media
   sweep deleted the suite run; it writes `work/catalog/keep-runs.txt`, the suite runs of the open
   problems, which the media sweep keeps past `media_retention_days` (their video too). A suite run whose
   label a later run reused is no longer shown as an older run's evidence. A run whose suite run was deleted
   before this version keeps no pictures: its page says so and links its report. **Dashboard:** a problem's
   page tells what happened, why and what to do in sentences, the facts folded under them; a step reads its
   whole locator (the control, where it is, where the click went); a failed check says what the product did
   not do; *Keep it as it is* closes a proposal at once (but a superseded test and a step-in, which stay
   jobs); the × of a list filter shows every row again; a picture or a video closes with its × or a click
   beside it. No new configuration.

## 4.1.2 — 2026-12-14

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart`, then rebuild and republish the catalog page
   ([catalog.md](docs/catalog.md) → Build and publish): `node scripts/design-findings.mjs merge
   --noticed-only`, `node scripts/catalog.mjs`, and when `page_changed` publish `work/catalog/live.html`
   as a revision of `work/catalog/artifact.id` and write `page.hash`. **Fix:** the page could not load
   once `work/catalog/data.json` passed 1 MiB: the platform's relay refuses one answer over 1 MiB
   (`response-too-large`), so the page showed *Can't reach Quality Inspector right now. Retrying…* for
   the size of a correct answer. `GET /api/catalog` now also answers `?parts=1` (`{hash, parts, bytes}`)
   and `?part=<k>&hash=<h>` (one 512 KiB part as base64), which the page reassembles; a request with
   neither still gets the whole data in one answer for a page of an older definition
   ([docs/catalog.md](docs/catalog.md) → The server). No new configuration.

## 4.1.1 — 2026-12-07

**Upgrade:**
1. Nothing to run: the next catalog build reads the runs again. **Behaviour change — true reports:** a walk
   that stopped before its check's still (a wait or an `expect` on the way, such as a reply it waits for)
   did not reach the check, also in a test of one check: `rerun.mjs`, `features.mjs`, `render-report.mjs`,
   `suite.sh` and the catalog read the stills from the test file (`lib/walk.mjs` → `stillsOf`), and the
   catalog reads an older run by hand recorded `failed` again from its report.json as `blocked`. A raw
   failure takes the cause of the check's last judged failure only, never of a stop before the check
   (`blocked`, `environment`). An `environment` problem is not shown by a failure of no known cause, and a
   newer result that reached any check of it ends it: such a problem moves from **Still there** to **Not
   seen now** on the next build. A problem's page shows the words, the screens and the steps of one run
   (the newest run that found it); a newer result from a run by hand is one line, *Newest result*. A walk
   that did not reach its check says what the failed step expected, never the criterion's Then beside it,
   and **▶ Play the video from step k** plays from the step that failed
   ([docs/dashboard-page.md](docs/dashboard-page.md) → The walk).
   A report or a test whose first button is **Run it again** no longer shows it twice.

## 4.1.0 — 2026-12-07

**Upgrade:**
1. Nothing to run: the dashboard page is read again on every load, and the next catalog build gives
   each walk its code. **New on the page:** a problem's page and a check's **What happened** show
   **The test's code**, folded, with the line of the failed step in red, and **What is wrong** names
   that line (*In the test*). **How it should look** is now the screen the failed step should have
   reached in a run where the test passed — never a picture from before that step, which both runs
   share; a run on the same build says that the result changes from run to run
   ([docs/dashboard-page.md](docs/dashboard-page.md) → The walk, The test's code).
2. **Behaviour change — a check before its block:** `scripts/lib/walk.mjs` counts a check `passed`
   only when a check step of it ran after its still. A walk that failed on an action after a still
   `<id>: …` but before that check's block now reads the check `not-reached` (its verdict `blocked`),
   not `passed` ([docs/test-authoring.md](docs/test-authoring.md) → **One walk, several checks**). Older
   reports are read again the same way on the next catalog build and rerun.

## 4.0.0 — 2026-12-07

**Upgrade:**
1. **operator-only**, direct session: `rm -f "$HOME/work/env/RUN_MODE"` — the Slack marker of a
   "test #N" is now one file per session, `work/env/RUN_MODE.d/<session>` (`precheck.sh slack <n>`
   writes it; the policy hook reads only this session's file). An old marker grants nothing.
2. Nothing to run: `work/suite/lib/criterion.ts` is refreshed from the skeleton by every
   `suite.sh run`. Every failure inside an AC block now takes the still `<id>: the failing check`
   (its red frame only when the locator matched), and `scripts/lib/walk.mjs` blames no passed check for
   a step that failed between two checks ([docs/test-authoring.md](docs/test-authoring.md) → **One walk,
   several checks**). Older reports are read again the same way on the next catalog build.
3. **Behaviour change — issue comments:** the dedup marker gains a verdict fingerprint,
   `<!-- <marker_prefix> issue=<n> ac=<ac_hash> build=<candidate> v=<fingerprint> -->`, written by
   `render-report.mjs` with its `-data` copy; `render-report.mjs posted` checks it. A comment posted
   before this version still counts when its `-data` verdicts are the same; a changed verdict on the same
   build now posts a new comment ([docs/reporting.md](docs/reporting.md) → **Delivery**). The comment now
   shows each AC that is not verified as **Evidence → Assessment → Recommended fix** and a **What is
   needed** list.
4. **Behaviour change — guards:** `render-report.mjs` refuses (exit 2) a verdicts file that the runs or
   the rules do not allow: a `verified` without a passing candidate and a red baseline, a `failed` whose
   cause is not `product`, a non-pass entry without `expected` and `wrong`, an issue verdict against the
   rule. Correct the file from the evidence and render again. Doubt between `product` and another cause
   is now `blocked` with no cause, never `failed` ([docs/reporting.md](docs/reporting.md) → Verdicts).
5. Nothing to run — new verdicts-file fields: `analysis.problems[].owner`, `next`, `suspects`,
   `first_seen`, and a night's `not_run[]` ([docs/reporting.md](docs/reporting.md) → **The agent's
   analysis**, [docs/regression.md](docs/regression.md)). Older files read as before.
6. Nothing to run — issues run: the listing reads every page; `reports_due` and stale `in_progress` rows
   come from `work/QA.md`, also for an issue the listing does not show; a retest waits for a newer build
   than the one tested; the new kind `rerun` tests a `blocked` or `inconclusive` issue, or one tested on a
   build from before its merge, again on a newer candidate; a maintainer's comment changes the criteria
   (the fingerprint fills `work/.cache/comments.json` over the next runs and re-tests nothing on upgrade);
   a found issue whose fix merged is rechecked (`found_due[]`); a takeover's abort restores
   `work/issues/<n>/claim.json`. A delivery blocker can name its issue (`blockers.mjs open --scope
   delivery --test #N`) and then holds only that report ([docs/issue-qa.md](docs/issue-qa.md)).
7. Nothing to run — Slack: every way a "test #N" turn ends has its reply ([docs/slack.md](docs/slack.md) →
   **The replies**); its quota is counted once the lock is held.
8. Nothing to run — triage: a heal needs `check-asserts.sh --heal-check` and stores its diff at
   `work/heals/<utc>-<file>.diff` (the first heal creates the folder); a changed visible name needs an
   issue or pull request. Each test has its own window (`changes.sh window`), with merged pull requests and
   `via_pr` issues; a failed change list or an open `outdated`/`predicted` row makes a failure
   `needs-review`. A `kept` maintenance row stops the same proposal (`--reopen` overrides). `env.sh keep
   regression-<c>` refuses while another build runs ([docs/triage.md](docs/triage.md)).
9. Nothing to run — found issues: the body is **Evidence**, **Assessment**, **Recommended fix**, then
   **Done when** and **When the fix is ready**; `issue-draft.mjs` refuses a ref whose cause is not the
   product (exit 3). Drafts that exist stay as written ([skills/create-issue](skills/create-issue/SKILL.md)).
10. Nothing to run — a dashboard job started before this version has no session: it is closed only past
    `max_wallclock_min_per_issue`. The audit no longer opens a definition-repository issue: a definition
    defect is a draft in its chat summary.
11. Build the catalog once (`node "$HOME/scripts/catalog.mjs"`) and publish the dashboard when it says
    `page_changed`: both pages now read the problems from the data. Each problem gets a fingerprint key
    (its cause and the checks it is about) and keeps its F-number; a dismissal by its old words still
    holds. A raw run's failure without a cause takes the check's last judged cause, else none — never
    the product's by default; a test the night did not run shows as **Not run**, never as a pass; a
    problem whose checks are retired shows as **Replaced**; **Create a bug issue…** shows only for a
    product cause ([docs/catalog.md](docs/catalog.md), [docs/dashboard-page.md](docs/dashboard-page.md)).
12. Nothing to run: each delivery now keeps its revision's own link in `report-<hash>-<candidate>/artifact.run`
    (`<shareUrl>?v=<version>`, written only when it shows that run's build), and the dashboard opens it for
    that run. A run delivered before this version still links the issue's newest report and says so
    ([docs/reporting.md](docs/reporting.md) → Delivery step 1).

## 3.83.0 — 2026-12-03

**Upgrade:**
1. Nothing to run: the dashboard page is read again on every load. **New on the page:** a test's page
   offers **Create a bug issue…** for its checks that fail (a failure with no cause of its own is the
   product's), and a failing check's open row its buttons; a test's runs open in place;
   **Repair the test…** asks first and takes the person's words; a check's page shows **What happened**
   in its newest run, and each section says whether it is expected, the test's plan or what the product did.
   A `do dashboard job` of `repair <ref>` may carry a `note`: the repair's basis `operator: <words>`
   ([docs/on-demand.md](docs/on-demand.md)).
2. **Behaviour change — a bug issue always starts with research** ([skills/create-issue](skills/create-issue/SKILL.md)
   → **Research**): every issue of the target, open and closed (`github.sh issues-all`, the issues endpoint
   the kit allows already: no egress change), the pull requests' text, the product knowledge, the
   maintenance queue, the UI map and runs again, recorded as `research` in `draft.json`. `github.sh
   create-issue` refuses a draft without `research`, and one whose decision is not `clear` or `reappeared`
   unless `--again` (`unsearched`: GitHub could not be read completely, is one of them). A draft in `work/found/` written before this version has no research: draft it again
   (`node "$HOME/scripts/issue-draft.mjs" "<its refs>"`) before it is opened; nothing else to migrate.
3. Nothing to run: the catalog build now also reads the issues that carry `found_label` and the pull
   requests that close them, so the dashboard shows where each bug issue stands (open, assigned, being
   fixed, closed). The Problems tab's **Still there** is now **To do** and **In hand**.
4. Nothing to run: a dismissal records the role of who pressed and their words. `work/PROBLEMS.md`,
   `work/design/DISMISSED.md` and the new `work/findings/DISMISSED.md` (validation, property and stress
   findings, dismissed on the page or by `modules.sh dismiss`) have the columns `| id | dismissed_utc |
   reason | by | note |`, the findings' file also `fingerprint` (a dismissal holds only for the same
   finding); older rows read as they are. The catalog build keeps two new files:
   `work/catalog/problem-ids.json` (each problem keeps its F-number; the first build takes today's numbers)
   and `work/catalog/bugs.json` (each bug issue's stage, for the bell). New in the data: `problem_ids`,
   `alignment` (C-k), `pages[].map_build`, `maintenance[].run`. Product → **Findings** shows the
   validation, property and stress results.

## 3.82.0 — 2026-12-03

**Upgrade:**
1. Nothing to run: `work/KNOWLEDGE.md` starts with the first rule the agent learns, and the dashboard page
   is read again on every load. **New:** the product knowledge ([docs/knowledge.md](docs/knowledge.md)) —
   what the product should do, why, on whose word (an issue, a pull request's text, a scenario, the
   operator) and how that changed, against what the product does. An issue run learns its criteria and
   observes its verdicts; a night learns the completed issues no issue run tested, looks at what a build
   added that nobody asked for, and observes its results; the Change radar learns from merged pull
   requests. Product → **Knowledge** shows it as a wiki, a topic a page, with its warnings.
2. **Behaviour change:** with `product_knowledge: enabled` (the default), the Change radar reads a merged
   pull request even when no recurring test can be affected (`learn: true` in `prs_due`). `- product_knowledge: disabled` in `work/CONFIG.md` turns all of it off.
3. **New maintenance kind `outdated`:** a test that checks a rule a newer requirement replaced. It closes
   by itself once the test checks a current rule. The weekly audit adds the `knowledge` check.

## 3.81.0 — 2026-12-03

**Upgrade:**
1. Nothing to run: **new**, the issues run compares each pull request that closes the issue with the
   frozen criteria after the freeze, and names a conflict `C-<k>` in the report, the issue comment (ids
   only) and the chat summary — never a criterion or a verdict change
   ([docs/pr-alignment.md](docs/pr-alignment.md)). Its files: `work/issues/<n>/alignment-<ac_hash>.md` and
   the ledger `work/ALIGNMENT.md` (`scripts/alignment.mjs`), created on first use; the audit checks it (`alignment`).
2. **Behaviour change:** the freeze also reads the issue's description beside its `Done when` and opens a
   `Q-<k>` where they contradict ([docs/acceptance-criteria.md](docs/acceptance-criteria.md) → Contradictions);
   the `ac_hash` does not change.
3. **Behaviour change:** the Change radar reads the pull requests also with no recurring test, and its
   worklist adds `alignment_due[]` and `alignment_channel`. `github.sh prs` adds `closes` and `criteria`; a
   pull request with a criteria section is due for the radar once more, as its text hash now covers it.
4. Offer `alignment_alerts: enabled` (default `disabled`): one Slack message per pull request that states
   what its issue does not allow, to `regression_channel`, else `slack_channel`.

## 3.80.0 — 2026-12-02

**Upgrade:**
1. Nothing to run: the page is read again on every load. A walk's steps show **Where the time went** (each
   step as long as it took, the slowest named), the video's dialog shows the steps beside the video and on
   a rail under it, and a check's page shows **The check in pictures** — its Given, When and Then each with
   its screenshot ([docs/dashboard-page.md](docs/dashboard-page.md) → The page). The data does not change.

## 3.79.0 — 2026-12-02

**Upgrade:**
1. Replace `work/suite/lib/prepare.ts` with `scripts/suite-skeleton/lib/prepare.ts`, and copy the entries of
   the old file's `STEPS` list into the new one unchanged. Then `bash "$HOME/scripts/suite.sh" run
   smoke-prepare --tag smoke` once: the sign-in setup must still pass. The preparation can now name an
   operator credential the profile declares as a param (`{LITELLM_CURVE_BENDER_TOKEN}`); `suite.sh`
   exports their names as `QI_OPERATOR_CREDENTIALS`.
2. Nothing else to run: the dashboard page is read again on every load, and the next catalog build
   adds `preparation`.
3. **Behaviour change:** a `setup` step-in ([docs/stepping-in.md](docs/stepping-in.md)) uses the operator
   credentials of `work/env/credentials.env` that the profile declares, beside the lent model. When the
   product refuses a value, the agent diagnoses it: it tries the other values, renders the install again
   with `env.sh up <build>` when a credential changed after the install, and blocks with the value's
   name and the product's answer only when every value is refused. A step-in that worked goes into the
   preparation at once, by the agent (`work/MAINTENANCE.md` state `applied`); the run's summary says it,
   and Settings → **The preparation** lists it with **Remove it** (`remove M-<k>`, state `removed`). A
   `flow` step-in still waits for a person's word. An open `prepare` proposal stays open for the operator.
4. **New, optional for a profile:** the helm-k3s engine fills `{{cred:<NAME>}}` with an operator
   credential and applies an overlay `when: "@cred:<NAME>"` while it is filled
   ([engines/helm-k3s/README.md](engines/helm-k3s/README.md) → Placeholders), so a profile can give the
   product a key at install, and a key the operator changes reaches the product with the next `env.sh up`.

## 3.78.1 — 2026-12-02

**Upgrade:**
1. Nothing to run: the page is read again on every load. **Behaviour change:** a problem on the
   dashboard is **Still there** while a check it names still fails on its newest result, from any run —
   **Run the tests again** (a run by hand) counts the same as an issue's run or a night — and not for
   another known cause; when its checks pass, it moves to **Not seen now**. A problem that names no
   check follows the newest run of its kind for the same issue or scenario, no longer the newest run of
   its kind for any issue. A result with no cause of its own (a run by hand writes none) takes it from its
   verdict, so a check that now fails in the product does not keep an environment problem open.
2. **Behaviour change:** a problem's page shows the problem as it is now: the newest run's words, only the
   checks that still fail with the screenshots of their newest run (a run by hand too), one line for the
   checks that pass now, and **Run the tests again** for the failing ones. A problem not seen now folds the
   steps of when it was found ([docs/dashboard-page.md](docs/dashboard-page.md) → Problems).

## 3.78.0 — 2026-12-02

**Upgrade:**
1. Nothing to run: the page is read again on every load. A click on a notification in the bell goes to
   what it is about and makes it flash ([docs/dashboard-page.md](docs/dashboard-page.md) → Notifications).

## 3.77.0 — 2026-12-02

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the server gets **Send again**
   (`POST /api/jobs/J-<n>/ping`) and gives each job the time its ping last went (`sent`). A job that
   still waits two minutes after its ping shows *Quality Inspector did not start it.* and **Send again**
   to its presser and to an admin. `work/dashboard/jobs.jsonl` gets a new row, `pinged`, which changes
   no state; older rows read as before.
2. Nothing else to run. The issues run now hands on a dashboard job whose ping was lost — still queued
   15 minutes after its ping — to a fresh session (`<qi-job-handoff>`; the policy hook lets a scheduled
   run send that one shape for a job `jobs.jsonl` holds as queued), and closes one it handed on three
   times as failed, with why ([docs/persistence.md](docs/persistence.md) → **A job that waits**). Jobs
   that wait now get handed on by the next issues run. A job whose ping comes twice runs
   once: the second ping finds it started and ends with no write.

## 3.76.0 — 2026-12-02

**Upgrade:**
1. Nothing to run: the page is read again on every load. **New command** `correct S-<k>` — a dashboard
   job whose `note` is a person's correction of a scenario ([docs/on-demand.md](docs/on-demand.md)). A
   run's page now shows the buttons of a result that needs a person, and a scenario's `needs-review`
   check offers **Correct the scenario…** and **Create a bug issue…**. **Open the check** opens the check
   in a dialog over the test's page. A run by hand of several checks of one test ("run <ref>, <ref>…")
   shows as one run, not one per check; a list of runs opens a run by a click anywhere on its line.
   **About this test** shows the steps as action and result, who acts said once. The agent writes a
   `@qi-scenario` line as `The <role> <verb> …; <what the product does>.`
   ([docs/test-authoring.md](docs/test-authoring.md)); older files show the same way. An issue whose QA
   label is on its pull request only shows its author, title and state (from the issue the run kept). A
   test's row in the Tests list shows only where it came from, its last run and who implemented it; a
   problem's row names the test (`#42`, `S-22`), not its checks; a run's row has no *Took*. **People** is
   a page of its own in the person's menu, no longer a part of Settings.
2. **New, optional profile command** `bin/build-info <build>` ([docs/profile-contract.md](docs/profile-contract.md));
   the helm-k3s engine has it. `env.sh up` keeps its answer in `work/builds/<build>.json`, and a build's
   page shows its version, commit (a link), publish time, the builds around it, its tests, issues,
   problems and screen changes. Nothing to run: a build gets it the next time it is installed.
3. Each tab's help starts with a diagram of its flow (who acts at each step), and Tests, Runs and How it
   works show **The states of a result**: Passing, Failing, Needs a look, Blocked (Not testable among
   them) and Not run yet, what each means and what a person does next.
4. **Behaviour change:** every run's steps, screenshots and video are on the dashboard, its report
   published or not — a run by hand ("Run it again") and a feature run included, from their suite runs.
   The daily media sweep keeps the raw run of a run by hand or a feature run while its record in
   `work/reruns/` stays: it is that run's only evidence. `work/suite/.e2e/runs/` grows with them.

## 3.75.0 — 2026-12-01

**Upgrade:**
1. `bash "$HOME/scripts/suite.sh" init` — once: it adds `work/suite/lib/prepare.ts`, the preparation with
   no step (missing files only).
2. In `work/suite/tests/auth.setup.e2e.ts`, add `import { prepare } from '../lib/prepare.js';` under the
   imports and `await prepare(role, { agent, app });` right before `await session.save(role);` — as in
   `scripts/suite-skeleton/tests/auth.setup.e2e.ts`. Then `bash "$HOME/scripts/suite.sh" run smoke-prepare
   --tag smoke` once: the sign-in setup must still pass.
3. **Behaviour change:** a test that stops before its check on a screen it did not expect gets a step-in
   ([docs/stepping-in.md](docs/stepping-in.md)): the agent does the one-time set-up the product waits for, or
   the missing step in a copy of the test, the test goes on to its check, the result carries `intervened`
   and the dashboard marks it *Stepped in*, and a proposal of the new kind `intervention` (proposal
   `prepare` or `rewrite`) asks whether the test does it alone next time. `work/MAINTENANCE.md` keeps its
   format.

## 3.74.0 — 2026-12-01

**Upgrade:**
1. Nothing to run: the page is read again on every load, and the next catalog build gives the data its new
   fields. **Behaviour change** for the agent: a test file's doc comment gets `@qi-scenario` — the test in
   plain words, a `- ` line each, from the user's side ([docs/test-authoring.md](docs/test-authoring.md));
   a file without one gets it the next time a run writes or repairs it. A criteria file's criterion gets a
   `from:` line — where in the issue its words stand ([docs/acceptance-criteria.md](docs/acceptance-criteria.md));
   older files stay. A verdict entry that is not a pass gets `expected` beside `wrong`: what the agent
   expected and what was there instead, in its own words ([docs/reporting.md](docs/reporting.md) → What is wrong).
   The dashboard: Tests and Runs open on **All**; Tests has the filter **Regression**; **About this test**
   starts with the test in plain words, its values short with the explanation in the tooltip and the
   closing PR as a link; a check's row opens its criterion in place; a criterion shows its **Source**; a
   report names its test above the title.

## 3.73.0 — 2026-11-30

**Upgrade:**
1. Nothing to run: the page is read again on every load, and the next catalog build gives the data its
   tests (`suites`), each issue's people (author, assignees, the pull requests that close it) and
   `work/catalog/closers.json`. **Behaviour change:** the Tests tab lists what is written as a test, one row
   per issue's or scenario's test, on the pages **From issues**, **Product scenarios**, **Requested**,
   **Proposed by QI** and **All**; *Nightly* is a row's fact, *Needs a change* the filter **Needs a decision**,
   *Features* moved to Product. A criterion with no test is on **Product → Criteria**, never a test.
   The dashboard names people: the issue's author, who implemented it (the closing pull request's
   author and assignees — `lib/pr-text.mjs` now reads them), who answers for the test. A profile
   scenario's file may name its owner (`owner:`, [docs/profile-contract.md](docs/profile-contract.md)).
   **Behaviour change:** the deploy gate reads a labelled pull request's closing keywords in its whole
   title and body, not only in the sanitized 2000 characters; one in an HTML comment or code is no
   reference. An issue that a long pull request closes can become due on the next issues run.

## 3.72.0 — 2026-11-25

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the server renames a test at once
   (`rename <ref> to: <name>`, a row of `work/TEST-NAMES.md`) and shows the new name. It must say `ok`.
2. Nothing else: the page is read again on every load, and the next catalog build gives each test its
   `case` and each run its `walk` (`scripts/lib/walk.mjs`). **Behaviour change:** a test can check several
   criteria on one walk ([docs/test-authoring.md](docs/test-authoring.md) → One walk, several checks);
   each criterion gets its own result, and a check that the walk did not reach is `blocked`.

## 3.71.0 — 2026-11-25

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the server gives each caller a role (admin,
   developer, tester, viewer — `work/dashboard/PEOPLE.md`, kept on Settings → People), records work as jobs
   `J-<n>` (`POST /api/jobs`, `work/dashboard/jobs.jsonl`) and serves the notifications. It must say `ok`.
2. Nothing else: the page is read again on every load. A press now does its work at once, as on Design Desk:
   no chat draft. The agent does `do dashboard job J-<n>` as `scripts/dashboard/jobs.mjs` says the role may,
   without asking again ([docs/on-demand.md](docs/on-demand.md)). **Behaviour change:** a person the
   dashboard is shared with is a viewer, and reads only, until an admin gives them a role; an older page's
   bare command from a shared person is declined.

## 3.70.0 — 2026-11-25

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the server gives each chat message the
   page's own session (`ping_conversation`) and a scenario request its own page (`request: true`, its
   progress from `work/SCENARIOS.md` and `work/scenarios/S-<k>/`). It must say `ok`.
2. Nothing else: the new page (`scripts/dashboard/page.html`) is read again on every load. Its chat is
   one session per page, as on Design Desk; a scenario sent from Ask for a test opens its own page
   `A-<n>` on Tests → Scenarios. The agent links that row to its scenario with
   `asks.mjs link A-<n> S-<k>` ([docs/scenarios.md](docs/scenarios.md) → The pipeline, step 2); a request
   from before has no link and shows only Sent and its answer.
3. `asks.mjs find` takes the command only from a file now (`--command-file <file>`, written with the file
   tool); `--command` is refused. A command can hold a person's free text, which never goes on a shell
   command line ([docs/on-demand.md](docs/on-demand.md) → "answer dashboard question").

## 3.69.0 — 2026-11-25

**Upgrade:**
1. Nothing to run: the product is one installation that stays up between runs
   ([docs/nested-env.md](docs/nested-env.md) → **One running product**). The regression, modules and
   discovery runs and an on-demand scenario start with `env.sh up <candidate>` and no reset — an
   upgrade in place. A run that ends with a reset brings the candidate back up before it unlocks.
2. Nothing to run: on the `helm-k3s` engine `env.sh reset` keeps the images, as `up` does, and removes
   them only below `prune_below_gi` free — the install after a reset pulls nothing it already has.

## 3.68.0 — 2026-11-25

**Upgrade:**
1. Nothing to run: the new page (`scripts/dashboard/page.html`) is read again on every load, and the next
   catalog build passes a verdict entry's new optional `wrong` ([docs/reporting.md](docs/reporting.md) →
   **What is wrong**). A failure shows its screen first with only what is wrong, how it should look where
   the test passes, and the steps folded.
2. Nothing to run for the reworks: from this version a step before a frozen block that no longer works is
   never rewritten alone. The night proves a new way in a copy, the test stays `needs-review`, and a `rework`
   proposal carries the diff and `work/maintenance/M-<k>.json` — the old and new steps, the issue or pull
   request behind it, or `"spec": false` ([docs/triage.md](docs/triage.md) → **Reworking the steps before
   a block**). An open `rework` row from before stays valid; its page shows the basis and the diff only.
3. Nothing to run: a test's page shows its steps on the product map's screens, the control each step uses
   or checks marked, and plays them, also before the test's first run
   ([docs/dashboard-page.md](docs/dashboard-page.md), the walk on the map).

## 3.67.0 — 2026-11-25

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the server writes the operator's
   `dismiss F-<k> [as <reason>]` and `reopen F-<k>` (a dashboard problem, `work/PROBLEMS.md`, made on the
   first dismissal) and gives the page the dismissed problems. It must say `ok`.
2. Nothing else: the page's commands gain `dismiss F-<k>`, `reopen F-<k>` and `delete <test ref>`
   ([docs/on-demand.md](docs/on-demand.md)), read from `scripts/catalog/viewer.html` as always. The new page
   (`scripts/dashboard/page.html`) is read again on every load; it shows a profile scenario as `P-<n>`, its
   slug on its page.

## 3.66.0 — 2026-11-25

**Upgrade:**
Nothing to run by hand. The interactive dashboard (`dashboard_interactive: enabled`) is now the new
page `scripts/dashboard/page.html`: `scripts/catalog.mjs` writes it as `work/catalog/live.html`, so
the next catalog build gives `page_changed: true` and the run publishes it in place of the old page
([docs/catalog.md](docs/catalog.md) → **Build and publish**). To see it before the next issues run,
build and publish the catalog now. The static dashboard (`disabled`) stays the old page
`scripts/catalog/viewer.html`.

## 3.65.1 — 2026-11-24

**Upgrade:**
Nothing — the page (`scripts/dashboard/page.html`) is read again on every load and is not published yet. A
preview artifact published from it must be republished to pick the fix up.

## 3.65.0 — 2026-11-24

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: `GET /api/me` gives the dashboard's share
   link (`work/catalog/artifact.url`) for the new page's **Copy link**. It must say `ok`.
2. Nothing else: the page's commands gain `send issue draft <id>[ for the architect]`, `revise issue
   draft <id>` and `discard issue draft <id>` ([skills/create-issue](skills/create-issue/SKILL.md) →
   step 4), read from `scripts/catalog/viewer.html` as always. The next catalog build adds the waiting
   bug issue drafts (`drafts`) and each report screenshot's step (`at`). A draft written before this
   version has no `utc`: its `draft.json`'s time stands for it.

## 3.64.2 — 2026-11-24

**Upgrade:**
Nothing — the new page (`scripts/dashboard/page.html`) is read again on every load and is not published yet.

## 3.64.1 — 2026-11-24

**Upgrade:**
Nothing — the new page (`scripts/dashboard/page.html`) is read again on every load and is not published yet.

## 3.64.0 — 2026-11-24

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" restart` — once: the dashboard server gets a report's video in
   parts (`GET /api/videos/<id>`) and the operator's own settings (`POST /api/settings`, written through
   `modules.sh`; [docs/modules.md](docs/modules.md) → Control). It must say `ok`.
2. Nothing else: the next catalog build numbers the runs (`R-<n>`, kept in `work/catalog/runs.json`) and
   names each report side's video. The new page (`scripts/dashboard/page.html`,
   [docs/dashboard-page.md](docs/dashboard-page.md)) is not published yet; the published dashboard stays.

## 3.63.0 — 2026-11-23

**Upgrade:**
1. `bash "$HOME/scripts/dashboard-service.sh" install` — once: the dashboard's server, a Login item
   (`quality-inspector-dashboard`, `kit.yaml` → `startupItems`, which only an agent created from the kit
   gets by itself). It must say `ok`.
2. With `dashboard_interactive: enabled`, nothing more: the next catalog build writes
   `work/catalog/data.json` and `live.html`, `page_changed` is true, and the build publishes `live.html` as a
   revision of the same interactive artifact — its link and sharing stay. From then on the page asks the
   server for its data, pictures and the agent's state, and a run publishes nothing
   ([docs/catalog.md](docs/catalog.md) → The server). With `disabled`, the static page stays as it was;
   offer the operator `dashboard_interactive: enabled` when they have Interactive artifacts on.

The dashboard now has Design Desk's look ([docs/catalog.md](docs/catalog.md) → The look); the places of its
controls did not change.

## 3.62.0 — 2026-11-23

**Upgrade:**
1. Nothing to run — docs are re-read per run, and `work/ESCAPES.md` and `work/RISKS.md` are made by the first
   `scripts/escapes.mjs intake` and `scripts/risks.mjs add`. An issue run now checks the risk rules its issue
   meets as explorations of heuristic `risk`; a new rule runs in `observe` (counted, not shown) until the
   operator's "enforce R-k" ([docs/risks.md](docs/risks.md)). The weekly audit adds the `escapes` and `risks`
   checks; a problem of the analysis may carry `pre_existing: true`, shown as "Pre-existing"
   ([docs/reporting.md](docs/reporting.md)).
2. **Offer** `incident_desk: enabled` with `incident_desk_channel` and `incident_desk_bot` when an Incident
   Desk agent (it traces the product's bugs and incidents to their issues) writes in a conversation this
   agent is bound to: its escaped-defect messages are recorded, their phase named and answered once
   ([docs/escapes.md](docs/escapes.md)); then `bash "$HOME/scripts/verify-onboarding.sh" --config`.
3. Nothing to run — `work/benchmark/cases.json` takes escape cases (`expected.bug`), graded stage by stage;
   the score adds `escape_recall` and `lost_at` ([docs/benchmark.md](docs/benchmark.md) → **Escape cases**).

## 3.61.0 — 2026-11-23

**Upgrade:**
1. `bash "$HOME/scripts/suite.sh" init` — installs the pinned `fast-check` into `work/suite` (idempotent).
2. Offer, never enable: `property_checks` (`disabled`; a cadence) turns on the property module — invariants
   tried with many generated inputs through the API, the CLI or the UI, a failure shrunk to the smallest one
   ([docs/property.md](docs/property.md)); its tunables `property_runs`, `property_max_properties`,
   `property_max_seconds` keep their defaults. Re-run `scripts/verify-onboarding.sh`.
3. **Operator-only**, with `design_desk_findings: enabled`: the Design Desk's owner accepts the new
   `Check: property` value first ([docs/design-checks.md](docs/design-checks.md) → **4. To the Design Desk**).

## 3.60.0 — 2026-11-23

**Upgrade:**
Nothing to run — the kit's `scripts/catalog.mjs` and `scripts/catalog/viewer.html` come with it; the next
catalog build publishes the new page. A report opens on the dashboard as a panel of its own — the steps,
the errors and the screenshots of each test — and no longer in a new window; the video stays in the
report artifact, which the panel links ([docs/catalog.md](docs/catalog.md) → **The report on the page**).
The first build renders the reports' screenshots into `work/catalog/thumbs/rep-*.jpg` once.

## 3.59.0 — 2026-11-04

**Upgrade:**
Nothing to run — the kit's `scripts/catalog/viewer.html` comes with it; the next catalog build publishes
the new page. Runs → **Problems found** lists every problem that the test runs found, one time each,
from the data the page already has ([docs/catalog.md](docs/catalog.md) → Content).

## 3.58.0 — 2026-11-03

**Upgrade:**
Nothing to run — docs are re-read per run, and the kit's `scripts/catalog/viewer.html` and
`scripts/modules.sh` come with it; the next catalog build publishes the new page. The dashboard has five
sections (Home, Tests, Runs, Product, Modules) in place of twelve tabs; an old address (`#v=catalog`, …)
still opens its view. Its new command `look into what needs attention` ([docs/on-demand.md](docs/on-demand.md))
and `show blockers` / `retry B-<k>` are page commands now, so a shared viewer's press of them goes to a
fresh session like the others ([docs/modules.md](docs/modules.md) → Control). `CLAUDE.md` → **How you
decide**: `docs/` is the usual way, not a script; the invariants and the trust boundary do not change.

## 3.57.0 — 2026-11-03

**Upgrade:**
Nothing to run — docs are re-read per run, and the kit's `scripts/precheck.sh` and
`scripts/preflight.sh` come with it. A pre-flight that cannot build its worklist (for example "issue
listing failed for the target repository") now opens or hits the `preflight` row of its mode in
`work/BLOCKERS.md`: the Precheck declines the occurrence until the second failure in a row, which wakes
the run once for the `opened` notice; the mode's next worklist resolves the row
([docs/autonomy.md](docs/autonomy.md) → **A pre-flight error**). The dashboard shows the open blockers
first in Overview → Needs attention ([docs/catalog.md](docs/catalog.md) → Content).

## 3.56.0 — 2026-11-03

**Upgrade:**
1. Nothing to run — docs are re-read per run, and `work/BLOCKERS.md` is made by the first
   `scripts/blockers.mjs open`. From now on a failure the agent cannot repair is registered with its
   owner and its one repair, and the pre-flight holds the work it stops (installs, report retries, a
   recurring test) with a growing back-off, released early by a change of the kit, `work/CONFIG.md`,
   the profile or the credentials file ([docs/autonomy.md](docs/autonomy.md)). Every worklist that
   installs, and the issues one, carries `blockers`; the nightly one `held_tests[]`. Seed the register
   from `work/LESSONS.md` only by the next failure that meets it — never by hand.
2. **Offer** `blocker_alerts: enabled` (default `disabled`) when `regression_channel` or `slack_channel`
   is set: one message there when a cause stops the agent's work and one when it is resolved; then
   `bash "$HOME/scripts/verify-onboarding.sh" --config`.
3. Nothing to run — the analysis' problems carry a `severity` (`critical` | `high` | `medium` |
   `low`; [docs/reporting.md](docs/reporting.md) → **The agent's analysis**); the report and the
   dashboard show it, an older run shows none.

## 3.55.0 — 2026-11-03

**Upgrade:**
`rm -f "$HOME/work/.cache/radar-since"` — the cut mark is no longer read; nothing else to run, docs
are re-read per run. The Change radar now lists the pull requests updated in the last
`radar_window_days` days (new key, default `3`; `module radar set radar_window_days=<n>`), newest
first, and never reads one updated before that; the pre-flight writes the ledger row of a pull
request with nothing to judge itself, so a run where no pull request names a recurring test is
declined and costs no model step ([docs/radar.md](docs/radar.md) → **The window**).

## 3.54.1 — 2026-11-02

**Upgrade:**
Nothing to run — docs are re-read per run. The docs say each rule once and link to its home;
no rule, key or default changed. Shared script helpers moved to `scripts/lib/util.mjs` and
`scripts/lib/state.sh`.

## 3.54.0 — 2026-11-02

**Upgrade:**
Nothing to run — docs are re-read per run. Each new run's file records who started it, from
where and why (`trigger`, [docs/reporting.md](docs/reporting.md) → **Who started the run**), and
the dashboard's Runs show it, a person's name included; an older run shows "not recorded".

## 3.53.1 — 2026-11-01

**Upgrade:**
Nothing to run — docs are re-read per run. A pull request build's UI map now goes to
`work/design-checks/pr-<n>/<build>/map`, never `work/inventory/` ([docs/design-checks.md](docs/design-checks.md) → **1**).

## 3.53.0 — 2026-10-31

**Upgrade:**
1. Nothing to run for an instance whose profile has no `ux_signals` entry: the new
   `ux-signals` module stays off ([docs/ux-signals.md](docs/ux-signals.md)). It reads how real
   users fare in the product's UI from the endpoint the profile names, replays the worst signals
   on the build they ran, and keeps the judge-confirmed ones as design findings (source `field`).
   When the profile has the entry, **offer** it to the operator once: `module ux-signals set
   ux_signals=daily` (or `weekly`) switches it on ([docs/modules.md](docs/modules.md) →
   **Control**). Before that: **operator-only** — the install that collects the data (DAM: its
   DEV install, for GDPR), as the `profile.<key>` the profile's endpoint names (`- profile.<key>:
   <host>` in `work/CONFIG.md`), the egress rule the profile's `egress` lists for the endpoint
   (`GET`, that host and path), and the API key in the `E2E_<NAME>` line of
   `work/env/credentials.env` (`bash "$HOME/scripts/env.sh" init` adds the empty line; fill it in
   the agent's files, never in chat); then `bash "$HOME/scripts/verify-onboarding.sh" --config`.
2. Nothing to run — the design register's findings go to the Design Desk on the path of 3.52.0:
   "send D-`<k>` to design", the Design view's button and, with `ux_handoff: auto` (default
   `manual`), the judge-confirmed field findings go through `design-outbox.mjs`, under its gate
   (`design_desk_findings`, `design_desk_channel`, `design_desk_bot`, the cap and the floor), each
   Ref once ([docs/ux-signals.md](docs/ux-signals.md) → **6. Handoff to Design Desk**). Offer
   `ux_handoff: auto`, never set it unasked.
3. Nothing to run — the UI map records the visible `data-testid` values from the next mapping on
   (`testids`); the module's "unused controls" need a map made by 3.53.0 or later.
4. Nothing to run — a profile may implement `bin/versions --resolve <build>`
   ([docs/profile-contract.md](docs/profile-contract.md)); the helm-k3s engine does: it maps a
   build id the product reports (a chart `appVersion`, `0.2.25-dev-<sha12>`) to the chart tag it
   installs, read from the registry's chart metadata and kept in `work/env/app-versions.json`. It
   makes the same `/v2` manifest and blob requests as `helm pull`: no new egress rule. A build no
   published chart has is kept signal-only, never replayed on another build.

## 3.52.0 — 2026-10-31

**Upgrade:**
1. Nothing to run — docs are re-read per run; off by default, both cost nothing. Two testing modules
   join the modules run ([docs/design-checks.md](docs/design-checks.md)): the inconsistency radar
   (`consistency_radar`; `weekly` is enough) and the design check of each pull request that carries
   `design_label` (default `qa:design`) — on the first main build after its merge, or before it on its
   own build where the profile names one (`bin/versions --prs`; the helm-k3s engine reads
   `engine_config.pull_requests`, [docs/profile-contract.md](docs/profile-contract.md)) — (`design_checks`).
   Offer them to the operator (`module consistency set consistency_radar=weekly`, `module design-check
   set design_checks=enabled`); never switch them on yourself. The product's repository labels its UI
   pull requests. Cost when on: about a minute per changed screen (a pull request's own build adds an
   install, 15–25 min), the radar a few seconds per screen — no model step in either.
2. Opt-in, off: `design_desk_findings: enabled` with `design_desk_channel` (the Slack conversation the
   Design Desk agent listens in) and `design_desk_bot` (its bot's `U…` id) sends each design finding
   once, as an automated test finding, at most `design_desk_max_per_run` (5) a run at or above
   `design_desk_min_severity` (`medium`). Offer it only where a Design Desk agent runs; then
   `bash "$HOME/scripts/verify-onboarding.sh" --config`. Up to 5 screenshots a run to look at (≈ 3–5k
   tokens each).

## 3.51.0 — 2026-10-30

**Upgrade:**
1. Nothing to run — docs are re-read per run and the policy hook runs from the checkout. A
   person the operator shared the interactive dashboard with may now use every control of the
   page: a scenario request runs in their turn, as before; every other command of the page goes
   to a fresh session by the viewer's handoff, where each confirmation waits for the operator
   ([docs/persistence.md](docs/persistence.md) → **Handoff**). Tell the operator once: share the
   dashboard only with people trusted to open issues, switch modules and promote tests
   ([docs/modules.md](docs/modules.md) → **Control**).

## 3.50.0 — 2026-10-30

**Upgrade:**
1. Run `bash "$HOME/scripts/hooks/install.sh"` once in the direct session: it registers the
   SessionStart hook `scripts/hooks/resume.sh`. From the next session after a VM restart (the
   platform hibernates an idle VM), the product comes back at the build it ran, in the background
   ([docs/nested-env.md](docs/nested-env.md) → **After a VM restart**). Do not install a boot
   service for this. The audit's `resume_hook` check warns until the hook is registered.

## 3.49.0 — 2026-10-30

**Upgrade:**
1. Nothing to run — docs are re-read per run, the dashboard is rebuilt by the next catalog
   publish. Its new "Run it again" buttons send `run <ref>, <ref>…` (up to 20 test cases),
   `recheck VAL-<k>` and `test scenario <slug>` ([docs/on-demand.md](docs/on-demand.md),
   [docs/validation.md](docs/validation.md) → **Recheck**); "Repair this test" now shows.

## 3.48.0 — 2026-10-30

**Upgrade:**
1. Nothing to run for an instance whose profile declares no `operator_credentials` — the key is
   optional and a profile without it behaves as before. When the profile declares one, run
   `bash "$HOME/scripts/env.sh" init` once (it only adds missing lines and never touches a
   value; with the file already there the engine's init does nothing else), then
   `bash "$HOME/scripts/verify-onboarding.sh" --config`. Each value then has an `E2E_<NAME>`
   line in `work/env/credentials.env`, reported as set, missing (required) or missing
   (optional) ([docs/profile-contract.md](docs/profile-contract.md) → `operator_credentials`).
   The operator fills it in the agent's files, never in chat. A name needs a `PASSWORD`,
   `TOKEN`, `SECRET` or `KEY` segment, so its value is masked; one without is not seeded.
2. Nothing to run — `scripts/lib/secrets.mjs` masks a value whose name ends in `KEY` too, in
   every run artefact and in the `work_repo` snapshot, so a line an operator filled as
   `..._KEY` no longer has to be renamed to `..._TOKEN` to stay out of them.

## 3.47.0 — 2026-10-30

**Upgrade:**
1. Nothing to run. Under `nested_target: auto` a profile that sets `engine_config.kvm` now runs
   in a platform Environment too, when this VM has `/dev/kvm` and the new Environment has it as
   well; an Environment without the device is deleted and the product runs in this VM, as before
   ([docs/nested-env.md](docs/nested-env.md) → **Where the product runs**). To keep it in this
   VM, set `- nested_target: vm` in `work/CONFIG.md`.

## 3.46.0 — 2026-10-30

**Upgrade:**
1. Nothing to run — docs are re-read per run. The deploy gate is on by default: an issue carrying
   `qa_label` is tested only once the candidate build was published after its change merged — the
   issue closed as completed, or a pull request with `qa_label` that closes it merged
   ([docs/issue-qa.md](docs/issue-qa.md) → **The deploy gate**). An open issue with no such pull
   request now waits; the logs and `issues_waiting[]` say why. Put the label on the fixing pull
   request too, or add `- deploy_gate: disabled` to `work/CONFIG.md` for the old behavior.

## 3.45.0 — 2026-10-30

**Upgrade:**
1. Nothing to run. From the next `env.sh up` the product runs in a platform Environment of this
   agent's own when the profile declares `environment`, `lend_model` is off, the profile does not
   set `engine_config.kvm` and the owner has the platform's `environments` feature; else in this VM as before, with the reason in the output
   ([docs/nested-env.md](docs/nested-env.md) → **Where the product runs**). To keep it in this
   VM, set `- nested_target: vm` in `work/CONFIG.md`.
2. A run in an Environment that fails keeps it 3 days for a person (`env.sh keep`), listed in
   `work/ENVIRONMENTS.json` (**Kept for a person**); "keep #N for <d> days" and "release #N" in the
   direct session change that.

## 3.44.0 — 2026-10-30

**Upgrade:**
1. Nothing — the engine is re-read per run. A helm-k3s profile that sets `kvm: true` (and
   `host_dirs`) gets VMs in its nested product on the next `env.sh up`, where the platform gives
   this agent's VM `/dev/kvm` ([engines/helm-k3s/README.md](engines/helm-k3s/README.md) → **KVM**).
   The first such `up` on a running cluster stops k3s once and starts it again, to move the
   kubelet's root off the overlay root.

## 3.43.0 — 2026-10-27

**Upgrade:**
1. `bash "$HOME/scripts/hooks/install.sh"`, effective from the next session: it registers the policy
   hook for the platform's schedule tools too (rule `platform-schedule`). Re-running changes nothing;
   until then the audit's `policy_schedules` warns, and the gate stays green.
2. Nothing else — docs are re-read per run. A dashboard button pressed beside a scheduled run's chat
   ("create issue for …", "module … set", "dismiss D-k", "recheck D-k", "discuss D-k") now goes to a
   fresh session of its own ([docs/persistence.md](docs/persistence.md) → **Handoff**); look for its
   answer there.

## 3.42.0 — 2026-10-27

**Upgrade:**
1. `cp "$HOME/scripts/suite-skeleton/lib/criterion.ts" "$HOME/work/suite/lib/criterion.ts"` —
   `suite.sh init` copies missing files only. The new `criterion()` puts a red frame on the
   control of a failed check ([docs/test-authoring.md](docs/test-authoring.md) → **The mark of a
   failed check**).
2. In each `work/suite/tests/*.e2e.ts` that imports `criterion`, import `expect` from
   `../lib/criterion.js` and remove it from the `from 'e2e'` import. Change only the import
   lines; no AC block changes, so `check-asserts.sh` stays clean. A test not yet changed works
   as before, without the red frame.
3. Nothing else to run: the report, the dashboard and the found-issue draft draw the frames on
   the next run, and a verdicts entry can now carry the agent's `mark`
   ([docs/reporting.md](docs/reporting.md) → **The mark**).

## 3.41.0 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run, and the dashboard rebuilds itself on the next catalog
build. New operator commands for a design finding, also on its card's "Manage" in the Design view:
`recheck D-<k>` sweeps its page and viewport again on the candidate now ([docs/ui-sweep.md](docs/ui-sweep.md)
→ **5. Recheck**; its files go to `work/design/recheck/`), and `discuss D-<k>[: <question>]` answers
about it, read-only (→ **6. Discuss**).

## 3.40.0 — 2026-10-27

**Upgrade:**
Nothing to run — the reports rebuild themselves on the next run. A report's video now pauses after
each step and names it, and a click on a step plays the video from there
([docs/reporting.md](docs/reporting.md) → **The report**). A report rendered before 3.35.1 opens a
screenshot as a page of its own; render it again to get the in-page viewer.

## 3.39.0 — 2026-10-27

**Upgrade:**
Nothing to run. A profile may now list `expected_requests` in its `profile.json`
([docs/profile-contract.md](docs/profile-contract.md)): requests the nested install answers with an
error on purpose. The UI sweep records no `failed-request` finding for them and the UI diff never
reports them as new. Open design findings of such a request resolve on the next sweep; to close them
now, dismiss them (`dismiss D-<k> as by-design`). Without the key nothing changes.

## 3.38.3 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run. A public report no longer uploads its videos: the
platform's `/raw` link serves only images inline, so the page carries the videos as data
([docs/reporting.md](docs/reporting.md) → **Delivery** step 1). A refused served type no longer
stops the report: `media-urls.json` records it under `refused`, and the page carries its files. A
report stopped by 3.33.1 (`blocked`) is delivered by the next run with no `unblock`. The rejected
public video artifacts stay: delete them in the app.

## 3.38.2 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run. From now on every finished report removes the retest
label, also with `issue_comments: disabled` ([docs/reporting.md](docs/reporting.md) → **Delivery**
step 4), so the GitHub connection needs issues write on the target. With a read-only connection the
removal fails and the report stays `report_pending`: give the account issues write, or remove the
label by hand. A `reports_due` entry now carries `retest_label_present`.

## 3.38.1 — 2026-10-27

**Upgrade:**
Nothing to run: the next run of `scripts/hooks/install.sh` takes `~/.claude/settings.json.lock` while it merges, so it no longer races the platform's own settings writes.

## 3.38.0 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run. Existing `work/MAINTENANCE.md`, `work/HEALS.md` and
`work/REGRESSION.log` stay valid (the new kind `rework` and the log key `reworked=` are additive);
the dashboard shows "Repair this test" from the next catalog build.

## 3.37.0 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run, and the dashboard and the reports rebuild themselves on
the next run. New:
1. Every verdicts file (an issue run, a scenario run, a night) carries the agent's `analysis`:
   a summary, each problem with what happened, where, the probable cause, its certainty and the
   repair, and the next step ([docs/reporting.md](docs/reporting.md) → **The agent's analysis**).
   The report shows it above its table; a run's panel on the dashboard opens with it.
2. The dashboard now shows the agent's sentence on each result that is not a pass (a night's
   `explanation`, a criterion's `note`). A verdicts file's `notes` stay off the page.
3. A run written before this version has no `analysis`: its panel shows a sentence that the page
   builds from the results ("Why this result"), until the next run of that kind.

## 3.36.0 — 2026-10-27

**Upgrade:**
Nothing to run — docs are re-read per run, and the reports and the dashboard rebuild themselves on
the next run. Changed:
1. A criterion that passes on the candidate while its baseline stopped for `environment`, `model`
   or `setup` is now `blocked` (with its `cause`), not `inconclusive`. A report written before this
   version keeps its verdict until the issue is tested again.
2. A pass whose `AC-<k>` screenshot shows an error message that the criterion does not expect does
   not count: the criterion is `blocked`, and the new verdicts-file field `error_at_check` quotes
   the message in the report.

## 3.35.1 — 2026-10-27

**Upgrade:**
Nothing to run — the reports and the evidence pages of found issues rebuild themselves on the next run.
A click on a screenshot, or "Enlarge" under a video, shows it larger over the page, with zoom in
and out, fit and 1:1. A screenshot no longer links its file, which opened an empty page in a
strict viewer and downloaded the file after a reload. A report made before this version keeps the
old behavior.

## 3.35.0 — 2026-10-26

**Upgrade:**
Nothing to run — docs are re-read per run, and the dashboard and the reports rebuild themselves on
the next run. New:
1. `include_comments` now defaults to `enabled`: an issue run reads the issue's comments too. A
   `work/CONFIG.md` line written before this version keeps its value; set `enabled` or `disabled`
   there as you want it.
2. A criterion quotes its source verbatim: `quote:` in the criteria file, shown in the report and
   in the dashboard. A file frozen before this version has none until its next freeze.
3. A contradiction between the issue and a comment, or between two comments, is an open question
   (`## Q-<k>`); the report and the run's chat summary show it. The operator's answer is a dated
   line in `work/OPERATOR.md`, and the next freeze follows it.
4. A run's panel shows its window as text (the builds and times of the night, never
   `[object Object]`); a dashboard side panel opens at half the width of the screen; a click on a
   report screenshot shows it at its full size over the page; every AC in a report links its
   source issue.
5. The hash of an issue's criteria now covers the operator's `#<n> Q-<k>:` answers in
   `work/OPERATOR.md`, and `github.sh comments` lints each comment for injection.

## 3.34.1 — 2026-10-26

**Upgrade:**
Nothing to run — scripts and docs are re-read per run. `live_cdp` now reads the shared browser's current
port from `~/.local/share/platform/browser/DevToolsActivePort` when `live_browser` is empty or its port
does not answer. Optional, operator: in `work/CONFIG.md` empty `live_browser:` (or drop the stale port) so
it follows the browser across restarts; `disabled` still turns live off.

## 3.34.0 — 2026-10-26

**Upgrade:**
Nothing to run — docs are re-read per run. New on the dashboard ([docs/catalog.md](docs/catalog.md)):
1. Every link to an issue or a scenario shows its title, and the issue's panels its summary: a
   criteria file now has a `summary:` line ([docs/acceptance-criteria.md](docs/acceptance-criteria.md)
   → Output). A file frozen before has none until its next freeze.
2. Every result that is not a pass names its `cause` — `product`, `test` or `environment`
   ([docs/reporting.md](docs/reporting.md) → Cause of a failure; regression entries
   [docs/triage.md](docs/triage.md) → Cause). Earlier verdicts files stay as they are: a `failed`
   or `regression` shows as a product defect, a `needs-review` as a test defect, the rest as not known.
3. Sharp screenshots: a WebP copy up to 1440 px beside each small JPEG in `work/catalog/thumbs/`,
   rendered on the next build of the catalog; the image budget is 8 MiB.
4. `work/FOUND.md` gets a `title` column, written by `github.sh create-issue`; earlier rows have none.

## 3.33.1 — 2026-10-26

**Upgrade:**
Nothing to run — docs are re-read per run. A refused served type now blocks the report's media
(`media-urls.json` key `blocked`) until the operator says so; then `report-media.mjs unblock <dir>`.

## 3.33.0 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run, and `scripts/lib/gherkin.mjs` needs no install. New:
1. **Gherkin in** ([docs/acceptance-criteria.md](docs/acceptance-criteria.md) → Gherkin): an issue's
   ```` ```gherkin ```` block is criteria. The worklist's `spec.gherkin` names it. The injection lint
   does not count a pure-Gherkin block as code (closed, no error, no doc string, every line reaches an AC
   or has no words to drop),
   so an issue that was an injection suspect only for such a block is not one any more; any other
   block still counts. Earlier frozen criteria stay as they are (the `ac_hash` is unchanged).
   A Gherkin error is a new spec-feedback trigger.
2. A profile may keep a scenario as `scenarios/<slug>.feature` ([docs/profile-contract.md](docs/profile-contract.md)
   → `scenarios/`); the nightly run adopts it like a `.md`, and its verbatim copy is `source-<spec_hash>.feature`.
   Profile maintainers: `check-profile.mjs` checks it with the core's parser.
3. **Gherkin out:** "export #N as Gherkin" in the direct session ([docs/on-demand.md](docs/on-demand.md)), and
   "Copy as Gherkin" on the catalog (a criterion's panel, each feature) from the next catalog build. The spec
   feedback's suggested "Done when" is now a ```` ```gherkin ```` block.

## 3.32.1 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run. Every artifact upload now sends its `Content-Type`
(`report-media.mjs list` gives each media file's); before, a public report's media were stored as
`application/x-www-form-urlencoded` and served as downloads, so a strict viewer showed no image or
video. Addresses in `media-urls.json` recorded before this version count as not uploaded, so the next
revision of a public report uploads its media again, typed. A report already published stays as it
is until then; to repair one now, ask in the direct session to deliver its report again by
[docs/reporting.md](docs/reporting.md) → **Delivery** step 1 (the media are uploaded again, typed;
`update_artifact` keeps the share link). The old
mis-typed media artifacts are then unused; delete them in the app when you want to.

## 3.32.0 — 2026-10-25

**Upgrade:**
1. Create the schedule `quality-inspector-radar-3h` from its `kit.yaml` entry, verbatim and switched
   off ([ONBOARDING.md](ONBOARDING.md) Step 5); offer the operator to switch it on. Then
   `bash "$HOME/scripts/verify-onboarding.sh" --schedules /tmp/quality-inspector-schedules.json` and
   `bash "$HOME/scripts/modules.sh" schedules /tmp/quality-inspector-schedules.json`.
2. Nothing else to run: `work/PRSCAN.md` is created on the first radar run. New: the Change radar
   ([docs/radar.md](docs/radar.md)) reads the target's pull requests — title and description only,
   sanitized by `github.sh prs` through the issues listing, never a diff; no new egress rule — and opens
   maintenance proposals of kind `predicted` for the recurring tests a change names. The regression
   run's `maintenance.mjs sweep` now takes `--built <to.utc>`. `github.sh comments`, `comment` and
   `unlabel` now refuse a pull request.

## 3.31.0 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run. New: from the next regression run on, step 3 opens
maintenance proposals before the replay ([docs/maintenance.md](docs/maintenance.md) → **Predicted
from the change context**): `obsolete`, `moved` and `renamed`, for a recurring test whose frozen block
names a control the UI map shows renamed, moved or removed, or that needs a page or interface that is
gone. The night's triage row of the test replaces such a proposal, and `maintenance.mjs sweep` closes
it when the test passes (`--unchanged`) or the triage absorbs the change (`--absorbed`). `impact.mjs`
now writes each hit's `type` and `block`. Existing rows of `work/MAINTENANCE.md` stay as they are.

## 3.30.0 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run. New: intent tests ([docs/intent.md](docs/intent.md)).
From the next issue run on, an issue that states its purpose gets up to two `IN-<k>` tests: frozen in
`intent-<ac_hash>.md` with the issue's goal sentence quoted, checked by the judge, run red-green with
the criteria, and reported as `intent_verdict` beside the issue verdict, which they never change.
Issues tested before have no intent file: "test #N" gives them one. `check-asserts.sh --hash` now
covers IN blocks too; a promoted file without IN blocks keeps its `assert_hash`, so no drift. A "test #N"
that adds IN blocks to a promoted file changes its hash: the run opens a `drift` proposal at once, and the
nightly run skips the file until the operator accepts it, also under `auto_promote: verified`.

## 3.29.1 — 2026-10-25

**Upgrade:**
Nothing — docs are re-read per run.

## 3.29.0 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run. New: a night whose environment fails writes why
(`work/regression/<candidate>/environment.json`: the failed step, cause, repair, next step and
evidence), shows it in the catalog's night panel, and posts it to `regression_channel` (🟠, or 🔴
from the second such night in a row). `env.sh up` and `reset` keep their whole output in
`work/env/last-up.log` / `last-reset.log`, and `env.sh wait` prints the end of a failed install.
Earlier failed nights have no file: the catalog says the cause was not recorded.

## 3.28.0 — 2026-10-25

**Upgrade:**
Nothing to run — docs are re-read per run, and `work/FEATURES.md` and `work/MAINTENANCE.md` are
created on first use by `scripts/features.mjs` and `scripts/maintenance.mjs`. New:
1. **Features** ([docs/features.md](docs/features.md)): from now on a test that becomes recurring
   goes into a feature, and "run feature …" (the direct session) or "test feature …" (Slack, within
   `slack_tests_per_day`) runs a feature's recurring tests. Tests promoted before have no feature:
   the operator may add them ("add #N to the feature <id>"), or ask the agent to propose features
   for the regression tier in the direct session ("propose features").
2. **Test maintenance** ([docs/maintenance.md](docs/maintenance.md)): the triage's `needs-review`,
   `superseded`, drift, quarantine and third-heal results open proposals `M-<k>` the operator answers
   with "accept / rewrite / retire / keep M-<k>"; "accept the review of #N" still works. Earlier
   nights' open items are not migrated: the next night opens what still holds.
3. The audit has two more checks, `features` and `maintenance`; the next catalog build shows the
   features, the open proposals and the feature runs.

## 3.27.0 — 2026-10-25

**Upgrade:**
1. In `work/CONFIG.md`, a key still at the old default moves to the new one:
   `e2e_version: 0.20.0` → `0.21.3`, `e2e_web_version: 0.14.0` → `0.15.3`. A value the
   operator chose differently stays. Under 0.20 every test that restores the setup session failed
   at its `app.screenshot()` with `POLICY_DENIED` and recorded a video without frames
   ([docs/test-authoring.md](docs/test-authoring.md) → **Upgrading `e2e`**). Both releases were
   two days old, an exception to the seven-day rule: no older release keeps screenshots and video
   after the setup's secret fill.
2. `bash "$HOME/scripts/suite.sh" init` — installs the new pins and re-checks that
   `playwright-core` (now 1.64.1) matches the image's browser.
3. Expect the next run of every test to record its steps again (the replay cache misses
   once across an `e2e` minor bump); no action.
4. Run the smoke test as in `ONBOARDING.md` Step 6 and `verify-onboarding.sh --live`.
5. A verdict of the last runs that is `blocked` or `failed` only by that `POLICY_DENIED` is no
   product result: tell the operator the issues, and test each again on their "test #N"
   ([docs/on-demand.md](docs/on-demand.md)).

## 3.26.1 — 2026-10-24

**Upgrade:**
Nothing to run. A link to another site on the catalog (a report, GitHub) now opens in a new tab also
when the page is drawn in a frame, or shows its address to copy. The next catalog build ships the page.

## 3.26.0 — 2026-10-24

**Upgrade:**
Nothing — the next catalog build ([docs/catalog.md](docs/catalog.md) → Build and publish) ships the
header with wrapped tabs, the day / night switch and a side panel that changes width by drag.

## 3.25.0 — 2026-10-24

**Upgrade:**
1. A report is now published as one file: `scripts/report-media.mjs` makes `publish.html` from the
   rendered report — public: each media file its own public artifact, linked by its address;
   private: the media inline ([docs/reporting.md](docs/reporting.md) → Delivery step 1). Reports
   published before show no video (their `media/` links answer 404). To repair one, publish its
   report directory again by the new step 1 as a new revision (`update_artifact`) when the operator
   asks; nothing else to run.
2. A verdicts file now carries `started_utc` (and `cost_usd` when the platform states the cost;
   [docs/reporting.md](docs/reporting.md) → Verdicts file): write them from the next run on. Older
   runs show their length from the logs, or none. The next catalog build ships the page.

## 3.24.0 — 2026-10-24

**Upgrade:**
Nothing — docs are re-read per run. The regression worklist's `profile_scenarios.deferred` is now a
list of the waiting scenarios (the same shape as `adopt[]`), not a count; the nightly summary names
them, `scenarios.sh queue` prints the whole adoption queue, and the next catalog build
([docs/catalog.md](docs/catalog.md) → Build and publish) shows it under Activity and Requests.

## 3.23.0 — 2026-10-24

**Upgrade:**
Nothing to run — the next catalog build ([docs/catalog.md](docs/catalog.md) → Build and publish) ships
the Test builder view. It sends the existing scenario request shape, and one new operator command,
`walk these steps live: …` ([docs/on-demand.md](docs/on-demand.md)); the live part needs `live_browser`
([docs/test-authoring.md](docs/test-authoring.md) → Watching live), else the walk runs headless.

## 3.22.0 — 2026-10-24

**Upgrade:**
Nothing to run — every session from the next one on names itself first, a scheduled run with the
pre-flight's new `title` ([docs/logging.md](docs/logging.md) → **Session titles**).

## 3.21.0 — 2026-10-24

**Upgrade:**
Nothing to run — the next catalog build ([docs/catalog.md](docs/catalog.md) → Build and publish) ships
the redesigned page. The operator command `open the report <id>` is gone: a private report on the
dashboard now shows a "private" mark that points to Artifacts in the app, and a report opens from the
page only by its share link (`report_visibility: public`, [docs/reporting.md](docs/reporting.md) →
Delivery). If the operator still types it, say that the report is in Artifacts in the app.

## 3.20.0 — 2026-10-23

**Upgrade:**
1. **Operator-only — the egress.** The kit now allows `POST` on `api.github.com`
   `/repos/*/*/issues` — opening an issue, only through `scripts/github.sh create-issue` on the
   operator's word — with the two denies beside it (`/repos/*/*/*/issues`, `/repos/*_2F*/issues`)
   ([docs/black-box.md](docs/black-box.md) → Egress rules). A kit never updates an existing agent's
   rules: recreate the agent from the kit, or give the operator what
   `bash "$HOME/scripts/egress-rules.sh" --kit` lists for these three rules (host, method, path) to add
   by hand. Until then "create issue for …" fails at the gateway; nothing else changes.
2. Optional config keys: `found_label` (default `qa:found`) and `fix_label` (no default — the label
   the software architect picks up). Ask the operator for `fix_label`; without it the dashboard
   offers no "for the architect".
3. Artifact text is now ASD-STE100 ([docs/reporting.md](docs/reporting.md) → **Artifact text is ASD-STE100**):
   write report notes and found issues so from now on; the next catalog build ships the rewritten page.
4. Nothing else — `work/design/DISMISSED.md` keeps its two columns until the next dismissal adds the
   reason column's rows; the next catalog build ships the new page.

## 3.19.0 — 2026-10-23

**Upgrade:**
Nothing to run — scripts and docs are re-read per run. A report's publish now writes its share link
to `artifact.url` beside `artifact.id` ([docs/reporting.md](docs/reporting.md) → Delivery step 1), and
the catalog links it, so the dashboard opens that report in one click; a report published before
gets the file at its next revision. Offer, never enable: with **`report_visibility: public`**
(default `private`) every report but the security run's is published as a public link anyone
holding it opens — for the dashboard only, never in an issue comment or a Slack answer but a
thread's under `slack_report_visibility: public`. Re-run `scripts/verify-onboarding.sh`: it now
knows the key.

## 3.18.0 — 2026-10-23

**Upgrade:**
Nothing — docs are re-read per run. A check is tested once: a scenario's criterion or an
exploration that would repeat what a `regression`-tier test, the security run, a module that is on,
or the profile's `## Tested elsewhere` list already checks is `testable: no — tested by <where>`
(an exploration is not written), and the judge flags it. A test's own earlier version (its
own id) never counts as elsewhere, for the judge's duplicate check too. An issue's ACs are exempt
([docs/test-authoring.md](docs/test-authoring.md) → **Tested once**).

## 3.17.0 — 2026-10-23

**Upgrade:**
Nothing — docs are re-read per run. From now on everything the agent writes is in English, its chat
included; product copy and words as received stay as written. Files written earlier stay as they are
([docs/acceptance-criteria.md](docs/acceptance-criteria.md) → Language).

## 3.16.0 — 2026-10-23

**Upgrade:**
Nothing — the next catalog build ([docs/catalog.md](docs/catalog.md) → Build and publish) ships the
linked viewer with back navigation. An address of the old page still opens (its keys are unchanged).

## 3.15.2 — 2026-10-23

**Upgrade:**
Nothing — the lint runs in every pre-flight. A product verb in a spec (run, delete, fetch,
open, post a comment, mark or report as passed) is an injection suspect only aimed at the agent
— an imperative at the sentence's start, after a leading word ("Then", "Next,") or after "please",
or in a sentence that addresses a QA agent — or at the tracker or the issue itself. "asks the agent to open a pull request" stays a
criterion now ([docs/acceptance-criteria.md](docs/acceptance-criteria.md) → Injection suspects).

## 3.15.1 — 2026-10-23

**Upgrade:**
Nothing — docs are re-read per run. "test scenario <slug>" now releases its own lock,
`env.sh unlock P-<slug>`, after the reply and on every abort. Before, the `S-<k>` unlock of
pipeline step 12 did nothing and left the lock held ([docs/scenarios.md](docs/scenarios.md) → Profile
scenarios → On demand).

## 3.15.0 — 2026-10-23

**Upgrade:**
1. `bash "$HOME/scripts/hooks/install.sh"`, effective from the next session: it registers the trace
   hook ([docs/logging.md](docs/logging.md) → Harness trace), and on Claude Code 2.1.101 or newer
   also the backup on an API-error stop. Re-running changes nothing; until then the audit's
   `trace_hooks` warns.
2. `bash "$HOME/scripts/verify-onboarding.sh"` and read its `trace_hook` line: a harness older than
   2.1.101 leaves failed tool calls untraced until the platform upgrades it — then repeat step 1.

## 3.14.0 — 2026-10-23

**Upgrade:**
Nothing to run — scripts and docs are re-read per run. Every `suite.sh run <label>` now runs as
a harness background task, followed by the new `suite.sh wait <label>` (exit 0 prints the
summary, 3 = call again), like `env.sh up` / `wait` ([docs/nested-env.md](docs/nested-env.md) →
Shape); both background tasks pass the tool a two-hour `timeout`, or a scheduled run stops
them at 30 minutes. `env.sh unlock` now refuses while a background suite run still runs.
A test whose criterion waits minutes sets its own `timeout`
([docs/test-authoring.md](docs/test-authoring.md) → Long waits). "test scenario <slug>" now
resets the nested product before the candidate comes up ([docs/scenarios.md](docs/scenarios.md)
→ Profile scenarios → On demand).

## 3.13.0 — 2026-10-23

**Upgrade:**
Nothing to run — scripts and docs are re-read per run. An answer in a Slack thread (a "test #N"
report, a scenario's reply) now carries one picture of the screenshots behind its verdicts
(`scripts/evidence-sheet.mjs`, from the report's new `proof.json`). It, a status answer, the
scenario digest and the nightly summary post a link only where one opens in Slack — the
report's or the dashboard's share link (once the operator shares the dashboard), never a
`platform://` reference. A Slack "test #N" report reply now goes after the catalog is published,
so the run is already there ([docs/slack.md](docs/slack.md) → **The answer in the thread**).
Offer, never enable: with **`slack_report_visibility: public`** (default `private`) a report answered in a thread is
published as a public link anyone holding it opens, posted in that thread only — never in a
status answer or an issue comment. `kit.yaml`'s Slack note changed wording only.

## 3.12.1 — 2026-10-23

**Upgrade:**
Nothing to run — scripts are re-read per run. A scheduled run is now known by the
`<qi-scheduled-run>` line its Precheck puts into the prompt, not by a run marker younger than
`lock_ttl_min`: a direct session opened soon after a scheduled run (the **Update** button's
included) is no longer refused `git fetch origin`, commits or `work/CONFIG.md` edits. A
`scheduled …` line left in `work/env/RUN_MODE` means nothing now. A Slack-ordered "test #N" is
marked only when the shell knows its session id, and its marker no longer expires.

## 3.12.0 — 2026-10-23

**Upgrade:**
Nothing to run. On the dashboard's next build, a tab or a navigation button walks the Product map
to the page it led to where the current UI map recorded it. From the next regression run on, the UI
map records where each link leads, the first row of a list per detail page, and every tab per page
([docs/change-awareness.md](docs/change-awareness.md)), so links, list rows and tabs walk too.

## 3.11.1 — 2026-10-23

**Upgrade:**
Nothing to run — scripts are re-read per run. The short locks (`work/scenarios/.lock`,
`work/env/LOCK.mutex`, the `work/` backup's lock) are now files, not directories; a lock directory
an older version left behind is removed on its own once it is past its age limit.

## 3.11.0 — 2026-10-23

**Upgrade:**
Nothing to run — only the `qi-profile-creator` skill changed, which a product team runs on its
own profile and an instance never does.

## 3.10.1 — 2026-10-23

**Upgrade:**
Nothing to run — the policy hook and the engine are re-read per call. In a scheduled run or a
channel turn the policy hook now also allows `modules.sh status|due|ran|focus-done|check|value|schedules` and a
read-only command naming it with `2>&1`/`2>/dev/null` and pipes into `jq|head|tail|grep|egrep|fgrep|wc`,
`$HOME/` written as such ([docs/modules.md](docs/modules.md) → Control). On the `helm-k3s`
engine, `env.sh reset` now removes every image no container uses, and `up` does so while the
k3s data volume has less than `engine_config.prune_below_gi` free (default 20 Gi). Where an
install was refused for disk space: once, **"reset the environment"**
([docs/on-demand.md](docs/on-demand.md)) — it holds the environment lock — frees the earlier
builds' images.

## 3.10.0 — 2026-10-22

**Upgrade:**
Nothing to run. On the dashboard's next build: Overview opens with **Activity** — what the agent
tests now (with its time budget), the queue, the schedules (from `work/schedules.json`, empty until
the agent next lists them) and the last 14 days of runs; the catalog is now
also published when a run claims an issue or a scenario. A report opens through "Open the report"
(the command `open the report <id>`, answered with the report's chip in the chat), and the Product
map draws every control — dashed where no test names it — with navigation items and links walking
to the page they lead to.

## 3.9.2 — 2026-10-22

**Upgrade:**
Nothing to run — scripts are re-read per run. A profile's `bin/<cmd>` now counts without its
exec bit and starts through the interpreter its `#!` line names (`bash` when it has none).
On a profile installed as plain files, its own `bin/env`, `bin/versions`, `bin/build-time` and
`bin/sandbox` now run where the engine's commands (or nothing, for `sandbox`) ran before:
1. `bash "$HOME/scripts/verify-onboarding.sh" --config` and read the `profile_bin:*` lines —
   each names the command that now runs.
2. `bash "$HOME/scripts/verify-onboarding.sh" --live` once to see the sandbox accounts checked.

## 3.9.1 — 2026-10-22

**Upgrade:**
1. Only where the profile lists `egress`: `bash "$HOME/scripts/egress-rules.sh"` and have the
   operator add each `by-hand` profile row the agent's network settings do not hold yet
   ([docs/black-box.md](docs/black-box.md) → Egress rules). New `by-hand` row: one that said
   `kit` but falls under a longer kit deny (a sandbox repository's
   `GET /repos/<owner>/<repo>/<rest>`) — no prompt appears for it.
2. Nothing to run for the suite: a test removes its sandbox leftovers only after its last
   criterion passes ([docs/test-authoring.md](docs/test-authoring.md) → Clean up only after a
   pass); a repair of a sandbox test follows it from the next run.

## 3.9.0 — 2026-10-22

**Upgrade:**
1. Nothing to run for the kit: the black-box probes gain the target's web pages on the next
   run ([docs/black-box.md](docs/black-box.md) → The gate).
2. Only where the profile's sandbox now lists git requests to its repository or the OAuth sign-in on `github.com`
   or the target's GitHub Enterprise host
   ([docs/black-box.md](docs/black-box.md) → Sandbox accounts): `bash "$HOME/scripts/egress-rules.sh"`
   and have the operator add its `by-hand` rows in the agent's network settings (on a GitHub
   Enterprise target every such row is `by-hand`, under that host's shared deny), then
   `bash "$HOME/scripts/sandbox.sh" template` for the new credential lines, which the operator
   fills in `work/env/credentials.env` — never in chat.

## 3.8.0 — 2026-10-22

**Upgrade:**
Nothing to run. The dashboard's Product map gains "Ask for a test" on its next build: a page or
control plus the person's own words become a scenario request ([docs/scenarios.md](docs/scenarios.md)
→ A request from the dashboard); a viewer the operator shared the page with may ask too, within
`max_scenarios_per_day`.

## 3.7.0 — 2026-10-22

**Upgrade:**
1. Create the schedule `quality-inspector-modules-nightly` from `kit.yaml` if
   `mcp__platform-outbound__list_schedules` lacks it (ONBOARDING.md Step 5); it declines while
   every module is off. Then `bash "$HOME/scripts/modules.sh" schedules` with that listing.
2. `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `FAIL` line's `fix:`. The new
   `work/CONFIG.md` keys may stay missing: each reads as its default (every module off).
3. `bash "$HOME/scripts/suite.sh" init` — installs axe-core into the suite for the UI sweep.
4. Offer the operator the testing modules ([docs/modules.md](docs/modules.md)): `ui_sweep`,
   `validation_checks`, `stress_checks` (`per-build` or `weekly`) and a feature focus — never
   switch one on unasked.
5. **operator-only:** to send the dashboard's commands with a click, switch on Interactive
   artifacts in the platform; then the operator's "module global set dashboard_interactive=enabled"
   — the next catalog publish creates a new, interactive artifact ([docs/catalog.md](docs/catalog.md)
   → Build and publish); the operator deletes the old one.

## 3.6.0 — 2026-10-22

**Upgrade:**
1. Nothing to run: the new version re-runs the black-box probes on the next run
   ([docs/black-box.md](docs/black-box.md) → The gate). They now also go through `git
   ls-remote` (HTTPS and SSH) and a GraphQL query for the target's tree, and an answer from
   GitHub itself fails whatever its status. A new `boundary_breach` is reported as before;
   a new `warn boundary:ssh:…` (an SSH server answers) goes to the operator as an
   **operator-only** request to the platform to block SSH to code hosts.
2. The gate now also runs `scripts/hooks/install.sh --check` once a day: when it fails, run
   `bash "$HOME/scripts/hooks/install.sh"` in the direct session (ONBOARDING.md Step 2e).
3. A breach is also posted to `regression_channel`, else `slack_channel`, when one is set
   ([docs/black-box.md](docs/black-box.md) → The gate). With neither set, offer the operator
   `regression_channel` — the offer, never the setting.

## 3.5.0 — 2026-10-22

**Upgrade:**
Nothing to run. The catalog gains the Runs and Product map views and "as of a build" on its next
build ([docs/catalog.md](docs/catalog.md)); the map's clickable controls appear once the next
regression run records a UI map with `boxes` — until then its pages show without them.

## 3.4.0 — 2026-10-20

**Upgrade:**
1. Nothing is required: a profile without a `sandbox` section works as before, and
   `scripts/sandbox.sh status` says so.
2. When the installed profile declares sandbox accounts
   ([docs/profile-contract.md](docs/profile-contract.md) → `sandbox`): offer the operator
   ONBOARDING.md Step 3a in the direct session — the guides, `sandbox.sh template`, the new
   `by-hand` egress rows of `bash "$HOME/scripts/egress-rules.sh"`, `sandbox.sh check`. Until
   then `verify-onboarding.sh` names the empty credentials and the criteria that need the
   accounts stay `testable: no`.
3. Nothing to run for the `helm-k3s` engine: it now fills `{{sandbox:<id>.<NAME>}}` and applies
   `when: "@sandbox:<id>"` overlays, fills `{{gateway_ip}}` (the VM gateway's address, for a nested
   platform's egress policy), and reads `credentials.env` with `export` and quotes. A test run and
   the `e2e` MCP server now have `QI_PROFILE_CONFIG` (the profile's config) in their environment.
4. A profile egress row now listed `refused` is never added: on a GitHub host only the
   sandbox shapes pass ([docs/black-box.md](docs/black-box.md) → Sandbox accounts). If the
   operator added such a rule earlier, ask them to delete it from the agent's network settings.

## 3.3.0 — 2026-10-20

**Upgrade:**
1. In `work/CONFIG.md`, a key still at the old default moves to the new one:
   `e2e_version: 0.17.0` → `0.20.0`, `e2e_web_version: 0.12.0` → `0.14.0`. A value the
   operator chose differently stays.
2. `bash "$HOME/scripts/suite.sh" init` — installs the new pins and re-checks that
   `playwright-core` matches the image's browser.
3. Expect the next run of every test to record its steps again (the replay cache misses
   once across an `e2e` minor bump); no action.
4. Run the smoke test as in `ONBOARDING.md` Step 6 and `verify-onboarding.sh --live`.

## 3.2.0 — 2026-10-20

**Upgrade:**
1. **Operator-only — the egress.** The kit now allows `GET` on `github.com` for two release files a
   helm-k3s profile applies: `/cert-manager/cert-manager/releases/download/v*/cert-manager.yaml`
   and `/kubernetes-sigs/gateway-api/releases/download/v*/standard-install.yaml`
   ([docs/black-box.md](docs/black-box.md) → Egress rules). A kit never updates an existing
   agent's rules: recreate the agent from the kit, or have the operator add these two allows in
   the agent's network settings. `bash "$HOME/scripts/egress-rules.sh"` now lists rules as host,
   method, path and why with how each lands (`prompt`, `by-hand`, `kit`) — never commands; give
   the operator its `by-hand` rows in those words, then run
   `bash "$HOME/scripts/verify-onboarding.sh" --egress` and have the operator approve each prompt.
2. The suite skeleton changed; `suite.sh init` copies only missing files, so bring
   `work/suite` up to it, keeping any operator change:
   - `grep -q "role === 'owner'" "$HOME/work/suite/e2e.config.ts"` fails → take the
     `credentials` filter of `scripts/suite-skeleton/e2e.config.ts` (a role without a password
     is left out; e2e refuses an empty one).
   - `grep -q "getByRole('main')" "$HOME/work/suite/tests/smoke.e2e.ts"` fails → copy the
     skeleton's `tests/smoke.e2e.ts` (it waits for the page before judging it).
   - `grep -q QI_CANARY_THING "$HOME/work/suite/tests/canary.e2e.ts"` fails → keep the old file as
     `canary.e2e.ts.pre-3.1` outside `tests/`, copy the skeleton's, and tell the operator: the
     object it creates now comes from the profile's `canary` ([docs/profile-contract.md](docs/profile-contract.md)).
3. A standing operator preference kept anywhere else (the harness memory, a note in chat) moves
   to `work/OPERATOR.md`, one dated line each (docs/persistence.md → **Operator preferences**).
4. Nothing to run for the rest: `verify-onboarding.sh --models` lists the models that answer,
   a 429 is reported as a rate limit, a restore without `work/VERSION` migrates from 1.0.0 and
   drops obsolete `CONFIG.md` keys itself.

## 3.1.0 — 2026-10-20

**Upgrade:**
1. Nothing is required: the two new keys default when missing — `profile_scenarios: enabled`,
   `regression_channel` empty. Add both lines to `work/CONFIG.md` to make them visible.
2. Optional — the product team's scenarios: a profile may now carry `scenarios/<slug>.md`
   ([docs/profile-contract.md](docs/profile-contract.md) → `scenarios/`). The nightly regression
   run (`quality-inspector-regression-nightly`, off by default) adopts each new or changed
   one — freezes its criteria, writes and runs its test, registers it in the regression
   tier without an operator "promote" — and retires one whose file is gone. Turn the schedule
   on to use them; set `profile_scenarios: disabled` to ignore them.
3. Optional — set `regression_channel` to a Slack conversation bound to this agent for the
   nightly summary post.

Cost: an adoption costs about what a scenario run does (a few hundred thousand tokens),
only for a new or changed text, at most `max_scenarios_per_run` a night; a night with no
new build and no changed text still wakes no model. Replays cost as other promoted tests.

## 3.0.2 — 2026-10-16

**Upgrade:**
Nothing — the policy hook runs from the checkout. In a channel turn the `channel-write` rule
is now a closed set: a command naming `github.sh`, `comment` or `unlabel` passes only as one
plain `github.sh` call or one plain read-only command, and no file naming `github.sh` is
written ([docs/slack.md](docs/slack.md)).

## 3.0.1 — 2026-10-16

**Upgrade:**
Nothing — the policy hook runs from the checkout. In a channel turn it now refuses
`comment|unlabel` after any path, script, expansion or glob but a literal `github.sh` path,
and an expansion after the path a command runs, after dropping quotes and redirections
(rule `channel-write`).

## 3.0.0 — 2026-10-15

**Upgrade:**
1. **Operator-only — the egress.** A kit never updates an existing agent's rules: recreate the
   agent from the kit, or apply what `bash "$HOME/scripts/egress-rules.sh" --kit` prints and
   delete the rules 2.x printed for this instance (`dam network list "$AGENT"`): the allows on
   `/repos/<target>/…`, `/repos/<definition>/*`, `github.com/<definition>/*`, the profile path
   and every `--source`. Until the probes pass, the black-box gate stops every run
   ([docs/black-box.md](docs/black-box.md) → The gate).
2. **Operator-only — the profile's home.** It moves to `.quality-inspector/<profile>/` of its
   repository (DAM: `qa/qi-profile-dam` → `.quality-inspector/qi-profile-dam` in
   `dam-agents/dam`), and its skill source's `path` becomes `.quality-inspector`
   ([docs/profile-contract.md](docs/profile-contract.md) → Where it lives).
3. Delete the `- profile_source_path:` line from `work/CONFIG.md` when present (obsolete).
4. `bash "$HOME/scripts/hooks/install.sh"` — the `github` rule and the wider deny list; they
   apply from the next session.
5. `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `FAIL` line's `fix:`.
6. Local edits in the checkout (`git -C /home/agent status --porcelain`): turn them into a
   patch per [docs/self-modification.md](docs/self-modification.md) §8 and show it to the
   operator — the live definition is no longer edited.

## 2.22.0 — 2026-10-15

**Upgrade:**
1. Agent steps now send the model connection's placeholder instead of a literal key
   ([docs/test-authoring.md](docs/test-authoring.md) → Model access). When
   `grep -q createAnthropic "$HOME/work/suite/e2e.config.ts"` fails, keep the old file and
   take the new one:
   `cp "$HOME/work/suite/e2e.config.ts" "$HOME/work/suite/e2e.config.ts.pre-2.22"` and
   `cp "$HOME/scripts/suite-skeleton/e2e.config.ts" "$HOME/work/suite/e2e.config.ts"`, then
   `diff` the two and carry over any operator change to `system`/`context`. Until then
   `suite.sh run` refuses with a pointer here.
2. **Operator-only:** in the agent's setup, *Inject only into addressed requests* stays on
   (`requireConnectionAddress: true` in `kit.yaml` reaches new agents only). On an agent
   where it is off, turn it on; the platform restarts the agent's gateway.
3. `bash "$HOME/scripts/verify-onboarding.sh" --live` — `model_provider` now makes one model
   call the way the tests do; apply its `fix:` when it fails.

## 2.21.0 — 2026-10-15

**Upgrade:**
Nothing — a `helm-k3s` prerequisite of kind `manifest` may now name a `file` of the
profile instead of a `url`; profiles that use `url` work as before.

## 2.20.0 — 2026-10-15

**Upgrade:**
1. Nothing to migrate: the new `github_login` key is empty by default and `gh api user` stays
   the identity. An agent whose GitHub connection is a GitHub App (`gh api user` answers
   `403 Resource not accessible by integration`) asks the operator for the app's bot login
   (`<slug>[bot]`), writes `- github_login: <login>` into `work/CONFIG.md`, then re-runs
   `scripts/verify-onboarding.sh --live`.

## 2.19.0 — 2026-10-15

**Upgrade:**
1. Nothing to migrate for `kit.yaml` (`backend: vm`, memory 12Gi): it reaches new agents
   only. An agent the kit created before as a container cannot run a nested product that
   needs root — `verify-onboarding.sh --live` reports `vm_root`; recreating it on the vm
   backend is **operator-only**. On a laptop host runner, lowering a larger agent's memory
   to 12Gi in its settings is **operator-only** too.
2. Nothing to install for the Browser Panel button: with `live_browser` set, a direct
   session pastes what `scripts/env.sh watch` prints ([docs/test-authoring.md](docs/test-authoring.md) → Watching live).
   Reports and issue comments say "N of M criteria tested" from the next render.

## 2.18.1 — 2026-10-15

**Upgrade:**
Nothing — `kit.yaml` is read before create only; the change is its schema line and `docsUrl`.

## 2.18.0 — 2026-10-14

**Upgrade:**
1. Nothing to migrate for the environment lock: `work/env/LOCK` lines written before this
   version (no session) are still read, by age ([docs/nested-env.md](docs/nested-env.md) → Shape).
   k3s takes its low priority at its next start (a VM restart).
2. Offer, once, the new off-by-default features — the step is the offer; a yes writes the
   key ([docs/persistence.md](docs/persistence.md) → **Definition version & upgrade**):
   - `slack_channel: <chat id>` — people in that Slack chat order "test #N" and get the
     report in the thread ([docs/slack.md](docs/slack.md)). It needs the Slack channel
     connected to the agent (2.12.0); `describe_channel` for `slack` names the id.
     `slack_tests_per_day: 3` caps it.
   - `lend_model: enabled` — the nested product calls this agent's model by placeholder
     instead of a mock; tokens per product AI step, and only once the profile uses
     `QI_MODEL_*` or a `when: "@model"` overlay ([docs/profile-contract.md](docs/profile-contract.md)).
   - `live_browser: <CDP endpoint>` — when `/etc/AGENTS.md` names the shared browser's: the
     operator watches exploration in the Browser Panel, in a direct session whose
     transcript the shell finds. It needs `work/suite/e2e.config.ts` to carry the
     skeleton's `E2E_CDP_ENDPOINT` lines — without them, copy those two changes from
     `scripts/suite-skeleton/e2e.config.ts` (`diff` shows them).
3. Nothing to install for the policy hook: its rule `channel-write` now lets a Slack-ordered
   "test #N" post its issue comment and remove its retest label on that one issue; every
   other GitHub write in a Slack turn stays refused. It applies with the hook, from the next
   session ([docs/slack.md](docs/slack.md)).
4. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:` — its new
   `lock_liveness` line says whether a dead run's lock is freed at once or after `lock_ttl_min`.

## 2.17.0 — 2026-10-14

**Upgrade:**
1. Seed `work/CATALOG.md` as in ONBOARDING.md Step 2b, only when it is missing.
2. Nothing to enable: `test_catalog` defaults to `enabled`, so the next run that changes the
   suite publishes the test catalog as a private artifact ([docs/catalog.md](docs/catalog.md));
   tell the operator, who shares it in the app or sets `test_catalog: disabled`.
3. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:`.

## 2.16.0 — 2026-10-14

**Upgrade:**
1. Run `bash "$HOME/scripts/hooks/install.sh"` — it adds the Stop backup hook, a no-op until
   `work_repo` is set; it applies from the next session.
2. Offer `work_repo` (unset = local-only): a private repository the Stop hook backs `work/` up
   to after every turn, so the suite, replay cache, criteria and state survive a lost volume or
   a move to another pod ([docs/persistence.md](docs/persistence.md) → **Backup & restore**). On a
   yes — **operator-only:** create the private repository (empty), give the connection's account
   Contents read & write on it, protect its `main` for that account where the GitHub plan offers
   protection on a private repository, run the work backup lines
   `bash "$HOME/scripts/egress-rules.sh"` prints; then write the key and run
   `bash "$HOME/scripts/work-backup.sh" persist` and `… check` in the direct session.
3. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:`.

## 2.15.0 — 2026-10-14

**Upgrade:**
1. **operator-only, with `profile_source_path` set:** first make sure the platform carries
   dam-agents/dam#4909 (README → Runtime requirements) — before it, the profile allow
   opens the repository through `<path>/..`. Then run the commands
   `bash "$HOME/scripts/egress-rules.sh"` prints, skipping the rules the agent already
   has: the new `GET /repos/<T>` and `GET /repos/<T>/git/refs/heads/*` allows, which the
   platform's scan of a private source needs ([docs/black-box.md](docs/black-box.md) →
   **Egress rules**).
2. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:`. Its new
   probe `boundary:…/issues/<n>/TIMELINE` fails or warns on every agent until the platform
   carries dam-agents/dam#4909.

## 2.14.2 — 2026-10-14

**Upgrade:**
Nothing — only the offline suite's runner changed.

## 2.14.1 — 2026-10-14

**Upgrade:**
Nothing — engine scripts are read per run.

## 2.14.0 — 2026-10-14

**Upgrade:**
Nothing — the `qi-profile-creator` skill (`skills/`) is for product teams writing a
profile, and the helm-k3s engine's `bin/check` runs only when a profile is checked;
neither runs on a deployed instance.

## 2.13.0 — 2026-10-14

**Upgrade:**
1. Add `- profile_source_path: <path>` to `work/CONFIG.md` unless present: the skill
   source's path when the profile's source is `target_repo` (for DAM: source
   `dam-agents/dam`, path `qa`), else empty.
2. **operator-only:** run the commands `bash "$HOME/scripts/egress-rules.sh"` prints (add
   `--source <owner>/<repo>` per other GitHub skill source), skipping the rules the agent
   already has, then delete the target rules it no longer prints — among them the
   `…/contents/<path>*` allow of 2.2.0 ([docs/black-box.md](docs/black-box.md) → **Egress
   rules**). The target's GitHub hosts become deny-by-default: forks, other-case spellings
   of the target and other repositories were readable.
3. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:` — the
   probes now also cover the target in the other case and a dot segment out of the
   profile's directory, and check that directory is readable and symlink-free. A `fail`
   on `…/contents/<path>/..` is the platform's gateway: its `fix:` empties
   `profile_source_path` and drops the profile allows; report the gateway.

## 2.12.0 — 2026-10-14

**Upgrade:**
1. Seed `work/SCENARIOS.md` and `work/scenarios/` as in ONBOARDING.md Step 2b (only what
   is missing).
2. Create the schedule `quality-inspector-scenarios-weekly` from its `kit.yaml` entry,
   **disabled**, unless it exists (ONBOARDING.md Step 5).
3. Offer `scenario_discovery: propose` (weekly judged scenario proposals) or `run` (also
   tested, a few hundred thousand tokens per scenario), and `scenario_channel` for their
   Slack digest — off when unanswered ([docs/scenarios.md](docs/scenarios.md)).
4. **operator-only:** to take scenario requests from Slack, connect a channel to the agent
   on the platform. The policy hook treats its turns as non-direct by itself.
5. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:`.

## 2.11.0 — 2026-10-14

**Upgrade:**
1. **operator-only:** run the commands `bash "$HOME/scripts/egress-rules.sh" --kit`
   prints, skipping the rules the agent already has ([docs/black-box.md](docs/black-box.md)
   → **Egress rules**): the kit's denies (GraphQL, code search, `/repositories/*`, gists,
   the code hosts) and `GET` denies for the target's issue timelines and events — the
   earlier method-`*` ones lost to the `GET` issues allow.
2. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:` — the
   probes now also cover GraphQL, code search, a repository by number, the target's web
   archive and the code hosts, and report a `404` as unproven instead of refused.

## 2.10.0 — 2026-10-14

**Upgrade:**
1. Offer the operator the new `work/CONFIG.md` keys at their defaults, adding only the
   ones the file lacks (`grep -q '^- <key>:' work/CONFIG.md` first):
   `max_wallclock_min_per_issue: 150`, `max_model_steps_per_issue: 400` (per-issue
   budgets, [docs/nested-env.md](docs/nested-env.md) → **Budgets**) and
   `min_free_disk_gi: 10` (`env.sh up` refuses below it). Keep `lock_ttl_min` above the
   wall-clock budget.
2. Unless an event of the last 14 days already has `"event":"ledger_start"`
   (`grep -l '"event":"ledger_start"' work/logs/events-*.jsonl`), log one:
   `. "$HOME/scripts/log.sh"; logev info ledger_start "external-write ledger begins"` —
   the audit's `ledger_reconcile` does not judge comments older than it.
3. Run `bash "$HOME/scripts/verify-onboarding.sh" --config` and apply every `fix:`.

## 2.9.0 — 2026-10-14

**Upgrade:**
1. Run `bash "$HOME/scripts/verify-onboarding.sh" --config` — it now knows
   `confirm_regressions` and `bisect_max_steps`; apply every `fix:`.
2. Offer once per key not yet in `work/CONFIG.md`, never enable unasked (missing = off):
   `- confirm_regressions: enabled` re-runs an unexplained regression on the previous
   build before reporting it — one extra install (15–25 min) on a night with one, none
   otherwise; `- bisect_max_steps: <n>` (needs the former) narrows a confirmed regression
   over the builds in between — up to n more installs, 15–25 min each
   ([docs/triage.md](docs/triage.md) → **Order of work**).
3. **operator-only**, optional: the profile's maintainers may add `interfaces` (`cli`,
   `openapi`) to its `profile.json`, and `bin/versions --between` to a profile with its
   own `bin/versions` ([docs/profile-contract.md](docs/profile-contract.md)); the
   interface snapshots then start on their own. Nothing else to run.

## 2.8.0 — 2026-10-14

**Upgrade:**
1. `mkdir -p "$HOME/work/security"`; `touch "$HOME/work/SECURITY.log"`.
2. Missing schedule `quality-inspector-security-weekly` → create it from its `kit.yaml` entry
   verbatim (cron, `sessionMode: fresh`, precheck, task), **disabled**. Offer once to enable
   it: frozen security checks of each new candidate, findings in a private artifact only
   ([docs/security.md](docs/security.md)). Footprint: one product reset + install per new
   candidate (time, no tokens), the script half without model calls, the e2e half and the
   report ~50–150k tokens — under 1M a month.
3. Offer once: `security_checks` (default `enabled`; `disabled` idles the security pre-flight)
   and `security_failed_logins` (default `10`). A yes writes the key; no answer writes nothing.
4. Re-run `bash "$HOME/scripts/suite.sh" init` (adds `tests/security.e2e.ts`). Older UI maps
   lack `api_requests`; the security pre-flight treats them as missing, so the run rebuilds them.
5. **operator-only:** full coverage needs the profile's `VIEWER`/`OUTSIDER` accounts,
   `security.entity` and optionally `suite/lib/security-api.ts`
   ([docs/profile-contract.md](docs/profile-contract.md)); without them those checks skip with the reason.
6. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:`.

## 2.7.0 — 2026-10-14

**Upgrade:**
1. Run `bash "$HOME/scripts/suite.sh" init` — it adds `work/suite/tests/canary.e2e.ts`
   (missing files only; existing tests are untouched).
2. Unless `work/suite/e2e.config.ts` already contains `dataNotInstructions`, copy that
   constant and the `agents:` line from `scripts/suite-skeleton/e2e.config.ts` into it
   (`init` never overwrites an existing config).

## 2.6.0 — 2026-10-14

**Upgrade:**
1. `work/COVERAGE.md` missing → create it with the `COVERAGE.md` block of
   [ONBOARDING.md](ONBOARDING.md) Step 2b (header only; the next regression run fills it).
2. Offer `auto_promote: verified` — the issues run promotes tests whose every criterion
   was verified red-green into the nightly regression without the operator's "promote"
   (missing key = `disabled`; [docs/regression.md](docs/regression.md) → Tiers).
3. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:`.

## 2.5.0 — 2026-10-14

**Upgrade:**
1. Offer the explorations layer ([docs/explorations.md](docs/explorations.md)): scenarios
   derived from each AC (negative paths, persistence, roles…), run on the candidate only and
   reported under "Beyond the criteria", never in a verdict. It is on by default; when
   `work/CONFIG.md` lacks `explorations` or `max_explorations_per_ac`, add the key with the
   operator's choice (defaults `enabled`, `3`). Cost per issue: at most 3 × its testable ACs
   extra tests and one extra candidate run (no install, video for failures only) — roughly
   +30–60 % of the issue's first-run tokens; nothing nightly (explorations are never
   replayed). Per month: that × the issues tested.
2. Run `bash "$HOME/scripts/suite.sh" init` (it copies missing skeleton files only). Then,
   when `work/suite/e2e.config.ts` has no `member` credential, replace its `credentials`
   with the four-role block of `scripts/suite-skeleton/e2e.config.ts`; when
   `work/suite/tests/auth.setup.e2e.ts` has no `ROLES`, adopt the skeleton's role loop,
   keeping the file's own sign-in steps and the `owner` session name.
3. **operator-only, optional:** ask the profile's maintainers for `MEMBER` / `VIEWER` /
   `OUTSIDER` accounts ([docs/profile-contract.md](docs/profile-contract.md)); without them
   `roles-isolation` explorations are `blocked`.
4. Run `bash "$HOME/scripts/verify-onboarding.sh" --config` and apply every `fix:`.

## 2.4.0 — 2026-10-14

**Upgrade:**
1. `mkdir -p "$HOME/work/perf"` — the test-duration history of `scripts/perf-trend.mjs`.
2. Nothing else: UI maps recorded before 2.4.0 carry no page signals, so the first diff
   against one reports none ([docs/change-awareness.md](docs/change-awareness.md)); re-run
   `bash "$HOME/scripts/verify-onboarding.sh"` to confirm.

## 2.3.0 — 2026-10-14

**Upgrade:**
1. Run `bash "$HOME/scripts/hooks/install.sh"` — merges the policy hook and its deny list
   into `$HOME/.claude/settings.json`, keeping every other key; re-running changes nothing.
   It applies from the next session.
2. Schedule `quality-inspector-audit-weekly`: when its precheck is empty, set it to
   `bash "$HOME/scripts/precheck.sh" audit` (its `kit.yaml` entry) with the platform's
   schedule tools; leave its enabled state alone.
3. **operator-only:** if the product ships npm packages the suite installs, ask the
   profile's maintainers to list their scopes under `boundary.packages`
   ([docs/profile-contract.md](docs/profile-contract.md)).
4. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:` until
   `policy_hook` is `ok`.

## 2.2.1 — 2026-10-14

**Upgrade:**
1. **operator-only:** replace the egress allow `DELETE api.github.com /repos/<T>/issues/*/labels/*`
   with the retest label only, `…/labels/<RL>` (README → Black-box boundary); skip when it
   is already narrowed.
2. Mask the runs written before this version (idempotent):
   `for d in "$HOME"/work/suite/.e2e/runs/*/; do node "$HOME/scripts/lib/secrets.mjs" mask "$HOME/work/env/credentials.env" "$d"; done`
   — the audit's `secrets_in_runs` confirms it.
3. Nothing else: markers now count only in the agent's own comments; if the GitHub
   account changed since the first comment, expect at most one repeated comment per issue.

## 2.2.0 — 2026-10-13

**Upgrade:**
1. **operator-only:** the profile is assigned on the platform now, and the DAM profile
   moved into the DAM repository: add the source `https://github.com/dam-agents/dam` with
   path `qa`, assign `qi-profile-dam`, and add the egress allow
   `GET api.github.com /repos/<T>/contents/qa*` (README → Black-box boundary). Remove the
   old `quality-inspector-profiles` source if one was added.
2. The DAM profile now runs on the `helm-k3s` engine; its `profile.*` keys are unchanged.
3. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:`.

## 2.1.1 — 2026-10-13

**Upgrade:**
1. **operator-only:** replace the egress rules with README → Black-box boundary: issue
   patterns end in `*` (the matched path includes the query string), explicit denies for
   `…/issues/*/timeline*` and `…/issues/*/events*`, and codeload denied for the target's
   path only (a host-wide codeload deny breaks skill installs).
2. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` — the boundary probes now also
   cover issue events.

## 2.1.0 — 2026-10-13

**Upgrade:**
1. `mkdir -p "$HOME/work/benchmark"`.
2. Create the schedule `quality-inspector-benchmark-monthly` from its `kit.yaml` entry
   (name, cron, `sessionMode: fresh`, precheck, task text verbatim), **disabled** — a
   suggested schedule the operator turns on once `work/benchmark/cases.json` holds cases
   ([docs/benchmark.md](docs/benchmark.md)).
3. Offer once: writing a first set of benchmark cases with the operator.

## 2.0.0 — 2026-10-13

**Upgrade:** (major — the product moved into a profile)
1. **operator-only:** connect the skill source holding the product's profile (for DAM:
   `https://github.com/dam-agents/quality-inspector-profiles`), then install it as in
   `ONBOARDING.md` Step 2 and write `- profile: <name>` into `work/CONFIG.md`.
2. Move the product keys into the profile's namespace, keeping their values:
   `chart_ref`, `mock_image`, `istio_version`, `cert_manager_version`,
   `gateway_api_version`, `helm_version` → `profile.<same key>`. Delete the old bullets.
   Empty `candidate_channel` / `baseline_channel` now mean the profile's defaults.
3. `work/env/values.yaml` and `credentials.env` stay; the profile's `bin/env` reads them.
4. Run `bash "$HOME/scripts/verify-onboarding.sh" --live` and apply every `fix:`.

## 1.1.0 — 2026-10-12

**Upgrade:**
1. Seed the new state, only where missing (`ONBOARDING.md` Step 2 holds the exact
   seeds): `work/HEALS.md`, `work/FLAKY.md`, `work/inventory/`, `work/regression/`.
2. Re-run `bash "$HOME/scripts/suite.sh" init` — it adds `work/suite/lib/criterion.ts`
   from the skeleton. Existing tests keep working; wrap their AC blocks in `criterion()`
   when they are next touched ([docs/test-authoring.md](docs/test-authoring.md)).
3. Offer once: `spec_feedback: enabled` — comment a suggested observable "Done when" on
   issues with nothing testable (public, opt-in; missing key = disabled).
4. `media_retention_days` defaults to 14 when missing; nothing to write.
5. Run `bash "$HOME/scripts/verify-onboarding.sh"` and apply every `fix:`.

## 1.0.0 — 2026-10-02

**Upgrade:**
Nothing — initial version; onboarding records it (`work/VERSION`).
