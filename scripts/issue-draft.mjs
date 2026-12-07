#!/usr/bin/env node
// issue-draft.mjs — the draft of a found issue (skills/create-issue): one or more product defects the
// agent saw — a failed test of a criterion, an intent test or an exploration, a design finding, a validation case,
// a stress check — written up for the people who fix them, each in three parts (docs/reporting.md → The agent's
// analysis): Evidence — the check and its source, the facts of the runs taken mechanically (expected and what was
// there, the message of the check, the step and page that failed, the screenshots, the baseline's result, the
// confirmation runs, first seen, the last pass), then the agent's own story and the steps to reproduce;
// Assessment — cause, certainty, why, pre-existing, suspects, where it started; Recommended fix — the fix, its
// owner, the next step. Then a "Done when" an issue run can test, and how to ask for that test. Reads work/ and,
// through scripts/github.sh (GET only), the target's issues and pull requests' text; writes work/found/<slug>/
// only. Never posts anything.
//
//   node issue-draft.mjs <ref>[, <ref>…] [--fix] [--again]
//     <ref>: `#42 AC-2`, `#42 EX-1`, `S-7 AC-1`, `P-sign-in AC-1`, `D-12`, `VAL-3`, `PROP-4`, `STRESS-API-2`
//     -> {"dir", "drafted", "refs", "build", "title", "labels", "images", "video", "missing", "refused", "already", "research", "notes"}
//     A test's ref whose cause is not the product (docs/reporting.md → Cause of a failure: its newest judged bad
//     result's `cause`, else its analysis problem's, else failed, regression and observation are the product) —
//     test, environment or not known — is no found issue: `refused` [{ref, verdict, cause}] and a note, the ref
//     left out; none left: exit 3. No flag overrides it. A module's finding is a check of the product.
//     The research runs first (below); a decision of duplicate, in_progress, deliberate or not_reproduced
//     writes no draft (`drafted: false`, `dir: null`) unless --again — the operator's word after they saw it.
//     A draft that waits for the same problems (the same directory, or a draft of the same refs, not discarded)
//     then gets this research in its draft.json (`research_updated`: their ids): create-issue refuses it, and the
//     dashboard shows the new decision. A decision of unsearched writes the draft; create-issue refuses it
//     without --again.
//   node issue-draft.mjs --research <ref>[, <ref>…]
//     -> {"refs", "missing", "refused", "already", "research", "notes"} — the research alone; writes nothing
//   node issue-draft.mjs --discard <slug>
//     -> {"dir", "discarded_utc"} — a person's "discard issue draft <slug>": the draft stays in
//        work/found/<slug>/ but leaves the dashboard (draft.json gets `discarded_utc`); exit 2 = no such draft
//
// The draft: title.txt (one line), body.md (Markdown with the hidden marker
// `<!-- <marker_prefix>-found refs="<ref>; <ref>" build=<b> -->` and the literal EVIDENCE_LINK where the
// evidence page's link goes), draft.json ({refs, build, labels, title, utc, problems, research}; a problem's `what` and
// `runs` are its facts, `story`, `assessment` and `fix` the agent's analysis, or defaults), and evidence/ — an
// index.html with media/ beside it; report-media.mjs makes the one file that is published. Several refs are one
// issue: one section per problem, one "Done when" for all. A ref the work/ state does not know is
// named in `missing` and left out (exit 2 when none is left); one already in work/FOUND.md is named
// in `already`. What it copies is data the agent judged — an issue's criteria, a test's steps, the
// product's screens, an entry's `expected`, `wrong`, `error_at_check` and mark, its analysis problem (`what`,
// `where`, `why`, `certainty`, `pre_existing`, `suspects`, `first_seen`, `fix`, `owner`, `next`) — never a verdict's
// notes, a triage explanation, LESSONS.md or work/env/. An older file without these fields reads as before.
//
// The research (skills/create-issue → Research), like a developer's before a change: draft.json `research` =
// {utc, searched, truncated, words, duplicates: [{number, title, state, state_reason, url, why}], related: [same],
//  in_progress: [{kind: pr|assignee, number, state, url, who}], deliberate: [{kind: knowledge|issue|maintenance,
//  ref, text}], map_changes: [{page, change}], repro: {runs, failed, baseline} | null, decision, reason}:
// - the target's issues, open and closed (github.sh issues-all), against the problems' words and the agent's own
//   found-marker (lib/issue-match.mjs): duplicates and related issues; the issue a criterion comes from is related;
// - the pull requests' text (github.sh prs): an open one that closes the source issue or a duplicate, or whose
//   text matches strongly, and the assignees of an open duplicate — work in progress;
// - work/KNOWLEDGE.md: a test that checks a rule a newer requirement superseded (lib/knowledge.mjs → status);
//   work/MAINTENANCE.md: an open rework, predicted, outdated or intervention proposal of the test; a duplicate
//   closed as not planned — a deliberate behaviour;
// - the UI-map diff (ui-diff.mjs) between the build where the test passed last and the bad build, on the pages
//   the test opens, when both maps are in work/inventory/;
// - the runs by hand of the test after its bad result (work/reruns/, "run <ref>", rerun.mjs): `repro` — how many
//   passed or failed, and the result on the baseline build; null when there are none.
// The decision: lib/issue-match.mjs → decide. `searched`: the number of issues read, null when they were not
// readable; `truncated`: true when a listing stopped after its page limit (github.sh issues-all, prs). The issues
// or the pull requests not read, or not all of them: the decision is unsearched (when no decision before it holds),
// and a note. body.md gets the section "Before this issue was written": links and counts only, and what was not read.

import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { basename, dirname, extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { decide, matchIssues, scoreOf, STRONG, wordsOf } from './lib/issue-match.mjs';
import { load as loadKnowledge, status as knowledgeStatus } from './lib/knowledge.mjs';
import { pageRe } from './lib/match.mjs';
import { VIEWER_CSS, VIEWER_HTML } from './lib/media-viewer.mjs';
import { AGENT_RGB, agentBoxes, drawMarks, splitMark } from './lib/shot-mark.mjs';
import { escHtml as esc, mtime, read, readJson, tableRows } from './lib/util.mjs';

const work = process.env.WORK_DIR ?? join(process.env.HOME ?? '/home/agent', 'work');
const runsRoot = process.env.QI_RUNS_ROOT ?? join(work, 'suite', '.e2e', 'runs');
const MAX_REFS = 20;
const MAX_SHOTS = 6; // per problem: the criterion's still, the failure, the last steps
const VIDEO_MAX = 40 * 1024 * 1024;

const ls = (p) => { try { return readdirSync(p).sort(); } catch { return []; } };
const size = (p) => { try { return statSync(p).size; } catch { return 0; } };
const slug = (s) => String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60);
const iso = (ms) => new Date(ms).toISOString().replace(/\.\d+Z$/, 'Z');
const one = (s, n = 300) => String(s ?? '').replace(/\s+/g, ' ').trim().slice(0, n);
const rows = (p) => tableRows(read(p));
const cfg = (k) => {
  const m = (read(join(work, 'CONFIG.md')) ?? '').match(new RegExp(`^- ${k}:[ \\t]*(.*)$`, 'm'));
  return m ? m[1].replace(/\s+#.*$/, '').trim().replace(/^[`"']|[`"']$/g, '') : '';
};
const mdq = (s) => String(s ?? '').replace(/([\\`*_[\]<>|])/g, '\\$1'); // product text in Markdown: shown, never markup

// ------------------------------------------------------------------ discard
if (process.argv[2] === '--discard') {
  const id = process.argv[3] ?? '';
  const file = join(work, 'found', id, 'draft.json');
  const d = /^[a-z0-9][a-z0-9-]{0,59}$/.test(id) ? readJson(file) : null;
  if (!d || typeof d !== 'object') { console.error(`issue-draft.mjs: no draft ${id || '(none)'} in work/found/`); process.exit(2); }
  d.discarded_utc = iso(Date.now());
  writeFileSync(`${file}.tmp`, `${JSON.stringify(d, null, 2)}\n`); renameSync(`${file}.tmp`, file);
  console.log(JSON.stringify({ dir: join(work, 'found', id), discarded_utc: d.discarded_utc }));
  process.exit(0);
}

// ------------------------------------------------------------------ arguments
const args = process.argv.slice(2);
const fix = args.includes('--fix');
const again = args.includes('--again');
const researchOnly = args.includes('--research');
const REF_RE = /^(#\d{1,7} (?:AC|IN|EX)-\d{1,3}|S-\d{1,6} AC-\d{1,3}|P-[a-z0-9][a-z0-9-]{0,40} AC-\d{1,3}|D-\d{1,6}|VAL-\d{1,6}|PROP-\d{1,4}|STRESS-[A-Z]{1,20}-\d{1,3})$/;
const refs = [...new Set(args.filter((a) => !['--fix', '--again', '--research'].includes(a)).join(' ').split(',').map((s) => s.trim().replace(/\s+/g, ' ')).filter(Boolean))];
if (!refs.length || refs.length > MAX_REFS || refs.some((r) => !REF_RE.test(r))) {
  console.error(`usage: issue-draft.mjs [--research] <ref>[, <ref>…] [--fix] [--again] — 1 to ${MAX_REFS} refs: #42 AC-2, #42 EX-1, S-7 AC-1, P-<slug> AC-1, D-12, VAL-3, PROP-4, STRESS-API-2`);
  process.exit(2);
}
const notes = [];

// ------------------------------------------------------------------ shared readers
const VERDICT = {
  failed: 'the check failed', regression: 'a regression: the test passed before and fails now', 'needs-review': 'the nightly test failed, and a person must examine it',
  flaky: 'the test passes and fails on the same build', observation: 'the exploration found a possible problem', blocked: 'the test did not get to its check',
  inconclusive: 'inconclusive', partial: 'partial', verified: 'verified', passed: 'passed', unchanged: 'unchanged', healed: 'repaired after a UI change', reworked: 'steps rewritten after a product change',
};
const BAD = new Set(['failed', 'regression', 'needs-review', 'flaky', 'observation', 'blocked']);
const OK = new Set(['verified', 'passed', 'unchanged', 'relearned', 'healed', 'reworked', 'observed-ok']);

function parseCriteria(text, id) {
  if (!text) return null;
  const title = (text.match(/^# (?:#\d+|S-\d+|P-[a-z0-9][a-z0-9-]*) — (.*?)(?:\s{2,}\S+:.*)?$/m) ?? [])[1] ?? null;
  for (const sec of text.split(/^## /m).slice(1)) {
    const head = sec.split('\n')[0];
    if ((head.match(/^((?:AC|IN|EX)-\d+)/) ?? [])[1] !== id) continue;
    const line = (k) => ((sec.match(new RegExp(`^${k}[: ]\\s*(.*)$`, 'm')) ?? [])[1] ?? null);
    return { title, name: (head.match(/ — (.*)$/) ?? [])[1] ?? null, given: line('Given'), when: line('When'),
      then: line('Then') ?? line('Expected'), quote: line('quote'), surface: line('surface'), from: (head.match(/\(from (AC-\d+)/) ?? [])[1] ?? null };
  }
  return { title };
}

// One test's steps and session from its file, the way catalog.mjs reads them.
const STEP = /\b(app\.open|agent\.act|agent\.assert|app\.screenshot)\(\s*(['"`])((?:\\.|(?!\2)[\s\S])*?)\2/g;
const unjs = (s) => s.replace(/\$\{\s*(\w+)\s*\}/g, '{$1}').replace(/\\(.)/g, '$1');
function testSteps(src, id) {
  if (!src) return null;
  const starts = [...src.matchAll(/^\s*test\(\s*/gm)].map((m) => m.index);
  for (let i = 0; i < starts.length; i++) {
    const body = src.slice(starts[i], starts[i + 1] ?? src.length);
    const title = (body.match(/^\s*test\(\s*(['"`])((?:\\.|(?!\1)[\s\S])*?)\1/) ?? [])[2] ?? '';
    if (!new RegExp(`\\b${id}\\b`).test(title)) continue;
    const steps = [];
    for (const m of body.matchAll(STEP)) steps.push({ kind: m[1], text: one(unjs(m[3]), 240), at: m.index });
    const block = body.match(new RegExp(String.raw`//\s*${id} begin([\s\S]*?)//\s*${id} end`))?.[1] ?? '';
    for (const m of block.matchAll(/expect\(([\s\S]*?)\)\s*\.\s*(not\.)?(to\w+)\(([^;]*?)\)\s*;/g)) {
      steps.push({ kind: 'expect', text: one(`${m[1]} ${m[2] ?? ''}${m[3]}(${m[4]})`, 240), at: body.indexOf(m[0]) });
    }
    steps.sort((a, b) => a.at - b.at);
    return { session: (body.match(/session:\s*['"]([\w-]+)['"]/) ?? [])[1] ?? 'owner', steps };
  }
  return null;
}

// The evidence of one test in one run: the error, the screenshots by their step, the video.
// The newest bad result's still carries its mark (scripts/lib/shot-mark.mjs): the test's own,
// else the verdicts entry's agent mark (`agentMark`) on the `<id>:` still or the shot it names.
// The framed copy of a PNG still in s.mark.png; false (and s unmarked) when nothing was drawn.
function frame(s, boxes, rgb) {
  if (extname(s.path).toLowerCase() !== '.png') return false;
  let out = null;
  try { out = drawMarks(readFileSync(s.path), boxes, rgb); } catch { out = null; }
  if (!out) return false;
  s.mark = { png: out.png };
  return true;
}
function runEvidence(label, tags, id = null, agentMark = null) {
  const dir = join(runsRoot, label);
  const report = readJson(join(dir, 'report.json'));
  if (!report) return null;
  const roots = [join(dir, 'artifacts'), join(dir, 'results'), dir];
  const at = (rel) => roots.map((r) => join(r, rel)).find(existsSync) ?? null;
  const res = (report.run?.results ?? []).find((r) => tags.every((t) => (r.tags ?? []).includes(t)));
  const att = res?.attempts?.at(-1);
  if (!att) return null;
  const arts = att.artifacts ?? [];
  const byId = new Map(arts.map((a) => [a.id, a]));
  const shots = [];
  (att.steps ?? []).forEach((s, i) => (s.artifacts ?? []).map((x) => byId.get(x)).filter((a) => a?.kind === 'screenshot' && a.path)
    .forEach((a) => {
      const m = s.api === 'app.screenshot' ? splitMark(s.label) : { label: s.label, boxes: [] };
      shots.push({ caption: s.api === 'app.screenshot' ? one(m.label, 120) : `after step ${i + 1}: ${s.api} ${one(s.label, 100)}`, path: at(a.path), still: s.api === 'app.screenshot', failed: s.status === 'failed', boxes: m.boxes });
    }));
  arts.filter((a) => a.kind === 'screenshot' && a.path && a.producer?.kind !== 'step').forEach((a) => shots.push({ caption: 'the screen at the failure', path: at(a.path), failed: true }));
  const video = arts.find((a) => a.kind === 'video' && a.path);
  // The criterion's still, the failing moments, then the last steps — at most MAX_SHOTS.
  const ok = shots.filter((s) => s.path);
  // A still is marked, and its caption names the frame, only when the frame was drawn: a box off
  // the screenshot or a PNG the decoder cannot read leaves it plain, and the agent's mark is tried.
  for (const s of ok) if (s.boxes?.length && frame(s, s.boxes)) s.caption = `${s.caption} — the red frame shows what the check found`;
  const boxes = agentBoxes(agentMark);
  if (boxes.length && agentMark?.side !== 'baseline' && !ok.some((s) => s.mark)) {
    const want = typeof agentMark.shot === 'string' && agentMark.shot ? agentMark.shot : `${id}:`;
    const s = ok.find((x) => x.still && x.caption.startsWith(want));
    const saw = one(agentMark.saw, 200);
    if (s && frame(s, boxes, AGENT_RGB)) s.caption = `${s.caption} — the orange frame is the agent's mark${saw ? `: ${saw}` : ''}`;
  }
  const pick = [...ok.filter((s) => s.mark), ...ok.filter((s) => s.still), ...ok.filter((s) => s.failed), ...ok.slice(-3)];
  const steps = att.steps ?? [];
  const fi = steps.findIndex((s) => s.status === 'failed');
  return {
    status: res.status, error: att.error ? one(`${att.error.message ?? ''}`, 600) : null,
    failedStep: fi >= 0 ? steps[fi] : null, page: fi >= 0 ? steps.slice(0, fi).filter((s) => s.api === 'app.open').at(-1)?.label ?? null : null,
    shots: [...new Set(pick)].slice(0, MAX_SHOTS), video: video ? at(video.path) : null,
  };
}

// The results of one test in one run (several with --repeat-each), without their media.
const runResults = (label, tags) => (typeof label === 'string' && /^[A-Za-z0-9._+-]{1,120}$/.test(label)
  ? (readJson(join(runsRoot, label, 'report.json'))?.run?.results ?? []).filter((r) => tags.every((t) => (r.tags ?? []).includes(t))) : []);
const STATUS = { passed: 'passed', failed: 'failed', timedOut: 'stopped at its time limit', interrupted: 'was interrupted' };
// The confirmation re-runs on a build (docs/triage.md → Order of work, step 1: confirm-<build>[-…]): how many failed.
function confirmed(build, tags) {
  if (!build) return null;
  let runs = 0; let failed = 0;
  for (const l of ls(runsRoot).filter((x) => x === `confirm-${build}` || x.startsWith(`confirm-${build}-`))) {
    for (const r of runResults(l, tags).filter((x) => x.status !== 'skipped')) { runs++; if (r.status !== 'passed') failed++; }
  }
  return runs ? { runs, failed } : null;
}
// The agent's reading of the problem (docs/reporting.md → The agent's analysis): the analysis problem whose
// `about` names the ref; its `next` is the problem's own, else the file's when the file has this one problem.
// Older files without `owner`, `suspects` or `first_seen` read as before.
function analysisFor(v, ref) {
  const all = (Array.isArray(v?.analysis?.problems) ? v.analysis.problems : []).filter((p) => p && typeof p === 'object');
  const p = all.find((x) => Array.isArray(x.about) && x.about.includes(ref));
  return p ? { ...p, next: p.next ?? (all.length === 1 ? v.analysis.next : null) } : null;
}
// Why a result is not a pass (docs/reporting.md → Cause of a failure): the entry's own cause, else its analysis
// problem's, else what the verdict claims — failed, regression and an exploration's observation a product defect.
const CAUSES = ['product', 'test', 'environment'];
const CAUSE_DEFAULT = { failed: 'product', regression: 'product', observation: 'product', 'needs-review': 'test' };
const causeOf = (r) => (!r ? null : CAUSES.includes(r.entry?.cause) ? r.entry.cause : CAUSES.includes(r.ap?.cause) ? r.ap.cause : CAUSE_DEFAULT[r.value] ?? null);
const OWNERS = { product: 'the product team', operator: 'the operator of Quality Inspector', profile: 'the owner of the product profile', agent: 'Quality Inspector, in its next run' };
const CERTAIN = { high: 'high. The evidence shows it directly.', medium: 'medium. It agrees with the evidence, but another reason is possible.', low: 'low. It is a hypothesis to examine.' };
const BUILD_RE = /^[A-Za-z0-9._+-]{1,80}$/;
const UTC_RE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/;
const said = (x, n = 400) => (typeof x === 'string' && x.trim() ? mdq(one(x, n)) : null); // the agent's own words, shown as text
// The assessment and the fix of a test's problem, from its analysis problem (none in an older file).
function assessOf(ap, cause, rb) {
  const suspects = (Array.isArray(ap?.suspects) ? ap.suspects : []).filter((x) => x && /^(#\d{1,7}|PR #\d{1,7})$/.test(x.ref ?? '')).slice(0, 8)
    .map((x) => ({ ref: x.ref, why: said(x.why, 200) }));
  const between = rb && BUILD_RE.test(rb.from ?? '') && BUILD_RE.test(rb.to ?? '')
    ? { from: rb.from, to: rb.to, builds_between: Number.isInteger(rb.builds_between) ? rb.builds_between : null } : null;
  const owner = Object.hasOwn(OWNERS, ap?.owner) ? ap.owner : 'product';
  return {
    assessment: { cause, certainty: Object.hasOwn(CERTAIN, ap?.certainty) ? ap.certainty : null, why: said(ap?.why), pre_existing: ap?.pre_existing === true, suspects, regressed_between: between },
    fix: { fix: said(ap?.fix), owner, next: said(ap?.next) },
  };
}

// ------------------------------------------------------------------ problems
const qa =new Map(rows(join(work, 'QA.md')).map(([n, h]) => [n, h]));
const scenRows = new Map(rows(join(work, 'SCENARIOS.md')).map(([id, , , , h]) => [id, h]));
const found = rows(join(work, 'FOUND.md')).map(([ref, issue, url]) => ({ ref, issue, url }));

function testProblem(ref) {
  const [, owner, id] = ref.match(/^(\S+) ((?:AC|IN|EX)-\d+)$/);
  const isIssue = owner.startsWith('#');
  const num = owner.slice(1);
  const okey = isIssue ? `issue-${num}` : owner.startsWith('P-') ? `profile-${owner.slice(2)}` : `scenario-${owner.slice(2)}`;
  const dir = isIssue ? join(work, 'issues', num) : join(work, 'scenarios', owner);
  const ex = id.startsWith('EX');
  const hash = isIssue ? qa.get(num) : scenRows.get(owner);
  const critFile = (pre) => (hash && existsSync(join(dir, `${pre}-${hash}.md`)) ? join(dir, `${pre}-${hash}.md`)
    : ls(dir).filter((f) => f.startsWith(`${pre}-`) && f.endsWith('.md')).map((f) => join(dir, f)).sort((a, b) => mtime(a) - mtime(b)).at(-1));
  // An intent test's frozen lines live in intent-<ac_hash>.md (docs/intent.md).
  const crit = parseCriteria(read(critFile(ex ? 'explorations' : id.startsWith('IN') ? 'intent' : 'criteria')), id) ?? {};
  const originTitle = parseCriteria(read(critFile('criteria')), 'AC-1')?.title ?? crit.title ?? null;

  // Every result of this test: issue and scenario runs, nights, runs by hand — the newest bad one.
  const results = [];
  for (const f of ls(dir).filter((x) => /^verdicts-.*\.json$/.test(x))) {
    const v = readJson(join(dir, f)); if (!v) continue;
    const e = [...(v.acs ?? []), ...(v.intents ?? []), ...(v.explorations ?? [])].find((x) => x?.id === id);
    if (e?.verdict) results.push({ value: e.verdict, build: v.candidate ?? v.build ?? null, baseline: v.baseline ?? null, baselineRun: ex ? null : v.baseline_run ?? null,
      utc: v.generated_utc ?? iso(mtime(join(dir, f))), label: ex ? v.explorations_run : v.candidate_run, run: isIssue ? 'issue run' : 'scenario run', title: v.title, mark: e.mark ?? null,
      entry: e, ap: analysisFor(v, ref) });
  }
  for (const c of ls(join(work, 'regression'))) {
    const v = readJson(join(work, 'regression', c, 'verdicts.json')); if (!v) continue;
    const e = (v.acs ?? v.entries ?? []).find((x) => x?.id === id && (isIssue ? String(x.issue) === num : x.scenario === owner));
    if (e?.verdict) results.push({ value: e.verdict, build: c, utc: v.generated_utc ?? iso(mtime(join(work, 'regression', c, 'verdicts.json'))), label: `regression-${c}`, run: 'nightly regression', mark: e.mark ?? null,
      entry: e, ap: analysisFor(v, ref) });
  }
  for (const f of ls(join(work, 'reruns', okey)).filter((x) => x.endsWith('.json'))) {
    const v = readJson(join(work, 'reruns', okey, f)); const e = v?.results?.[id];
    if (e?.status) results.push({ value: e.status, build: v.build ?? null, utc: v.utc ?? iso(mtime(join(work, 'reruns', okey, f))), label: v.label, run: 'manual run' });
  }
  results.sort((a, b) => String(a.utc).localeCompare(String(b.utc)));
  if (!results.length && !crit.then) return null;
  const bad = results.filter((r) => BAD.has(r.value)).at(-1) ?? results.at(-1) ?? null;
  const lastOk = bad ? results.filter((r) => OK.has(r.value) && String(r.utc) < String(bad.utc)).at(-1) ?? null : null;
  const ev = bad?.label ? runEvidence(bad.label, [ex ? `${okey}-ex` : okey, id.toLowerCase()], id, bad.mark) : null;
  if (bad?.label && !ev) notes.push(`${ref}: no evidence in run ${bad.label} (its report.json or the test's result is gone)`);
  const file = `tests/${okey}.e2e.ts`;
  const t = testSteps(read(join(work, 'suite', file)), id);

  const repro = [];
  if (t) {
    repro.push(`Sign in to the product as a user with the \`${t.session}\` role.`);
    for (const s of t.steps) {
      if (s.kind === 'app.open') repro.push(`Open \`${s.text}\`.`);
      else if (s.kind === 'agent.act') repro.push(mdq(s.text.charAt(0).toUpperCase() + s.text.slice(1)));
      else if (s.kind === 'agent.assert') repro.push(`Check: ${mdq(s.text)}`);
      else if (s.kind === 'expect') repro.push(`The test expects: \`${s.text.replace(/`/g, "'")}\``);
    }
  } else if (crit.given || crit.when) {
    if (crit.given) repro.push(`Set up: ${mdq(crit.given)}`);
    if (crit.when) repro.push(mdq(crit.when));
  }
  // The evidence: the facts of the runs first, mechanically; the agent's own story of what it saw after them.
  const tags = [ex ? `${okey}-ex` : okey, id.toLowerCase()];
  const judged = results.filter((r) => r.entry && BAD.has(r.value)).at(-1) ?? null; // the newest bad result the agent judged
  const e = judged?.entry ?? {}; const ap = judged?.ap ?? null;
  const cause = causeOf(judged);
  const code = (x, n) => `\`${one(x, n).replace(/`/g, "'")}\``;
  const facts = [`On build \`${bad?.build ?? '?'}\` (${bad?.run ?? 'no run yet'}${bad?.utc ? `, ${String(bad.utc).slice(0, 10)}` : ''}), ${ref}${crit.name ? ` — ${mdq(crit.name)}` : ''}: ${VERDICT[bad?.value] ?? bad?.value ?? 'no result yet'}.`];
  if (said(e.expected)) facts.push(`Expected: ${said(e.expected)}`);
  if (said(e.wrong) ?? said(e.mark?.saw)) facts.push(`What was there: ${said(e.wrong) ?? said(e.mark?.saw)}`);
  if (ev?.error) facts.push(`The message of the check: ${code(ev.error, 600)}`);
  if (said(e.error_at_check)) facts.push(`The error on the screen at the check: “${said(e.error_at_check)}”`);
  if (ev?.failedStep) facts.push(`The step that failed: ${code(`${ev.failedStep.api} ${ev.failedStep.label ?? ''}`, 160)}${ev.page ? ` on the page ${code(ev.page, 160)}` : ''}.`);
  if (said(ap?.where)) facts.push(`Where: ${said(ap.where, 200)}.`);
  const seenAt = facts.length; // the facts of the bad run; the screenshots follow them, then the other runs
  if (judged && !ex && judged.run !== 'nightly regression') {
    const b = judged.baselineRun ? runResults(judged.baselineRun, tags).at(-1) ?? null : null;
    const stop = typeof e.baseline_blocked_reason === 'string' && /^[a-z]{1,20}$/.test(e.baseline_blocked_reason) ? ` It stopped before its check (\`${e.baseline_blocked_reason}\`).` : '';
    facts.push(!judged.baseline ? 'No baseline build ran.' : b ? `On the baseline build \`${judged.baseline}\`, the test ${STATUS[b.status] ?? `ended with the status "${one(b.status, 20)}"`}.${stop}`
      : `The baseline build was \`${judged.baseline}\`. Its result of this test is not known.${stop}`);
  }
  for (const b of [...new Set([bad?.build, judged?.build].filter(Boolean))]) {
    const c = confirmed(b, tags);
    if (c) facts.push(`Confirmation runs on build \`${b}\`: ${c.failed} of ${c.runs} failed.`);
  }
  const fs = ap?.first_seen;
  const firstBad = results.find((r) => BAD.has(r.value) && (!lastOk || String(r.utc) > String(lastOk.utc))) ?? null;
  if (fs && BUILD_RE.test(fs.build ?? '')) facts.push(`First seen: build \`${fs.build}\`${UTC_RE.test(fs.utc ?? '') ? `, ${fs.utc}` : ''}.`);
  else if (firstBad && firstBad !== bad) facts.push(`First seen: build \`${firstBad.build ?? '?'}\`, ${firstBad.utc} (${firstBad.run}).`);
  if (lastOk) facts.push(`The test passed last on build \`${lastOk.build}\` (${lastOk.run}, ${String(lastOk.utc).slice(0, 10)}).`);
  return {
    ref, kind: ex ? 'exploration' : 'criterion', build: bad?.build ?? null, utc: bad?.utc ?? null, verdict: bad?.value ?? null, cause,
    title: one(crit.name ?? crit.then ?? `${ref} fails`, 120),
    what: facts.slice(0, seenAt), runs: facts.slice(seenAt), story: said(ap?.what, 600),
    expected: { source: isIssue ? `#${num}${originTitle ? ` (${mdq(originTitle)})` : ''}, ${ex ? `exploration ${id}${crit.from ? ` of ${crit.from}` : ''}` : id.startsWith('IN') ? `intent test ${id} (the purpose the issue states)` : `acceptance criterion ${id}`}`
      : `the scenario ${owner}${originTitle ? ` (${mdq(originTitle)})` : ''}, criterion ${id}`,
      quote: isIssue && crit.quote ? mdq(one(crit.quote, 400)) : null, given: crit.given, when: crit.when, then: crit.then },
    done: crit.then ? { given: crit.given, when: crit.when, then: crit.then } : null,
    repro, ...assessOf(ap, cause, e.regressed_between),
    meta: [`test \`${file}\``, bad?.label ? `run \`${bad.label}\`` : null, existsSync(join(dir, 'artifact.id')) ? 'the full report is the agent\'s private artifact of this issue run' : null].filter(Boolean),
    shots: (ev?.shots ?? []).map((s) => ({ path: s.path, caption: s.caption, mark: s.mark ?? null })), video: ev?.video ?? null,
    _t: { src: read(join(work, 'suite', file)), okBuild: lastOk?.build ?? null, badBuild: bad?.build ?? null, results,
      pages: (t?.steps ?? []).filter((s) => s.kind === 'app.open').map((s) => s.text), source: isIssue ? +num : null },
  };
}

// A module's finding is a check of the running product itself (docs/modules.md): its cause is the product.
const moduleAssess = (suspect = false) => ({ verdict: 'finding', cause: 'product', runs: [], story: null, ...assessOf(suspect ? { certainty: 'low' } : null, 'product', null) });

// What a design check expects of a screen (docs/ui-sweep.md → the checks and the review rubric).
const DESIGN_EXPECT = {
  'overflow-x': 'the page is not wider than the screen, and no element is wider than the screen',
  offscreen: 'every control is fully on the screen', 'broken-image': 'every image loads',
  'placeholder-text': 'no raw placeholder (`undefined`, `NaN`, `[object Object]`, `{{…}}`, an untranslated key) is shown',
  'no-name': 'every button, link and field has an accessible name', 'clipped-text': 'no text is cut off by its box without an ellipsis',
  overlap: 'controls do not cover each other', contrast: 'text meets the WCAG AA contrast ratio against its background',
  'tap-target': 'every control is at least 24 px in both directions on a phone screen', 'layout-shift': 'the layout does not move while the page loads (CLS ≤ 0.1)',
  'console-error': 'the page logs no error in the browser console', 'failed-request': 'no request of the page is answered with an error (≥ 400)',
  'review:alignment': 'elements meant to line up do line up', 'review:spacing': 'spacing between like elements is consistent',
  'review:typography': 'like texts use the same size, weight and font', 'review:layout': 'every region is laid out in full: nothing collapsed, stacked wrongly, cut off or empty',
  'review:truncation': 'a user can read the full text of each text that the user needs', 'review:legibility': 'text is readable on its background',
};
function designProblem(ref) {
  const f = (readJson(join(work, 'design', 'findings.json'))?.findings ?? []).find((x) => x?.id === ref);
  if (!f) return null;
  const category = rows(join(work, 'design', 'CATEGORIES.md')).find(([id]) => id === ref)?.[1] ?? null;
  const check = String(f.check ?? '');
  const expect = DESIGN_EXPECT[check] ?? (check.startsWith('a11y:') ? `the page passes the WCAG 2 A/AA rule \`${check.slice(5)}\`` : 'the screen shows no visible defect');
  const vp = f.viewport && f.viewport !== '-' ? String(f.viewport) : null;
  const abs = (p) => (!p ? null : p.startsWith('/') ? p : join(work, p));
  const shots = [{ path: abs(f.crop) ?? join(work, 'design', 'crops', `${ref}.jpg`), caption: `${ref}: the finding with a mark` }, { path: abs(f.shot), caption: `the full page${vp ? ` at ${vp}` : ''}` }]
    .filter((s) => s.path && existsSync(s.path));
  return {
    ref, kind: 'design', build: f.last_seen ?? null, utc: null,
    title: one(f.saw || `${check} on ${f.pattern}`, 120),
    what: [`On build \`${f.last_seen ?? '?'}\`, the page \`${f.pattern}\`${vp ? ` at ${vp}` : ''}: ${mdq(one(f.saw, 400)) || check}.`,
      `Check: \`${check}\`. Severity: ${f.severity ?? '?'}.${category ? ` Category: \`${category}\`.` : ''} First seen on build \`${f.first_seen ?? '?'}\`.${f.suspect ? ' The model was not sure. Examine the screenshot first.' : ''}`,
      f.target ? `The element: \`${one(f.target, 200).replace(/`/g, "'")}\`` : null].filter(Boolean),
    expected: { source: { sweep: 'the UI sweep\'s layout and accessibility checks', review: 'the design review rubric', noticed: 'noticed while testing' }[f.source] ?? 'the UI sweep', then: expect },
    done: { given: `the page \`${f.pattern}\`${vp ? ` in a ${vp} window` : ''}`, when: 'it is open', then: expect },
    repro: [`Open a page with the address pattern \`${f.pattern}\`${vp ? ` in a browser window of ${vp}` : ''}.`, f.target ? `Examine \`${one(f.target, 200).replace(/`/g, "'")}\`.` : 'Examine the area with the mark on the screenshot.'],
    meta: [`design finding ${ref}`], shots, video: null, ...moduleAssess(f.suspect === true),
  };
}

const VAL_EXPECT = {
  'refused-visibly': 'the form refuses the input visibly (with an error message or a mark on the field) and does not save it',
  'refused-or-intact': 'the form refuses the input visibly, or saves it exactly as the user typed it',
  'single-effect': 'when the user submits the form two times, it has an effect one time only', 'no-server-error': 'the server answers without a 5xx',
  'no-uncaught-error': 'the page throws no uncaught error', 'no-error-page': 'no error page is shown', 'value-intact': 'the form keeps an accepted value exactly as the user typed it',
};
function validationProblem(ref) {
  const dirs = ls(join(work, 'validation')).map((b) => join(work, 'validation', b)).filter((d) => existsSync(join(d, 'results.json')))
    .sort((a, b) => mtime(join(b, 'results.json')) - mtime(join(a, 'results.json')));
  for (const d of dirs) {
    const r = readJson(join(d, 'results.json')); const c = (r?.cases ?? []).find((x) => x?.id === ref);
    if (!c) continue;
    const p = (readJson(join(d, 'plan.json'))?.cases ?? []).find((x) => x?.id === ref) ?? {};
    const oracle = String(/^\[([a-z-]+)\]/.exec(c.message ?? '')?.[1] ?? c.oracle ?? '');
    const fill = Object.entries(p.fill ?? {}).map(([k, v]) => `\`${k}\` = \`${String(v).replace(/`/g, "'")}\``);
    return {
      ref, kind: 'validation', build: r.build ?? null, utc: r.generated_utc ?? null,
      title: one(`${c.form ?? 'form'}${c.field ? ` · ${c.field}` : ''}: ${c.kind} input ${c.result === 'finding' ? 'mishandled' : c.result}`, 120),
      what: [`On build \`${r.build ?? '?'}\`, the form \`${mdq(c.form)}\` on \`${c.page}\`${c.field ? `, field \`${mdq(c.field)}\`` : ''}, the input of type \`${c.kind}\` gives the result "${c.result}"${c.severity ? ` (${c.severity})` : ''}.`,
        c.message ? `The message of the check: \`${one(c.message, 400).replace(/`/g, "'")}\`` : null].filter(Boolean),
      expected: { source: `the validation oracle \`${oracle || c.oracle}\``, then: VAL_EXPECT[oracle] ?? VAL_EXPECT[c.oracle] ?? String(c.oracle ?? '') },
      done: { given: `the form \`${mdq(c.form)}\` on \`${c.page}\``, when: `a \`${c.kind}\` value is entered${c.field ? ` in \`${mdq(c.field)}\`` : ''} and submitted`, then: VAL_EXPECT[oracle] ?? VAL_EXPECT[c.oracle] ?? String(c.oracle ?? '') },
      repro: [`Open \`${p.example ?? c.page}\`.`, fill.length ? `Put values into the other required fields: ${fill.join(', ')}.` : null,
        c.field ? `Put \`${String(p.value ?? '').replace(/`/g, "'").slice(0, 200)}\` into \`${mdq(c.field)}\`.` : null,
        `Submit the form with \`${mdq(p.submit ?? 'its submit button')}\`${c.kind === 'duplicate-submit' ? ' two times quickly' : ''}.`].filter(Boolean),
      meta: [`validation case ${ref}`, r.run ? `run \`${r.run}\`` : null].filter(Boolean), ...moduleAssess(),
      shots: [], video: null,
    };
  }
  return null;
}
// A property of the newest property run that has it (scripts/property.mjs): its rule, its smallest
// breaking input and the seed that replays it.
function propertyProblem(ref) {
  const files = ls(join(work, 'property')).map((b) => join(work, 'property', b, 'results.json')).filter(existsSync).sort((a, b) => mtime(b) - mtime(a));
  for (const f of files) {
    const r = readJson(f); const c = (r?.properties ?? []).find((x) => x?.id === ref);
    if (!c) continue;
    const spec = ((readJson(join(f, '..', 'properties.json')) ?? readJson(r.properties_file ?? ''))?.properties ?? []).find((x) => x?.id === ref) ?? {};
    const cx = `\`${one(JSON.stringify(c.counterexample ?? null), 300).replace(/`/g, "'")}\``;
    const steps = c.kind === 'design' ? [`Open \`${spec.page ?? '?'}\` with the window, zoom, text length and locale of the input ${cx}.`, 'Examine the layout.']
      : (spec.steps ?? []).map((s) => (s.api ? `Send \`${s.api.method} ${s.api.path}\`${s.api.body ? ` with the body \`${one(JSON.stringify(s.api.body), 200).replace(/`/g, "'")}\`` : ''}${s.repeat > 1 ? ` ${s.repeat} times` : ''}.`
        : s.cli ? `Run the CLI with \`${one(s.cli.join(' '), 200).replace(/`/g, "'")}\`${s.repeat > 1 ? ` ${s.repeat} times` : ''}.` : `Open \`${s.ui?.open ?? '?'}\`.`));
    return {
      ref, kind: 'property', build: r.build ?? null, utc: r.generated_utc ?? null,
      title: one(`${c.statement}: ${c.result === 'finding' ? 'broken' : c.result}`, 120),
      what: [`On build \`${r.build ?? '?'}\`, the ${c.kind} property ${ref} "${mdq(one(c.statement, 200))}" gives the result "${c.result}"${c.severity ? ` (${c.severity})` : ''}.`,
        `The smallest generated input that breaks it: ${cx}.`, c.message ? `What broke: \`${one(c.message, 400).replace(/`/g, "'")}\`` : null].filter(Boolean),
      expected: { source: `the property ${ref}${spec.source ? ` (from: ${mdq(one(spec.source, 200))})` : ''}`, then: one(c.statement, 300) },
      done: { given: 'any input of the generated kinds', when: c.kind === 'design' ? `\`${spec.page ?? '?'}\` is open` : 'the steps below run', then: one(c.statement, 300) },
      repro: [...steps, `The input is ${cx}, where the steps say {input}.`],
      ...moduleAssess(), meta: [`property ${ref}`, `seed \`${c.seed ?? r.seed}\`${c.path ? `, path \`${one(c.path, 200)}\`` : ''}`], shots: [], video: null,
    };
  }
  return null;
}
// A stress check is one id across its targets (scripts/stress.mjs): every target it failed on in the newest run.
function stressProblem(ref) {
  const files = ls(join(work, 'stress')).map((b) => join(work, 'stress', b, 'stress.json')).filter(existsSync).sort((a, b) => mtime(b) - mtime(a));
  for (const f of files) {
    const s = readJson(f); const all = (s?.checks ?? []).filter((x) => x?.id === ref);
    if (!all.length) continue;
    const bad = all.filter((c) => c.status === 'fail');
    const cs = bad.length ? bad : all;
    const load = s.config ? `${s.config.concurrency ?? '?'} parallel users for ${s.config.duration_s ?? '?'} s` : 'the configured load';
    const targets = cs.map((c) => `\`${one(c.target, 160).replace(/`/g, "'")}\``);
    return {
      ref, kind: 'stress', build: s.build ?? null, utc: s.generated_utc ?? null,
      title: one(`${ref} under load: ${cs[0].reason || cs[0].status}`, 120),
      what: [`On build \`${s.build ?? '?'}\`, under ${load}, the stress check \`${ref}\` (${cs[0].severity ?? '?'}) ${bad.length ? 'failed' : cs[0].status} on ${targets.join(', ')}.`,
        ...cs.map((c) => `- \`${one(c.target, 160).replace(/`/g, "'")}\`: ${mdq(one(c.reason || c.status, 300))}${c.evidence && typeof c.evidence === 'object' && Object.keys(c.evidence).length ? ` — measured \`${one(JSON.stringify(c.evidence), 300).replace(/`/g, "'")}\`` : typeof c.evidence === 'string' && c.evidence ? ` — ${mdq(one(c.evidence, 300))}` : ''}`)],
      expected: { source: 'the stress module\'s thresholds (docs/stress.md)', then: `every target holds under ${load}: no error answers (at most 1 % errors, no 5xx), pages load` },
      done: { given: load, when: `${targets.join(', ')} ${cs.length > 1 ? 'are' : 'is'} requested`, then: 'no error answers and no 5xx, within the thresholds' },
      repro: [`Send a load of ${load} to ${targets.join(', ')}.`, 'Examine the status codes, the errors and the response times of the answers.'],
      meta: [`stress check ${ref}`], shots: [], video: null, ...moduleAssess(),
    };
  }
  return null;
}

const problems = []; const missing = []; const refused = [];
for (const ref of refs) {
  const p = ref.startsWith('D-') ? designProblem(ref) : ref.startsWith('VAL-') ? validationProblem(ref) : ref.startsWith('PROP-') ? propertyProblem(ref) : ref.startsWith('STRESS-') ? stressProblem(ref) : testProblem(ref);
  // Only a product defect is a found issue: a test, environment or unknown cause is repaired where it is.
  if (p && p.cause !== 'product') {
    refused.push({ ref, verdict: p.verdict, cause: p.cause });
    notes.push(`${ref}: the cause is ${p.cause ? `the ${p.cause}` : 'not known'} (${p.verdict ?? 'no result'}) — not a product defect, so no issue; repair the ${p.cause === 'environment' ? 'environment' : 'test'}, or judge a new run (skills/create-issue → Not a product defect)`);
  } else if (p) problems.push(p); else missing.push(ref);
}
if (!problems.length && refused.length) { console.log(JSON.stringify({ error: 'no ref is a product defect', refused, missing, notes })); process.exit(3); }
if (!problems.length) { console.log(JSON.stringify({ error: 'none of the refs is known to work/', missing })); process.exit(2); }
const already = problems.filter((p) => found.some((f) => f.ref === p.ref)).map((p) => ({ ref: p.ref, ...found.filter((f) => f.ref === p.ref).at(-1) }));

// ------------------------------------------------------------------ the research
const scriptDir = dirname(fileURLToPath(import.meta.url));
const prefix = cfg('marker_prefix') || 'quality-inspector';
const target = process.env.QI_TARGET_REPO ?? cfg('target_repo');
const tParts = String(target ?? '').split('/');
const pullUrl = (n) => (tParts.length >= 2 ? `https://${tParts.length === 3 ? tParts[0] : 'github.com'}/${tParts.slice(-2).join('/')}/pull/${n}` : null);
const githubJson = (sub) => {
  try {
    return JSON.parse(execFileSync('bash', [join(scriptDir, 'github.sh'), sub], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], timeout: 180000, maxBuffer: 64 << 20 }));
  } catch { return null; }
};
const SING = { headings: 'heading', nav: 'nav item', buttons: 'button', tabs: 'tab', inputs: 'field', links: 'link' };
function mapChanges(p) {
  const t = p._t;
  if (!t?.src || !t.okBuild || !t.badBuild || t.okBuild === t.badBuild || ![t.okBuild, t.badBuild].every((b) => /^[A-Za-z0-9._+-]{1,80}$/.test(b))) return [];
  const [a, b] = [t.okBuild, t.badBuild].map((x) => join(work, 'inventory', x, 'inventory.json'));
  if (!existsSync(a) || !existsSync(b)) return [];
  let d;
  try { d = JSON.parse(execFileSync('node', [join(scriptDir, 'ui-diff.mjs'), a, b], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], timeout: 60000 })); } catch { return []; }
  const opens = (route) => { try { return pageRe(route).test(t.src); } catch { return false; } };
  const out = [];
  const add = (routes, change) => { for (const page of routes ?? []) if (opens(page)) out.push({ page, change: one(change, 200) }); };
  add(d.pages_removed, 'the page is gone');
  for (const r of d.renamed ?? []) add(r.routes, `${SING[r.kind] ?? r.kind} "${r.from}" is now "${r.to}"`);
  for (const m of d.moved ?? []) add(m.from, `${SING[m.kind] ?? m.kind} "${m.name}" moved to ${(m.to ?? []).join(', ')}`);
  for (const x of d.removed ?? []) add(x.routes, `${SING[x.kind] ?? x.kind} "${x.name}" is gone`);
  for (const x of d.added ?? []) add(x.routes, `${SING[x.kind] ?? x.kind} "${x.name}" is new`);
  for (const c of d.console_errors_new ?? []) add([c.route], `${(c.errors ?? []).length} new console error(s)`);
  for (const c of d.failed_requests_new ?? []) for (const q of c.requests ?? []) add([c.route], `${q.method} ${q.path} answers ${q.status}`);
  return out;
}
// The runs by hand of a test after its newest bad result of an issue, scenario or night run (all of them when
// there is none): how many passed or failed, and apart the newest one on that result's baseline build.
function reproOf(p) {
  const rs = p._t?.results ?? [];
  const run = rs.filter((r) => r.run !== 'manual run' && BAD.has(r.value)).at(-1);
  const base = run?.baseline ?? null;
  const manual = rs.filter((r) => r.run === 'manual run' && String(r.utc) > String(run?.utc ?? ''));
  const onBase = base ? manual.filter((r) => r.build === base).at(-1)?.value ?? null : null;
  const own = manual.filter((r) => !base || r.build !== base);
  return { runs: own.filter((r) => r.value === 'passed' || r.value === 'failed').length, failed: own.filter((r) => r.value === 'failed').length,
    blocked: own.filter((r) => r.value === 'blocked').length, baseline: ['passed', 'failed', 'blocked'].includes(onBase) ? onBase : null };
}
const seen = { issues: 'none', prs: 'none' }; // what the research read: all, part or none (the body says it)
function research() {
  const iAll = githubJson('issues-all'), pAll = githubJson('prs');
  const issues = Array.isArray(iAll?.issues) ? iAll.issues : null;
  const prs = Array.isArray(pAll?.prs) ? pAll.prs : null;
  // What was not read: the decision is unsearched (lib/issue-match.mjs → decide), never clear.
  const unread = [];
  seen.issues = !issues ? 'none' : iAll.truncated === true ? 'part' : 'all';
  seen.prs = !prs ? 'none' : pAll.truncated === true ? 'part' : 'all';
  if (!issues) unread.push('the issues were not readable');
  else if (iAll.truncated === true) unread.push(`only the newest ${issues.length} issues were read`);
  if (!prs) unread.push('the pull requests were not readable');
  else if (pAll.truncated === true) unread.push('only the newest pull requests were read');
  if (!issues) notes.push('research: the issues of the target repository were not readable (github.sh issues-all) — no issue was searched');
  else if (iAll.truncated === true) notes.push('research: the issues listing stopped after its page limit (github.sh issues-all) — the older issues were not searched');
  if (!prs) notes.push('research: the pull requests were not readable (github.sh prs) — none was searched');
  else if (pAll.truncated === true) notes.push('research: the pull requests listing stopped after its page limit (github.sh prs) — the older ones were not searched');
  const words = wordsOf(problems.flatMap((p) => [p.title, p.expected?.then, ...(p._t?.pages ?? [])]));
  const sources = [...new Set(problems.map((p) => p._t?.source).filter((n) => Number.isInteger(n)))];
  const m = matchIssues(issues ?? [], { words, refs: problems.map((p) => p.ref), prefix, exclude: sources });
  const hit = (x) => ({ number: x.number, title: x.title, state: x.state, state_reason: x.state_reason, url: x.url, why: x.why });
  const duplicates = m.strong.map(hit);
  const related = [...sources.map((n) => (issues ?? []).find((i) => i?.number === n)).filter(Boolean)
    .map((i) => ({ number: i.number, title: String(i.title ?? '').slice(0, 200), state: i.state === 'closed' ? 'closed' : 'open', state_reason: i.state_reason ?? null, url: i.url ?? null, why: 'the issue the criterion comes from' })),
  ...m.related.map(hit)];
  const in_progress = [];
  const watch = new Set([...sources, ...m.strong.map((x) => x.number)]);
  for (const pr of (prs ?? []).filter((x) => x?.state === 'open' && Number.isInteger(x.number))) {
    const s = scoreOf(pr, words);
    if ((pr.closes ?? []).some((n) => watch.has(n)) || (s.hits.length >= 2 && s.score >= STRONG)) {
      in_progress.push({ kind: 'pr', number: pr.number, state: 'open', url: pullUrl(pr.number), who: pr.author ?? null });
    }
  }
  for (const x of m.strong.filter((d) => d.state === 'open')) for (const who of x.assignees.slice(0, 3)) in_progress.push({ kind: 'assignee', number: x.number, state: 'open', url: x.url, who });
  const deliberate = [];
  const testRefs = problems.filter((p) => p._t).map((p) => p.ref);
  try {
    for (const o of knowledgeStatus(loadKnowledge()).outdated.filter((x) => testRefs.includes(x.test))) {
      deliberate.push({ kind: 'knowledge', ref: o.rule, text: one(`${o.test} checks ${o.rule}; a newer requirement superseded it: ${o.by.join(', ')}${o.source.length ? ` (${o.source.join(', ')})` : ''}`, 300) });
    }
  } catch { notes.push('research: work/KNOWLEDGE.md was not readable'); }
  for (const [id, test, kind, , basis, proposal, state] of rows(join(work, 'MAINTENANCE.md'))) {
    if (state !== 'open' || !['rework', 'predicted', 'outdated', 'intervention'].includes(kind) || !/^M-\d+$/.test(id ?? '')) continue;
    if (!testRefs.some((r) => r === test || r.startsWith(`${test} `))) continue;
    deliberate.push({ kind: 'maintenance', ref: id, text: one(`${test}: ${kind} — ${basis ?? ''}${proposal ? ` (proposal: ${proposal})` : ''}`, 300) });
  }
  for (const x of m.strong.filter((d) => d.state === 'closed' && d.state_reason === 'not_planned')) {
    deliberate.push({ kind: 'issue', ref: `#${x.number}`, text: one(`closed as not planned: ${x.title}`, 300) });
  }
  const map_changes = problems.flatMap(mapChanges).slice(0, 20);
  const reps = problems.filter((p) => p._t).map(reproOf);
  const repro = reps.some((r) => r.runs || r.blocked || r.baseline) ? { runs: reps.reduce((a, r) => a + r.runs, 0), failed: reps.reduce((a, r) => a + r.failed, 0),
    baseline: reps.map((r) => r.baseline).find(Boolean) ?? null } : null;
  const d = decide({ duplicates, in_progress, deliberate, repro, unread });
  // A decision before unsearched (duplicate, in_progress, not_reproduced, deliberate) holds on what was read; its
  // reason also says what was not read.
  const gap = unread.length && d.decision !== 'unsearched' ? `; ${unread.join('; ')}` : '';
  return { utc: iso(Date.now()), searched: issues ? issues.length : null, truncated: iAll?.truncated === true || pAll?.truncated === true, words, duplicates,
    related: related.slice(0, 6), in_progress: in_progress.slice(0, 10), deliberate: deliberate.slice(0, 10), map_changes, repro, decision: d.decision, reason: `${d.reason}${gap}` };
}
const found_ = research();
if (researchOnly) {
  console.log(JSON.stringify({ refs: problems.map((p) => p.ref), missing, refused, already, research: found_, notes }));
  process.exit(0);
}
const build = problems.map((p) => p.build).filter((b) => /^[A-Za-z0-9._+-]{1,80}$/.test(String(b ?? ''))).at(0) ?? '-';
const name = problems.length === 1 ? `${problems[0].ref}-${problems[0].build ?? 'x'}` : `${problems.length}-problems-${build}-${slug(refs.join(' ')).slice(0, 24)}`;
const dir = join(work, 'found', slug(name));
if (['duplicate', 'in_progress', 'deliberate', 'not_reproduced'].includes(found_.decision) && !again) {
  // A draft that waits for the same problems (this draft's directory, or a draft of the same refs) gets this
  // research: create-issue refuses it, and the dashboard shows the new decision. The draft stays for the operator.
  const same = (xs) => Array.isArray(xs) && xs.length === problems.length && problems.every((p) => xs.includes(p.ref));
  const research_updated = [];
  for (const id of ls(join(work, 'found')).filter((x) => /^[a-z0-9][a-z0-9-]{0,59}$/.test(x))) {
    const file = join(work, 'found', id, 'draft.json'), d = readJson(file);
    if (!d || typeof d !== 'object' || Array.isArray(d) || d.discarded_utc || (join(work, 'found', id) !== dir && !same(d.refs))) continue;
    try { writeFileSync(`${file}.tmp`, `${JSON.stringify({ ...d, research: found_ }, null, 2)}\n`); renameSync(`${file}.tmp`, file); research_updated.push(id); }
    catch { notes.push(`research: the draft ${id} could not get the new research`); }
  }
  console.log(JSON.stringify({ dir: null, drafted: false, refs: problems.map((p) => p.ref), missing, refused, already, research: found_, research_updated,
    notes: [...notes, `research: ${found_.decision} — no draft; on the operator's word after they saw the research, --again writes it`,
      ...(research_updated.length ? [`research: the waiting draft${research_updated.length > 1 ? 's' : ''} ${research_updated.join(', ')} now carr${research_updated.length > 1 ? 'y' : 'ies'} this research — create-issue refuses ${research_updated.length > 1 ? 'them' : 'it'} without --again`] : [])] }));
  process.exit(0);
}

// ------------------------------------------------------------------ the draft
const labels = [cfg('found_label') || 'qa:found', ...(fix && cfg('fix_label') ? [cfg('fix_label')] : [])];
if (fix && !cfg('fix_label')) notes.push('--fix: fix_label is not set in work/CONFIG.md — no label for the architect');
rmSync(dir, { recursive: true, force: true });
mkdirSync(join(dir, 'evidence', 'media'), { recursive: true });

// Media copied beside the evidence page; a missing or oversized file is a note, not a failure.
let images = 0; let video = 0;
for (const p of problems) {
  p.media = [];
  for (const [k, s] of p.shots.entries()) {
    const ext = extname(s.path) || '.png';
    const dst = `media/${slug(p.ref)}-${k + 1}${ext}`;
    try {
      if (s.mark?.png) writeFileSync(join(dir, 'evidence', dst), s.mark.png); else copyFileSync(s.path, join(dir, 'evidence', dst));
      p.media.push({ src: dst, caption: s.caption, kind: 'image' }); images++;
    } catch { notes.push(`${p.ref}: could not copy ${basename(s.path)}`); }
  }
  if (p.video) {
    if (size(p.video) > VIDEO_MAX) notes.push(`${p.ref}: the video exceeds ${VIDEO_MAX >> 20} MiB — left out`);
    else { const dst = `media/${slug(p.ref)}-video${extname(p.video) || '.webm'}`; try { copyFileSync(p.video, join(dir, 'evidence', dst)); p.media.push({ src: dst, caption: 'the video of the full test', kind: 'video' }); video++; } catch { notes.push(`${p.ref}: could not copy the video`); } }
  }
}

const many = problems.length > 1;
const title = many ? `${problems.length} problems on build ${build}: ${problems.map((p) => p.title).join('; ')}`.slice(0, 200)
  : `${problems[0].title}${problems[0].build ? ` (build ${problems[0].build})` : ''}`.slice(0, 200);
const gwt = (x, lead = '') => [x.given ? `${lead}**Given** ${x.given}` : null, x.when ? `${lead}**When** ${x.when}` : null, x.then ? `${lead}**Then** ${x.then}` : null].filter(Boolean);
const bullet = (x) => (x.startsWith('- ') ? `  ${x}` : `- ${x}`);
// One problem in three parts, in this order (docs/reporting.md → The agent's analysis): Evidence — the facts of the
// runs, mechanically, then the agent's own story and the steps; Assessment — the agent's judgement; Recommended fix.
function parts(p) {
  const test = p.kind === 'criterion' || p.kind === 'exploration';
  const a = p.assessment; const f = p.fix;
  const evidence = [
    `**The check.** Source: ${p.expected.source}.`, '', ...(p.expected.quote ? [`> The issue says: “${p.expected.quote}”`, ''] : []), ...gwt(p.expected, '- '), '',
    '**What happened**', '', ...p.what.map(bullet),
    `- ${p.media.length ? `Screenshots: the evidence page shows ${p.media.map((m) => m.caption).join(' · ')}. Link: EVIDENCE_LINK` : 'There is no screenshot for this problem. The measured values are above.'}`,
    ...p.runs.map(bullet), '',
    ...(p.story ? [`What the test did and saw: ${p.story}`, ''] : []),
    '**Steps to reproduce**', '', ...p.repro.map((s, k) => `${k + 1}. ${s}`), '',
    ...(p.meta.length ? [`<sub>${p.meta.join(' · ')}</sub>`, ''] : []),
  ];
  const between = a.regressed_between;
  const assessment = [
    `- Cause: the product. ${test ? 'The function under test does not do what the check expects. The test and the environment worked.' : 'The check examines the running product only.'}`,
    ...(a.certainty ? [`- Certainty: ${CERTAIN[a.certainty]}`] : []),
    ...(a.why ? [`- Why: ${a.why}`] : []),
    ...(a.pre_existing ? ['- Pre-existing: yes. The baseline build shows the problem too, so the change under test did not bring it in.'] : []),
    ...(a.suspects.length ? ['- Suspects in the period when the problem started:', ...a.suspects.map((x) => `  - ${x.ref}${x.why ? `: ${x.why}` : ''}`)] : []),
    ...(between ? [`- The problem started between build \`${between.from}\` (the test passed) and build \`${between.to}\` (the test failed)${between.builds_between === null ? '' : `. ${between.builds_between} builds between them were not tested`}.`] : []),
    ...(test && !a.certainty && !a.why ? ['- Quality Inspector recorded no analysis of this result.'] : []), '',
  ];
  const fix = [
    `- Fix: ${f.fix ?? (test ? 'Make the product do what the check above expects.' : 'Make the product obey the rule of the check above.')}`,
    `- Owner: ${OWNERS[f.owner]}.`,
    `- Next step: ${f.next ?? 'Do the steps to reproduce on the newest build. Then repair the function.'}`, '',
  ];
  return { evidence, assessment, fix };
}
const section = (p) => {
  const x = parts(p); const h = many ? '###' : '##';
  return [...(many ? [`## ${p.ref} — ${mdq(p.title)}`, ''] : []), `${h} Evidence`, '', ...x.evidence, `${h} Assessment`, '', ...x.assessment, `${h} Recommended fix`, '', ...x.fix];
};
// What Quality Inspector read before it wrote the issue — true in each case: all, a part, or nothing.
function beforeRead(r) {
  const day = r.utc.slice(0, 10);
  const issues = { all: `On ${day}, Quality Inspector read ${r.searched} issues of this repository.`,
    part: `On ${day}, Quality Inspector read only the newest ${r.searched} issues of this repository. It did not read the older issues.`,
    none: 'Quality Inspector could not read the issues of this repository before it wrote this issue.' }[seen.issues];
  const prs = { all: 'It read the open pull requests.', part: 'It read only the newest pull requests. It did not read the older pull requests.',
    none: 'It could not read the pull requests.' }[seen.prs];
  return [`${issues} ${prs}`];
}
const back = found_.decision === 'reappeared' ? found_.duplicates.find((x) => x.state === 'closed' && (x.state_reason ?? 'completed') === 'completed') : null;
const nums = (xs) => xs.map((x) => `#${x.number}${x.state === 'closed' ? ` (closed${x.state_reason ? ` as ${x.state_reason.replace(/_/g, ' ')}` : ''})` : ' (open)'}`).join(', ');
const before = [
  '## Before this issue was written', '',
  ...beforeRead(found_),
  `- Issues about the same problem: ${found_.duplicates.length ? nums(found_.duplicates) : 'none'}.${back ? ` The problem came back after #${back.number}.` : ''}`,
  `- Related issues: ${found_.related.length ? nums(found_.related) : 'none'}.`,
  `- Work in progress: ${found_.in_progress.length ? [...new Set(found_.in_progress.map((x) => (x.kind === 'pr' ? `pull request #${x.number}` : `#${x.number} has an assignee`)))].join(', ') : 'none'}.`,
  ...(found_.deliberate.length ? [`- Possible intended changes that the operator examined: ${found_.deliberate.length}.`] : []),
  ...(found_.repro ? [`- Runs by hand after the failure: ${found_.repro.failed} of ${found_.repro.runs} failed.${found_.repro.baseline ? ` On the baseline build, the test ${found_.repro.baseline}.` : ''}`] : []),
  ...(found_.map_changes.length ? [`- Changes of the UI map on the pages of the test since its last pass: ${found_.map_changes.length}.`] : []),
  '',
];
const doneLines = problems.filter((p) => p.done).map((p) => `- ${[p.done.given ? `Given ${p.done.given}` : null, p.done.when ? `when ${p.done.when}` : null, `then ${p.done.then}`].filter(Boolean).join(', ')}${many ? ` (${p.ref})` : ''}`);
const body = [
  `<!-- ${prefix}-found refs="${problems.map((p) => p.ref).join('; ')}" build=${build} -->`,
  many ? `Quality Inspector found ${problems.length} problems on build \`${build}\`. Each problem has a section with its evidence, the assessment and the recommended fix.\n` : '',
  back ? `This problem came back: #${back.number} was closed as completed.\n` : '',
  ...problems.flatMap(section),
  '## Done when', '', ...(doneLines.length ? doneLines : ['- the problems above no longer occur']), '',
  // Closes the loop: the fix is tested by its own issue run (docs/issue-qa.md). Its own heading ends the Done when.
  '## When the fix is ready', '', `Add the label \`${cfg('qa_label') || 'qa:ready'}\` to this issue or to its pull request. Quality Inspector then tests the items of "Done when".`, '',
  ...before,
  '---',
  `<sub>${cfg('display_name') || 'Quality Inspector'} found ${many ? 'these problems' : 'this problem'}. It tests the running product through its UI and does not read the source code. The evidence page has the screenshots${video ? ' and the video' : ''}.</sub>`, '',
].join('\n');
writeFileSync(join(dir, 'title.txt'), `${title}\n`);
writeFileSync(join(dir, 'body.md'), body);
writeFileSync(join(dir, 'draft.json'), `${JSON.stringify({ refs: problems.map((p) => p.ref), build, labels, title, utc: iso(Date.now()),
  problems: problems.map(({ shots: _s, video: _v, _t, media, ...p }) => ({ ...p, media })), research: found_ }, null, 2)}\n`);

// The evidence page: self-contained, one section per problem in the same three parts, the media beside it.
const plain = (x) => String(x).replace(/\*\*/g, '').replace(/\\(.)/g, '$1');
const items = (lines) => lines.filter((l) => /^ {0,2}- /.test(l)).map((l) => `<li>${esc(plain(l.replace(/^ {0,2}- /, '')))}</li>`).join('');
const page = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(many ? `${problems.length} problems — evidence` : `${problems[0].ref} — evidence`)}</title>
<style>:root{--bg:#fff;--fg:#1b1f24;--dim:#57606a;--line:#d0d7de;--card:#f6f8fa}@media (prefers-color-scheme:dark){:root{--bg:#0d1117;--fg:#e6edf3;--dim:#8d96a0;--line:#30363d;--card:#161b22}}
body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,sans-serif}main{max-width:1000px;margin:0 auto;padding:16px}
section{border:1px solid var(--line);border-radius:8px;padding:12px 16px;margin:16px 0;background:var(--card)}figure{margin:12px 0}img,video{max-width:100%;border:1px solid var(--line);border-radius:6px;background:#fff}
figcaption,.dim{color:var(--dim);font-size:13px}code{font-size:13px;overflow-wrap:anywhere}
${VIEWER_CSS}</style></head><body><main>
<h1>${esc(title)}</h1><p class="dim">Build ${esc(build)}. A black-box test of the running product found ${many ? 'these problems' : 'this problem'}.</p>
${problems.map((p) => { const x = parts(p); return `<section><h2>${esc(p.ref)} — ${esc(p.title)}</h2>
<h3>Evidence</h3>
<p><b>The check</b> — source: ${esc(plain(p.expected.source))}.${p.expected.quote ? `<br>The issue says: “${esc(plain(p.expected.quote))}”` : ''}<br>${gwt(p.expected).map((g) => esc(plain(g))).join('<br>')}</p>
<ul>${[...p.what, ...p.runs].map((g) => `<li>${esc(plain(g.replace(/^- /, '')))}</li>`).join('')}</ul>${p.story ? `<p>What the test did and saw: ${esc(plain(p.story))}</p>` : ''}
<p><b>Steps to reproduce</b></p><ol>${p.repro.map((g) => `<li>${esc(plain(g))}</li>`).join('')}</ol>
${p.media.map((m) => (m.kind === 'video' ? `<figure><video controls preload="metadata" src="${esc(m.src)}"></video><figcaption>${esc(m.caption)}</figcaption></figure>`
    : `<figure><img src="${esc(m.src)}" alt="${esc(m.caption)}" loading="lazy"><figcaption>${esc(m.caption)}</figcaption></figure>`)).join('\n')}
<h3>Assessment</h3><ul>${items(x.assessment)}</ul>
<h3>Recommended fix</h3><ul>${items(x.fix)}</ul>
</section>`; }).join('\n')}
</main>${VIEWER_HTML}</body></html>
`;
writeFileSync(join(dir, 'evidence', 'index.html'), page);

console.log(JSON.stringify({ dir, drafted: true, refs: problems.map((p) => p.ref), build, title, labels, images, video, missing, refused, already,
  research: { decision: found_.decision, reason: found_.reason, searched: found_.searched }, notes }));
