#!/usr/bin/env node
// catalog.mjs — the test catalog: every criterion, intent test (docs/intent.md), exploration and scenario test of
// work/suite as one self-contained, browsable HTML page (docs/catalog.md). Reads work/ and,
// once, the target's labelled issues (GET, for labels and state); writes work/catalog/ only.
//
//   node catalog.mjs   -> {"html", "bytes", "items", "images", "dropped_images", "sharp_images",
//                          "sharp_dropped", "reports", "report_shots", "report_shots_dropped",
//                          "thumbnails", "notes", "hash", "changed", "data", "live", "page_hash",
//                          "page_changed"}
//
// Two pages of one data: index.html carries the data and its pictures (within the render limit),
// for a static artifact (scripts/catalog/viewer.html); data.json carries every picture by reference
// and live.html none, for the interactive dashboard (scripts/dashboard/page.html), whose server (scripts/dashboard/server.mjs) serves data.json at once —
// the agent publishes live.html again only when `page_changed` (docs/catalog.md → The server).
//
// `notes` names every source that could not be read (the issues listing, the drift check, the
// coverage of the UI map): the page is still built, without what that source gives. A credential
// value or a token in the data -> exit 1, {"refused", "notes", "hash", "changed": false}, no page.
//
// Test-related content only — the page may be shared: who asked for a test and what they asked are no
// secret (a run's `trigger` names the person, `spec_texts` a scenario's words); never a verdicts file's `notes`, LESSONS.md, the operator
// conversation, a security finding, or anything of work/env/. The agent's `analysis` of a run and its
// sentence on a result (`explanation`, `note`) are written for the page (docs/reporting.md → The agent's
// analysis) and travel; the secrets scan holds them like everything else. `hash` covers the data without its
// generation time; `changed` = it differs from work/catalog/published.hash, which the agent
// writes after a publish. Stills and page shots are cached in work/catalog/thumbs/ twice — a small
// JPEG for lists and cards, a sharp WebP for the panel, the zoom and the product map (rendered by
// the suite's own playwright-core; none without it). Every small one is embedded first; then the
// sharp ones in the same order, while the page stays under its limit.
// `runs` lists every night, issue run, scenario run and run by hand with its number (`id`, R-<n>), build, verdicts and report
// reference — the page is the way into all of them; `rep` a run's report on the page (its tests' steps, errors and screenshots); `found` the issues opened from its problems; `pages[].hotspots` are the controls of the
// newest UI map with the items that name them, or reach the page the control leads to (the product map). `modules`, `design` and
// `findings` make it the control center (docs/modules.md): the modules' state, the design
// findings with their crops, the newest validation, property and stress results — of the security run its
// counts and report reference only.
// `features` (work/FEATURES.md) and `maintenance` (the open rows of work/MAINTENANCE.md) are the
// agent's groups of recurring tests and the proposals waiting for the operator (docs/features.md,
// docs/maintenance.md); a feature run (work/reruns/feature-<id>/) is a run of type `feature`.
// `knowledge` is work/KNOWLEDGE.md (docs/knowledge.md): the rules by topic with their versions, and the
// warnings — a conflict, an outdated test, an old behaviour still there, a behaviour nobody asked for.
// `problem_ids` numbers each problem of the runs F-<k> for good (work/catalog/problem-ids.json, lib/problems.mjs);
// `problems` is the one list both pages show — each problem's words, runs, state now and checks, the scenario
// whose text it is about, its words' changes, the jobs about it and its bug issue's moves (its history) — and
// `problems_dismissed` the rows of work/PROBLEMS.md, `problems_history` the dismissals and reopens of
// work/PROBLEMS-history.jsonl;
// `found` rows that moved on GitHub since the last build are events of work/catalog/bugs.json (lib/bugs.mjs),
// the dashboard's notifications. `alignment` lists the conflicts C-<k> of a pull request with the issue it
// closes (work/ALIGNMENT.md and its files, docs/pr-alignment.md): ids, numbers and the agent's own sentence only.
// The dismissals of the design findings and of the testing modules' findings (work/design/DISMISSED.md,
// work/findings/DISMISSED.md, lib/dismissals.mjs) travel with their findings: when, why, the role, the note.
// `blockers` are the open rows of work/BLOCKERS.md (`blockers.mjs list --open`, docs/autonomy.md): what
// stops the agent's work, its scope, owner, since, hits and retry time, the signature as the agent's own
// text — never a row's notes file (work/blockers/), which holds the evidence and the diagnosis.

import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { controlRe, esc, matchable, pageRe } from './lib/match.mjs';
import { AGENT_RGB, agentBoxes, drawMarks, splitMark } from './lib/shot-mark.mjs';
import { checksOf, stillsReader } from './lib/walk.mjs';
import { load as loadKnowledge, status as knowledgeStatus, successors, topicId } from './lib/knowledge.mjs';
import { login, logins, prOf } from './lib/pr-text.mjs';
import { closingNumbers } from './lib/scan-issues.mjs';
import { deskRef } from './lib/ux-field.mjs';
import { mtime, read, readJson, tableRows } from './lib/util.mjs';
import { designDismissal, dismissals, withFindingDismissals } from './lib/dismissals.mjs';
import { OWNERS, dismissedProblems, keyOf as problemKey, numberProblems, ownerOf, problemHistory, problemIds, problemsOf } from './lib/problems.mjs';
import { jobs as jobsOf } from './lib/jobs.mjs';
import { track as trackBugs } from './lib/bugs.mjs';
import { parse as parseAlignment } from './alignment.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const work = process.env.WORK_DIR ?? join(process.env.HOME ?? '/home/agent', 'work');
const runsRoot = process.env.QI_RUNS_ROOT ?? join(work, 'suite', '.e2e', 'runs');
const outDir = join(work, 'catalog');
const thumbsDir = join(outDir, 'thumbs');
const IMG_BUDGET = Number(process.env.QI_CATALOG_IMG_BUDGET ?? 8 * 1024 * 1024); // base64 bytes
const PAGE_MAX = 9 * 1024 * 1024; // the platform renders a page up to 10 MiB; images give way first
const notes = [];
const THUMB_W = 360;
const MAP_W = 720; // a page shot of the product map: wide enough to click a control on it
const SHARP_W = 1440; // the sharp copy: the screen at its own size, up to a wide viewport
const HISTORY_MAX = 30; // newest history entries per item: the page stays a few MB at a year of nights
const RUNS_MAX = 400; // newest runs of the Runs view
const HOTSPOTS_MAX = 120; // controls per page of the product map
const CLICKED = new Set(['nav', 'tabs', 'buttons', 'links']); // box kinds a click of the UI map's crawl can be
const DESIGN_CROPS_MAX = 80; // design findings' crops embedded, open and major first

const ls = (p) => { try { return readdirSync(p); } catch { return []; } };
const slug = (s) => String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const rows = (p) => tableRows(read(p));
const cfg = (k) => {
  const m = (read(join(work, 'CONFIG.md')) ?? '').match(new RegExp(`^- ${k.replace('.', '\\.')}:[ \\t]*(.*)$`, 'm'));
  return m ? m[1].replace(/\s+#.*$/, '').trim().replace(/^[`"']|[`"']$/g, '') : '';
};

// ------------------------------------------------------------------ state tables
const suite = new Map(rows(join(work, 'SUITE.md')).map(([test, owner, tier, hash, promoted]) =>
  [test, { owner, tier, hash, promoted: promoted && promoted !== '-' ? promoted : null }]));
const qa = new Map(rows(join(work, 'QA.md')).map(([n, acHash]) => [n, { acHash }]));
const scen = new Map(rows(join(work, 'SCENARIOS.md')).map(([id, source, , , specHash, build, verdict, status, utc]) => [id,
  { source, specHash, status: status || null, result: verdict && verdict !== '-' ? { verdict, build: build && build !== '-' ? build : null, utc: utc || null } : null }]));
// A scenario's test key: S-7 -> scenario-7, a profile scenario P-sign-in -> profile-sign-in.
const scenKey = (id) => (String(id).startsWith('P-') ? `profile-${String(id).slice(2)}` : `scenario-${String(id).replace(/^S-/i, '')}`);
const heals = rows(join(work, 'HEALS.md')).map(([utc, test, ac, build, , , basis]) => ({ utc, test, ac, build, basis }));
const flaky = rows(join(work, 'FLAKY.md')).map(([utc, test, ac, build, runs, passes]) => ({ utc, test, ac, build, runs: +runs || null, passes: +passes || 0 }));
// The names people gave tests on the dashboard (work/TEST-NAMES.md `| key | name | renamed_utc |`, written by
// the dashboard server for a "rename" press): a name there wins over the criterion's own.
const testNames = new Map(rows(join(work, 'TEST-NAMES.md')).filter(([k, n]) => /^(?:issue-\d+|scenario-\d+|profile-[a-z0-9][a-z0-9-]*)\/(?:AC|IN)-\d+$/.test(k ?? '') && n).map(([k, n]) => [k, n]));
const collections = rows(join(work, 'CATALOG.md')).map(([name, members]) =>
  ({ name, members: String(members ?? '').split(',').map((s) => s.trim()).filter(Boolean) })).filter((c) => c.name);
// The agent's features (docs/features.md) and the open test maintenance proposals (docs/maintenance.md).
const cells = (s, sep) => String(s ?? '').split(sep).map((x) => x.trim()).filter((x) => x && x !== '-');
const features = rows(join(work, 'FEATURES.md')).filter(([id]) => /^[a-z0-9][a-z0-9-]{0,39}$/.test(id ?? ''))
  .map(([id, name, aliases, members]) => ({ id, name: name || id, aliases: cells(aliases, ';'), members: cells(members, ',') }));
// The product knowledge (docs/knowledge.md): every rule — what the product should do, why, on whose word, what the
// product did when last seen — with its versions, grouped by topic, and the warnings the rules give together.
function knowledgeData() {
  let kr;
  try { kr = loadKnowledge(join(work, 'KNOWLEDGE.md')); } catch (e) { notes.push(`${e.message}: no product knowledge on the page`); return null; }
  if (!kr.length) return null;
  const own = (t) => (t && t !== '-' ? t : null);
  const opt = (v) => (v && v !== '-' ? v : null);
  const rules = kr.map((r) => ({ id: r.id, topic: topicId(r.topic), statement: own(r.statement), why: own(r.why), source: r.source,
    quote: own(r.quote), state: r.state, supersedes: r.supersedes, superseded_by: successors(kr, r.id).map((x) => x.id),
    reality: r.reality, reality_build: opt(r.reality_build), reality_ref: opt(r.reality_ref), reality_utc: opt(r.reality_utc),
    tests: r.tests, added_utc: r.added_utc }));
  const topics = new Map();
  for (const r of kr) { const id = topicId(r.topic); if (!topics.has(id)) topics.set(id, { id, name: r.topic, rules: [] }); topics.get(id).rules.push(r.id); }
  return { rules, topics: [...topics.values()].sort((a, b) => a.name.localeCompare(b.name)), status: knowledgeStatus(kr) };
}
const knowledge = knowledgeData();
// A rework's details (docs/maintenance.md → The proposal's details) and its diff: the agent's own words,
// cut and checked like a basis; a file of another shape is left out.
const MAINT_DIFF_MAX = 12 * 1024;
const TEST_REF_RE = /^(#\d{1,7}|S-\d{1,6}|P-[a-z0-9][a-z0-9-]{0,40})( (AC|IN)-\d{1,3})?$/;
function maintDetails(id) {
  const d = readJson(join(work, 'maintenance', `${id}.json`));
  const out = {};
  if (d && typeof d === 'object' && !Array.isArray(d) && typeof d.spec === 'boolean') {
    const steps = (xs) => (Array.isArray(xs) ? xs.slice(0, 20).map((x) => said(x, 200)).filter(Boolean) : []);
    const because = (Array.isArray(d.because) ? d.because : []).slice(0, 3).map((b) => {
      const n = Number.isInteger(b?.issue) ? b.issue : Number.isInteger(b?.pr) ? b.pr : null;
      return n && n > 0 ? { [Number.isInteger(b.issue) ? 'issue' : 'pr']: n, quote: said(b.quote, 300) } : null; }).filter(Boolean);
    Object.assign(out, { spec: d.spec && because.length > 0, because: d.spec ? because : [], before: steps(d.before), after: steps(d.after), found: said(d.found, 300) });
  }
  // A step-in's details (docs/stepping-in.md → Record and tell): its class, what the agent saw and did,
  // the step it proposes in words, and the tests the same screen stopped.
  if (d && typeof d === 'object' && !Array.isArray(d) && ['setup', 'flow'].includes(d.step_in)) {
    Object.assign(out, { step_in: d.step_in, saw: said(d.saw, 300), did: said(d.did, 300), step: said(d.step, 300),
      stopped: (Array.isArray(d.stopped) ? d.stopped : []).filter((t) => typeof t === 'string' && TEST_REF_RE.test(t)).slice(0, 30) });
  }
  let diff = null;
  try { diff = readFileSync(join(work, 'maintenance', `${id}.diff`), 'utf8'); } catch { /* none prepared */ }
  if (diff && !/[\u0000-\u0008\u000e-\u001f]/.test(diff)) out.diff = diff.length > MAINT_DIFF_MAX ? `${diff.slice(0, MAINT_DIFF_MAX)}\n… cut: the full diff is work/maintenance/${id}.diff` : diff;
  return out;
}
const maintenance = rows(join(work, 'MAINTENANCE.md')).filter((r) => /^M-\d{1,6}$/.test(r[0] ?? '') && r[6] === 'open')
  .map(([id, test, kind, build, basis, proposal, , opened]) => ({ id, test, kind, build, basis, proposal, opened_utc: opened }));
let drift = [];
try {
  drift = JSON.parse(execFileSync('bash', [join(HERE, 'check-asserts.sh'), '--json'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })).drift ?? [];
} catch { notes.push('drift not measured (check-asserts.sh --json failed)'); }
const drifted = (file) => drift.some((d) => String(d.test ?? d.file ?? d).endsWith(file));

// --------------------------------------------------------------------- criteria
// `# #42 — <title>` / `# S-7 — <title>`, an issue's `summary:` line (docs/acceptance-criteria.md → Output),
// then `## AC-1 — <name>` (or `## EX-1 (from AC-1, …)`) sections with Given/When/Then (Expected) lines,
// the source's `quote:`, surface and testable. A `## Q-<k>` section is no criterion.
function parseCriteria(text) {
  if (!text) return null;
  const title = (text.match(/^# (?:#\d+|S-\d+|P-[a-z0-9][a-z0-9-]*) — (.*?)(?:\s{2,}\S+:.*)?$/m) ?? [])[1] ?? null;
  const summary = (text.split(/^## /m)[0].match(/^summary:\s*(\S.*?)\s*$/m) ?? [])[1]?.slice(0, 400) ?? null;
  const source = (text.split(/^## /m)[0].match(/^source:\s*([\w-]+)/m) ?? [])[1] ?? null;
  // When the agent froze the criteria (the header's `frozen_utc:`): how old the words it holds are.
  const frozen = (text.split(/^## /m)[0].match(/\bfrozen_utc:\s*(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z)/) ?? [])[1] ?? null;
  const acs = [];
  for (const sec of text.split(/^## /m).slice(1)) {
    const head = sec.split('\n')[0];
    const id = (head.match(/^((?:AC|IN|EX)-\d+)/) ?? [])[1];
    if (!id) continue;
    const line = (k) => ((sec.match(new RegExp(`^${k}[: ]\\s*(.*)$`, 'm')) ?? [])[1] ?? null);
    const testable = line('testable');
    acs.push({
      id, name: (head.match(/ — (.*)$/) ?? [])[1] ?? null, goal: line('Goal'),
      // A scenario's file without `from:` lines (frozen before they were written) names no source per criterion.
      quote: line('quote'), from: line('from') != null ? FROM_OF(line('from')) : source === 'request' ? null : FROM_OF(source),
      given: line('Given'), when: line('When'), then: line('Then') ?? line('Expected'),
      surface: line('surface'), testable: testable == null ? true : /^yes/.test(testable),
    });
  }
  return { title, summary, source, frozen, acs };
}
// Where a criterion's words stand (docs/acceptance-criteria.md → Output, A scenario's sources): its `from:`
// line, else the file's `source:` line. In an issue's file a part of the issue; in a scenario's file an issue
// (`issue #<n>`, `issue #<n> comment <date>`), the profile, the operator's word of a date, the request, or a
// discovery basis (`ui|heuristic|lead <what>`). Only these shapes; anything else is no source.
function FROM_OF(v) {
  const t = String(v ?? '').trim(), c = t.match(/^comment\s+(\d{4}-\d{2}-\d{2})\b/);
  if (c) return { kind: 'comment', date: c[1] };
  if (['title', 'done-when', 'body', 'profile', 'request'].includes(t)) return { kind: t };
  const i = t.match(/^issue\s+#(\d{1,9})(?:\s+comment\s+(\d{4}-\d{2}-\d{2}))?$/);
  if (i && +i[1] > 0) return { kind: 'issue', issue: +i[1], ...(i[2] ? { date: i[2] } : {}) };
  const o = t.match(/^operator\s+(\d{4}-\d{2}-\d{2})$/);
  if (o) return { kind: 'operator', date: o[1] };
  const b = t.match(/^(ui|heuristic|lead)\s+(\S.{0,199})$/);
  return b ? { kind: b[1], what: b[2] } : null;
}

// ------------------------------------------------------------------- test files
const STR = String.raw`(['"\x60])((?:\\.|(?!\1)[\s\S])*?)\1`;
const STEP = new RegExp(String.raw`\b(app\.open|agent\.act|agent\.assert|app\.screenshot)\(\s*(['"\x60])((?:\\.|(?!\2)[\s\S])*?)\2`, 'g');
const STEP_KIND = { 'app.open': 'open', 'agent.act': 'act', 'agent.assert': 'assert', 'app.screenshot': 'shot' };
const unjs = (s) => s.replace(/\$\{\s*(\w+)\s*\}/g, '{$1}').replace(/\\(.)/g, '$1');

function parseTestFile(src) {
  const first = src.search(/^\s*test\(/m);
  const head = first >= 0 ? src.slice(0, first) : src;
  const summary = (head.match(/@qi-summary\s+(.+?)(?=\s*(?:@qi-|\*\/|\n|$))/) ?? [])[1]?.trim() ?? null;
  const area = (head.match(/@qi-area\s+([\w-]+)/) ?? [])[1] ?? null;
  // The test in plain words, from the user's side (docs/test-authoring.md → File and test shape):
  // `@qi-scenario` and a `- ` bullet a line, up to the next tag or the comment's end.
  const scenario = [];
  for (const l of ((head.match(/@qi-scenario\b([\s\S]*?)(?=@qi-|\*\/|$)/) ?? [])[1] ?? '').split('\n').map((x) => x.replace(/^\s*\*?\s?/, '').trim())) {
    if (/^[-•]\s+/.test(l)) scenario.push(l.replace(/^[-•]\s+/, ''));
    else if (l && scenario.length) scenario[scenario.length - 1] += ` ${l}`;
  }
  const starts = [...src.matchAll(/^\s*test\(\s*/gm)].map((m) => m.index);
  const tests = starts.map((s, i) => {
    const body = src.slice(s, starts[i + 1] ?? src.length);
    const title = unjs((body.match(new RegExp(String.raw`^\s*test\(\s*` + STR)) ?? [])[2] ?? '');
    const id = (title.match(/\b((?:AC|IN|EX)-\d+)\b/) ?? [])[1] ?? null;
    // The criteria this walk checks (lib/walk.mjs): its `criterion('<id>', …)` calls in order, else the title's one.
    const ids = [...new Set([...body.matchAll(/\bcriterion\(\s*['"]((?:AC|IN|EX)-\d+)['"]/g)].map((m) => m[1]))];
    if (!ids.length && id) ids.push(id);
    const session = (body.match(/session:\s*['"]([\w-]+)['"]/) ?? [])[1] ?? 'owner';
    const tags = [...((body.match(/tags:\s*\[([^\]]*)\]/) ?? [])[1] ?? '').matchAll(/['"]([^'"]+)['"]/g)].map((m) => m[1]);
    const steps = [];
    for (const m of body.matchAll(STEP)) steps.push({ kind: STEP_KIND[m[1]], text: unjs(m[3]).slice(0, 240), at: m.index });
    const inBlock = ids.map((x) => body.match(new RegExp(String.raw`//\s*${x} begin([\s\S]*?)//\s*${x} end`))?.[1] ?? '').join('\n');
    for (const m of inBlock.matchAll(/expect\(([\s\S]*?)\)\s*\.\s*(not\.)?(to\w+)\(([^;]*?)\)\s*;/g)) {
      steps.push({ kind: 'expect', text: `${m[1].replace(/\s+/g, ' ').trim()} ${m[2] ?? ''}${m[3]}(${m[4].replace(/\s+/g, ' ').trim()})`.slice(0, 240), at: body.indexOf(m[0]) });
    }
    steps.sort((a, b) => a.at - b.at);
    // Where the test starts in its file (1-based), for its code on the page (docs/dashboard-page.md → The test's code).
    const lead = body.length - body.trimStart().length, line = src.slice(0, s + lead).split('\n').length;
    return {
      title, id: ids[0] ?? id, ids, session, tags, line,
      steps: steps.map(({ kind, text }) => ({ kind, text })),
      checks: { expects: (inBlock.match(/\bexpect\(/g) ?? []).length, agent_asserts: (body.match(/\bagent\.assert\(/g) ?? []).length },
      pages: [...new Set(steps.filter((x) => x.kind === 'open' && x.text.startsWith('/')).map((x) => x.text.replace(/\?.*$/, '')))],
      body,
    };
  });
  return { summary, area, scenario, tests };
}

// --------------------------------------------------------------------- verdicts
const history = new Map(); // item key -> [{build, run, value, utc}]
const addHist = (key, h) => { if (!h.value) return; (history.get(key) ?? history.set(key, []).get(key)).push(h); };
// A risk check in observe mode (docs/risks.md) counts in work/RISKS.md only: no reader sees it yet.
const observedRisk = new Set(); // item keys
const isObserved = (e) => !!(e?.risk && e.mode === 'observe');
const stillRuns = new Map(); // item key -> [{label, utc, mark}] candidate runs, newest last; mark: the entry's agent mark
const evidence = new Map(); // origin key -> artifact reference
const titles = new Map(); // origin key -> title from a verdicts file
const runs = []; // every run: nights, issue runs, scenario runs (the Runs view)
// artifact.id holds the platform's reference; a link when it is one. artifact.url, beside it, the
// report's share link (docs/reporting.md → Delivery step 1) — a link the page opens in one click.
// The security report never links: its findings stay out of the page (docs/catalog.md → Never).
const HTTPS = /^https:\/\/\S+$/;
// A run's own revision: `<report dir>/artifact.run`, the link the delivery opened and saw this run's
// build on (docs/reporting.md → Delivery step 1). Without it a run links the issue's newest report.
const runRef = (dir, f) => {
  const u = read(join(dir, f.replace(/^verdicts-/, 'report-').replace(/\.json$/, ''), 'artifact.run'))?.trim();
  return u && HTTPS.test(u) ? u : null;
};
const artRef = (dir, { link = true } = {}) => {
  const u = link ? read(join(dir, 'artifact.url'))?.trim() : null;
  if (u && HTTPS.test(u)) return u;
  const a = read(join(dir, 'artifact.id'))?.trim();
  return a ? (HTTPS.test(a) ? a : `platform://artifacts/${a}`) : null;
};

// How long a run took and what it cost (docs/catalog.md → every run). From the run's own file:
// `minutes`, else `started_utc` to its time; `cost_usd` only when the file has it — never estimated.
const epoch = (u) => { const t = Date.parse(u); return Number.isFinite(t) ? t / 1000 : null; };
const span = (from, to) => { const a = epoch(from); const b = epoch(to); return a != null && b != null && b >= a && b - a < 86400 ? Math.round(b - a) : null; };
const secsOf = (v, utc) => (typeof v.minutes === 'number' && v.minutes > 0 && v.minutes < 1440 ? Math.round(v.minutes * 60) : span(v.started_utc, utc));
const costOf = (v) => (typeof v.cost_usd === 'number' && Number.isFinite(v.cost_usd) && v.cost_usd >= 0 ? Math.round(v.cost_usd * 100) / 100 : null);

// Why a result is not a pass (docs/reporting.md → Cause of a failure): the product (the feature under
// test), the test itself, or the environment (the product as a whole did not work in the agent's VM:
// its install, its deployment configuration, the nested platform). The verdict's own `cause`, else
// what the verdict claims: `failed` and `regression` a product defect, `needs-review` the test.
const CAUSES = ['product', 'test', 'environment'];
const CAUSE_OF = new Set(['failed', 'regression', 'needs-review', 'blocked', 'flaky']);
const CAUSE_DEFAULT = { failed: 'product', regression: 'product', 'needs-review': 'test' };
const causeOf = (e, judged = true) => (!CAUSE_OF.has(e?.verdict ?? e?.status) ? null
  : CAUSES.includes(e?.cause) ? e.cause : judged ? CAUSE_DEFAULT[e?.verdict] ?? null : null);
// The agent's reading of a run (docs/reporting.md → The agent's analysis) and its one sentence on a
// result that is not a pass: text only, each field capped.
const txt = (x, n = 600) => (typeof x === 'string' && x.trim() ? x.trim().slice(0, n) : null);
const said = (x, n) => txt(x, n); // the agent's own text
for (const m of maintenance) Object.assign(m, maintDetails(m.id));
// The preparation's steps (docs/stepping-in.md → The preparation): a step-in's `prepare` row the agent
// applied itself or the operator accepted, with what it saw and did, so a person can take it out again.
const preparation = rows(join(work, 'MAINTENANCE.md')).filter((r) => /^M-\d{1,6}$/.test(r[0] ?? '') && r[2] === 'intervention' && r[5] === 'prepare' && ['applied', 'accepted'].includes(r[6]))
  .map(([id, test, , build, basis, , state, , closed]) => { const d = maintDetails(id); return { id, test, build, basis, state, utc: closed, saw: d.saw ?? null, did: d.did ?? null, step: d.step ?? null, stopped: d.stopped ?? [] }; });
const CERTAINTY = new Set(['high', 'medium', 'low']);
const PROBLEM_SEVERITY = new Set(['critical', 'high', 'medium', 'low']);
// A regression's suspects (`[{ref: "#123" | "PR #812", why}]`) and when it was first seen (`{build, utc}`).
const BUILD_RE = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,127}$/;
const suspectsOf = (xs) => (Array.isArray(xs) ? xs : []).filter((x) => x && /^(#|PR #)[1-9]\d{0,6}$/.test(String(x.ref))).slice(0, 10).map((x) => ({ ref: x.ref, why: said(x.why, 200) }));
const firstSeenOf = (x) => (x && BUILD_RE.test(String(x.build)) ? { build: x.build, utc: /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(String(x.utc)) ? x.utc : null } : null);
const analysisOf = (v) => {
  const a = v?.analysis;
  if (!a || typeof a !== 'object') return null;
  const problems = (Array.isArray(a.problems) ? a.problems : []).filter((p) => p && typeof p === 'object' && said(p.title, 120)).slice(0, 20).map((p) => {
    const cause = CAUSES.includes(p.cause) ? p.cause : null;
    return { title: said(p.title, 120), cause, severity: PROBLEM_SEVERITY.has(p.severity) ? p.severity : null, certainty: CERTAINTY.has(p.certainty) ? p.certainty : null,
      about: (Array.isArray(p.about) ? p.about : []).map((r) => txt(r, 80)).filter((r) => r && /^(#\d+|S-\d+|P-[a-z0-9][a-z0-9-]*)( (AC|IN|EX)-\d+)?$/.test(r)).slice(0, 30),
      what: said(p.what), where: said(p.where), why: said(p.why), fix: said(p.fix), next: said(p.next),
      // Whose task the fix is: its own, else by its cause (a file of an earlier version has none).
      owner: OWNERS.includes(p.owner) ? p.owner : ownerOf({ cause }), pre_existing: p.pre_existing === true,
      ...(suspectsOf(p.suspects).length ? { suspects: suspectsOf(p.suspects) } : {}), ...(firstSeenOf(p.first_seen) ? { first_seen: firstSeenOf(p.first_seen) } : {}) };
  });
  const out = { summary: said(a.summary, 1200), problems, next: said(a.next) };
  return out.summary || problems.length || out.next ? out : null;
};
// Who started a run, from where, and why (docs/reporting.md → **Who started the run**): `via` from a
// closed set, `who` a person's or a schedule's name, `why` the agent's one line. A field that is not text
// is left out; a file without `trigger`
// says nothing.
const VIA = new Set(['github', 'schedule', 'slack', 'chat', 'dashboard', 'discovery', 'profile']);
const triggerOf = (v) => {
  const t = v?.trigger;
  if (!t || typeof t !== 'object' || !VIA.has(t.via)) return null;
  const who = txt(t.who, 80);
  return { via: t.via, who: who && !/[\u0000-\u001f\u007f<>]/.test(who) ? who : null, why: said(t.why, 200) };
};
const whyOf = (e) => (CAUSE_OF.has(e?.verdict) || e?.verdict === 'inconclusive' || e?.verdict === 'healed' || e?.verdict === 'superseded' ? said(e.explanation) ?? said(e.note) : null);
const withWhy = (o, w) => (w ? { ...o, why: w } : o); // only a result the agent explained carries `why`
// What is wrong, in the agent's words (docs/reporting.md → `expected` and `wrong`): what it expected and what
// was there instead. The page puts them beside the screen at the failure.
const wrongOf = (e) => {
  if (!(CAUSE_OF.has(e?.verdict) || e?.verdict === 'partial')) return null;
  const wrong = said(e?.wrong, 300), expected = said(e?.expected, 300);
  return wrong || expected ? { ...(wrong ? { wrong } : {}), ...(expected ? { expected } : {}) } : null;
};
const withWrong = (o, w) => (w ? { ...o, ...w } : o);
// Where the agent stepped in (docs/stepping-in.md → Record): its class, the step, what it saw and what it
// did, in its own words — on a pass too. The page marks the result with it.
const STEP_AT_MAX = 999;
const stepInOf = (e) => {
  const x = e?.intervened;
  if (!x || typeof x !== 'object' || !['setup', 'flow'].includes(x.kind)) return null;
  const saw = said(x.saw, 300), did = said(x.did, 300);
  return saw || did ? { kind: x.kind, at: Number.isInteger(x.at) && x.at > 0 && x.at <= STEP_AT_MAX ? x.at : null, saw, did } : null;
};
// The facts of a result (docs/reporting.md → Verdicts file): the product's error at the check as written, why the
// baseline stopped, the builds a regression came between (docs/triage.md), the issue that explains a change.
const factsOf = (e) => {
  const out = {}, rb = e?.regressed_between;
  const err = said(e?.error_at_check, 300); if (err) out.error_at_check = err;
  if (/^[a-z][a-z-]{0,30}$/.test(String(e?.baseline_blocked_reason ?? ''))) out.baseline_blocked_reason = e.baseline_blocked_reason;
  if (rb && BUILD_RE.test(String(rb.from)) && BUILD_RE.test(String(rb.to))) out.regressed_between = { from: rb.from, to: rb.to, builds_between: Number.isInteger(rb.builds_between) && rb.builds_between >= 0 ? rb.builds_between : null };
  if (Number.isInteger(e?.because_issue) && e.because_issue > 0) out.because_issue = e.because_issue;
  return Object.keys(out).length ? out : null;
};
// An entry's own words beside its verdict: what was wrong (not a pass), where the agent stepped in, and its facts.
const wordsOf = (e) => { const w = wrongOf(e), s = stepInOf(e), f = factsOf(e); return w || s || f ? { ...(w ?? {}), ...(s ? { intervened: s } : {}), ...(f ?? {}) } : null; };
// The agent's mark (docs/reporting.md → The mark), kept only to frame the report's shot it names; never on the page as such.
const withMark = (o, m) => (agentBoxes(m).length && m.side !== 'baseline' ? { ...o, _mark: m } : o);
const WORST = ['regression', 'failed', 'needs-review', 'flaky', 'inconclusive', 'partial', 'blocked', 'not-testable', 'passed', 'verified'];
const rank = (v) => (WORST.includes(v) ? WORST.indexOf(v) : WORST.length);
// The issue's or the scenario's criteria now (its ac_hash or spec_hash) against a file's (`verdicts-<hash>-<candidate>`):
// a file of earlier criteria is a run of its own, but its results are no result of a criterion now (docs/issue-qa.md → ac_changed).
const hashOfFile = (v, f) => String((/^verdicts-([^-]+)-/.exec(f) ?? [])[1] ?? v.ac_hash ?? v.spec_hash ?? '');
const hashNow = (h) => (h && h !== '-' ? h : null);
function readVerdicts(dir, okey, run, ref, current = null) {
  const mine = [];
  for (const f of ls(dir).filter((x) => /^verdicts-.*\.json$/.test(x))) {
    const v = readJson(join(dir, f));
    if (!v) continue;
    const utc = v.generated_utc ?? new Date(mtime(join(dir, f))).toISOString().replace(/\.\d+Z$/, 'Z');
    const build = v.candidate ?? v.build ?? null;
    const earlier = !!current && hashOfFile(v, f) !== current;
    if (v.title && !earlier) titles.set(okey, v.title);
    for (const ex of v.explorations ?? []) if (isObserved(ex)) observedRisk.add(`${okey}/${ex.id}`);
    // A scenario's file has no top verdict: its worst criterion stands for the run.
    const worst = (v.acs ?? []).map((e) => e?.verdict).filter(Boolean).sort((a, b) => rank(a) - rank(b))[0] ?? null;
    const own = runRef(dir, f);
    const r = { type: run, ref, build, baseline: v.baseline ?? null, utc, verdict: v.verdict ?? worst, report: own ?? artRef(dir), ...(own ? { report_own: true } : {}), secs: secsOf(v, utc), cost_usd: costOf(v),
      analysis: analysisOf(v), trigger: triggerOf(v), _ev: { c: v.candidate_run ?? null, b: v.baseline_run ?? null, x: v.explorations_run ?? null },
      _media: `${relative(work, dir)}/${f.replace(/^verdicts-/, 'report-').replace(/\.json$/, '')}`,
      ...(earlier ? { earlier_criteria: true } : {}),
      entries: [...(v.acs ?? []), ...(v.intents ?? []), ...(v.explorations ?? []).filter((e) => !isObserved(e))].filter((e) => e?.id && e.verdict).map((e) => withMark(withWrong(withWhy({ key: `${okey}/${e.id}`, value: e.verdict, cause: causeOf(e) }, whyOf(e)), wordsOf(e)), e.mark)) };
    runs.push(r); mine.push(r);
    if (earlier) continue;
    // An intent test (docs/intent.md) runs in the same candidate run as the criteria.
    for (const ac of [...(v.acs ?? []), ...(v.intents ?? [])]) {
      const key = `${okey}/${ac.id}`;
      addHist(key, withWhy({ build, run, value: ac.verdict, utc, cause: causeOf(ac) }, whyOf(ac)));
      if (v.candidate_run) (stillRuns.get(key) ?? stillRuns.set(key, []).get(key)).push({ label: v.candidate_run, utc, mark: ac.mark ?? null });
    }
    for (const ex of (v.explorations ?? []).filter((e) => !isObserved(e))) {
      const key = `${okey}/${ex.id}`;
      addHist(key, withWhy({ build, run: 'exploration', value: ex.verdict, utc, cause: causeOf(ex) }, whyOf(ex)));
      if (v.explorations_run) (stillRuns.get(key) ?? stillRuns.set(key, []).get(key)).push({ label: v.explorations_run, utc, mark: ex.mark ?? null });
    }
  }
  // One report artifact an issue or scenario, a revision a run (docs/reporting.md → Delivery step 1): a run
  // with its revision's link opens its own report; any other older run says that its link is the newest report.
  mine.sort((a, b) => String(a.utc).localeCompare(String(b.utc))).slice(0, -1).forEach((r) => { if (r.report && !r.report_own) r.report_newer = true; });
  if (artRef(dir)) evidence.set(okey, artRef(dir));
}
for (const n of ls(join(work, 'issues')).filter((x) => /^\d+$/.test(x))) readVerdicts(join(work, 'issues', n), `issue-${n}`, 'issue', `#${n}`, hashNow(qa.get(n)?.acHash));
for (const s of ls(join(work, 'scenarios')).filter((x) => /^(S-\d+|P-[a-z0-9][a-z0-9-]*)$/.test(x))) readVerdicts(join(work, 'scenarios', s), scenKey(s), 'scenario', s, hashNow(scen.get(s)?.specHash));
// A raw result's history entry and its run's entry: a failure with no cause of its own takes the cause of the
// check's last judged failure (below, with the items; never of a stop before the check), else its cause is not known — never the product's by default.
const raws = new Map(); // history entry -> run entry
// A suite run's report.json, read once per label: its results and where its files are.
const e2eRuns = new Map();
const e2eRun = (label) => {
  if (!label || !/^[A-Za-z0-9._-]{1,120}$/.test(label)) return null;
  if (!e2eRuns.has(label)) {
    const r = readJson(join(runsRoot, label, 'report.json'));
    // `start`: when the suite run began (its first attempt), to tell whose it is when a label serves runs one after another.
    const starts = (r?.run?.results ?? []).flatMap((x) => (x?.attempts ?? []).map((a) => Date.parse(a?.startedAt ?? ''))).filter(Number.isFinite);
    e2eRuns.set(label, r ? { results: r.run?.results ?? [], start: starts.length ? Math.min(...starts) : null, roots: [join(runsRoot, label, 'artifacts'), join(runsRoot, label, 'results'), join(runsRoot, label)] } : null);
  }
  return e2eRuns.get(label);
};
// The test files' stills (lib/walk.mjs): a walk that stopped before its check's still did not reach the check.
const stillsFor = stillsReader(join(work, 'suite'), (f) => readFileSync(f, 'utf8'));
// One check's result in a suite run, as its walk reads it now; null when the run's report is gone.
function walkOf(label, key) {
  const run = e2eRun(label); if (!run) return null;
  const [okey, id] = key.split('/');
  const tags = [id.startsWith('EX-') ? `${okey}-ex` : okey, id.toLowerCase()];
  const res = run.results.find((r) => tags.every((t) => (r.tags ?? []).includes(t)));
  return res ? checksOf(res, { stills: stillsFor(res) }).find((c) => c.id === id)?.status ?? null : null;
}
// A raw result recorded `failed` whose walk stopped before its check (a record of an earlier rerun.mjs,
// which read a test of one check without its still as failed) is `blocked`: the check was not reached.
const rawStatus = (label, key, stored) => (stored === 'failed' && walkOf(label, key) === 'not-reached' ? 'blocked' : stored);
// Runs by hand (scripts/rerun.mjs, docs/on-demand.md → "run #N"): each criterion's raw result —
// passed, failed or blocked — never a verdict. No published report: their report on the page is their
// suite runs' steps, screenshots and video (`rep`, below), as for every run.
const RERUN_REF = /^(?:#\d{1,7}(?: (?:AC|IN|EX)-\d{1,3})?|S-\d{1,6}(?: (?:AC|EX)-\d{1,3})?|P-[a-z0-9][a-z0-9-]{0,40}(?: (?:AC|EX)-\d{1,3})?)$/;
const stemRef = (stem) => (stem.startsWith('issue-') ? `#${stem.slice(6)}` : stem.startsWith('profile-') ? `P-${stem.slice(8)}` : `S-${stem.slice(9)}`);
// One "run <ref>, <ref>…" is one run: its records of one test (labels `…-<HHMM>-<position>`,
// docs/on-demand.md) join under the label without the position, at the time of the last of them.
const LABEL_OK = /^[A-Za-z0-9._-]{1,120}$/;
const batchOf = (label) => (/^(rerun-.+-\d{4})-\d{1,2}$/.exec(label) ?? [])[1] ?? null;
for (const stem of ls(join(work, 'reruns')).filter((x) => /^(issue-\d+|scenario-\d+|profile-[a-z0-9][a-z0-9-]*)$/.test(x))) {
  const groups = new Map(); // batch label (or the file) -> [{v, utc}]
  for (const f of ls(join(work, 'reruns', stem)).filter((x) => x.endsWith('.json'))) {
    const v = readJson(join(work, 'reruns', stem, f));
    if (!v || typeof v.results !== 'object') continue;
    const utc = v.utc ?? new Date(mtime(join(work, 'reruns', stem, f))).toISOString().replace(/\.\d+Z$/, 'Z');
    const label = LABEL_OK.test(String(v.label)) ? v.label : null, batch = label && batchOf(label);
    const k = batch ? `batch:${batch}:${v.build ?? ''}` : `file:${f}`;
    (groups.get(k) ?? groups.set(k, []).get(k)).push({ v, utc, label, batch });
  }
  for (const g of groups.values()) {
    g.sort((a, b) => String(a.utc).localeCompare(String(b.utc)) || String(a.label).localeCompare(String(b.label), 'en', { numeric: true }));
    const last = g.at(-1), utc = last.utc, build = g[0].v.build ?? null;
    const byKey = new Map(), evBy = {};
    for (const { v, label } of g) for (const [id, r] of Object.entries(v.results)) {
      if (!/^(AC|IN|EX)-\d+$/.test(id) || !['passed', 'failed', 'blocked'].includes(r?.status)) continue;
      const value = label ? rawStatus(label, `${stem}/${id}`, r.status) : r.status;
      byKey.set(`${stem}/${id}`, { key: `${stem}/${id}`, value, cause: value === r.status ? causeOf(r, false) : null });
      // The suite run each result came from (rerun.mjs's <label>): its steps, screenshots and video.
      if (label) evBy[`${stem}/${id}`] = label;
    }
    const entries = [...byKey.values()].sort((a, b) => a.key.localeCompare(b.key, 'en', { numeric: true }));
    for (const e of entries) { const h = { build, run: 'rerun', value: e.value, utc, cause: e.cause }; addHist(e.key, h); raws.set(h, e); }
    const worst = entries.map((e) => e.value).sort((a, b) => rank(a) - rank(b))[0] ?? null;
    // What it ran (rerun.mjs's <ref>, a list for a batch), for the page's "Run the same tests again".
    const scopes = [...new Set(g.map(({ v }) => (typeof v.ref === 'string' && RERUN_REF.test(v.ref) ? v.ref : null)))];
    const scope = scopes.every(Boolean) && scopes.length <= 20 ? scopes.join(', ') : null;
    const secs = g.length > 1 ? g.reduce((n, { v, utc: u }) => n + (secsOf(v, u) ?? 0), 0) || null : secsOf(last.v, utc);
    const costs = g.map(({ v }) => costOf(v)).filter((c) => c !== null);
    const trigger = triggerOf(g[0].v);
    if (trigger && g.length > 1 && scope) trigger.why = `run ${scope}`;
    runs.push({ type: 'rerun', ref: stemRef(stem), build, utc, verdict: worst, report: null, secs, cost_usd: costs.length ? Math.round(costs.reduce((a, b) => a + b, 0) * 100) / 100 : null, trigger,
      label: g.length > 1 ? last.batch : last.label, entries, scope,
      // A run by hand is a run like any other (`suite.sh run … --evidence full`): its report on the page
      // is its suite runs' steps, screenshots and video, per check (below, `rep`).
      _ev: { c: null, b: null, x: null, by: evBy } });
  }
}

// Feature runs (scripts/features.mjs record, docs/features.md): the raw results of a feature's
// criteria, keyed by item — a run by hand like the above, never a verdict.
for (const dir of ls(join(work, 'reruns')).filter((x) => /^feature-[a-z0-9][a-z0-9-]{0,39}$/.test(x))) {
  for (const f of ls(join(work, 'reruns', dir)).filter((x) => x.endsWith('.json'))) {
    const v = readJson(join(work, 'reruns', dir, f));
    if (!v || typeof v.results !== 'object') continue;
    const utc = v.utc ?? new Date(mtime(join(work, 'reruns', dir, f))).toISOString().replace(/\.\d+Z$/, 'Z');
    const entries = Object.entries(v.results).filter(([k, r]) => /^(issue-\d+\/(?:AC|IN)|scenario-\d+\/AC|profile-[a-z0-9][a-z0-9-]*\/AC)-\d+$/.test(k) && ['passed', 'failed', 'blocked'].includes(r?.status))
      .map(([k, r]) => { const value = LABEL_OK.test(String(v.label)) ? rawStatus(v.label, k, r.status) : r.status;
        return { key: k, value, cause: value === r.status ? causeOf(r, false) : null }; });
    for (const e of entries) { const h = { build: v.build ?? null, run: 'feature', value: e.value, utc, cause: e.cause }; addHist(e.key, h); raws.set(h, e); }
    const worst = entries.map((e) => e.value).sort((a, b) => rank(a) - rank(b))[0] ?? null;
    const label = /^[A-Za-z0-9._-]{1,120}$/.test(String(v.label)) ? v.label : null;
    runs.push({ type: 'feature', ref: dir.slice(8), build: v.build ?? null, utc, verdict: worst, report: null, secs: secsOf(v, utc), cost_usd: costOf(v), trigger: triggerOf(v),
      label, entries, _ev: { c: null, b: null, x: null, by: label ? Object.fromEntries(entries.map((e) => [e.key, label])) : {} } });
  }
}

// Nightly runs: REGRESSION.log `ran candidate=` lines, and per run the criteria that were not
// unchanged (work/regression/<candidate>/verdicts.json); every other regression-tier item of
// that night counts as unchanged. A night whose environment failed is a run without results.
// Why a night's environment failed (docs/regression.md step 2): work/regression/<c>/environment.json
// when its `utc` is the ERROR line's — a later failure of the same build rewrites the file.
const envFailure = (file, utc) => {
  const f = readJson(file);
  if (!f || f.utc !== utc) return null;
  return { stage: /^(lock|reset|up|smoke|canary)$/.test(f.stage) ? f.stage : null, exit: Number.isInteger(f.exit) ? f.exit : null,
    cause: txt(f.cause, 600), repair: txt(f.repair, 600), next: txt(f.next, 600),
    evidence: (Array.isArray(f.evidence) ? f.evidence : []).filter((l) => typeof l === 'string').slice(-30).map((l) => l.slice(0, 300)) };
};
const nights = [];
const nightOutcomes = new Map(); // build -> Map(item key -> value)
const nightCauses = new Map(); // build -> Map(item key -> cause)
const nightWhy = new Map(); // build -> Map(item key -> the agent's sentence)
const nightWrong = new Map(); // build -> Map(item key -> what is wrong, alone, and where the agent stepped in)
const nightMark = new Map(); // build -> Map(item key -> the agent's mark)
const nightFile = new Map(); // build -> its verdicts.json
// build -> Map(test file -> {reason, note, first_seen, suspects}): every kept test the night did not run (its
// `not_run`, docs/regression.md). A night file without `not_run` (an earlier version) has none: its kept tests
// that it does not name passed.
const nightNotRun = new Map();
// The agent's note on it (`said`, which the loop below shadows with its own map).
const notRunNote = (x) => said(x, 300);
const NOT_RUN = new Set(['held', 'drift', 'budget', 'quarantined', 'skipped']);
for (const c of ls(join(work, 'regression'))) {
  const v = readJson(join(work, 'regression', c, 'verdicts.json'));
  if (!v) continue;
  nightFile.set(c, v);
  if (Array.isArray(v.not_run)) nightNotRun.set(c, new Map(v.not_run.filter((x) => x && /^tests\/[A-Za-z0-9._-]{1,120}\.e2e\.ts$/.test(String(x.test)))
    .map((x) => [x.test, { reason: NOT_RUN.has(x.reason) ? x.reason : 'skipped', note: notRunNote(x.note), first_seen: firstSeenOf(x.first_seen), suspects: suspectsOf(x.suspects) }])));
  const per = new Map(); const why = new Map(); const said = new Map(); const wrong = new Map(); const marks = new Map();
  for (const e of v.acs ?? v.entries ?? []) {
    const okey = e.scenario ? scenKey(e.scenario) : `issue-${e.issue}`;
    per.set(`${okey}/${e.id}`, e.verdict);
    if (causeOf(e)) why.set(`${okey}/${e.id}`, causeOf(e));
    if (whyOf(e)) said.set(`${okey}/${e.id}`, whyOf(e));
    if (wordsOf(e)) wrong.set(`${okey}/${e.id}`, wordsOf(e));
    if (withMark({}, e.mark)._mark) marks.set(`${okey}/${e.id}`, e.mark);
  }
  nightOutcomes.set(c, per); nightCauses.set(c, why); nightWhy.set(c, said); nightWrong.set(c, wrong); nightMark.set(c, marks);
}
const TOP = ['regression', 'needs-review', 'healed', 'reworked', 'relearned'];
const nightRunOf = new Map(); // build -> its run (the newest night of the build)
const due = new Map(); // candidate -> the pre-flight's `due` time: the night's start
for (const line of (read(join(work, 'REGRESSION.log')) ?? '').split('\n')) {
  const d = line.match(/^(\S+) due candidate=(\S+)/);
  if (d) { due.set(d[2], d[1]); continue; }
  const env = line.match(/^(\S+) ERROR: environment candidate=(\S+)/);
  if (env) {
    runs.push({ type: 'regression', ref: null, build: env[2], utc: env[1], verdict: 'environment', report: null, secs: span(due.get(env[2]), env[1]), cost_usd: null, entries: [],
      trigger: triggerOf(readJson(join(work, 'regression', env[2], 'environment.json'))),
      failure: envFailure(join(work, 'regression', env[2], 'environment.json'), env[1]) });
    due.delete(env[2]); continue;
  }
  const m = line.match(/^(\S+) ran candidate=(\S+)(.*)$/);
  if (!m) continue;
  const started = due.get(m[2]); due.delete(m[2]);
  const counts = {};
  for (const [, k, v] of m[3].matchAll(/(\w[\w-]*)=(\d+)/g)) counts[k.replace(/_/g, '-')] = +v;
  nights.push({ build: m[2], utc: m[1], counts });
  // What the night's report says beside its entries: the change context's issues, the UI diff's
  // text, the signals' counts and the agent's analysis.
  const v = nightFile.get(m[2]);
  // A night's entries are candidate runs too: a kept test's and a profile scenario the night adopted
  // (docs/scenarios.md → Profile scenarios), whose stills come from the night's run.
  const nightRun = v?.candidate_run ?? (existsSync(join(runsRoot, `regression-${m[2]}`, 'report.json')) ? `regression-${m[2]}` : null);
  if (nightRun) for (const [key] of nightOutcomes.get(m[2]) ?? []) (stillRuns.get(key) ?? stillRuns.set(key, []).get(key)).push({ label: nightRun, utc: m[1], mark: nightMark.get(m[2])?.get(key) ?? null });
  const ctx = v?.context ?? {};
  const signals = Object.fromEntries(Object.entries(ctx.signals ?? {}).map(([k, x]) => [k, Array.isArray(x) ? x.length : +x || 0]));
  runs.push(nightRunOf.set(m[2], { type: 'regression', ref: null, build: m[2], utc: m[1], counts,
    secs: v ? secsOf(v, m[1]) ?? span(started, m[1]) : span(started, m[1]), cost_usd: v ? costOf(v) : null,
    verdict: v?.verdict ?? TOP.find((k) => counts[k] > 0) ?? 'unchanged',
    previous: ctx.previous ?? nights.at(-2)?.build ?? null, window: ctx.window ?? null,
    issues: (ctx.issues ?? []).filter((x) => x?.number != null).slice(0, 60).map((x) => ({ number: x.number, title: x.title ?? null })),
    ui_diff: typeof ctx.ui_diff === 'string' ? ctx.ui_diff.slice(0, 4000) : null, signals,
    report: artRef(join(work, 'regression', m[2])), analysis: analysisOf(v), trigger: triggerOf(v), _media: `regression/${m[2]}/report`,
    _ev: { c: v?.candidate_run ?? (existsSync(join(runsRoot, `regression-${m[2]}`, 'report.json')) ? `regression-${m[2]}` : null), b: null, x: null },
    entries: [...(nightOutcomes.get(m[2]) ?? new Map())].map(([key, value]) => withMark(withWrong(withWhy({ key, value, cause: nightCauses.get(m[2])?.get(key) ?? null }, nightWhy.get(m[2])?.get(key)), nightWrong.get(m[2])?.get(key)), nightMark.get(m[2])?.get(key))) }).get(m[2]));
}
// A run whose file says nothing of its length: the events log (docs/logging.md, 14 days) — an issue
// run's `issue_done minutes=` nearest its verdicts, a scenario run's `scenario_run` before them.
const evs = ls(join(work, 'logs')).filter((f) => /^events-\d{4}-\d{2}-\d{2}\.jsonl$/.test(f))
  .flatMap((f) => (read(join(work, 'logs', f)) ?? '').split('\n'))
  .filter((l) => /"event":"(?:issue_done|scenario_run)"/.test(l))
  .map((l) => { try { return JSON.parse(l); } catch { return null; } })
  .filter((e) => e && typeof e.msg === 'string' && epoch(e.ts) != null);
const near = (list, t) => list.sort((a, b) => Math.abs(epoch(a.ts) - t) - Math.abs(epoch(b.ts) - t))[0];
for (const r of runs) {
  if (r.secs != null || epoch(r.utc) == null) continue;
  const t = epoch(r.utc);
  if (r.type === 'issue') {
    const done = near(evs.filter((e) => e.event === 'issue_done' && new RegExp(`(^| )issue=${r.ref.slice(1)}( |$)`).test(e.msg) && Math.abs(epoch(e.ts) - t) < 3 * 3600), t);
    const min = done ? +(done.msg.match(/(?:^| )minutes=(\d+)/)?.[1] ?? NaN) : NaN;
    if (min > 0 && min < 1440) r.secs = min * 60;
  } else if (r.type === 'scenario') {
    const start = near(evs.filter((e) => e.event === 'scenario_run' && new RegExp(`(^| )id=${r.ref}( |$)`).test(e.msg) && epoch(e.ts) <= t), t);
    if (start) r.secs = span(start.ts, r.utc);
  }
}
runs.sort((a, b) => String(b.utc).localeCompare(String(a.utc)));
// Each run is its report, numbered R-1, R-2 … in the order the catalog first saw it (the oldest first
// within one build of the catalog). work/catalog/runs.json keeps every number given, so a run keeps
// its number, and a link to it its target, when older runs leave the page; a number is never given twice.
const RUN_IDS = join(outDir, 'runs.json');
const runIds = (() => { const r = readJson(RUN_IDS); return r && Number.isInteger(r.next) && r.next > 0 && r.ids && typeof r.ids === 'object' ? r : { next: 1, ids: {} }; })();
const runIdKey = (r) => [r.type, r.ref ?? '', r.build ?? '', r.utc ?? ''].join('|');
for (const r of runs.slice().reverse()) {
  const k = runIdKey(r);
  if (!/^R-\d+$/.test(runIds.ids[k] ?? '')) runIds.ids[k] = `R-${runIds.next++}`;
  r.id = runIds.ids[k];
}
runs.splice(RUNS_MAX);
// Each problem of a run's analysis carries its key (lib/problems.mjs): the page finds its F-<k> by it.
for (const r of runs) for (const p of r.analysis?.problems ?? []) p.key = problemKey(p);

// ------------------------------------------------------------------------ issues
// One listing of the labelled issues for labels, state and title (best effort), page by page.
const issueMeta = new Map();
let qaListed = []; // the QA listing's items, issues and pull requests: its pull requests may close a found issue too
const foundMeta = new Map(); // a found issue's number -> what became of it on GitHub (below)
const prsOf = new Map(); // issue number -> the labelled pull requests that close it: [{number, state, author, assignees}]
let issuesListed = false;
const target = process.env.QI_TARGET_REPO ?? cfg('target_repo');
if (target && process.env.QI_CATALOG_OFFLINE !== '1') {
  const host = target.split('/').length === 3 ? target.split('/')[0] : null;
  const repo = host ? target.split('/').slice(1).join('/') : target;
  // One GET: its items, one JSON a line (gh's --jq) or one array.
  const gh = (args) => {
    const out = execFileSync('gh', ['api', ...(host ? ['--hostname', host] : []), ...args], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], timeout: 60000 });
    const xs = [];
    for (const line of out.split('\n').filter(Boolean)) { let x; try { x = JSON.parse(line); } catch { continue; } for (const i of [x].flat()) if (i?.number != null) xs.push(i); }
    return xs;
  };
  // Every page of a listing: `page=<n>`, 100 a page, until a short page, at most PAGES_MAX — never gh's
  // --paginate, which follows GitHub's next links to /repositories/<id>/…, which the egress denies (scripts/github.sh → list_all).
  const PAGES_MAX = 20;
  const allPages = (args, what) => {
    const seen = new Map();
    for (let page = 1; page <= PAGES_MAX; page++) {
      const xs = gh([...args, '-f', `page=${page}`]);
      for (const i of xs) if (!seen.has(i.number)) seen.set(i.number, i);
      if (xs.length < 100) return [...seen.values()];
    }
    notes.push(`${what}: only the first ${PAGES_MAX * 100} items were read`);
    return [...seen.values()];
  };
  try {
    const listed = allPages(['-X', 'GET', `repos/${repo}/issues`, '-f', `labels=${cfg('qa_label') || 'qa:ready'}`, '-f', 'state=all', '-f', 'per_page=100',
      // GitHub lists pull requests among the issues: a labelled one names who implemented the issue it
      // closes (its author and assignees, lib/pr-text.mjs); its body is read only for "Closes #N".
      '--jq', '.[] | {number, title, state, closed_at, created_at, labels: [.labels[]? | .name? // .], "user": {login: .user.login}, assignees: [.assignees[]? | {login}],'
        + ' pull_request: (if has("pull_request") then {merged_at: .pull_request.merged_at} else null end), body: (if has("pull_request") then .body else null end),'
        + ' draft: (.draft == true), html_url: (if has("pull_request") then .html_url else null end)} | tojson'], 'the issues listing');
    for (const i of listed.filter((x) => !x.pull_request)) {
      issueMeta.set(String(i.number), { title: i.title ?? null, labels: (i.labels ?? []).map((l) => l?.name ?? l), state: i.state ?? null,
        author: login(i.user?.login), assignees: logins(i.assignees), closed_at: typeof i.closed_at === 'string' ? i.closed_at : null, created_at: isoOr(i.created_at) });
    }
    // The issues a pull request closes: "Closes #N" in its whole title or body (lib/scan-issues.mjs,
    // the deploy gate's own reading). Only the numbers are read; the text is never kept.
    const closesOf = closingNumbers;
    const prsIn = (xs) => xs.filter((x) => x?.pull_request && Number.isInteger(x.number)).map((x) => ({ ...prOf(x), closes: closesOf(x) }));
    const closers = (xs) => { for (const p of prsIn(xs)) for (const n of p.closes) {
      const list = prsOf.get(String(n)) ?? prsOf.set(String(n), []).get(String(n));
      if (!list.some((x) => x.number === p.number)) list.push({ number: p.number, state: p.state, author: p.author, assignees: p.assignees });
    } };
    closers(listed);
    qaListed = listed;
    issuesListed = true;
    // A pull request that closes a tested issue need not carry the QA label. For a closed tested issue
    // with no labelled closer: one page of the listing, the items updated from just before the issue
    // closed, oldest update first — the merge that closed it is among the first. Only a pull request's
    // number, state, people and "Closes #N" are read (lib/pr-text.mjs). work/catalog/closers.json keeps
    // what was found per issue and its close time, so an issue is asked for once; at most CLOSER_ASKS a build.
    const CLOSERS = join(outDir, 'closers.json'), CLOSER_ASKS = 20;
    const known = (() => { const c = readJson(CLOSERS); return c && typeof c === 'object' && !Array.isArray(c) ? c : {}; })();
    let asked = 0, failed = false;
    for (const n of [...qa.keys()].filter((x) => issueMeta.get(x)?.state === 'closed' && issueMeta.get(x)?.closed_at && !prsOf.has(x))) {
      const closed = issueMeta.get(n).closed_at;
      if (known[n]?.closed_at !== closed) {
        if (asked >= CLOSER_ASKS || failed) continue;
        asked++;
        try {
          const since = new Date(Date.parse(closed) - 120000).toISOString().replace(/\.\d+Z$/, 'Z');
          const prs = gh(['-X', 'GET', `repos/${repo}/issues`, '-f', 'state=closed', '-f', `since=${since}`,
            '-f', 'sort=updated', '-f', 'direction=asc', '-f', 'per_page=100', '--jq', '.[] | select(has("pull_request")) | {number, title, state, labels: [], "user": {login: .user.login},'
              + ' assignees: [.assignees[]? | {login}], pull_request: {merged_at: .pull_request.merged_at}, body} | tojson']).filter((i) => i?.pull_request);
          known[n] = { closed_at: closed, prs: prsIn(prs).filter((p) => p.closes.includes(+n)).map((p) => ({ number: p.number, state: p.state, author: p.author, assignees: p.assignees })) };
        } catch { failed = true; notes.push('who implemented some tested issues is not known (the pull requests listing failed)'); continue; }
      }
      if (known[n]?.prs?.length) prsOf.set(n, known[n].prs.filter((p) => Number.isInteger(p?.number)).map((p) => ({ number: p.number, state: p.state ?? null, author: login(p.author), assignees: logins(p.assignees) })));
    }
    if (asked) { mkdirSync(outDir, { recursive: true }); writeFileSync(`${CLOSERS}.tmp`, JSON.stringify(known)); renameSync(`${CLOSERS}.tmp`, CLOSERS); }
  } catch { notes.push('issue labels and state unavailable (the issues listing failed)'); }
  // What became of the issues opened from the problems (work/FOUND.md, skills/create-issue): one listing, page by page,
  // of the issues carrying found_label, open and closed — each one's state, why it closed and when, its
  // assignees, its labels now — and the pull requests that close it ("Closes #N", lib/scan-issues.mjs), found
  // the way the closers of a tested issue are: a labelled pull request of this listing or the QA listing; for a
  // closed found issue with none, one page of the items updated from just before it closed (work/catalog/
  // closers.json, key `found:<n>`, asked once per close time); for an open one, one page of the open items,
  // newest update first, asked on each build. Only a pull request's number, state, draft flag and address are
  // kept. Data that is missing leaves its fields out; it never fails the build.
  const foundNums = new Set(rows(join(work, 'FOUND.md')).map(([, issue]) => (/^#(\d{1,7})$/.exec(issue ?? '') ?? [])[1]).filter(Boolean));
  if (foundNums.size) {
    const JQ = '.[] | {number, title, state, state_reason, closed_at, labels: [.labels[]? | .name? // .], assignees: [.assignees[]? | {login}],'
      + ' pull_request: (if has("pull_request") then {merged_at: .pull_request.merged_at} else null end), body: (if has("pull_request") then .body else null end),'
      + ' draft: (.draft == true), html_url: (if has("pull_request") then .html_url else null end)} | tojson';
    const pullUrl = (x) => (typeof x.html_url === 'string' && /^https:\/\/[^\s"'<>]+$/.test(x.html_url) ? x.html_url : `https://${host ?? 'github.com'}/${repo}/pull/${x.number}`);
    const closerOf = (x) => ({ number: x.number, state: x.state === 'open' ? 'open' : 'closed', merged: !!x.pull_request?.merged_at, draft: x.draft === true, url: pullUrl(x) });
    const closersOf = new Map();
    const addClosers = (xs, only = null) => { for (const x of xs.filter((i) => i?.pull_request && Number.isInteger(i.number))) for (const n of closingNumbers(x)) {
      const k = String(n);
      if (!foundNums.has(k) || (only && !only.has(k))) continue;
      const list = closersOf.get(k) ?? closersOf.set(k, []).get(k);
      if (!list.some((p) => p.number === x.number)) list.push(closerOf(x));
    } };
    let listedFound = null;
    try {
      listedFound = allPages(['-X', 'GET', `repos/${repo}/issues`, '-f', `labels=${cfg('found_label') || 'qa:found'}`, '-f', 'state=all', '-f', 'per_page=100', '--jq', JQ], 'the found issues listing');
    } catch { notes.push('what became of the found issues is not known (the found issues listing failed)'); }
    const metaOfIssue = (i) => ({ state: i.state === 'closed' ? 'closed' : 'open', state_reason: typeof i.state_reason === 'string' ? i.state_reason.slice(0, 40) : null,
      closed_utc: i.state === 'closed' && typeof i.closed_at === 'string' ? i.closed_at : null, assignees: logins(i.assignees),
      labels_now: (i.labels ?? []).map((l) => (typeof l === 'string' ? l : l?.name)).filter((l) => typeof l === 'string' && l).map((l) => l.slice(0, 50)).slice(0, 20) });
    const CLOSERS = join(outDir, 'closers.json'), FOUND_ASKS = 10, ISSUE_ASKS = 10;
    const known = (() => { const c = readJson(CLOSERS); return c && typeof c === 'object' && !Array.isArray(c) ? c : {}; })();
    let dirty = false;
    // Why a found issue has no state (the page says it): a short reason, on its row as `state_unknown_reason`.
    const unknown = new Map();
    if (!listedFound) for (const n of foundNums) unknown.set(n, 'the found issues listing failed');
    if (listedFound) {
      for (const i of listedFound.filter((x) => !x.pull_request && foundNums.has(String(x.number)))) foundMeta.set(String(i.number), metaOfIssue(i));
      // A found issue the listing does not have (its label removed, moved to another repository, deleted): the
      // issue itself, `GET repos/<target>/issues/<n>`, at most ISSUE_ASKS a build, those asked longest ago first;
      // the answer kept in closers.json (`issue:<n>`) for the builds that do not ask it.
      const missing = [...foundNums].filter((n) => !foundMeta.has(n))
        .sort((a, b) => String(known[`issue:${a}`]?.asked_utc ?? '').localeCompare(String(known[`issue:${b}`]?.asked_utc ?? '')) || +a - +b);
      let issueAsks = 0, issueFailed = false;
      for (const n of missing) {
        const key = `issue:${n}`;
        if (issueAsks < ISSUE_ASKS && !issueFailed) {
          issueAsks++;
          let i = null;
          try { i = gh(['-X', 'GET', `repos/${repo}/issues/${n}`, '--jq', JQ.replace(/^\.\[\] \| /, '')])[0] ?? null; } catch { i = null; }
          const ok_ = i && String(i.number) === n && !i.pull_request && ['open', 'closed'].includes(i.state);
          known[key] = { asked_utc: new Date().toISOString().replace(/\.\d+Z$/, 'Z'), meta: ok_ ? metaOfIssue(i) : null,
            why: ok_ ? null : i?.pull_request ? 'the number is a pull request' : 'GitHub did not give the issue (moved, deleted or not readable)' };
          dirty = true;
        }
        const k = known[key];
        if (k?.meta && ['open', 'closed'].includes(k.meta.state)) foundMeta.set(n, { ...k.meta, assignees: logins(k.meta.assignees), labels_now: Array.isArray(k.meta.labels_now) ? k.meta.labels_now.filter((l) => typeof l === 'string').slice(0, 20) : [] });
        else unknown.set(n, `not in the found issues listing; ${k?.why ?? 'a later build reads the issue itself'}`.slice(0, 120));
      }
      addClosers(listedFound); addClosers(qaListed);
      const ok = new Set(); // the found issues whose closers are known
      for (const n of foundMeta.keys()) if (closersOf.has(n)) ok.add(n);
      const open = [...foundMeta].filter(([n, m]) => m.state === 'open' && !ok.has(n)).map(([n]) => n);
      if (open.length) {
        try {
          const page = gh(['-X', 'GET', `repos/${repo}/issues`, '-f', 'state=open', '-f', 'sort=updated', '-f', 'direction=desc', '-f', 'per_page=100', '--jq', JQ]);
          addClosers(page, new Set(open));
          // A page of fewer than 100 items holds every open item: an issue without a closer there has none. A full
          // page does not: only an issue with a closer there is known.
          for (const n of open) if (page.length < 100 || closersOf.has(n)) ok.add(n);
        } catch { notes.push('the pull requests of some open found issues are not known (the listing failed)'); }
      }
      // An open found issue whose closers are not known this build: the closers of the last build that knew them
      // (closers.json, `open:<n>`), else none known — its stage stays as it was (lib/bugs.mjs → stageOf).
      for (const n of open.filter((x) => !ok.has(x))) {
        const prs = known[`open:${n}`]?.prs;
        if (!Array.isArray(prs)) continue;
        for (const p of prs) {
          if (!Number.isInteger(p?.number) || typeof p.url !== 'string' || !/^https:\/\/\S+$/.test(p.url)) continue;
          const list = closersOf.get(n) ?? closersOf.set(n, []).get(n);
          if (!list.some((x) => x.number === p.number)) list.push({ number: p.number, state: p.state === 'open' ? 'open' : 'closed', merged: p.merged === true, draft: p.draft === true, url: p.url });
        }
        ok.add(n);
      }
      let asked = 0, failed = false;
      for (const [n, m] of [...foundMeta].filter(([x, y]) => y.state === 'closed' && y.closed_utc && !ok.has(x))) {
        const key = `found:${n}`;
        if (known[key]?.closed_at !== m.closed_utc) {
          if (asked >= FOUND_ASKS || failed) continue;
          asked++;
          try {
            const since = new Date(Date.parse(m.closed_utc) - 120000).toISOString().replace(/\.\d+Z$/, 'Z');
            const before = closersOf.get(n)?.length ?? 0;
            addClosers(gh(['-X', 'GET', `repos/${repo}/issues`, '-f', 'state=closed', '-f', `since=${since}`, '-f', 'sort=updated', '-f', 'direction=asc', '-f', 'per_page=100', '--jq', JQ]), new Set([n]));
            known[key] = { closed_at: m.closed_utc, prs: (closersOf.get(n) ?? []).slice(before) }; dirty = true;
          } catch { failed = true; notes.push('the pull requests of some closed found issues are not known (the listing failed)'); continue; }
        } else {
          for (const p of Array.isArray(known[key]?.prs) ? known[key].prs : []) {
            if (!Number.isInteger(p?.number) || typeof p.url !== 'string' || !/^https:\/\/\S+$/.test(p.url)) continue;
            const list = closersOf.get(n) ?? closersOf.set(n, []).get(n);
            if (!list.some((x) => x.number === p.number)) list.push({ number: p.number, state: p.state === 'open' ? 'open' : 'closed', merged: p.merged === true, draft: p.draft === true, url: p.url });
          }
        }
        ok.add(n);
      }
      for (const n of ok) foundMeta.get(n).closers = (closersOf.get(n) ?? []).sort((a, b) => a.number - b.number).slice(0, 10);
      // The closers of each open found issue this build knows, for a build that does not.
      for (const [n, m] of foundMeta) {
        if (m.state !== 'open' || !Array.isArray(m.closers)) continue;
        if (JSON.stringify(known[`open:${n}`]?.prs) !== JSON.stringify(m.closers)) { known[`open:${n}`] = { prs: m.closers }; dirty = true; }
      }
    }
    for (const [n, why] of unknown) if (!foundMeta.has(n)) foundMeta.set(n, { state_unknown_reason: why });
    if (dirty) { try { mkdirSync(outDir, { recursive: true }); writeFileSync(`${CLOSERS}.tmp`, JSON.stringify(known)); renameSync(`${CLOSERS}.tmp`, CLOSERS); } catch { notes.push('work/catalog/closers.json cannot be written'); } }
  }
}
// An issue the listing does not have — the QA label is on the pull request that closes it, not on the
// issue (docs/issue-qa.md), or the listing failed: its title, state, labels and author from the copy the
// issues run kept (`issues/<n>/issue-<ac_hash>.json`, scripts/github.sh's issue), the frozen one first.
// Kept apart from the listing, so it never makes an issue wait for a run.
const snapMeta = new Map();
function isoOr(v) { return typeof v === 'string' && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/.test(v) ? v.replace(/\.\d+Z$/, 'Z') : null; }
function metaOf(n) {
  if (issueMeta.has(n)) return issueMeta.get(n);
  if (snapMeta.has(n)) return snapMeta.get(n);
  const dir = join(work, 'issues', n), h = qa.get(n)?.acHash;
  const files = ls(dir).filter((f) => /^issue-[A-Za-z0-9]+\.json$/.test(f)).sort((a, b) => (mtime(join(dir, b)) ?? 0) - (mtime(join(dir, a)) ?? 0));
  const f = files.find((x) => x === `issue-${h}.json`) ?? files[0];
  const i = f ? readJson(join(dir, f)) : null;
  const m = i && typeof i === 'object' && String(i.number) === n ? { title: typeof i.title === 'string' ? i.title : null,
    labels: Array.isArray(i.labels) ? i.labels.map((l) => (typeof l === 'string' ? l : l?.name)).filter((l) => typeof l === 'string') : null,
    state: ['open', 'closed'].includes(i.state) ? i.state : null, author: login(typeof i.user === 'string' ? i.user : i.user?.login ?? i.author?.login),
    assignees: logins(i.assignees), closed_at: typeof i.closed_at === 'string' ? i.closed_at : null, created_at: isoOr(i.created_at ?? i.createdAt) } : null;
  snapMeta.set(n, m);
  return m;
}

// A scenario's state beside its criteria (docs/catalog.md → People): its row's status; when the judge
// turned its text down, the judge's reason (the agent's words, said), its verdict, and each criterion it
// turned down with its problems and its fix (docs/judge.md → Spec: `acs[]`); a profile scenario's `owner:`
// line, the product team's person answerable for it, and its file in the profile (docs/profile-contract.md → scenarios/).
const OWNER_RE = /^[\p{L}\p{N}][\p{L}\p{N} .,'@()_+-]{0,79}$/u;
function scenarioFacts(ref) {
  const row = scen.get(ref), dir = join(work, 'scenarios', ref), h = row?.specHash;
  const judge = h ? readJson(join(dir, `judge-spec-${h}.json`)) : null;
  const src = h ? read(join(dir, `source-${h}.md`)) ?? read(join(dir, `source-${h}.feature`)) : null;
  const owner = (/^[ \t#]*owner:[ \t]*(.+?)[ \t]*$/im.exec((src ?? '').split('\n').slice(0, 30).join('\n')) ?? [])[1] ?? null;
  // The row's verdict: the scenario's last result as a whole, for when its runs' files are gone (retention).
  const no = row?.status === 'rejected' && judge && typeof judge === 'object' && !Array.isArray(judge);
  const acs = no && Array.isArray(judge.acs) ? judge.acs.filter((a) => a && /^AC-\d{1,3}$/.test(String(a.id)) && a.ok === false).slice(0, 30)
    .map((a) => ({ id: a.id, problems: (Array.isArray(a.problems) ? a.problems : []).map((x) => said(x, 300)).filter(Boolean).slice(0, 5), fix: said(a.fix, 300) }))
    .filter((a) => a.problems.length || a.fix) : [];
  const feature = h && !read(join(dir, `source-${h}.md`)) && src != null;
  return { status: row?.status ?? null, result: row?.result ?? null, judge: no ? said(judge.reason, 400) : null,
    judge_verdict: no && ['revise', 'reject'].includes(judge.verdict) ? judge.verdict : null, judge_acs: acs,
    duplicate_of: no ? said(judge.duplicate_of, 120) : null,
    file: ref.startsWith('P-') ? `scenarios/${ref.slice(2)}.${feature ? 'feature' : 'md'}` : null,
    owner: ref.startsWith('P-') && owner && OWNER_RE.test(owner) ? owner : null };
}

// Where a scenario's criteria come from (docs/catalog.md → Where it comes from): what states the expected
// behaviour and who wrote it — a proposal's `basis` (an issue's Done when line with the issue's author), a
// profile scenario's file — and the words as received. A scenario's `request.md` without its title and its
// header lines (`- requester:`, `- thread:` and the rest: ids, not words for a reader); a profile scenario's
// file as the product team wrote it. From the header: `received_utc` and a proposal's `basis`. The texts go
// to `spec_texts` (once each, not on every criterion); one that holds a credential value or a token is left
// out below, so a person's message never refuses the page.
const SPEC_TEXT_MAX = 4000;
const specTexts = {};
const HEAD_KEYS = new Set(['source', 'requester', 'thread', 'received_utc', 'attachments', 'basis']);
function requestFacts(ref) {
  const row = scen.get(ref), dir = join(work, 'scenarios', ref), h = row?.specHash;
  let raw = null, head = {};
  if (ref.startsWith('P-')) raw = h ? read(join(dir, `source-${h}.md`)) ?? read(join(dir, `source-${h}.feature`)) : null;
  else {
    const req = read(join(dir, 'request.md'));
    if (req != null) {
      const body = [];
      for (const l of req.split('\n')) {
        const m = l.match(/^\s*[-*]\s*([a-z_]+):\s*(.*?)\s*$/i), k = m?.[1].toLowerCase();
        if (m && HEAD_KEYS.has(k)) { if (!(k in head)) head[k] = m[2]; continue; }
        if (/^#\s+S-\d+\b/.test(l)) continue;
        body.push(l);
      }
      raw = body.join('\n');
    }
  }
  if (raw != null) {
    const t = raw.replace(/\r/g, '').replace(/\n{3,}/g, '\n\n').trim();
    if (t) specTexts[ref] = t.length > SPEC_TEXT_MAX ? `${t.slice(0, SPEC_TEXT_MAX).trimEnd()} …` : t;
  }
  // A basis that names an issue: its number, title and author, so a person knows whom to ask about the behaviour.
  const basis = txt(head.basis, 400), n = (basis?.match(/^issue\s+#(\d+)\b/i) ?? [])[1], meta = n ? metaOf(n) : null;
  return { received_utc: isoOr(head.received_utc), basis,
    basis_issue: n ? { number: +n, title: meta?.title ?? null, author: meta?.author ?? null } : null };
}

// ------------------------------------------------------------------------- items
const perf = readJson(join(work, 'perf', 'trend.json'))?.tests ?? {};
const items = [];
const plainSteps = new Map(); // test key (issue-42) -> the file's `@qi-scenario` bullets
const SCENARIO_MAX = 12;
// A test's code, for the server's copy only (docs/dashboard-page.md → The test's code): the walk's own
// `test(…)` from its first line, at most CODE_LINES lines, each file's walk once. The item names it by
// `<file>:<line>`; the static page has none. The secrets scan reads it with the data.
const CODE_LINES = 250;
const codes = {};
const codeOf = (file, t) => {
  const k = `${file}:${t.line}`;
  if (!(k in codes)) codes[k] = t.body.trimStart().trimEnd().split('\n').slice(0, CODE_LINES).join('\n');
  return k;
};
// A criterion's source with what the page shows of it: for an issue a scenario's criterion quotes, its title
// and its author, whom a reader asks whether the test reads it right.
const fromWith = (f) => { if (f?.kind !== 'issue') return f ?? null;
  const m = metaOf(String(f.issue)); return { ...f, title: m?.title ?? null, author: m?.author ?? null }; };
const testFiles = ls(join(work, 'suite', 'tests')).filter((f) => /^((issue|scenario)-\d+|profile-[a-z0-9][a-z0-9-]*)\.e2e\.ts$/.test(f)).sort((a, b) =>
  a.localeCompare(b, 'en', { numeric: true }));
const origins = new Set([...testFiles.map((f) => f.replace(/\.e2e\.ts$/, '')),
  ...[...qa.keys()].map((n) => `issue-${n}`), ...[...scen.keys()].map(scenKey)]);

for (const okey of [...origins].sort((a, b) => a.localeCompare(b, 'en', { numeric: true }))) {
  const kind = okey.slice(0, okey.indexOf('-')), num = okey.slice(okey.indexOf('-') + 1);
  const isIssue = kind === 'issue';
  const file = `tests/${okey}.e2e.ts`;
  const row = suite.get(file);
  const ref = isIssue ? `#${num}` : kind === 'profile' ? `P-${num}` : `S-${num}`;
  const crit = isIssue
    ? parseCriteria(read(join(work, 'issues', num, `criteria-${qa.get(num)?.acHash}.md`)))
    : parseCriteria(read(join(work, 'scenarios', ref, `criteria-${scen.get(ref)?.specHash}.md`)));
  const exps = isIssue ? parseCriteria(read(join(work, 'issues', num, `explorations-${qa.get(num)?.acHash}.md`))) : null;
  const ins = isIssue ? parseCriteria(read(join(work, 'issues', num, `intent-${qa.get(num)?.acHash}.md`))) : null;
  const src = read(join(work, 'suite', file));
  const parsed = src ? parseTestFile(src) : { summary: null, area: null, scenario: [], tests: [] };
  if (parsed.scenario.length) plainSteps.set(okey, parsed.scenario.slice(0, SCENARIO_MAX).map((x) => said(x, 240)).filter(Boolean));
  const meta = isIssue ? metaOf(num) : null;
  const origin = isIssue
    ? { kind: 'issue', ref, number: +num, title: meta?.title ?? titles.get(okey) ?? crit?.title ?? null, summary: crit?.summary ?? null, labels: meta?.labels ?? null, state: meta?.state ?? null,
      author: meta?.author ?? null, assignees: meta?.assignees ?? [], prs: prsOf.get(num) ?? [], created_utc: meta?.created_at ?? null, frozen_utc: crit?.frozen ?? null }
    : { kind: 'scenario', ref, title: crit?.title ?? titles.get(okey) ?? null, source: scen.get(ref)?.source ?? null, frozen_utc: crit?.frozen ?? null, ...scenarioFacts(ref), ...requestFacts(ref) };
  const ids = [...new Set([...(crit?.acs ?? []).map((a) => a.id), ...(ins?.acs ?? []).map((a) => a.id), ...(exps?.acs ?? []).map((a) => a.id),
    ...parsed.tests.flatMap((t) => t.ids)])];
  for (const id of ids) {
    const c = [...(crit?.acs ?? []), ...(ins?.acs ?? []), ...(exps?.acs ?? [])].find((a) => a.id === id) ?? {};
    const t = parsed.tests.find((x) => x.ids.includes(id));
    const key = `${okey}/${id}`;
    if (observedRisk.has(key)) continue;
    const ex = id.startsWith('EX');
    const hist = (history.get(key) ?? []).slice();
    if (row?.tier === 'regression' && !ex && t) {
      // A drifted file is not run (regression.md step 4), and only a heal or a new promotion
      // ends the drift: while it is drifted, the trailing nights that skipped a drift show `drift`.
      const since = nights.filter((n) => !row.promoted || n.utc >= row.promoted);
      let skipped = since.length;
      if (drifted(file)) while (skipped > 0 && since[skipped - 1].counts.drift > 0) skipped--;
      // A test the night names in `not_run` did not run: `not-run` with its reason (`drift` as drift), never a pass.
      since.forEach((n, j) => { const miss = nightNotRun.get(n.build)?.get(file), had = nightOutcomes.get(n.build)?.get(key);
        hist.push(withWhy({ build: n.build, run: 'regression',
          value: had ?? (j >= skipped || miss?.reason === 'drift' ? 'drift' : miss ? 'not-run' : 'unchanged'), utc: n.utc, cause: nightCauses.get(n.build)?.get(key) ?? null,
          ...(!had && miss ? { reason: miss.reason } : {}) }, nightWhy.get(n.build)?.get(key) ?? (!had ? miss?.note : null))); });
    } else {
      // Not kept each night, yet a night ran it: a profile scenario the night adopted or retried.
      for (const n of nights) { const value = nightOutcomes.get(n.build)?.get(key);
        if (value) hist.push(withWhy({ build: n.build, run: 'regression', value, utc: n.utc, cause: nightCauses.get(n.build)?.get(key) ?? null }, nightWhy.get(n.build)?.get(key))); }
    }
    hist.sort((a, b) => String(a.utc).localeCompare(String(b.utc)));
    // A raw failure with no cause of its own: the cause of the check's last judged failure before it — a
    // judged result that reached its check (none after a pass). A result that stopped before its check
    // (blocked, environment) is passed over: why a walk did not reach the check says nothing about why
    // a later walk failed in it.
    let judged = null;
    for (const h of hist) {
      if (raws.has(h)) { if (h.value === 'failed' && !h.cause && judged) { h.cause = judged; h.cause_inherited = true; Object.assign(raws.get(h), { cause: judged, cause_inherited: true }); } }
      else if (['failed', 'regression', 'partial', 'flaky', 'needs-review'].includes(h.value)) judged = h.cause ?? null;
      else if (!['not-run', 'drift', 'blocked', 'environment'].includes(h.value)) judged = null;
    }
    hist.splice(0, Math.max(0, hist.length - HISTORY_MAX));
    const perfKey = t ? Object.keys(perf).find((k) => k === t.title || k.endsWith(` › ${t.title}`)) : null;
    items.push({
      key, file: t ? file : null, origin, id,
      kind: ex ? 'exploration' : id.startsWith('IN') ? 'intent' : 'criterion',
      name: testNames.get(key) ?? c.name ?? t?.title?.replace(/^.*?(?:AC|IN|EX)-\d+(?:,\s*(?:AC|IN|EX)-\d+)*:\s*/, '') ?? null, renamed: testNames.has(key), goal: c.goal ?? null,
      quote: c.quote ?? null, from: fromWith(c.from), given: c.given ?? null, when: c.when ?? null, then: c.then ?? null,
      surface: c.surface ?? null, testable: c.testable ?? true,
      tier: !t ? 'untracked' : ex ? 'exploratory' : (row?.tier ?? 'untracked'), // explorations are never promoted
      promoted_utc: t && !ex ? row?.promoted ?? null : null, drift: t && !ex ? drifted(file) : false,
      area: parsed.area ?? (t?.pages[0]?.split('/')[1] || null),
      summary: parsed.summary, session: t?.session ?? null, pages: t?.pages ?? [],
      steps: t?.steps ?? [], checks: t?.checks ?? null,
      // Its test case (lib/walk.mjs): the walk it is checked on and every criterion that walk checks, in order.
      case: t ? { id: t.ids[0], title: t.title, checks: t.ids } : null,
      verdict: hist.at(-1) ?? null, history: hist,
      heals: heals.filter((h) => h.test === file && h.ac === id).map(({ utc, build, basis }) => ({ utc, build, basis })),
      flaky: flaky.filter((f) => f.test === file && f.ac === id).map(({ utc, build, runs, passes }) => ({ utc, build, runs, passes })),
      duration_ms: perfKey ? (perf[perfKey].samples ?? []).map((s) => s.ms).filter(Number.isFinite) : [],
      still: null, marked: null, mark_saw: null, evidence: evidence.get(okey) ?? null, _body: t?.body ?? null,
      code: t ? codeOf(file, t) : null,
    });
  }
}

// A night's report lists the kept checks it did not run too: `not-run` with its reason and note, never a pass.
for (const [build, miss] of nightNotRun) {
  const r = nightRunOf.get(build);
  if (!r) continue;
  const had = new Set(r.entries.map((e) => e.key));
  for (const i of items.filter((x) => x.kind !== 'exploration' && x.file && miss.has(x.file) && !had.has(x.key) && suite.get(x.file)?.tier === 'regression')) {
    const m = miss.get(i.file);
    r.entries.push({ key: i.key, value: m.reason === 'drift' ? 'drift' : 'not-run', cause: null, reason: m.reason, ...(m.note ? { why: m.note } : {}),
      ...(m.first_seen ? { first_seen: m.first_seen } : {}), ...(m.suspects.length ? { suspects: m.suspects } : {}) });
  }
}

// ------------------------------------------------------------------------- tests
// The tests the Tests tab lists (docs/dashboard-page.md → Tests): one per test file — an issue's, a
// scenario's — with its checks (the items its file covers) and the criteria it does not cover. Its
// group says where it came from: from issues, the product's scenarios, a person's request, or proposed
// by Quality Inspector. Its first run's trigger says who asked for it (docs/reporting.md → Who started the run).
const GROUP_OF = (o) => (o.kind === 'issue' ? 'issues' : String(o.ref).startsWith('P-') ? 'product' : o.source === 'discovery' ? 'proposed' : 'requested');
const suites = testFiles.map((f) => {
  const okey = f.replace(/\.e2e\.ts$/, ''), file = `tests/${f}`, row = suite.get(file);
  const its = items.filter((i) => i.key.startsWith(`${okey}/`));
  const kind = okey.slice(0, okey.indexOf('-')), num = okey.slice(okey.indexOf('-') + 1);
  const ref = kind === 'issue' ? `#${num}` : kind === 'profile' ? `P-${num}` : `S-${num}`;
  const origin = its[0]?.origin ?? (kind === 'issue' ? { kind: 'issue', ref, number: +num, title: metaOf(num)?.title ?? null }
    : { kind: 'scenario', ref, title: null, source: scen.get(ref)?.source ?? null });
  const keys = new Set(its.map((i) => i.key));
  const mine = runs.filter((r) => ((r.type === 'issue' || r.type === 'scenario') && r.ref === ref) || (r.entries ?? []).some((e) => keys.has(e.key)))
    .sort((a, b) => String(a.utc).localeCompare(String(b.utc)));
  const first = mine[0] ?? null;
  return { key: okey, ref, file, group: GROUP_OF(origin), title: origin.title ?? its.find((i) => i.name)?.name ?? null,
    summary: its.find((i) => i.summary)?.summary ?? null, area: its.find((i) => i.area)?.area ?? null,
    scenario: plainSteps.get(okey) ?? [],
    tier: row?.tier ?? 'untracked', promoted_utc: row?.promoted ?? null,
    checks: its.filter((i) => i.file).map((i) => i.key), criteria: its.filter((i) => !i.file).map((i) => i.key),
    first_run: first?.utc ?? null, last_run: mine.at(-1)?.utc ?? null, asked: first?.trigger ?? null };
});

// --------------------------------------------------------------------- coverage
const maps = ls(join(work, 'inventory')).filter((b) => existsSync(join(work, 'inventory', b, 'inventory.json')))
  .sort((a, b) => mtime(join(work, 'inventory', a, 'inventory.json')) - mtime(join(work, 'inventory', b, 'inventory.json')));
const newestMap = maps.at(-1) ? join(work, 'inventory', maps.at(-1)) : null;
let pages = [];
let uncoveredNav = [];
if (newestMap) {
  try {
    const cov = JSON.parse(execFileSync(process.execPath, [join(HERE, 'coverage.mjs'), join(newestMap, 'inventory.json'), join(work, 'SUITE.md'),
      ...testFiles.map((f) => join(work, 'suite', 'tests', f))], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
    const inv = readJson(join(newestMap, 'inventory.json'));
    const BUILD_OK = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,127}$/;
    const mapBuild = BUILD_OK.test(String(inv?.build ?? '')) ? inv.build : BUILD_OK.test(maps.at(-1)) ? maps.at(-1) : null;
    const mapUtc = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(String(inv?.generated_utc ?? '')) ? inv.generated_utc : null;
    const rootNav = Object.entries(inv?.routes?.['/']?.navigates ?? {});
    const noGolden = new Set((cov.nav_without_golden_path ?? []).map((n) => n.target));
    uncoveredNav = (cov.nav_without_golden_path ?? []).map((n) => n.item);
    // A control's label shown on one page only names that page; shared chrome needs the page opened.
    const onPages = new Map();
    for (const [pat, r] of Object.entries(inv?.routes ?? {})) for (const b of r?.boxes ?? []) {
      const k = String(b[1]).toLowerCase(); onPages.set(k, (onPages.get(k) ?? new Set()).add(pat));
    }
    // A control that leads to another page stands for that page: the items that reach it.
    const routes = Object.entries(inv?.routes ?? {});
    const routeOf = (path) => path && routes.map(([pat]) => pat)
      .find((pat) => new RegExp(`^${pat.split('/').map((x) => (x === ':id' ? '[^/]+' : esc(x))).join('/')}/?$`).test(path));
    const navOf = (r, name) => (r?.navigates && Object.hasOwn(r.navigates, name) && typeof r.navigates[name] === 'string' ? r.navigates[name] : null);
    const navTarget = (name) => routes.map(([, r]) => navOf(r, name)).find(Boolean)
      ?? routeOf(routes.flatMap(([, r]) => r?.links ?? []).map((l) => String(l).split(' → ')).find(([n]) => n === name)?.[1]);
    const reach = (files) => items.filter((i) => i.file && files.some((f) => f === i.file || f.endsWith(`/${i.file}`))).map((i) => i.key);
    const reachOf = new Map((cov.pages ?? []).map((p) => [p.pattern, reach((p.tests ?? []).map((x) => x.test))]));
    const hotspots = (pat) => {
      const r = inv?.routes?.[pat]; const [vw, vh] = Array.isArray(r?.viewport) ? r.viewport : [0, 0];
      if (!(vw > 0 && vh > 0)) return [];
      const opens = pageRe(pat);
      const f = (n) => Math.round(n * 10000) / 10000;
      return (r.boxes ?? []).filter((b) => Array.isArray(b) && matchable(String(b[1]))).slice(0, HOTSPOTS_MAX).map(([kind, name, x, y, w, h, link]) => {
        const box = [f(x / vw), f(y / vh), f(w / vw), f(h / vh)];
        // Where it leads: its link's page, else what clicking it on this page did (only what the crawl
        // clicks: a heading or a field of a tab's name leads nowhere); a navigation item or a link of a
        // map without them by its name anywhere; a tab only on its own page.
        const to = (typeof link === 'string' && link.startsWith('/') ? link : null) ?? (CLICKED.has(kind) ? navOf(r, name) : null)
          ?? (kind === 'nav' || kind === 'links' ? navTarget(name) : null);
        if (to) return { kind, name, box, to, items: reachOf.get(to) ?? [] };
        const re = controlRe(String(name), { quoted: true });
        const only = onPages.get(String(name).toLowerCase())?.size === 1;
        return { kind, name, box, items: items.filter((i) => i._body && re.test(i._body) && (only || opens.test(i._body))).map((i) => i.key) };
      });
    };
    pages = (cov.pages ?? []).map((p) => {
      const files = (p.tests ?? []).map((x) => x.test);
      const seg = p.pattern.split('/')[1] ?? '';
      const nav = rootNav.find(([, to]) => to === p.pattern || (seg && to.split('/')[1] === seg))?.[0] ?? (seg || 'home');
      return {
        pattern: p.pattern, title: p.title ?? null, nav,
        covered: p.covered ? 'regression' : files.length ? 'exploratory' : 'none',
        items: reachOf.get(p.pattern) ?? [],
        shot: null, golden_path: !noGolden.has(p.pattern), _shot: inv?.routes?.[p.pattern]?.shot ?? null,
        viewport: inv?.routes?.[p.pattern]?.viewport ?? null, hotspots: hotspots(p.pattern),
        // Where the map comes from: the build and the time of the crawl that took this screen.
        map_build: mapBuild, map_utc: mapUtc,
      };
    });
  } catch { notes.push(`coverage unavailable (coverage.mjs failed on ${maps.at(-1)})`); }
}

// ------------------------------------------------------------- control center
// The testing modules (docs/modules.md): their state from modules.sh status, the design findings
// register (docs/ui-sweep.md), the newest validation and stress results, and of the security run
// only its counts and its private report's reference — never a finding (docs/security.md).
let modules = null;
try {
  modules = JSON.parse(execFileSync('bash', [join(HERE, 'modules.sh'), 'status'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
  delete modules.generated_utc; // the hash covers state, not the time it was read
} catch { notes.push('module state unavailable (modules.sh status failed)'); }
// What stops the agent's work (docs/autonomy.md → The register).
const BLOCKER_SCOPES = new Set(['env', 'delivery', 'tests', 'preflight']);
const BLOCKER_OWNERS = new Set(['agent', 'operator', 'profile', 'product', 'platform', 'unknown']);
const utcOr = (x) => (/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(String(x ?? '')) ? x : null);
// `blockersAll` keeps the resolved rows too, with their state and when it changed: a resolved row repairs the
// problems of its tests (lib/problems.mjs → repairsOf); the page shows the open ones only.
let blockers = [], blockersAll = [];
try {
  blockersAll = (JSON.parse(execFileSync(process.execPath, [join(HERE, 'blockers.mjs'), 'list'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })).blockers ?? [])
    .filter((b) => b && /^B-\d{1,6}$/.test(String(b.id)) && BLOCKER_SCOPES.has(b.scope) && BLOCKER_OWNERS.has(b.owner) && ['open', 'resolved', 'closed'].includes(b.state))
    .map((b) => ({ id: b.id, scope: b.scope, owner: b.owner, state: b.state, last_utc: utcOr(b.last_utc),
      tests: (Array.isArray(b.tests) ? b.tests : []).filter((t) => /^(#\d{1,7}|S-\d{1,6}|P-[a-z0-9][a-z0-9-]{0,40})$/.test(String(t))),
      stage: /^[a-z][a-z-]{0,19}$/.test(String(b.stage)) ? b.stage : null, signature: said(b.signature, 160),
      build: /^[A-Za-z0-9._+-]{1,80}$/.test(String(b.build)) && b.build !== 'none' ? b.build : null,
      hits: Number.isInteger(b.hits) && b.hits > 0 ? b.hits : null, first_utc: utcOr(b.first_utc), retry_utc: utcOr(b.retry_utc) }));
  blockers = blockersAll.filter((b) => b.state === 'open').map(({ state: _s, last_utc: _l, ...b }) => b);
} catch { notes.push('blockers unavailable (blockers.mjs list failed)'); }
const newestOf = (dir, file) => ls(join(work, dir)).map((b) => join(work, dir, b, file)).filter(existsSync)
  .sort((a, b) => mtime(a) - mtime(b)).at(-1) ?? null;
const DESIGN_KEYS = ['id', 'source', 'check', 'severity', 'suspect', 'pattern', 'viewport', 'target', 'saw', 'first_seen', 'last_seen', 'status', 'resolved_build'];
// The operator's triage of the findings (docs/ui-sweep.md → Triage): a category, a dismissal's reason.
const CATEGORY_RE = /^[a-z0-9][a-z0-9-]{0,29}$/;
const categoryOf = new Map(rows(join(work, 'design', 'CATEGORIES.md')).filter(([id, c]) => /^D-\d+$/.test(id) && CATEGORY_RE.test(c ?? '')).map(([id, c]) => [id, c]));
const dismissRows = new Map(dismissals(join(work, 'design', 'DISMISSED.md')).filter((x) => /^D-\d+$/.test(x.id)).map((x) => [x.id, x]));
// A field finding's numbers and class (docs/ux-signals.md), and its Ref's row in the Design Desk
// outbox's ledger (work/design-checks/SENT.md): sent, or held back.
const deskRows = rows(join(work, 'design-checks', 'SENT.md')).filter(([ref, status, , , build, , utc]) => ref && /^(sent|held)$/.test(status ?? '') && build && utc);
const fieldOf = (x) => (x && typeof x === 'object' ? { class: x.class ?? null, signal: x.signal ?? null, ui: x.ui !== false, users: x.users ?? null,
  rate: x.rate ?? null, prev_rate: x.prev_rate ?? null, trend: x.trend ?? null, regression: !!x.regression, build: x.build ?? null,
  period: x.period ? { from: x.period.from ?? null, to: x.period.to ?? null } : null, judged: x.judge ? x.judge.agree === true : null } : null);
const design = (readJson(join(work, 'design', 'findings.json'))?.findings ?? []).filter((f) => f && /^D-\d+$/.test(String(f.id)))
  .map((f) => ({ ...Object.fromEntries(DESIGN_KEYS.map((k) => [k, f[k] ?? null])), category: categoryOf.get(f.id) ?? null,
    ...designDismissal(f.status === 'dismissed' ? dismissRows.get(f.id) : null), crop: null, _crop: join(work, 'design', 'crops', `${f.id}.jpg`),
    field: f.source === 'field' ? fieldOf(f.field) : null, desk: f.fingerprint ? deskRows.filter(([ref]) => ref === deskRef(f)).map(([, status, , , build, , utc]) => ({ status, build, utc })) : [] }));
// The issues opened from the dashboard's problems (skills/create-issue, work/FOUND.md): per problem
// its issue's number and address — one issue may stand for several problems — and, when the found issues
// listing answered (above), what became of it on GitHub: `state` (open | closed), `state_reason`,
// `closed_utc`, `assignees`, `labels_now` and `closers` [{number, state, merged, draft, url}].
const found = rows(join(work, 'FOUND.md')).filter(([ref, issue, url]) => ref && /^#\d+$/.test(issue ?? '') && /^https:\/\/\S+$/.test(url ?? ''))
  .map(([ref, issue, url, build, labels, utc, title]) => ({ ref, issue: +issue.slice(1), url, build: build && build !== '-' ? build : null,
    labels: String(labels ?? '').split(',').map((x) => x.trim()).filter((x) => x && x !== '-'), utc: utc || null,
    title: title && title !== '-' ? title.slice(0, 200) : null, ...(foundMeta.get(issue.slice(1)) ?? {}) }));
// The drafts of bug issues that wait for a person (skills/create-issue → Ask): each work/found/<slug>/
// with draft.json, title.txt and body.md, not discarded, whose refs have no issue opened since it was
// written. The page shows its title, labels and text to read; a person opens it, sends it to developers,
// asks for changes or discards it.
const foundAt = new Map(found.map((f) => [f.ref, f.utc ?? '']));
// A draft's research (skills/create-issue → Research, scripts/issue-draft.mjs): the fields of its shape only,
// each string cut, each list capped; anything else in draft.json stays off the page. null without one.
const DECISIONS = ['clear', 'duplicate', 'reappeared', 'in_progress', 'deliberate', 'not_reproduced', 'unsearched'];
const httpsOr = (u) => (typeof u === 'string' && /^https:\/\/[^\s"'<>]+$/.test(u) ? u.slice(0, 300) : null);
const intOr = (n) => (Number.isInteger(n) && n >= 0 ? n : null);
const listOf = (xs, f, n = 10) => (Array.isArray(xs) ? xs : []).filter((x) => x && typeof x === 'object').map(f).filter(Boolean).slice(0, n);
const issueHit = (x) => (intOr(x.number) ? { number: x.number, title: txt(x.title, 200), state: x.state === 'closed' ? 'closed' : x.state === 'open' ? 'open' : null,
  state_reason: txt(x.state_reason, 40), url: httpsOr(x.url), why: txt(x.why, 200) } : null);
function researchOf(r) {
  if (!r || typeof r !== 'object' || Array.isArray(r) || !DECISIONS.includes(r.decision)) return null;
  const rp = r.repro && typeof r.repro === 'object' ? r.repro : null;
  return {
    utc: typeof r.utc === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(r.utc) ? r.utc : null, searched: intOr(r.searched), truncated: r.truncated === true,
    words: (Array.isArray(r.words) ? r.words : []).map((w) => txt(w, 40)).filter(Boolean).slice(0, 20),
    duplicates: listOf(r.duplicates, issueHit), related: listOf(r.related, issueHit),
    in_progress: listOf(r.in_progress, (x) => (['pr', 'assignee'].includes(x.kind) && intOr(x.number) ? { kind: x.kind, number: x.number,
      state: ['open', 'closed', 'merged'].includes(x.state) ? x.state : null, url: httpsOr(x.url), who: login(x.who) } : null)),
    deliberate: listOf(r.deliberate, (x) => (['knowledge', 'issue', 'maintenance'].includes(x.kind) ? { kind: x.kind, ref: txt(x.ref, 20), text: txt(x.text, 300) } : null)),
    map_changes: listOf(r.map_changes, (x) => (txt(x.page, 200) && txt(x.change, 200) ? { page: txt(x.page, 200), change: txt(x.change, 200) } : null), 20),
    repro: rp ? { runs: intOr(rp.runs) ?? 0, failed: intOr(rp.failed) ?? 0, baseline: ['passed', 'failed', 'blocked'].includes(rp.baseline) ? rp.baseline : null } : null,
    decision: r.decision, reason: txt(r.reason, 400),
  };
}
const drafts = (existsSync(join(work, 'found')) ? readdirSync(join(work, 'found'), { withFileTypes: true }) : []).filter((e) => e.isDirectory() && /^[a-z0-9][a-z0-9-]{0,59}$/.test(e.name)).map((e) => {
  const dir = join(work, 'found', e.name), d = readJson(join(dir, 'draft.json')), body = read(join(dir, 'body.md')), title = (read(join(dir, 'title.txt')) ?? '').trim();
  if (!d || typeof d !== 'object' || d.discarded_utc || !body || !title) return null;
  const refs = (Array.isArray(d.refs) ? d.refs : []).map((r) => txt(r, 80)).filter(Boolean).slice(0, 20);
  const utc = typeof d.utc === 'string' ? d.utc : new Date(mtime(join(dir, 'draft.json'))).toISOString().replace(/\.\d+Z$/, 'Z');
  if (!refs.length || refs.every((r) => foundAt.has(r) && String(foundAt.get(r)) >= utc)) return null;
  return { id: e.name, refs, title: title.slice(0, 200), build: typeof d.build === 'string' ? d.build.slice(0, 80) : null,
    labels: (Array.isArray(d.labels) ? d.labels : []).map((l) => txt(l, 50)).filter(Boolean).slice(0, 6), utc, body: body.slice(0, 30000), research: researchOf(d.research) };
}).filter(Boolean).sort((a, b) => b.utc.localeCompare(a.utc));
const valFile = newestOf('validation', 'results.json');
const val = valFile ? readJson(valFile) : null;
const propFile = newestOf('property', 'results.json');
const prop = propFile ? readJson(propFile) : null;
const stressFile = newestOf('stress', 'stress.json');
const stress = stressFile ? readJson(stressFile) : null;
const secFile = newestOf('security', 'verdicts.json');
const sec = secFile ? readJson(secFile) : null;
// The feature focus runs (docs/modules.md → Feature focus): the newest five, each check's verdict —
// never its note.
const focus = ls(join(work, 'focus')).map((d) => ({ d, f: join(work, 'focus', d, 'results.json') })).filter((x) => existsSync(x.f))
  .sort((a, b) => mtime(b.f) - mtime(a.f)).slice(0, 5).map(({ d, f }) => {
    const r = readJson(f) ?? {};
    return { run: d, area: r.area ?? null, build: r.build ?? r.candidate ?? null, utc: r.generated_utc ?? null,
      checks: (Array.isArray(r) ? r : r.checks ?? r.explorations ?? []).filter((c) => c && c.id).map((c) => ({ id: c.id, heuristic: c.heuristic ?? null,
        given: c.given ?? null, when: c.when ?? null, expected: c.expected ?? null, verdict: c.verdict ?? null, severity: c.severity ?? null })) };
  });
// Scenario requests still on their way (docs/scenarios.md): id, source, state and the frozen
// title once there is one; their words are in `spec_texts`.
const requests = rows(join(work, 'SCENARIOS.md')).filter(([id, , , , , , , status]) => /^S-\d+$/.test(id) && ['queued', 'in_progress', 'report_pending', 'rejected'].includes(status))
  .map(([id, source, , , specHash, build, verdict, status, utc]) => ({ id, source, status, build: build && build !== '-' ? build : null,
    verdict: verdict && verdict !== '-' ? verdict : null, utc: utc || null,
    title: parseCriteria(read(join(work, 'scenarios', id, `criteria-${specHash}.md`)) ?? '')?.title ?? null }))
  .sort((a, b) => String(b.utc).localeCompare(String(a.utc))).slice(0, 50);
// The profile scenarios still to adopt (docs/scenarios.md → Profile scenarios → What waits), in
// the nightly regression's order: id, the file's title, kind and when — `next` within
// max_scenarios_per_run, `later` past it, `new-build` for a retry. null: switched off or unknown.
let profileQueue = null;
try {
  const q = JSON.parse(execFileSync('bash', [join(HERE, 'scenarios.sh'), 'queue'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
  if (q && Array.isArray(q.queue)) {
    const cap = Number.isInteger(q.cap) && q.cap >= 0 ? q.cap : 3;
    profileQueue = { cap, list: q.queue.filter((x) => x && /^P-[a-z0-9][a-z0-9-]*$/.test(String(x.id))).slice(0, 100)
      .map((x, i) => ({ id: x.id, title: typeof x.title === 'string' ? x.title : null, kind: ['new', 'changed', 'retry'].includes(x.kind) ? x.kind : null,
        when: x.kind === 'retry' ? 'new-build' : i < cap ? 'next' : 'later' })) };
  }
} catch { notes.push('profile scenario queue unavailable (scenarios.sh queue failed)'); }
const sweepFile = newestOf('design', 'sweep.json');
const findings = withFindingDismissals({
  requests,
  profile_queue: profileQueue,
  focus,
  design_build: sweepFile ? readJson(sweepFile)?.build ?? null : null,
  validation: val ? { build: val.build ?? null, run: val.run ?? null, utc: val.generated_utc ?? null,
    cases: (val.cases ?? []).map((c) => ({ id: c.id, page: c.page, form: c.form, field: c.field ?? null, kind: c.kind, oracle: c.oracle,
      result: c.result, severity: c.severity ?? null, message: c.message ?? null })) } : null,
  property: prop?.schema === 'qi-property/v1' ? { build: prop.build ?? null, utc: prop.generated_utc ?? null, seed: prop.seed ?? null,
    properties: (prop.properties ?? []).map((c) => ({ id: c.id, kind: c.kind, statement: c.statement, result: c.result, severity: c.severity ?? null,
      message: c.message ?? null, counterexample: c.counterexample ?? null })) } : null,
  stress: stress ? { build: stress.build ?? null, utc: stress.generated_utc ?? null, config: stress.config ?? null, counts: stress.counts ?? null,
    checks: (stress.checks ?? []).map((c) => ({ id: c.id, target: c.target, status: c.status, severity: c.severity, evidence: c.evidence ?? null, reason: c.reason ?? null })) } : null,
  security: sec ? { candidate: sec.candidate ?? null, utc: sec.generated_utc ?? null, counts: sec.counts ?? null, report: artRef(dirname(secFile), { link: false }) } : null,
}, dismissals(join(work, 'findings', 'DISMISSED.md')));
// What the agent does now, what waits, and when it runs (Home → Activity): the lock's holder
// and since (never its session), the rows in progress or awaiting delivery, the labelled open
// issues with no row yet, the queued scenario requests, and the schedules' name, switch and cron.
const lockLine = (read(join(work, 'env', 'LOCK')) ?? '').trim().split(/\s+/);
const qaRows = rows(join(work, 'QA.md')).filter(([n]) => /^\d+$/.test(n));
// An issue's title: GitHub's, else its frozen criteria's (the listing may have failed).
const issueTitle = (n) => metaOf(n)?.title ?? parseCriteria(read(join(work, 'issues', n, `criteria-${qa.get(n)?.acHash}.md`)))?.title ?? null;
const qaRow = ([n, , candidate, baseline, verdict, status, utc]) => ({ issue: +n, title: issueTitle(n), build: candidate && candidate !== '-' ? candidate : null,
  baseline: baseline && baseline !== '-' ? baseline : null, verdict: verdict && verdict !== '-' ? verdict : null, status, utc: utc || null });
const retestLabel = cfg('retest_label') || 'qa:retest';
const sched = readJson(join(work, 'schedules.json'));
const activity = {
  lock: /^[A-Za-z][A-Za-z0-9-]{0,40}$/.test(lockLine[0] ?? '') && /^\d{4}-\d\d-\d\dT[\d:]{8}Z$/.test(lockLine[1] ?? '') ? { owner: lockLine[0], since: lockLine[1] } : null,
  issues: qaRows.filter(([, , , , , st]) => st === 'in_progress' || st === 'report_pending').map(qaRow),
  // null: the listing failed or did not run — unknown, not empty.
  // A row in progress or awaiting delivery is shown as such, never also as waiting.
  waiting: !issuesListed ? null : [...issueMeta].filter(([n, m]) => m.state === 'open'
    && !qaRows.some(([q, , , , , st]) => q === n && (st === 'in_progress' || st === 'report_pending'))
    && (!qaRows.some(([q]) => q === n) || (m.labels ?? []).includes(retestLabel)))
    .map(([n, m]) => ({ issue: +n, title: m.title ?? null, kind: qaRows.some(([q]) => q === n) ? 'retest' : 'new' })).sort((a, b) => a.issue - b.issue).slice(0, 50),
  // Through the registry (modules.sh status), so an out-of-range value reads as its default.
  budget_min: (() => { const v = +(modules?.modules ?? []).find((m) => m?.id === 'issues')?.settings?.max_wallclock_min_per_issue?.value; return v > 0 ? v : 150; })(),
  schedules: sched && typeof sched.schedules === 'object' ? { taken_utc: sched.taken_utc ?? null,
    list: Object.entries(sched.schedules).filter(([n]) => /^quality-inspector-[a-z0-9-]+$/.test(n))
      .map(([name, x]) => ({ name, enabled: typeof x?.enabled === 'boolean' ? x.enabled : null, cron: typeof x?.cron === 'string' && /^[0-9*,/ -]{9,40}$/.test(x.cron) ? x.cron : null })) } : null,
};
const areas = [...new Set([...items.map((i) => i.area).filter(Boolean), ...pages.map((p) => p.nav).filter(Boolean)].map(String))]
  .filter((a) => /^[A-Za-z0-9][A-Za-z0-9 _./-]{0,39}$/.test(a)).sort();

// ---------------------------------------------------------------------- stills
// The AC still: the `app.screenshot('<id>: …')` of the item's newest candidate run. A still the
// test marked (`<id>: the failing check [mark …]`, docs/test-authoring.md → The mark of a failed
// check) wins; else the entry's agent mark (docs/reporting.md → The mark) is drawn on the still its
// `shot` names, or on the AC still. The framed copy is cached in thumbs/ as <key>.mark-<hash>.png.
// A frame that cannot be drawn (a box off the still, a PNG the decoder cannot read) gives null, and
// the next choice is tried; the plain AC still never is the failing check's own still.
const markCache = new Set();
function framed(item, src, boxes, by, saw) {
  const h = createHash('sha256').update(`${src}\n${JSON.stringify(boxes)}\n${by}`).digest('hex').slice(0, 10);
  const dst = join(thumbsDir, `${slug(item.key)}.mark-${h}.png`);
  if (mtime(dst) < mtime(src)) {
    let out = null; try { out = drawMarks(readFileSync(src), boxes, by === 'agent' ? AGENT_RGB : undefined); } catch { /* left unmarked */ }
    if (!out) return null;
    mkdirSync(thumbsDir, { recursive: true }); writeFileSync(`${dst}.tmp`, out.png); renameSync(`${dst}.tmp`, dst);
  }
  markCache.add(dst); item.marked = by; item.mark_saw = by === 'agent' ? said(saw, 300) : null;
  return dst;
}
function stillSource(item) {
  const [okey] = item.key.split('/');
  const tag = item.kind === 'exploration' ? `${okey}-ex` : okey;
  for (const { label, mark } of (stillRuns.get(item.key) ?? []).slice().sort((a, b) => String(a.utc).localeCompare(String(b.utc))).reverse()) {
    const report = readJson(join(runsRoot, label, 'report.json'));
    const res = (report?.run?.results ?? []).find((r) => (r.tags ?? []).includes(tag) && (r.tags ?? []).includes(item.id.toLowerCase()));
    const att = res?.attempts?.at(-1);
    if (!att) continue;
    const roots = [join(runsRoot, label, 'artifacts'), join(runsRoot, label, 'results'), join(runsRoot, label)];
    const fileOf = (step) => {
      const art = (att.artifacts ?? []).find((a) => step?.artifacts?.includes(a.id) && a.kind === 'screenshot' && a.path);
      return art ? roots.map((r) => join(r, art.path)).find(existsSync) ?? null : null;
    };
    const shots = (att.steps ?? []).filter((s) => s.api === 'app.screenshot').map((s) => ({ ...splitMark(s.label), file: fileOf(s) })).filter((s) => s.file);
    const tested = shots.find((s) => s.label.startsWith(`${item.id}:`) && s.boxes.length);
    const byTest = tested ? framed(item, tested.file, tested.boxes, 'test') : null;
    if (byTest) return byTest;
    const still = shots.find((s) => s.label.startsWith(`${item.id}:`) && !s.boxes.length);
    const boxes = agentBoxes(mark);
    const named = boxes.length && mark?.side !== 'baseline' ? (typeof mark.shot === 'string' && mark.shot ? shots.find((s) => s.label.startsWith(mark.shot)) : still) : null;
    const byAgent = named ? framed(item, named.file, boxes, 'agent', mark.saw) : null;
    if (byAgent) return byAgent;
    if (still) return still.file;
  }
  return null;
}

const jobs = [];
const thumbOf = (name) => join(thumbsDir, `${slug(name)}.jpg`);
const sharpOf = (name) => join(thumbsDir, `${slug(name)}.full.webp`);
// Each source twice: the small JPEG (`h` at most 1.25 × its width, as before) and the sharp WebP
// (a still up to twice its width tall; a page shot as its small one, so the map's outlines agree).
const queue = (src, name, w, tall) => {
  const dst = thumbOf(name); const full = sharpOf(name);
  if (src && mtime(src) > mtime(dst)) jobs.push({ src, dst, w, tall: 1.25, type: 'image/jpeg', q: 0.72 });
  if (src && mtime(src) > mtime(full)) jobs.push({ src, dst: full, w: SHARP_W, tall, type: 'image/webp', q: 0.82 });
  return [dst, full];
};
for (const item of items) [item._thumb, item._sharp] = queue(stillSource(item), item.key, THUMB_W, 2);
for (const p of pages) {
  const src = p._shot ? join(newestMap, p._shot) : null;
  [p._thumb, p._sharp] = queue(src && existsSync(src) ? src : null, `map-${p.pattern}`, MAP_W, 1.25);
}

// A browser draws each image onto a canvas `w` wide (tall shots cropped) and returns a JPEG.
async function renderThumbs(list) {
  if (!list.length) return 'none due';
  let pw;
  try {
    const req = createRequire(join(work, 'suite', 'package.json'));
    pw = await import(pathToFileURL(req.resolve('playwright-core')).href);
  } catch { return 'unavailable: playwright-core is not installed in work/suite'; }
  let browser;
  try {
    browser = await (pw.chromium ?? pw.default.chromium).launch();
    const page = await browser.newPage();
    await page.route('**', (r) => r.abort());
    mkdirSync(thumbsDir, { recursive: true });
    let n = 0;
    for (const { src, dst, w, tall, type, q } of list) {
      const mime = src.endsWith('.png') ? 'image/png' : 'image/jpeg';
      const data = `data:${mime};base64,${readFileSync(src).toString('base64')}`;
      const out = await page.evaluate(async ({ data, w, tall, type, q }) => {
        const img = new Image(); img.src = data; await img.decode();
        const s = Math.min(1, w / img.naturalWidth);
        const c = document.createElement('canvas');
        c.width = Math.round(img.naturalWidth * s); c.height = Math.round(Math.min(img.naturalHeight * s, c.width * tall));
        const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height);
        g.imageSmoothingQuality = 'high';
        g.drawImage(img, 0, 0, img.naturalWidth * s, img.naturalHeight * s);
        return c.toDataURL(type, q);
      }, { data, w, tall, type, q }).catch(() => null);
      if (!out || !out.startsWith(`data:${type};`)) continue;
      writeFileSync(`${dst}.tmp`, Buffer.from(out.split(',')[1], 'base64')); renameSync(`${dst}.tmp`, dst); n++;
    }
    return `${n} rendered`;
  } catch (e) { return `unavailable: ${String(e.message).split('\n')[0].slice(0, 120)}`; }
  finally { await browser?.close().catch(() => {}); }
}
// ------------------------------------------------------------------- reports
// The report of a run on the page (docs/catalog.md → **The report on the page**): per result, its test
// on each side — the status, the length, the error and the steps — and up to REPORT_SHOTS screenshots
// per side as JPEGs REPORT_W wide, embedded last, while the image budget lasts — and each as a sharp WebP
// up to SHARP_W wide (`thumbs/rep-<hash>.full.webp`), by reference only: the server's copy shows it at full
// size (docs/catalog.md → The report on the page). Newest runs first,
// while the text stays under REPORT_MAX; an older run has none, and the page links its report only.
// The video stays in the report artifact: it does not fit in the page.
const REPORT_MAX = Number(process.env.QI_CATALOG_REPORT_MAX ?? 768 * 1024);
const REPORT_STEPS = 60; const REPORT_SHOTS = 6; const REPORT_W = 720;
const STATES = new Set(['passed', 'failed', 'flaky', 'timed-out', 'interrupted', 'skipped']);
const repShots = []; // [{shot, src}] in the order the runs come: newest first
// A side's video, for the server's copy only (docs/catalog.md → The server): the page plays it from
// there. The static page has none — a video does not fit in it.
const sideVideo = new Map();
// A shot's frame (docs/reporting.md → The mark; docs/test-authoring.md → The mark of a failed check):
// the boxes as parts of the screenshot's width [x, y, w, h], so the page draws them over any size of it.
// Only a PNG gives its width here; any other file keeps no frame.
const pngWidth = (src) => { try { const b = readFileSync(src); return b.length > 24 && b.readUInt32BE(0) === 0x89504e47 ? b.readUInt32BE(16) : 0; } catch { return 0; } };
const frameOf = (src, boxes, by, saw) => { const w = boxes.length ? pngWidth(src) : 0; if (!w) return null;
  const f = (n) => Math.round((n / w) * 10000) / 10000;
  const bx = boxes.filter((b) => b.x >= 0 && b.y >= 0 && b.x + b.w <= w).map((b) => [f(b.x), f(b.y), f(b.w), f(b.h)]);
  return bx.length ? { by, boxes: bx, ...(saw ? { saw } : {}) } : null; };
// The evidence kept (docs/catalog.md → **The evidence kept**): each side the catalog reads from a suite run is
// written to work/catalog/evidence/<label>--<the run's time>.json, its screenshots kept as their thumbnails,
// so the steps and the pictures stay on the page after the daily media sweep took the suite run — only the
// video goes with it. One label serves the runs of an issue one after another: a suite run that began after
// the run's record was written is a later run's, never this run's evidence.
const evDir = join(outDir, 'evidence');
const evOut = new Map(); // file name -> {key: side}, from suite runs read this time
const evUsed = new Set(); // every file name a run names
const evKeptThumbs = new Set(); // the thumbnails a kept side names
const evRead = new Map();
const evName = (label, utc) => `${label}--${String(utc ?? '').replace(/[^0-9TZ]/g, '') || 'undated'}`;
const evKept = (name) => { if (!evRead.has(name)) { const j = readJson(join(evDir, `${name}.json`)); evRead.set(name, j && typeof j === 'object' && !Array.isArray(j) ? j : null); } return evRead.get(name); };
const ownRun = (run, utc) => !!run && !(Number.isFinite(run.start) && Number.isFinite(Date.parse(utc ?? '')) && run.start > Date.parse(utc) + 60000);
const repName = (src) => `rep-${createHash('sha256').update(src).digest('hex').slice(0, 16)}`;
const THUMB_NAME = /^rep-[0-9a-f]{16}\.jpg$/;
// A report screenshot's sharp copy, beside its thumbnail: the same name, `.full.webp`.
const repSharp = (dst) => dst.replace(/\.jpg$/, '.full.webp');
// A side from the evidence kept: as it was read, its screenshots from their thumbnails, `kept: true` (no video).
function keptSide(name, key) {
  const k = evKept(name)?.[key]; if (!k || typeof k !== 'object' || typeof k.st !== 'string') return null;
  const shots = (Array.isArray(k.shots) ? k.shots : []).filter((x) => x && THUMB_NAME.test(x.thumb ?? '')).map((x) => {
    const dst = join(thumbsDir, x.thumb); evKeptThumbs.add(dst); evKeptThumbs.add(repSharp(dst));
    const shot = { cap: txt(x.cap, 200) ?? '', img: null, at: Number.isInteger(x.at) ? x.at : null, ...(x.fail ? { fail: true } : {}), ...(x.frame ? { frame: x.frame } : {}) };
    if (existsSync(dst)) repShots.push({ shot, src: null, dst }); return existsSync(dst) ? shot : null; }).filter(Boolean);
  return { ...k, shots, kept: true };
}
// `utc`: the run's time — the suite run is its evidence only when it began before it.
function sideOf(label, key, mark = null, utc = null) {
  if (!label) return null;
  const name = evName(label, utc); evUsed.add(name);
  const run = e2eRun(label);
  if (!ownRun(run, utc)) return keptSide(name, key) ?? { st: 'missing' };
  const keep = (side) => { (evOut.get(name) ?? evOut.set(name, {}).get(name))[key] = side; };
  const [okey, id] = key.split('/');
  const tags = [id.startsWith('EX-') ? `${okey}-ex` : okey, id.toLowerCase()];
  const res = run.results.find((r) => tags.every((t) => (r.tags ?? []).includes(t)));
  if (!res) { keep({ st: 'no-test' }); return { st: 'no-test' }; }
  // A walk that checks several criteria (lib/walk.mjs): this one's own state, and every check of the walk.
  const walk = checksOf(res, { stills: stillsFor(res) }), mine = walk.find((c) => c.id === id)?.status ?? res.status;
  const att = res.attempts?.at(-1) ?? {};
  const arts = new Map((att.artifacts ?? []).filter((a) => a?.kind === 'screenshot' && a.path).map((a) => [a.id, a]));
  const fileOf = (a) => run.roots.map((r) => join(r, a.path)).find(existsSync) ?? null;
  const shots = [];
  const all = att.steps ?? [];
  const steps = all.slice(0, REPORT_STEPS).map((s, n) => {
    const label = said(splitMark(String(s?.label ?? '')).label, 400) ?? '';
    const boxes = s?.api === 'app.screenshot' ? splitMark(String(s?.label ?? '')).boxes : [];
    for (const a of (s?.artifacts ?? []).map((x) => arts.get(x)).filter(Boolean)) shots.push({ cap: s.api === 'app.screenshot' ? label : `After step ${n + 1}`, a, check: s.api === 'app.screenshot', at: n, boxes });
    return [txt(s?.api, 40) ?? '', label, STATES.has(s?.status) ? s.status : null, Number.isFinite(s?.durationMs) ? Math.round(s.durationMs) : null];
  });
  // The screen at the failure first, then the screenshots the test took, then the ones after a step.
  // Each shot keeps the step it was taken at (`at`, 0-based), so the page shows the walk step by step; the
  // screen at the failure is at the first step that failed (else the last one).
  const failedAt = all.findIndex((s) => s?.status === 'failed' || s?.status === 'timed-out');
  const fail = [...arts.values()].filter((a) => a.producer?.kind !== 'step' && !all.some((s) => s?.artifacts?.includes(a.id))).map((a) => ({ cap: 'The screen at the failure', a, check: true, at: failedAt >= 0 ? failedAt : Math.max(0, all.length - 1), fail: true }));
  // The agent's mark goes on the shot it names (`shot`), else the criterion's own still, else the screen at the failure.
  const agent = agentBoxes(mark), still = shots.find((x) => x.check && x.cap.startsWith(`${id}:`) && !x.boxes?.length);
  const named = !agent.length ? null : typeof mark.shot === 'string' && mark.shot ? shots.find((x) => x.check && x.cap.startsWith(mark.shot)) : still || fail[0];
  const picked = [...fail, ...shots.filter((x) => x.check && !fail.includes(x)), ...shots.filter((x) => !x.check)].slice(0, REPORT_SHOTS)
    .sort((x, y) => x.at - y.at).map((x) => { const src = fileOf(x.a); if (!src) return null;
      const frame = x.boxes?.length ? frameOf(src, x.boxes, 'test') : x === named ? frameOf(src, agent, 'agent', said(mark.saw, 300)) : null;
      return { cap: x.cap, src, at: x.at, fail: !!x.fail, frame }; }).filter(Boolean);
  const err = att.error && !['passed', 'not-reached'].includes(mine) ? said([att.error.code, att.error.message].filter((x) => typeof x === 'string' && x).join(': '), 600) : null;
  const side = { st: mine === 'not-reached' || STATES.has(mine) ? mine : 'failed', ...(walk.length > 1 ? { walk: walk.map((c) => [c.id, c.at, c.status]) } : {}), ms: Number.isFinite(att.durationMs) ? Math.round(att.durationMs) : null, err,
    steps, more: Math.max(0, all.length - REPORT_STEPS), shots: picked.map(({ cap, src, at, fail: f, frame }) => { const shot = { cap, img: null, at, ...(f ? { fail: true } : {}), ...(frame ? { frame } : {}) }; repShots.push({ shot, src }); return shot; }) };
  const video = (att.artifacts ?? []).find((a) => a?.kind === 'video' && a.path);
  const vsrc = video ? fileOf(video) : null;
  if (vsrc) sideVideo.set(side, vsrc);
  keep({ ...side, shots: picked.map(({ cap, src, at, fail: f, frame }) => ({ cap, at, thumb: `${repName(src)}.jpg`, ...(f ? { fail: true } : {}), ...(frame ? { frame } : {}) })) });
  for (const x of picked) { const dst = join(thumbsDir, `${repName(x.src)}.jpg`); evKeptThumbs.add(dst); evKeptThumbs.add(repSharp(dst)); }
  return side;
}
let repUsed = 0; let repCut = 0;
const runLabels = new Map(); // run -> the suite runs it names
for (const r of runs) {
  const ev = r._ev; delete r._ev;
  if (ev) runLabels.set(r, [ev.c, ev.b, ev.x, ...Object.values(ev.by ?? {})].filter((l) => typeof l === 'string' && /^[A-Za-z0-9._-]{1,120}$/.test(l)));
  // Every run's evidence is on the page, published as a report or not (docs/catalog.md → Content): its
  // suite runs' steps, screenshots and video. A run by hand names its suite run per check (`ev.by`).
  if (!ev || (!ev.c && !ev.x && !Object.keys(ev.by ?? {}).length)) continue;
  const mark = repShots.length;
  const results = {};
  for (const e of r.entries) {
    const ex = /\/EX-\d+$/.test(e.key);
    const c = sideOf(ev.by?.[e.key] ?? (ex ? ev.x : ev.c), e.key, e._mark, r.utc); const b = ex || ev.by ? null : sideOf(ev.b, e.key, null, r.utc);
    if (c || b) results[e.key] = { c, b };
  }
  const size = Buffer.byteLength(JSON.stringify(results));
  if (!Object.keys(results).length || repUsed + size > REPORT_MAX) { repShots.splice(mark); if (Object.keys(results).length) repCut++; continue; }
  repUsed += size; r.rep = { results, side: ev.b ? 'both' : 'candidate' };
}
for (const r of runs) for (const e of r.entries ?? []) delete e._mark;
if (repCut) notes.push(`${repCut} older report(s) not on the page: their text is over ${Math.round(REPORT_MAX / 1024)} KiB; the page links them`);
for (const x of repShots) {
  x.dst ??= join(thumbsDir, `${repName(x.src)}.jpg`); x.sharp = repSharp(x.dst);
  if (x.src && mtime(x.src) > mtime(x.dst)) jobs.push({ src: x.src, dst: x.dst, w: REPORT_W, tall: 2, type: 'image/jpeg', q: 0.72 });
  if (x.src && mtime(x.src) > mtime(x.sharp)) jobs.push({ src: x.src, dst: x.sharp, w: SHARP_W, tall: 2, type: 'image/webp', q: 0.82 });
}
// The evidence kept: a file per suite run a run names, written again when read from the run; the files of
// suite runs no run names any more go. The raw runs and the report media of every run of an open problem stay
// (keep-runs.txt, keep-media.txt, read by the media sweep, scripts/preflight.sh), so their video stays too.
try {
  mkdirSync(evDir, { recursive: true });
  for (const [name, sides] of evOut) {
    const f = join(evDir, `${name}.json`), body = JSON.stringify(sides);
    if (read(f) !== body) { writeFileSync(`${f}.tmp`, body); renameSync(`${f}.tmp`, f); } }
  for (const f of ls(evDir).filter((x) => x.endsWith('.json'))) if (!evUsed.has(f.slice(0, -5))) rmSync(join(evDir, f), { force: true });
} catch { notes.push('the evidence of the runs is not kept (work/catalog/evidence cannot be written)'); }

const thumbnails = await renderThumbs(jobs);

// Thumbnails of items and pages that no longer exist are a stale cache: removed one by one.
const wanted = new Set([...[...items, ...pages].flatMap((x) => [x._thumb, x._sharp]), ...repShots.flatMap((x) => [x.dst, x.sharp]), ...evKeptThumbs]);
for (const f of ls(thumbsDir).filter((x) => x.endsWith('.jpg') || x.endsWith('.webp') || /\.mark-[0-9a-f]+\.png$/.test(x))) if (!wanted.has(join(thumbsDir, f)) && !markCache.has(join(thumbsDir, f))) { try { rmSync(join(thumbsDir, f)); } catch { /* next run */ } }

// Embed within the budget — what the data leaves of PAGE_MAX, at most IMG_BUDGET: regression
// items' stills first, then the design crops, then the product map's page shots (pages tests reach first), then the
// other stills by tier, newest verdict first. A page without its shot still shows its controls.
// What the small ones leave goes to the sharp copies, in the same order; the page shows the small
// one where its sharp copy did not fit.
const images = {};
let used = 0; let dropped = 0; let seq = 0; let sharpN = 0; let sharpDropped = 0;
const base = Buffer.byteLength(JSON.stringify({ items, pages, nights, runs, modules, design, findings, found, features, maintenance, blockers, knowledge }, (k, v) => (k.startsWith('_') ? undefined : v)))
  + Buffer.byteLength(read(join(HERE, 'catalog', 'viewer.html')) ?? '');
const budget = Math.max(0, Math.min(IMG_BUDGET, PAGE_MAX - base));
if (budget < IMG_BUDGET) notes.push(`image budget cut to ${Math.round(budget / 1024)} KiB by the size of the data`);
const embed = (path, sharp = false) => {
  if (!path || !existsSync(path)) return null;
  const uri = `data:image/${path.endsWith('.webp') ? 'webp' : 'jpeg'};base64,${readFileSync(path).toString('base64')}`;
  if (used + uri.length > budget) { if (sharp) sharpDropped++; else dropped++; return null; }
  used += uri.length; const id = `i${seq++}`; images[id] = uri; if (sharp) sharpN++; return id;
};
const RANK = { regression: 0, promotable: 1, exploratory: 2 };
const byRank = items.slice().sort((a, b) => (RANK[a.tier] ?? 3) - (RANK[b.tier] ?? 3)
  || String(b.verdict?.utc ?? '').localeCompare(String(a.verdict?.utc ?? '')));
for (const item of byRank.filter((i) => i.tier === 'regression')) item.still = embed(item._thumb);
const DSEV = { major: 0, minor: 1 };
for (const f of design.slice().sort((a, b) => (a.status === 'open' ? 0 : 1) - (b.status === 'open' ? 0 : 1) || (DSEV[a.severity] ?? 2) - (DSEV[b.severity] ?? 2)
  || String(b.last_seen ?? '').localeCompare(String(a.last_seen ?? ''))).slice(0, DESIGN_CROPS_MAX)) f.crop = embed(f._crop);
const COV = { regression: 0, exploratory: 1 };
const pagesByCov = pages.slice().sort((a, b) => (COV[a.covered] ?? 2) - (COV[b.covered] ?? 2));
for (const p of pagesByCov) p.shot = embed(p._thumb);
for (const item of byRank.filter((i) => i.tier !== 'regression')) item.still = embed(item._thumb);
for (const item of byRank.filter((i) => i.tier === 'regression')) item.still_sharp = item.still ? embed(item._sharp, true) : null;
for (const p of pagesByCov) p.shot_sharp = p.shot ? embed(p._sharp, true) : null;
for (const item of byRank.filter((i) => i.tier !== 'regression')) item.still_sharp = item.still ? embed(item._sharp, true) : null;
// The report screenshots last: newest runs first, each one once (a revision shows the same screen).
const repIds = new Map();
const beforeRep = dropped;
for (const { shot, dst } of repShots) { if (!repIds.has(dst)) repIds.set(dst, embed(dst)); shot.img = repIds.get(dst); }
const repDropped = dropped - beforeRep; dropped = beforeRep;
// The server's copy (docs/catalog.md → The server): every picture by reference — its path under
// work/, which scripts/dashboard/server.mjs reads on the page's request — with no budget, so the
// interactive dashboard shows every still and every page shot at its sharp size.
const refs = {}; let refSeq = 0;
const refOf = (path) => {
  if (!path || !existsSync(path) || !path.startsWith(`${work}/`)) return null;
  const id = `r${refSeq++}`; refs[id] = path.slice(work.length + 1); return id;
};
const pictureFields = (x, k, small, big) => ({ [k]: refOf(small), [`${k}_sharp`]: refOf(big) });
// A report side's video by reference, in its own map: the server sends it in parts (docs/catalog.md → The server).
const videoRefs = {}; let videoSeq = 0;
const videoOf = (x) => { const path = sideVideo.get(x);
  if (!path || !existsSync(path) || !path.startsWith(`${work}/`)) return null;
  const id = `v${videoSeq++}`; videoRefs[id] = path.slice(work.length + 1); return id; };
const live = {
  code: codes,
  items: items.map((i) => ({ ...i, ...pictureFields(i, 'still', i._thumb, i._sharp) })),
  pages: pages.map((p) => ({ ...p, ...pictureFields(p, 'shot', p._thumb, p._sharp) })),
  design: design.map((f) => ({ ...f, crop: refOf(f._crop) })),
  // A report's screenshots by reference too, each one once, with its sharp copy (`img_sharp`, null when
  // there is none: no browser rendered it, or a restore brought back only the thumbnail); the report's text is the same.
  runs: (() => {
    const shotRef = new Map(); const byDst = new Map();
    const once = (path) => { if (!byDst.has(path)) byDst.set(path, refOf(path)); return byDst.get(path); };
    for (const { shot, dst, sharp } of repShots) shotRef.set(shot, [once(dst), once(sharp)]);
    const side = (x) => (x?.shots ? { ...x, shots: x.shots.map((sh) => { const [img, sharp] = shotRef.get(sh) ?? [];
      return { ...sh, img: img ?? null, img_sharp: img ? sharp ?? null : null }; }), video: videoOf(x) } : x);
    return runs.map((r) => (r.rep ? { ...r, rep: { ...r.rep, results: Object.fromEntries(Object.entries(r.rep.results)
      .map(([k, v]) => [k, { ...v, c: side(v.c), b: side(v.b) }])) } } : r));
  })(),
};
const strip = (k, v) => (k.startsWith('_') ? undefined : v);
for (const x of [...items, ...pages, ...design]) { delete x._thumb; delete x._sharp; delete x._shot; delete x._body; delete x._crop; }

// ------------------------------------------------------------------------ output
// Each build tested, oldest first: when it was first tested, and what it is (work/builds/<build>.json, env.sh
// up from the profile's bin/build-info — its version, the commit it names, when it was published); an
// Environment kept with it for a person (work/ENVIRONMENTS.json): its label and until when, never its
// address or account.
const UTC_RE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;
const keptEnvs = (() => { const k = readJson(join(work, 'ENVIRONMENTS.json')); return Array.isArray(k) ? k : []; })();
const builds = [...new Map([...items.flatMap((i) => i.history), ...nights].filter((h) => h.build)
  .sort((a, b) => String(a.utc).localeCompare(String(b.utc))).map((h) => [h.build, { id: h.build, utc: h.utc }])).values()]
  .map((b) => {
    const info = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,127}$/.test(b.id) ? readJson(join(work, 'builds', `${b.id}.json`)) : null;
    const ok = info && typeof info === 'object' && info.build === b.id;
    const kept = keptEnvs.filter((e) => e && e.build === b.id && /^[a-z0-9][a-z0-9-]{0,60}$/.test(String(e.label)) && UTC_RE.test(String(e.expires_utc)))
      .map((e) => ({ label: e.label, expires_utc: e.expires_utc }));
    return { ...b, version: ok ? txt(info.version, 80) : null, commit: ok && /^[0-9a-f]{7,40}$/.test(String(info.commit)) ? info.commit : null,
      published_utc: ok && UTC_RE.test(String(info.published_utc)) ? info.published_utc : null, ...(kept.length ? { kept } : {}) };
  });
const product = (() => { try {
  const dir = execFileSync('bash', ['-c', '. "$1"; CONFIG="$2"; . "$3"; profile_dir', '_',
    join(HERE, 'lib', 'config.sh'), join(work, 'CONFIG.md'), join(HERE, 'lib', 'profile.sh')],
    { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
  return readJson(join(dir, 'profile.json'))?.product ?? null;
} catch { return null; } })();
const host = target.split('/').length === 3 ? target.split('/')[0] : 'github.com';
// The problems' numbers (lib/problems.mjs): a key keeps its F-<k> for good, work/catalog/problem-ids.json.
// Not written: the numbers the file keeps still hold; a new key gets the next one, for this build only.
const problemIdsNow = (() => { try { return numberProblems(runs, join(outDir, 'problem-ids.json')); } catch { notes.push('problem numbers not kept (work/catalog/problem-ids.json cannot be written)');
  return Object.fromEntries(problemIds(runs, readJson(join(outDir, 'problem-ids.json'))?.ids ?? null).map((p) => [p.key, p.id])); } })();
// A test ref as its item key: #42 AC-1 → issue-42/AC-1, S-7 → scenario-7, P-x AC-1 → profile-x/AC-1; else null.
const refKey = (ref) => {
  const m = /^(?:#(\d{1,7})|S-(\d{1,6})|P-([a-z0-9][a-z0-9-]{0,40}))(?: ((?:AC|IN|EX)-\d{1,3}))?$/.exec(String(ref ?? ''));
  if (!m) return null;
  const o = m[1] ? `issue-${m[1]}` : m[2] ? `scenario-${m[2]}` : `profile-${m[3]}`;
  return m[4] ? `${o}/${m[4]}` : o;
};
// A bug issue that moved on GitHub since the last build (lib/bugs.mjs): an event of work/catalog/bugs.json,
// which the dashboard shows every person. Its item: the problem's F-<k> (a problem whose checks name the
// issue's ref), else the ref's test key, else the ref (a design or module finding).
const problemList = problemIds(runs, problemIdsNow);
// The problems as both pages show them (lib/problems.mjs): one model, its state now; and the dismissed ones
// (work/PROBLEMS.md), which the server reads again on each request (docs/catalog.md → Dismissals).
// A problem whose cause was repaired since it was shown (a resolved blocker, the agent's `repaired`) is
// `repaired`, and the agent's `noted` words are its news (docs/autonomy.md → Revisit the problems).
const problemsHistory = problemHistory(join(work, 'PROBLEMS.md'));
const problems = problemsOf(runs, items, problemIdsNow, { history: problemsHistory, blockers: blockersAll, maintenance });
const problemsDismissed = dismissedProblems(join(work, 'PROBLEMS.md'));
// The evidence of the open problems, not dismissed (docs/catalog.md → **The evidence kept**): every run of one —
// the runs that found it and every later run of one of its checks — keeps its suite runs (keep-runs.txt) and its
// report's media/ (keep-media.txt, the report folders under work/) past media_retention_days: the media sweep
// (scripts/preflight.sh) deletes neither until the problem is closed — it passes, goes, is replaced or dismissed.
try {
  const off = new Set(problemsDismissed.map((d) => d.key));
  const ids = new Set();
  for (const p of problems.filter((x) => ['open', 'repaired'].includes(x.state) && !(x.keys ?? [x.key]).some((k) => off.has(k)))) {
    for (const id of p.runs) ids.add(id);
    const checks = new Set((p.checks ?? []).map((c) => c.key));
    for (const r of runs) if (String(r.utc ?? '') >= String(p.first ?? '') && (r.entries ?? []).some((e) => checks.has(e.key))) ids.add(r.id);
  }
  const kept = runs.filter((r) => ids.has(r.id));
  const write = (name, list) => { const f = join(outDir, name), body = [...new Set(list)].sort().map((l) => `${l}\n`).join('');
    if (read(f) !== body) { mkdirSync(outDir, { recursive: true }); writeFileSync(`${f}.tmp`, body); renameSync(`${f}.tmp`, f); } };
  write('keep-runs.txt', kept.flatMap((r) => runLabels.get(r) ?? []));
  write('keep-media.txt', kept.map((r) => r._media).filter((d) => typeof d === 'string' && /^[A-Za-z0-9._-]+(\/[A-Za-z0-9._-]+){1,3}$/.test(d)));
} catch { notes.push('the evidence of the open problems is not listed (work/catalog/keep-runs.txt, keep-media.txt cannot be written)'); }
const bugItem = (n) => {
  const refs = found.filter((f) => f.issue === n).map((f) => f.ref);
  const p = problemList.find((x) => refs.some((r) => x.about.includes(r) || x.about.includes(String(r).split(' ')[0])));
  return p ? p.id : refs.length ? refKey(refs[0]) ?? refs[0] : null;
};
try { trackBugs(join(outDir, 'bugs.json'), found, bugItem, new Date().toISOString().replace(/\.\d+Z$/, 'Z')); } catch { notes.push('bug issue stages not kept (work/catalog/bugs.json cannot be written)'); }
// A problem's history (docs/dashboard-page.md → A problem's history): what people did about it and what came
// of it — the jobs that name it or its checks (the page's own commands; the presser's role, never an email; the
// agent's words when it ended) and the moves of its bug issue. People's dismissals and reopens are the data's
// `problems_history` (lib/problems.mjs → problemHistory), the dashboard server's file.
const HIST_REFS = /(#\d+(?: (?:AC|IN|EX)-\d+)?|S-\d+(?: AC-\d+)?|P-[a-z0-9][a-z0-9-]*(?: AC-\d+)?|F-\d+)/g;
const sameHistRef = (a, b) => a === b || a.startsWith(`${b} `) || b.startsWith(`${a} `);
const allJobs = (() => { try { return jobsOf(join(work, 'dashboard', 'jobs.jsonl')); } catch { notes.push('the jobs are not in the problems\' history (work/dashboard/jobs.jsonl cannot be read)'); return []; } })();
const bugEvents = (readJson(join(outDir, 'bugs.json'))?.events ?? []).filter((e) => e && Number.isInteger(e.issue) && typeof e.utc === 'string' && typeof e.item === 'string');
for (const p of problems) {
  const refs = [p.id, ...p.about];
  p.jobs = allJobs.filter((j) => j.utc >= String(p.first ?? '') && (j.item === p.id
      || [...String(j.command ?? '').matchAll(HIST_REFS)].some((m) => refs.some((r) => sameHistRef(m[1], r)))))
    .slice(-20).map((j) => ({ id: j.id, utc: j.utc, command: txt(j.command, 300), label: txt(j.label, 80), role: j.role ?? null, state: j.state,
      started: j.started ?? null, finished: j.finished ?? null, text: said(j.text, 600) }));
  p.bug_events = bugEvents.filter((e) => e.item === p.id).slice(-20).map((e) => ({ utc: e.utc, issue: e.issue, from: e.from ?? null, to: e.to, pr: Number.isInteger(e.pr) ? e.pr : null }));
}
// The conflicts of a pull request with the issue it closes (docs/pr-alignment.md): the ledger's rows with a
// conflict, each C-<k> from the pair's alignment file — its criterion and the agent's own sentence, never a
// quote of the issue or the pull request. Its build: the issue's tested build when the row's ac_hash is the
// issue row's (work/QA.md), else null.
const qaBuild = new Map(rows(join(work, 'QA.md')).filter(([n, h, c]) => /^\d+$/.test(n ?? '') && h && c && c !== '-').map(([n, h, c]) => [n, { h, c }]));
const alignment = rows(join(work, 'ALIGNMENT.md')).filter(([i, pr, h, , cs]) => /^[1-9]\d{0,6}$/.test(i ?? '') && /^[1-9]\d{0,6}$/.test(pr ?? '')
  && /^[0-9a-f]{12}$/.test(h ?? '') && cs && cs !== '-').flatMap(([i, pr, h, , cs, checked]) => {
  const file = join(work, 'issues', i, `alignment-${h}.md`), a = parseAlignment(read(file) ?? '', file);
  if (a.issue !== +i || a.ac_hash !== h) return [];
  const ids = cs.split(',').map((x) => x.trim());
  return a.conflicts.filter((c) => c.pr === +pr && ids.includes(c.id) && said(c.conflict, 300)).map((c) => ({ id: c.id, issue: +i, pr: +pr,
    criterion: /^(?:AC|IN)-\d{1,3}$/.test(c.ac ?? '') ? c.ac : null, text: said(c.conflict, 300), utc: utcOr(checked),
    build: qaBuild.get(i)?.h === h ? qaBuild.get(i).c : null }));
}).sort((a, b) => String(b.utc).localeCompare(String(a.utc)) || a.issue - b.issue || a.pr - b.pr).slice(0, 200);
// The run that opened a maintenance proposal: a run of its build within 12 hours of its opened_utc, one that
// ran its test first, the nearest in time; else one that ran its test then. null when none is kept.
for (const m of maintenance) {
  const t = epoch(m.opened_utc), k = refKey(m.test);
  const runsTest = (r) => !!k && (r.entries ?? []).some((e) => e.key === k || String(e.key).startsWith(`${k}/`));
  const fit = (r) => (r.build === m.build ? 2 : 0) + (runsTest(r) ? 1 : 0);
  const near = t == null ? [] : runs.filter((r) => epoch(r.utc) != null && Math.abs(epoch(r.utc) - t) <= 12 * 3600 && fit(r) > 0)
    .sort((x, y) => fit(y) - fit(x) || Math.abs(epoch(x.utc) - t) - Math.abs(epoch(y.utc) - t));
  m.run = near[0]?.id ?? null;
}
// A scenario's words come from anybody in a bound conversation: a text that holds a credential value or a
// token is left out here, one by one, so it never refuses the whole page below — its words as received, and
// the quote of each criterion whose only source is its request. A scan that cannot run leaves every one out.
const reqQuotes = items.filter((i) => i.origin?.kind === 'scenario' && i.from?.kind === 'request' && i.quote);
const scanned = [...Object.keys(specTexts).map((r) => ({ name: r, text: specTexts[r], drop: () => { delete specTexts[r]; } })),
  ...reqQuotes.map((i) => ({ name: `${i.origin.ref} ${i.id}`, text: i.quote, drop: () => { i.quote = null; } }))];
if (scanned.length) {
  const dir = mkdtempSync(join(tmpdir(), 'quality-inspector-spec-'));
  let bad = scanned;
  try {
    scanned.forEach((x, k) => writeFileSync(join(dir, `${k}.txt`), x.text));
    const r = JSON.parse(execFileSync(process.execPath, [join(HERE, 'lib', 'secrets.mjs'), 'scan-all', join(work, 'env', 'credentials.env'), dir],
      { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
    if (Array.isArray(r.files)) bad = r.files.map((f) => scanned[+String(f).replace(/^.*[\\/]/, '').replace(/\.txt$/, '')]).filter(Boolean);
  } catch { /* the scan did not run: every text stays out */ } finally { rmSync(dir, { recursive: true, force: true }); }
  for (const x of bad) x.drop();
  if (bad.length) notes.push(`${bad.length} scenario text(s) left out (${bad.map((x) => x.name).join(', ')}): a credential value or a token in it, or the scan did not run`);
}
const data = {
  schema: 'qi-catalog/v1',
  agent: { display_name: cfg('display_name') || 'Quality Inspector', version: (read(join(HERE, '..', 'VERSION')) ?? '').trim() || null },
  product, target: target || null,
  issue_url: target ? `https://${host}/${target.split('/').slice(-2).join('/')}/issues/{n}` : null,
  // A build's commit as a link for people (the agent never opens it: docs/black-box.md).
  commit_url: target ? `https://${host}/${target.split('/').slice(-2).join('/')}/commit/{sha}` : null,
  builds, collections, features, knowledge, maintenance, preparation, blockers, items, suites, spec_texts: specTexts, pages, uncovered_nav: uncoveredNav, nights, runs,
  modules, design, findings, activity, areas, found, drafts, problem_ids: problemIdsNow, problems, problems_dismissed: problemsDismissed, problems_history: problemsHistory, alignment,
  // The labels a new issue gets: found_label always, fix_label (the software architect's) on request.
  issue_labels: { found: cfg('found_label') || 'qa:found', fix: cfg('fix_label') || null },
  interactive: modules?.global?.dashboard_interactive?.value === 'enabled', images,
};
const hash = createHash('sha256').update(JSON.stringify(data)).digest('hex').slice(0, 12);
data.generated_utc = new Date().toISOString().replace(/\.\d+Z$/, 'Z');

const template = read(join(HERE, 'catalog', 'viewer.html'));
if (!template || !template.includes('__QI_CATALOG_DATA__')) { console.error('catalog: scripts/catalog/viewer.html missing or without its data token'); process.exit(1); }
const livePage = read(join(HERE, 'dashboard', 'page.html'));
if (!livePage) { console.error('catalog: scripts/dashboard/page.html missing'); process.exit(1); }
// The page may be shared: a credential value of work/env/credentials.env or a token in its data
// (the images aside — base64 would match short values by chance) refuses the page, as the backup
// refuses the snapshot. A scan that cannot run refuses too; the last page stays as it was.
const scanDir = mkdtempSync(join(tmpdir(), 'quality-inspector-catalog-'));
let leak = true;
try {
  writeFileSync(join(scanDir, 'data.json'), JSON.stringify({ ...data, code: codes, images: {} }));
  const r = JSON.parse(execFileSync(process.execPath, [join(HERE, 'lib', 'secrets.mjs'), 'scan-all', join(work, 'env', 'credentials.env'), scanDir],
    { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
  leak = !Array.isArray(r.files) || r.files.length > 0;
} catch { /* the scan did not run: refused */ } finally { rmSync(scanDir, { recursive: true, force: true }); }
if (leak) {
  console.log(JSON.stringify({ refused: 'a credential value or a token in the page data, or the scan did not run', notes, hash, changed: false }));
  process.exit(1);
}
mkdirSync(outDir, { recursive: true });
const html = template.replace('__QI_CATALOG_DATA__', () => JSON.stringify(data).replace(/</g, '\\u003c'));
writeFileSync(join(outDir, 'index.html.tmp'), html); renameSync(join(outDir, 'index.html.tmp'), join(outDir, 'index.html'));
// The interactive dashboard: data.json, which the server serves (the same data, every picture by
// reference), and live.html, the page with no data (the new page), published once and again only when the page
// itself changes (`page_hash`, compared with work/catalog/page.hash after a publish).
const liveData = JSON.stringify({ ...data, ...live, images: refs, videos: videoRefs, hash }, strip);
writeFileSync(join(outDir, 'data.json.tmp'), liveData); renameSync(join(outDir, 'data.json.tmp'), join(outDir, 'data.json'));
writeFileSync(`${RUN_IDS}.tmp`, JSON.stringify(runIds)); renameSync(`${RUN_IDS}.tmp`, RUN_IDS);
// live.html is the new page (scripts/dashboard/page.html, docs/dashboard-page.md): it asks the server
// for everything it shows. index.html stays the old page with its data, for a static dashboard and
// for the time the server does not answer: the new page cannot work without the server.
const liveHtml = livePage;
writeFileSync(join(outDir, 'live.html.tmp'), liveHtml); renameSync(join(outDir, 'live.html.tmp'), join(outDir, 'live.html'));
const pageHash = createHash('sha256').update(liveHtml).digest('hex').slice(0, 12);
const pagePublished = (read(join(outDir, 'page.hash')) ?? '').trim();
const published = (read(join(outDir, 'published.hash')) ?? '').trim();
console.log(JSON.stringify({ html: join(outDir, 'index.html'), bytes: Buffer.byteLength(html), items: items.length,
  images: Object.keys(images).length, dropped_images: dropped, sharp_images: sharpN, sharp_dropped: sharpDropped,
  reports: runs.filter((r) => r.rep).length, report_shots: [...repIds.values()].filter(Boolean).length, report_shots_dropped: repDropped, thumbnails, notes, hash, changed: hash !== published,
  data: join(outDir, 'data.json'), live: join(outDir, 'live.html'), page_hash: pageHash, page_changed: pageHash !== pagePublished }));
