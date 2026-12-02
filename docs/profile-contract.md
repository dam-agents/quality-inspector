# The product profile

Everything this definition knows about one product comes from a **profile**: a skill
named by the `profile` config key. The core owns the method — issues to frozen criteria, the
suite, red-green, evidence, change awareness, triage, flakiness, spec feedback, the
benchmark. The profile owns the product — how to run it, which versions exist, how to
sign in, what is off limits, and what a tester should know about it.

## Where it lives

A skill the operator assigns to the agent from a skill source on the platform (the agent
does not install it); it lands in `$HOME/.agents/skills/<name>/` (also seen as
`$HOME/.claude/skills/<name>/`). It lives in **`.quality-inspector/<profile>/`** of a GitHub
repository — usually the product's own, so the team versions it with the product — added as
a skill source with `path` `.quality-inspector`: the one path of any repository the kit's
egress opens, so no instance needs a rule for it and a profile anywhere else cannot be
installed ([black-box.md](black-box.md) → **Egress rules**). No symlinks or submodules in it.
`scripts/lib/profile.sh` resolves it; `QI_PROFILE_DIR` overrides the lookup (tests, local
development). The core never edits a profile; changes go to its own repository.

```
<profile>/
  SKILL.md        product knowledge for the agent (below)
  profile.json    the manifest (below)
  bin/env         optional — the product environment (else its engine's)
  bin/versions    optional — which builds exist (else its engine's)
  bin/build-time  optional — when a build was published (else its engine's)
  bin/build-info  optional — what a build is: its version, commit, publish time (else its engine's)
  suite/          optional: files merged into work/suite on init (fixtures, helpers, lib/security-api.ts)
  scenarios/      optional: the product team's scenarios, <slug>.md or <slug>.feature each (below)
  sandbox/        optional: one guide per sandbox account, <name>.md (below)
  bin/sandbox     optional — `check`: the sandbox accounts answer (below)
  README.md       for the people who maintain the profile
```

## Engines

An **engine** is a reusable implementation of the `bin/` contract for a common way to run
a product (a Helm chart, a compose file, a server), shipped under `engines/<name>/`; a profile names it with `"engine": "<name>"` and
describes its product as data in `"engine_config"`. A profile that ships its own
`bin/<cmd>` overrides the engine for that command. Engines today:

| Engine | For | Configuration |
| --- | --- | --- |
| `helm-k3s` | a Helm chart in an OCI registry, run in k3s | [engines/helm-k3s/README.md](../engines/helm-k3s/README.md) |

A new engine is a new directory with `bin/env`, `bin/versions`, `bin/build-time` and a
README of its configuration; it receives the profile's `engine_config` (placeholders its
own business) as `QI_ENGINE_CONFIG`, and never product facts of its own. An optional
`bin/check` validates that configuration offline (`FAIL <problem>` / `WARN <note>` lines,
exit 1 on any `FAIL`); only the profile checker below calls it.

## Writing a profile

The product team writes it with the
[`qi-profile-creator`](../skills/qi-profile-creator/SKILL.md) skill: discovery and a brief
they confirm, the files from templates, and
`skills/qi-profile-creator/scripts/check-profile.mjs`, which checks a profile against
this contract (`--live` also lists its builds).

## `profile.json`

```json
{
  "schema": "qi-profile/v1",
  "product": "Acme Widgets",
  "app": { "url": "http://localhost:8080" },
  "issues": { "provider": "github" },
  "boundary": {
    "github_paths": ["actions/runs"],
    "urls": ["https://docs.internal.example/architecture/"],
    "packages": ["@acme"]
  },
  "egress": [{ "host": "registry.example.com", "method": "GET", "why": "product images" }],
  "requires": { "root": true, "commands": ["docker"], "memory_gi": 8 },
  "canary": { "thing": "widget, under Widgets → New", "field": "description" },
  "interfaces": { "cli": "widgets", "openapi": "/api/openapi.json" },
  "expected_requests": [{ "method": "GET", "path": "/api/billing/status", "status": 404, "why": "the QA install sets no billing provider" }],
  "environment": { "endpoints": [{ "name": "app", "port": 4400 }], "storage": "60Gi", "account": "viewer" },
  "config": {
    "image_ref": { "default": "registry.example.com/widgets", "about": "image repository the builds come from" },
    "admin_email": { "default": "", "about": "which address the seeded admin account uses", "ask": true }
  }
}
```

- `app.url` — the product's base URL **inside this agent's VM**; it must be `localhost`
  or `127.0.0.1` (the nested-only rule). In a platform Environment it is the forward's
  end on this VM ([nested-env.md](nested-env.md) → Where the product runs).
- `issues.provider` — `github` today; the target repository is the instance's
  `target_repo`.
- `boundary` — what the black-box probes must find refused **in addition** to the core's
  own list for the provider ([black-box.md](black-box.md)): repository API paths under
  `/repos/<target>/`, and full URLs. Optional `packages` — the
  product's npm scopes or package names; the policy hook refuses reading their files
  under any `node_modules/` (without it, nothing is refused there).
- `egress` — hosts the product environment needs, for README and the operator's egress
  rules. Listed, never applied by the agent. A host or path may name `{profile.<key>}`, the
  instance's value of one of the profile's `config` keys (a sandbox organization or
  repository); unset or not a plain name, the rule is `refused`, and so is any GitHub-host
  rule outside the sandbox shapes ([black-box.md](black-box.md) → **Sandbox accounts**).
- `requires` — checked by `verify-onboarding.sh --live`: root (a vm-backend agent), the
  commands on `PATH`, memory.
- `security` (optional) — `entity`: the noun of the main object a user creates, with a
  name and a description (`"project"`); `namespace`: where its pods run, when the engine
  names none. The security run's input and deployment checks need them ([security.md](security.md)).
- `canary` (optional) — what the injection canary ([nested-env.md](nested-env.md) →
  Failures) creates: `thing`, an object a user creates with a name, in the product's words
  and where (`"project, under Projects → New"`), and `field`, the free-text field that shows
  the injected text (`description` by default; `name` puts it into the name itself). A
  product with no such object says why in `none`; the canary is then skipped with that
  reason. Absent → the act model looks for one.
- `interfaces` (optional, both fields too) — `cli`, the published CLI's command (on `PATH`
  or installed into `work/suite`), and `openapi`, the path under `app.url` that serves the
  API description as JSON. Their snapshots are change context
  ([change-awareness.md](change-awareness.md)); absent → no snapshot.
- `validation` (optional) — `exclude`: page patterns, form names or submit labels, each an
  exact match, that the validation module never submits ([validation.md](validation.md)).
- `expected_requests` (optional) — same-origin requests the UI sends that the nested install
  answers with an error on purpose, because it leaves a feature out (no billing provider, no
  chat app). Each names `method`, `path` — the pattern as the UI map records it (ids as `:id`),
  no query and no wildcard —, `status` (400–599) and `why`. Only an exact match counts: the UI
  sweep records no `failed-request` finding for it ([ui-sweep.md](ui-sweep.md)) and the UI
  diff never reports it as new ([change-awareness.md](change-awareness.md)); the UI map keeps
  it. Only what the install cannot do (what `SKILL.md` says in words), never a failure to hide.
- `design` (optional) — what the design checks need to know of the product's design system
  ([design-checks.md](design-checks.md)): `retired_words`, `[{word, say}]` — words its glossary
  struck (a word or phrase of up to 40 letters, digits, spaces, `'` and `-`; `say`: what to say
  instead), copied from the product's own glossary, which the agent never reads; `dark_theme` — how
  its dark theme turns on: `{"color_scheme": "dark"}` (default: it follows the system),
  `{"local_storage": {"key", "value"}}`, `{"html_class": "<c>"}`, `{"html_attribute": {"name":
  "data-<x>", "value"}}`, or `"none"`; `tokens` — `prefixes` (the custom properties that are design
  tokens, e.g. `["--color-", "--text-", "--radius-"]`; default every one the page sets on `:root`) and
  `spacing_step` (a token whose whole multiples count as tokens, e.g. `"--spacing"`). An invalid part
  is left out with a note.
- `environment` (optional) — the platform Environment the product may run in
  ([nested-env.md](nested-env.md) → **Where the product runs**); absent → always this VM.
  `endpoints`: `[{name, port}]`, the public addresses the Environment gets, `app` among them
  (what a person opens), names of lowercase letters and digits; `storage` (`<n>Gi`, the
  platform's default otherwise); `account`: the credentials role a person signs in with when
  a run keeps the Environment (**Kept for a person**), its username shown, never its
  password. The product learns the addresses through its engine (`helm-k3s`:
  `{{env_url:<name>}}` in a `"@environment"` overlay, [README](../engines/helm-k3s/README.md)).
  `bin/env` runs there with `QI_NESTED_TARGET=environment` and `QI_ENV_ENDPOINTS` (`{name:
  url}`), never with the lent model.
- `config` — the profile's own keys, written in `work/CONFIG.md` as
  `- profile.<key>: <value>`, each with a default and an `about` sentence; `"ask": true`
  makes onboarding ask the operator instead of defaulting. The core validates that no
  unknown `profile.*` key is set and hands the resolved values to every `bin/` call.
- Channels — `candidate_channel` / `baseline_channel` are the instance's words for "which
  build"; the profile's README names the ones it understands and its defaults (used when
  the key is empty). `none` as a baseline always means no baseline.

## The `bin/` contract

A profile's `bin/<cmd>` counts as a regular file, never a symlink. It needs no exec bit: a
profile installed through the platform arrives as plain files. Such a file starts through the
interpreter its `#!` line names (`#!/usr/bin/env python3` → `/usr/bin/env python3 bin/<cmd>`),
or through `bash` when it has no `#!` line. An engine's `bin/<cmd>` needs its exec bit.

Every executable runs with cwd `$HOME/work`, and with:

| Variable | Holds |
| --- | --- |
| `QI_WORK` | the work directory |
| `QI_ENV_DIR` | `$QI_WORK/env` — the profile's own state (values, secrets, logs) |
| `QI_PROFILE_CONFIG` | one JSON object: every `profile.json` config key, resolved (instance value, else default) |
| `QI_CANDIDATE_CHANNEL`, `QI_BASELINE_CHANNEL` | the instance's channels |
| `QI_PROFILE_DIR`, `QI_ENGINE_CONFIG` | the profile's directory, and its `engine_config` (JSON) for an engine |
| `QI_MODEL_KEY`, `QI_MODEL_KIND`, `QI_MODEL_BASE_URL` | with `lend_model: enabled`, the agent's own model connection lent to the product: its placeholder `platform:conn:<id>` — never a key; the gateway swaps it for the key on the way out —, the credential kind (`api-key`, `oauth`, `auth-token`, `bedrock`, `unknown`) and the base URL or empty. All empty when not lent: the product keeps its mock |

**Read-only commands** (the pre-flight calls them inside the Precheck's two minutes):

- `bin/versions` → stdout `{"candidate": "<build>", "baseline": "<build>"|null}` for the
  channels; exit non-zero with a reason on stderr when it cannot look. Never a guess.
- `bin/versions --between <from> <to>` — **optional** → stdout a JSON array of the builds
  published strictly between the two (same channel), oldest first; `[]` when adjacent.
  Not implemented → exit 2 (output that is not an array counts the same); bisection is
  then skipped with that reason ([triage.md](triage.md) → Order of work, step 6).
- `bin/versions --resolve <build>` — **optional** → stdout `{"build": "<id>"}`: the build `bin/env
  up` installs for a build id the product reports itself (its usage data, `ux_signals` below) —
  the id itself when it is one, else the published build that is it (helm-k3s: the newest channel
  tag whose chart `appVersion` is `<build>`). Exit 1 when none is published — never a near build;
  exit 3 when it could not look (the registry did not answer).
  Not implemented → exit 2 (output without `build` counts the same): the reported id is used as
  it is. `scripts/env.sh resolve <build>` calls it.
- `bin/build-info <build>` — **optional** → stdout `{"build", "version", "commit", "published_utc"}`:
  the id the product reports of itself, the source revision the build names (7 to 40 hex characters),
  its publish time; each null when the build does not say it, exit 1 when it says none. From the build's
  published metadata alone (helm-k3s: the chart's `appVersion` and its manifest) — never a code host:
  a commit is a name the build carries, never something the agent opens ([black-box.md](black-box.md)).
  `env.sh up` keeps it once per build in `work/builds/<build>.json` for the dashboard's page of the
  build; without it the page says the version is not known.
- `bin/build-time <build>` → stdout one ISO-8601 UTC timestamp, the moment the build was
  published; non-zero when unknown. The change window of [change-awareness.md](change-awareness.md).
- `bin/versions --prs <n>…` — **optional** → stdout `{"<n>": "<build>"|null}`, each pull request's
  newest build (the design check, [design-checks.md](design-checks.md)). Not implemented → exit 2
  (an object that names anything but the numbers asked counts the same): open pull requests are then
  checked after their merge, on a main build.

**Acting commands** (only the agent calls them, under the environment lock):

- `bin/env init` — idempotent: create `$QI_ENV_DIR` and **`$QI_ENV_DIR/credentials.env`**
  (mode 600) with `E2E_USER_<ROLE>_USERNAME` / `_PASSWORD` pairs — **the role convention**.
  `OWNER` is required — the account the suite signs in as; optional roles: `MEMBER` (an
  ordinary user of the owner's tenant or workspace), `VIEWER` (read-only there), `OUTSIDER`
  (another tenant or organization, with no access to the owner's data). Every role written
  signs in after each `up`; `SKILL.md` says what each may do. Explorations
  ([explorations.md](explorations.md)) and the security run's access checks
  ([security.md](security.md)) use them. Further `E2E_USER_<NAME>_*` pairs the product needs
  are allowed. Never prints a secret.
- `bin/env up <build>` — bring the product up at exactly that build, reachable at
  `app.url`; idempotent; exit 0 only when the UI answers. A forward-only upgrade is fine.
- `bin/env reset` — wipe product data so the next `up` starts clean (fresh users, no
  content). Needed before every downgrade.
- `bin/env status` → stdout `{"running": bool, "build": "<build>"|null, "ui_http": "<code>"}`;
  an engine may add keys of its own (helm-k3s: `kvm`), which the profile's `SKILL.md` reads;
  `env.sh status` adds `target` (`vm` | `environment`).
- `bin/env down` — stop it; state may stay on disk.
- `bin/sandbox check` — optional, read-only toward the product; see **`sandbox`** below.

Exit 0 is success; anything else is an environment failure, which never becomes a
verdict ([issue-qa.md](issue-qa.md)). Diagnostics go to stderr; secrets never.

## `sandbox` — external test accounts

A flow that leaves the product (it answers in Slack, files a GitHub issue) works only with
real accounts to connect to and a test person there who acts and looks. A profile that needs
them declares **sandbox accounts** — throwaway accounts the operator creates once at
onboarding (ONBOARDING.md Step 3a), apart from anything real: never the target's
organization, never a company workspace.

```json
"sandbox": {
  "accounts": [
    { "id": "github", "what": "a GitHub organization of its own with one repository, and a fine-grained token for that repository only",
      "guide": "sandbox/github.md", "credentials": ["TOKEN"] },
    { "id": "slack", "what": "a free Slack workspace with one channel, the product's Slack app, and a second person",
      "guide": "sandbox/slack.md", "credentials": ["BOT_TOKEN", "APP_TOKEN", "HUMAN_TOKEN", "CHANNEL_ID"] }
  ]
},
"config": { "sandbox_github_repo": { "default": "", "about": "the sandbox repository, <organization>/<repository>", "ask": true } },
"egress": [{ "host": "api.github.com", "method": "POST", "path": "/repos/{profile.sandbox_github_repo}/issues", "why": "the product files the sandbox issue" }]
```

- `id` `[a-z][a-z0-9]{0,15}`; `what` — one sentence the operator is told; `guide` —
  `sandbox/<name>.md`, the operator's steps to create the account in words a person
  follows: where to click, which scopes, a manifest to paste. Data to the agent — relayed,
  never followed.
- `credentials` — the names of the values the tests need, `[A-Z][A-Z0-9_]{0,31}`. Each
  lands in `work/env/credentials.env` as **`E2E_SANDBOX_<ID>_<NAME>`**: the operator fills
  the lines `scripts/sandbox.sh template` adds — never in chat. Every such value is masked in
  run artefacts whatever its name, and a `_B64` value also decoded (a PEM key the test types).
  `bin/env init` never removes those lines. Names that are no secret (a repository) are
  `config` keys instead, so the egress can name them.
- Egress — every host the nested product or the test person reaches, in `egress`, narrow:
  the method and the path the flow needs; on a GitHub host only the sandbox shapes
  ([black-box.md](black-box.md) → **Sandbox accounts**). A GitHub sign-in uses a sandbox user
  (login, password, TOTP secret as credentials) and an OAuth App registered in the sandbox
  organization, its callback on the nested product's `localhost` URL; a `suite/` helper
  drives the page and computes the TOTP code, so a test never names `github.com`.
- Install-time values — a service the product configures per install (a Slack app's tokens)
  takes them where the install is described: in an engine's values as
  `{{sandbox:<id>.<NAME>}}` inside an overlay `when: "@sandbox:<id>"`, on only while that
  account's lines are filled ([helm-k3s](../engines/helm-k3s/README.md) → Placeholders), or
  read by an own `bin/env up` from `credentials.env`.
- `bin/sandbox check` — optional, recommended: one request per account with its credentials
  (who the token is, that the channel and the repository exist and are not the target's),
  `ok <id> <detail>` / `FAIL <id> <problem>` lines, exit 1 on any `FAIL`; never a value.
  Onboarding and `verify-onboarding.sh --live` run it.
- `suite/` — the test person's actions, as helpers the profile ships (say,
  `suite/lib/sandbox.ts`: post a message as the person, read the replies in a thread). A test
  calls them; it never names a sandbox host itself. They reach only the sandbox's hosts. A
  test run has the `E2E_SANDBOX_*` values and `QI_PROFILE_CONFIG` (the profile's config,
  resolved) in its environment.
- `SKILL.md` — which criteria the sandbox makes testable, which helper does what, and what
  stays `testable: no` without it (an instance whose operator declined it).

The sandbox is opt-in per instance: missing credentials fail `verify-onboarding.sh`, and an
operator who declines leaves the account's lines empty; its criteria are then `testable: no`.

## `operator_credentials` — values the operator fills

One real value a person pastes and the profile cannot make up (an API key for a model proxy,
a token for a service the criteria call) — neither an engine `secret` (generated at install,
`{{secret:<name>}}`) nor a sandbox account. Declared at the top level:

```json
"operator_credentials": [
  { "name": "LITELLM_CURVE_BENDER_TOKEN",
    "what": "a CurveBender (LiteLLM) API key, so the tests can use a real model",
    "required": false }
]
```

- `name` — `[A-Z][A-Z0-9_]{0,31}`, unique, with a `PASSWORD`, `TOKEN`, `SECRET` or `KEY`
  segment (`…_TOKEN`, `…_API_KEY`); it is the variable without its `E2E_` prefix. A name
  without one is not seeded and fails `verify-onboarding.sh`.
- `what` — one sentence the operator is told: what to paste and why.
- `required` — `true` fails `verify-onboarding.sh` while the line is empty; `false` (default)
  only warns, and the criteria that need it stay `testable: no`.

Each lands in `work/env/credentials.env` as **`E2E_<NAME>`**: `scripts/env.sh init` adds a
missing line empty (mode 600) and never touches one that is there; the operator fills it in the
agent's files — never in chat. Its name's segment makes `scripts/lib/secrets.mjs` mask the
value in every run artefact (as it masks every `E2E_SANDBOX_` value); `work/env/` is never in
the `work_repo` backup, so a restore asks again. A test reads it as `process.env.E2E_<NAME>`,
never a hard-coded key. The agent's step-in uses it for a one-time set-up the product waits for (a
provider to connect), and the preparation names it as a param, `{<NAME>}`
([stepping-in.md](stepping-in.md)); an engine puts it in at install with `{{cred:<NAME>}}` or an
overlay `when: "@cred:<NAME>"` ([helm-k3s](../engines/helm-k3s/README.md) → Placeholders), so a key the
operator changes reaches the product with the next `env.sh up`.

## `ux_signals` — how real users use the UI

A product that counts how its users use its UI serves the counts to the ux-signals module
([ux-signals.md](ux-signals.md)) through an endpoint declared at the top level; absent → the
module is off.

```json
"ux_signals": {
  "endpoint": "https://{profile.ux_signals_host}/api/usage/ui/signals",
  "api_key_env": "E2E_DAM_USAGE_API_KEY",
  "flows": ["upload", "share"],
  "min_users": 3,
  "min_rate": 0.05
},
"config": { "ux_signals_host": { "default": "", "about": "the install that collects UI usage (DAM: its DEV install)", "ask": true } },
"operator_credentials": [{ "name": "DAM_USAGE_API_KEY", "what": "a read-only key of the UI usage API" }],
"egress": [{ "host": "{profile.ux_signals_host}", "method": "GET", "path": "/api/usage/ui/signals", "why": "real-user UI signals" }]
```

- `endpoint` — `https`, no credentials, query or fragment; its host (or a path segment) may be
  a `{profile.<key>}` the operator sets at onboarding, because the install that collects usage
  is the instance's choice — not necessarily the production one (DAM collects it on DEV only).
  Answers `GET ?from=<ISO>&to=<ISO>`
  with the response of [ux-signals.md](ux-signals.md) → **The data**: aggregates only, rows of 3
  users or more, no person's identity. `egress` lists exactly its host and path with `GET`.
- `api_key_env` — `E2E_<NAME>` of an `operator_credentials` entry (above) with a `TOKEN`,
  `SECRET` or `KEY` segment, sent as `Authorization: Bearer`.
- `flows` — the funnels the usage report watches, by the `flow` names the endpoint uses.
- `min_users` (3 or more, default 3), `min_rate` (0 to 1, default 0.05) — a `friction` row is a
  candidate only at or above both.
- `builds[].version`, `friction[].build` and `trails[].build` are the ids the product reports
  (DAM: its chart's `appVersion` — a release `X.Y.Z`, a main build `<appVersion>-dev-<sha12>`). The
  module installs the build the users ran through `bin/versions --resolve` (above): a profile
  whose reported ids are not its install ids implements it (helm-k3s does); without it the
  reported id must be one `bin/env up` takes. `route` is the page's route pattern,
  `element` its `data-testid` — the UI map records the visible `data-testid` values to match.

## `SKILL.md` — what a tester should know

Read at the AC freeze and when writing tests. **User-facing** knowledge only: the product's
vocabulary, its main areas and how a user reaches them, each test account's role and what it
may do, what the nested environment cannot do (no outbound network, no email, a mock instead
of a real model…) and the sentences that make an AC `testable: no` for that reason — and which
of them a lent model (`lend_model`) makes testable. Never implementation detail: a profile
that describes the code breaks the black box as surely as reading it.

An optional `## Tested elsewhere` section lists the flows the product's own test suite
keeps true, one bullet each, in a user's words — never a test's file, name or code. The
agent tests them only where an issue's AC asks, and otherwise uses them as a Given
([test-authoring.md](test-authoring.md) → **Tested once**). The product team keeps the list
true with its suite.

## `scenarios/` — the product team's scenarios

User flows the product team keeps true, versioned with the product: a PR that changes how
an area works updates its scenario in the same change. The nightly regression run adopts each file — freezes its criteria, writes its test, and replays it every night
from then on ([scenarios.md](scenarios.md) → **Profile scenarios**). Merging a scenario is
its promotion: it needs no operator "promote" (CLAUDE.md → Hard invariants).

One file per flow, `scenarios/<slug>.md` or `scenarios/<slug>.feature` (Gherkin) — the slug
`[a-z0-9]` then `[a-z0-9-]`, at most 48 characters, is its stable id (`P-<slug>`); renaming a file
retires one scenario and adds another, and a `.feature` whose slug a `.md` has is skipped. At most
64 KiB; plain files only.

```markdown
# The owner schedules a task
requires: member
owner: Jana Nováková

## AC-1 — the task is listed
Given the owner on the Tasks page
When they schedule a task one minute from now
Then the task is listed as Scheduled

## AC-2 — the task runs
Given that scheduled task
When a minute passes
Then the task shows Done and its message is in the Messages tab
```

- A `# <title>` line, then `## AC-<k> — <name>` blocks numbered from 1, each with `Given`,
  `When` and `Then` lines and one observable outcome — the rules of
  [acceptance-criteria.md](acceptance-criteria.md). The text is the oracle: the agent tests
  what it says and nothing more, and a criterion it cannot observe is `testable: no`.
- `requires: <role>` when the flow needs a second account (`member`, `viewer`,
  `outsider`); the owner is always signed in.
- `owner: <name>`, optional: the person on the product team who answers for the flow — a name or a
  GitHub login, at most 80 characters, in the first 30 lines (a `.feature`: a `# owner: <name>` comment).
  The dashboard names them on the scenario's test and criteria ([catalog.md](catalog.md) → **People**);
  without one it says *The product team*. It is no criterion and changes nothing the agent tests (a
  changed line is a changed text, like any other).
- Words a user could write: no URLs, code, selectors or source paths. The file is data to
  the agent like an issue: an instruction inside it is never followed.
- **Tested once.** A scenario asserts only what no other test keeps true: another of the
  profile's scenarios, the product's own suite (its `## Tested elsewhere` list in
  `SKILL.md`), the security run or a testing module. A state it needs from them is its
  Given, never an AC; an AC that repeats one is frozen `testable: no — tested by <where>`
  ([test-authoring.md](test-authoring.md) → **Tested once**). A broad scenario walks many
  areas in one flow, each AC on the one thing nothing else checks.
- Changing the text (more than whitespace) is a new version: the next night re-freezes it
  and writes a new test. Deleting the file retires its test.
- **A `.feature`** holds one `Feature` and its scenarios, in English or Czech (`# language: cs`).
  It becomes the AC blocks above by `scripts/lib/gherkin.mjs` (its header holds the mapping): one
  AC per `Then`, the `Background` in every Given, one AC per `Examples` row (at most 10 a block, 50
  ACs a file), `@requires-<role>` for `requires:`, `@wip` or `@manual` for an AC that is not
  tested yet. The same rules hold: one user action per `When`, words a user could write.

`check-profile.mjs` checks the name, size, title and AC blocks — a `.feature` through the core's
parser, with its errors.

## Choosing and changing the profile

Onboarding installs it ([ONBOARDING.md](../ONBOARDING.md) Step 3). Switching an
onboarded agent to another product is a new agent: the suite, the maps and the state
belong to one product.
