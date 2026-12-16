# Product knowledge — what the product should do, why, and how that changed

The agent keeps what it knows about the product as **rules**: one statement each of what the product
does for its user, in a **topic** (the user's name for that part of the product), with **why**, on
**whose word** (an issue, a pull request's text, a scenario, the operator) and **which tests** check it.
A newer requirement never edits a rule: it adds a rule that **supersedes** the old one, so every rule
keeps its history — what was asked, when, and by which issue or pull request it changed.

So the agent can answer *how should this work, why, on what basis, and how did it change* — and can
say, with evidence, three things a test suite alone does not:

- **The product does not do what was last asked** (a *conflict*): the newest requirement and the
  product differ. That is a defect — the product's, or the requirement's to correct.
- **A test holds an old version of the requirement** (*outdated*): it checks a rule a newer one replaced.
- **The product does something nobody asked for** (*unasked*): a behaviour with no issue, pull
  request or scenario behind it.

Switch: `product_knowledge` (`enabled` | `disabled`, default `enabled`; registry `scripts/lib/modules.json`).
Disabled: no step below runs; the register and the page stay as they are.

## Reality comes from the product only

A text gives the **requirement**; only the running product gives the **reality**. A rule's `reality`
changes only by what the product did: a test's result (`observe --verdicts`) or the agent's own look at
the nested product (`observe <K-k>`, `saw`, ref `look`). Never because an issue was closed, a pull request
merged or a text claims it is done. The wiki shows a rule as working only when it was seen working.

Between the requirement and the reality the agent never picks the more convenient one: a difference is
a **conflict**, reported as a defect, and it is a failing test where a test can check it (**Conflicts**).
The black box holds ([black-box.md](black-box.md)): rules come from what the agent may read — the issue
and its comments, a pull request's sanitized text, scenarios, the product's screens — never from code.

## The register — `work/KNOWLEDGE.md`

`| id | topic | statement | why | source | quote | state | supersedes | reality | reality_build | reality_ref | reality_utc | tests | added_utc |`,
written only by `node "$HOME/scripts/knowledge.mjs" …` (its header lists the commands, their JSON and
the limits) under a mutex — never by hand; the policy hook refuses a file-tool edit of it in a scheduled
run or a channel turn.

- `statement` — one sentence a user can check, in English, product copy as written: *"A member uploads
  a file of up to 100 MB to a task."* No implementation word: what a user does and sees.
- `topic` — the user's name for that part of the product ("Files on a task"), the feature's name when one
  fits ([features.md](features.md)). One topic, one spelling: the first stays.
- `source` — `#<n>`, `PR #<n>`, `S-<k>`, `P-<slug>`, `operator`, or `observed` (nobody asked: **Unasked**).
  `quote` — the source's own words (an issue's sentence, a profile scenario's line, a request's sentence);
  **never** for `PR #<n>` (the radar's text is never quoted, [radar.md](radar.md)). `why` — the reason the
  source gives, else `-`.
- `state` — `current` | `superseded` (a newer rule replaced it) | `unspecified` (seen, nobody asked) |
  `retired` (the operator: it no longer holds, nothing replaced it).
- `reality` — `matches` | `differs` | `unknown`, with the build, what showed it (`#N AC-k`, `R-<n>`, `look`)
  and when.
- `tests` — the criteria that check it (`#N AC-k`, `#N IN-k`, `S-k AC-j`, `P-<slug> AC-j`). A rule of a
  pull request's text has none: that text never enters a test ([radar.md](radar.md)).

Words reach the script in files (`mktemp /tmp/quality-inspector-words.XXXXXX`, one per value, written with
a file tool), never on the command line ([maintenance.md](maintenance.md) → **The queue**).

## Learning — where rules come from

Each step is part of the run named; with `product_knowledge: disabled` it is skipped.

1. **An issue run** ([issue-qa.md](issue-qa.md) step 9). Per testable AC of the frozen criteria file:
   `knowledge.mjs list` first and find the rule of the same behaviour, by meaning. Then
   `learn --source "#<n>" --test "#<n> AC-<k>"` with the AC's behaviour as the statement, its `quote:` as
   the quote and the issue's reason as why — and `--supersedes K-<k>` for each current rule this AC
   changes (the same behaviour, now asked otherwise; a retest's new criteria of the same issue too). An AC
   that only restates a current rule links its test (`link K-<k> --test …`) instead. Then
   `observe --verdicts <the verdicts file> --build <candidate>`. An `outdated_tests` answer opens one
   proposal per test (**Outdated tests**). An open question ([acceptance-criteria.md](acceptance-criteria.md)
   → **Contradictions**) learns nothing for its AC until the operator answers it.
2. **A night** ([regression.md](regression.md)). Step 3: each completed issue of `changes.json` that is
   not tested by an issue run (no `work/QA.md` row): its "Done when" sentences, by the same rules, with no
   test (`untested` until one checks it); then `unasked` (**Unasked**). Step 7, after the verdicts file:
   `observe --verdicts work/regression/<candidate>/verdicts.json --build <candidate> --rest-passed`
   with `--not-run <test>` for each `assert_drift` file.
3. **A Change radar run** ([radar.md](radar.md)). Each due entry that is merged (`merged_at` set): what the
   text says the product now does, in your own words — `learn --source "PR #<n>"`, no quote, no test. A
   pull request that closes an issue adds nothing the issue does not: the issue is the requirement.
4. **A scenario or a profile scenario** that becomes recurring ([scenarios.md](scenarios.md) → Saving,
   Adopt): one rule per criterion, from its `from:` ([acceptance-criteria.md](acceptance-criteria.md) → A
   scenario's sources) — `--source "#<n>"` for `issue #<n>`, `P-<slug>` for a profile scenario, `operator`
   for the operator's word, else `--source S-<k>` —, its `quote:` as the quote and its test linked. A
   criterion that only restates a current rule links its test (`link K-<k> --test …`) instead.
5. **The operator**, in the direct session: "the product should …" → `learn --source operator`.

A rule is never learned from a test's steps, an exploration, a module's finding or the agent's own idea of
what is right: only from a requirement someone wrote, or (`saw`) from the product itself.

## The warnings

`knowledge.mjs status` lists them; the catalog shows them (**On the page**).

- **Conflicts** — a current rule with `reality: differs`. With a test, the test failed: its verdict and
  the dashboard's problem already carry it — name the rule beside it in the report's `analysis` and the
  run's summary. With no test, it must become one when a test can hold it: an issue's or a profile
  scenario's rule → its criterion is already a test, or will be at its next run; a rule of the operator →
  `test this scenario: <the statement>` ([scenarios.md](scenarios.md)); a pull request's rule never — the
  warning is the record, and the operator decides whether it is a bug issue or a requirement to correct. Every new
  conflict (`conflicts_new` of `observe`) is named in the run's chat summary, first.
- **Outdated tests** — a test that checks a superseded rule and no current one. Open one proposal per test:
  `maintenance.mjs open "<test>" --kind outdated --build <candidate> --proposal rewrite --basis-file <f>`
  (basis `K-<old> → K-<new> (<source>)`; `retire` when the new rule removes the behaviour; `review` when
  you cannot tell). It closes by itself once the test checks a current rule ([maintenance.md](maintenance.md)).
  The frozen block changes only on the operator's word, as for any proposal.
- **Old behaviour still there** (`still_old`) — a superseded rule seen working after its successor was asked,
  while the successor is not seen working: the newer requirement may not be in the product. A lead: check
  the successor (`observe` it from a test, or look) before the summary calls it a defect.
- **Unasked** — `state: unspecified`. Leads come from `knowledge.mjs unasked --diff <ctx>/diff.json
  --changes <ctx>/changes.json [--iface <ctx>/iface.json]`: the pages, controls, commands, flags and endpoints
  a build added that no completed issue of the window, no rule and no feature names. Look at each one on the
  candidate; a behaviour a user meets (not a label or a layout) → `saw --build <candidate> --ref look`.
  The operator decides: "confirm K-<k>" (it is on purpose: the operator's requirement now) or a bug issue
  ([skills/create-issue](../skills/create-issue/SKILL.md)). Never a verdict, never an issue on the agent's own.
- **Untested** — a current rule no test checks and nobody looked at. A lead for the discovery run
  ([scenarios.md](scenarios.md)) and for "check K-<k>".

## Answering

"How should <x> work?", "why does it …?", "what changed in <topic>?", "on what basis …?" — from
`knowledge.mjs list [--topic <id>]` and `history <K-k>`: the current rules with their source (linked), why,
the tests and the last reality; then the changes, newest first. Say plainly what is a requirement and what
was seen, and name every warning of the topic. A topic the register does not hold: say so — never fill it
from the product's code or from guesses.

## The operator's words (direct session; the dashboard's buttons send the same)

- **"check K-`<k>`"** — on the up candidate: run the rule's tests (`run <refs>`, [on-demand.md](on-demand.md))
  and `observe --verdicts`; a rule with no test: look at the product and `observe <K-k> --ref look`.
  Answer with what the product did.
- **"confirm K-`<k>`"** — an unasked behaviour is intended: `knowledge.mjs confirm`.
- **"retire K-`<k>`"** — the rule no longer holds and nothing replaced it: `knowledge.mjs retire`.
- **"show knowledge [<topic>]"**, **"history of K-`<k>`"** — **Answering**.

`confirm` and `retire` are the operator's (an admin's on the dashboard); `check` any role that may run tests.

## On the page

The catalog carries the register as `knowledge` (`rules`, `topics`, `status`) — [catalog.md](catalog.md).
The dashboard shows it under **Product → Knowledge**, one page a topic, like a wiki: the warnings first,
then **How it works now** — each rule with why, who asked (a link to the issue or pull request), since
when, the tests that check it and what the product did when last seen, its versions folded — then **How it
changed**, newest first ([dashboard-page.md](dashboard-page.md)). A test that checks an outdated rule says
so on its own page.

## The audit

The weekly audit's `knowledge` check ([audit.md](audit.md)): `knowledge.mjs check` — the format (fail);
the counts of conflicts, outdated tests, old behaviour still there and unasked behaviour (warn while any).
