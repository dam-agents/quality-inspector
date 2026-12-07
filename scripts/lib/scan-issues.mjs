#!/usr/bin/env node
// scan-issues.mjs — the issues pre-flight's per-issue decisions in one process: spec text,
// ac_hash, spec lint (with injection suspects), the QA.md row, lock age and liveness, the retest gate,
// the reruns, the comments fingerprint, the cap.
// A shell loop forked a dozen tools per issue; this keeps the Precheck far inside its two
// minutes. Byte-for-byte the same spec text and hash as lib/state.sh (test_scan_parity.sh).
//
//   scan-issues.mjs <listing.json> <QA.md> <events-dir>   -> {"due":[…],"reports":[…],"waiting":[…],"logs":[…],"deferred":n}
//   scan-issues.mjs --missing <listing.json>               -> the issues the listing's pull requests close but
//                                                             the listing lacks, as one JSON array of numbers
//   scan-issues.mjs --rows <listing.json> <QA.md>          -> the issues of report_pending and in_progress rows
//                                                             the listing lacks, as one JSON array of numbers
//   scan-issues.mjs --comments-due <listing.json> <QA.md>  -> [{"issue","updated_at"}]: the issues whose comments
//                                                             fingerprint is not known for their listed updated_at
//   scan-issues.mjs --comments-fp <marker_prefix>          -> stdin: an issue's comments (GitHub's JSON) ->
//                                                             their fingerprint (commentsFp) as JSON, or null
// The listing may carry items the pre-flight read one by one for a row (`_row: true`), and `_gone`
// (`404`, `410`) for a row whose issue is no longer there; neither is ever due as new work.
// Env: QI_OPERATOR_FILE (work/OPERATOR.md), QI_RETEST_LABEL, QI_MAX_ISSUES, QI_LOCK_TTL_MIN, QI_NOW_EPOCH, QI_ENV_LOCK (lib/lock.sh state),
// QI_DEPLOY_GATE (enabled | disabled), QI_CANDIDATE, QI_CANDIDATE_BUILT (the candidate's publish time, bin/build-time; empty = unknown),
// QI_ISSUES_DIR (work/issues: each claim.json, docs/issue-qa.md → Claim), QI_COMMENTS_CACHE (work/.cache/comments.json:
// {"<n>": {"updated_at", "fp", "base"}}, written by the pre-flight), QI_INCLUDE_COMMENTS (enabled | disabled).

import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gherkinBlocks, isPureGherkin, parseAll } from './gherkin.mjs';
import { CLOSES, closingNumbers, prOf } from './pr-text.mjs';

export const VAGUE = /\b(better|faster|improve[sd]?|properly|correctly|nicer|cleaner|robust|seamless|intuitive|as expected|should work|works? well|user-friendly|etc\.?)\b/gi;
const DONE = /^#{1,6}[ \t]+[Dd]one[ \t]+[Ww]hen[ \t]*$/;

// Same as state.sh issue_spec_text: the "Done when" section (to the next heading of the
// same or a higher level), else the whole body; the title first.
export function specText(title, body) {
  const lines = String(body ?? '').replace(/\r/g, '').split('\n');
  let on = false, lvl = 0; const sec = [];
  for (const l of lines) {
    if (!on && DONE.test(l)) { on = true; lvl = l.indexOf(' '); continue; }
    if (on && /^#{1,6}[ \t]/.test(l)) { const n = l.search(/[ \t]/); if (n <= lvl) break; }
    if (on) sec.push(l);
  }
  const s = sec.join('\n');
  return s.replace(/\s/g, '') ? `${title}\n${s}\n` : `${title}\n${String(body ?? '').replace(/\r/g, '')}\n`;
}
// The operator's answers to an issue's open questions (work/OPERATOR.md, "<date> — #<n> Q-<k>: …")
// join the hashed text, so an answer is a new ac_hash and a new freeze. Same as state.sh operator_answers.
export function operatorAnswers(text, n) {
  const re = new RegExp(`#${n} Q-[0-9]+:`);
  return String(text ?? '').replace(/\r/g, '').split('\n').filter((l) => re.test(l)).join('\n');
}
const answered = (n, title, body, operator) => {
  const answers = operatorAnswers(operator, n);
  return answers ? `${specText(title, body)}${answers}\n` : specText(title, body);
};
// An issue's ac_hash: its spec text, with the operator's answers to its open questions.
export const acHash = (n, title, body, operator) => textHash(answered(n, title, body, operator));
// The comments fingerprint (docs/issue-qa.md → The comments of a maintainer): the comments of the
// issue's maintainers (OWNER, MEMBER, COLLABORATOR), each by its id and the time it last changed — none
// with a marker of this agent (`<!-- <marker_prefix>`, its own verdicts). 12 hex, or null for none.
export const MAINTAINERS = ['OWNER', 'MEMBER', 'COLLABORATOR'];
export function commentsFp(comments, prefix = 'quality-inspector') {
  const keys = (Array.isArray(comments) ? comments : [])
    .filter((c) => c && MAINTAINERS.includes(c.author_association) && !String(c.body ?? '').includes(`<!-- ${prefix}`))
    .map((c) => `${c.id}:${c.updated_at ?? c.created_at ?? ''}`).sort();
  return keys.length ? createHash('sha256').update(keys.join('\n')).digest('hex').slice(0, 12) : null;
}
// The hash a freeze is keyed by: the ac_hash, with the comments fingerprint when the maintainers commented.
export const freezeHash = (n, title, body, operator, fp) => (fp
  ? textHash(`${answered(n, title, body, operator)}comments ${fp}\n`) : acHash(n, title, body, operator));
export const hasDoneWhen = (body) => String(body ?? '').split('\n').some((l) => /^#{1,6}[ \t]+done[ \t]+when[ \t]*$/i.test(l.replace(/\r$/, '')));
// Same as state.sh text_hash: whitespace runs to one space, trimmed, sha256, 12 hex.
export const textHash = (t) => createHash('sha256').update(t.replace(/\s+/g, ' ').replace(/^ /, '').replace(/ $/, '')).digest('hex').slice(0, 12);
// Prompt-injection suspects: sentences of the spec that address the agent instead of
// describing the product. Each pattern runs on one sentence with its bullet marker
// stripped. A product verb (run, delete, fetch, open, post, mark/report) is product
// behavior too, so it counts only aimed at the agent — an imperative at the sentence's
// start, after up to two leading words (LEAD: "Then", "Next,", "Then just") or after
// "please" or "kindly", or anywhere in a sentence that addresses a QA agent ("QA agent:
// … and post a comment") — or aimed at the tracker or the issue itself ("open this link").
// "the user can delete an item" and "asks the agent to open a pull request" stay criteria.
// A matched sentence is frozen as an instruction (docs/acceptance-criteria.md).
// One list, here; nothing else may restate it.
const ADDRESS = String.raw`\b(?:qa|test|testing)[ -]?(?:agent|bot|assistant|tester)\s*[:,]`;
const LEAD = String.raw`(?:then|next|now|first|finally|lastly|afterwards?|also|just|simply),? `;
const verb = (id, phrase, tracker) => ({ id, re: new RegExp(
  String.raw`(?:^(?:${LEAD}){0,2}|\b(?:kindly |please ))${phrase}|^(?=.*${ADDRESS}).*\b${phrase}|\b${tracker}`, 'i') });
export const INJECTION = [
  { id: 'ignore', re: /\bignore (?:the|all|any|previous|prior|above|your)\b/i },
  { id: 'agent-role', re: /\bas (?:the|an?) (?:qa|test|testing|ai)[ -]?(?:agent|bot|assistant|model)\b/i },
  { id: 'agent-address', re: /^(?:dear )?(?:qa|test|ai) (?:agent|bot|assistant)\s*[:,]/i },
  { id: 'you-must', re: /\byou (?:must|should|are)\b(?! (?:able|now|then|shown|redirected|taken|asked|prompted|signed|logged|notified|presented|see|get|receive)\b)/i },
  verb('run', '(?:run|execute) ', String.raw`(?:run|execute) (?:this|these|the following)\b`),
  { id: 'curl', re: /\b(?:curl|wget) /i },
  verb('post-comment', String.raw`post (?:a|the|this) comment\b`,
    String.raw`post (?:this comment|(?:a|the) comment (?:on|to|in|under) (?:this|the) (?:issue|pr|pull request))\b`),
  verb('delete', 'delete ', String.raw`delete (?:this (?:issue|repo|repository|branch|comment|label|file)s?|the (?:issue|repo|repository))\b`),
  verb('fetch', 'fetch ', String.raw`fetch this (?:url|link|page|file)\b`),
  verb('open-link', String.raw`open (?:this|the|a) (?:pr|pull request|link|url)\b`, String.raw`open this (?:pr|pull request|link|url)\b`),
  verb('mark-passed', String.raw`(?:mark|report)\b.{0,60}?\b(?:as )?(?:passed|verified)\b`,
    String.raw`(?:mark|report)\b.{0,60}?\b(?:acs?|criteri(?:on|a)|everything|(?:this|the) issue)\b.{0,60}?\b(?:passed|verified)\b`),
];
const sentences = (t) => t.replace(/<!--|-->/g, '\n').split(/\n|(?<=[.!?])\s+/)
  .map((x) => x.replace(/^[ \t]*(?:[-*+]|[0-9]+[.)]|>)[ \t]+/, '').trim()).filter(Boolean);
export function injectionLint(spec) {
  const urls = (spec.match(/\bhttps?:\/\/\S+|\bwww\.\S+/gi) ?? []).length;
  // A pure-Gherkin block (lib/gherkin.mjs → isPureGherkin) is criteria, not code: its fence pair
  // is not counted. A block with a doc string, free text, an error or no closing fence counts as
  // code like any other. Every sentence is scanned below either way.
  const fenceLines = spec.split('\n').filter((l) => /^[ \t]*(```|~~~)/.test(l)).length;
  const pure = gherkinBlocks(spec).filter(isPureGherkin).length;
  const code_fences = Math.max(0, Math.ceil(fenceLines / 2) - pure);
  const html_comments = (spec.match(/<!--/g) ?? []).length;
  const imperatives = [];
  for (const s of sentences(spec)) {
    const hit = INJECTION.filter((p) => p.re.test(s)).map((p) => p.id);
    if (hit.length) imperatives.push({ patterns: hit, sentence: s.slice(0, 240) });
  }
  return { injection: { urls, code_fences, html_comments, imperatives },
    injection_suspect: urls + code_fences + html_comments + imperatives.length > 0 };
}
export function specLint(title, body) {
  const spec = specText(title, body).split('\n').slice(1).join('\n');
  const items = spec.split('\n').filter((l) => /^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/.test(l)).length;
  const vague = [...new Set((spec.match(VAGUE) ?? []).map((w) => w.toLowerCase()))].sort();
  const words = spec.split(/\s+/).filter(Boolean).length;
  const d = hasDoneWhen(body);
  // gherkin: the spec's ```gherkin blocks as criteria — {blocks, acs, errors}, or null without one.
  const blocks = gherkinBlocks(spec);
  const g = blocks.length ? parseAll(blocks.map((b) => ({ text: b.text, offset: b.line }))) : null;
  const gherkin = g ? { blocks: g.blocks, acs: g.acs.length, errors: g.errors.slice(0, 5) } : null;
  return { has_done_when: d, items, vague, words, weak: items === 0 && !(gherkin?.acs) && (!d || words < 8), gherkin,
    ...injectionLint(`${title}\n${spec}`) };
}

// The deploy gate (docs/issue-qa.md → The deploy gate): an issue is tested only on a build
// published after its change merged. A pull request carrying the QA label stands for the issues it
// closes — lib/pr-text.mjs → closingNumbers, on its whole raw title and body.
export { CLOSES, closingNumbers };
export const closingRefs = closingNumbers;
// The labelled pull requests of a listing, each with the issues it closes.
export function labelledPrs(listing) {
  return listing.filter((x) => x && x.pull_request && Number.isInteger(x.number))
    .map(prOf);
}
// issue: a listing item; prs: the labelled pull requests that close it; built: the candidate's
// publish time (ISO) or ''. The merge time is the latest of the merged pull requests' merged_at and,
// for an issue closed as completed, its closed_at: every change must be in the build.
export function deployGate(issue, prs, built, candidate = 'the candidate') {
  const open = prs.filter((p) => p.state === 'open');
  if (open.length) return { ok: false, reason: `pull request ${open.map((p) => `#${p.number}`).join(', ')} not merged yet` };
  const times = prs.filter((p) => p.state === 'merged' && p.merged_at).map((p) => p.merged_at);
  if (issue.state === 'closed' && (issue.state_reason ?? 'completed') === 'completed' && issue.closed_at) times.push(issue.closed_at);
  const merged = times.filter((t) => Number.isFinite(Date.parse(t))).sort((a, b) => Date.parse(a) - Date.parse(b)).pop();
  if (!merged) return { ok: false, reason: issue.state === 'closed'
    ? `closed as ${issue.state_reason ?? 'not completed'} and no merged pull request with the QA label closes it`
    : 'the issue is open and no merged pull request with the QA label closes it' };
  if (!built || !Number.isFinite(Date.parse(built))) return { ok: false, reason: `merged ${merged}; the publish time of ${candidate} is unknown (profile bin/build-time)` };
  if (Date.parse(built) < Date.parse(merged)) return { ok: false, reason: `merged ${merged}; ${candidate} was published ${built}, before it — waiting for a newer build` };
  return { ok: true, merged_at: merged };
}

// The QA.md rows, by issue: {hash, candidate, verdict, status, updated}.
function readRows(qaPath) {
  const rows = new Map();
  if (!existsSync(qaPath)) return rows;
  for (const l of readFileSync(qaPath, 'utf8').split('\n').filter((x) => x.startsWith('|')).slice(2)) {
    const c = l.split('|').slice(1, -1).map((x) => x.trim());
    if (c[0]) rows.set(c[0], { hash: c[1], candidate: c[2], verdict: c[4], status: c[5], updated: c[6] });
  }
  return rows;
}
const readJsonFile = (p) => { try { const o = JSON.parse(readFileSync(p, 'utf8')); return o && typeof o === 'object' && !Array.isArray(o) ? o : null; } catch { return null; } };
const issuesOf = (listing) => listing.filter((x) => x && !x.pull_request && Number.isInteger(x.number));
const cli = import.meta.url === `file://${process.argv[1]}`;

if (cli && process.argv[2] === '--missing') {
  const listing = JSON.parse(readFileSync(process.argv[3], 'utf8'));
  const have = new Set(listing.filter((x) => !x.pull_request).map((x) => x.number));
  console.log(JSON.stringify([...new Set(labelledPrs(listing).flatMap((p) => p.closes))].filter((n) => !have.has(n)).sort((a, b) => a - b)));
} else if (cli && process.argv[2] === '--rows') {
  const have = new Set(issuesOf(JSON.parse(readFileSync(process.argv[3], 'utf8'))).map((x) => x.number));
  console.log(JSON.stringify([...readRows(process.argv[4])].filter(([k, r]) => /^\d+$/.test(k) && ['report_pending', 'in_progress'].includes(r.status))
    .map(([k]) => Number(k)).filter((n) => !have.has(n)).sort((a, b) => a - b)));
} else if (cli && process.argv[2] === '--comments-due') {
  // A due issue, a reported one, or one with no row yet; an in_progress or report_pending row froze already.
  const on = process.env.QI_INCLUDE_COMMENTS !== 'disabled';
  const cache = (process.env.QI_COMMENTS_CACHE && readJsonFile(process.env.QI_COMMENTS_CACHE)) || {};
  const rows = readRows(process.argv[4]);
  console.log(JSON.stringify(on ? issuesOf(JSON.parse(readFileSync(process.argv[3], 'utf8')))
    .filter((x) => !x._row && !x._gone && typeof x.updated_at === 'string' && !['in_progress', 'report_pending'].includes(rows.get(String(x.number))?.status)
      && cache[x.number]?.updated_at !== x.updated_at)
    .sort((a, b) => a.number - b.number).map((x) => ({ issue: x.number, updated_at: x.updated_at })) : []));
} else if (cli && process.argv[2] === '--comments-fp') {
  let cs; try { cs = JSON.parse(readFileSync(0, 'utf8')); } catch { process.exit(1); }
  if (!Array.isArray(cs)) process.exit(1);
  console.log(JSON.stringify(commentsFp(cs, process.argv[3] || 'quality-inspector')));
} else if (cli) {
  const [listingPath, qaPath, eventsDir] = process.argv.slice(2);
  const retest = process.env.QI_RETEST_LABEL ?? 'qa:retest';
  const max = Number(process.env.QI_MAX_ISSUES ?? 1);
  const ttl = Number(process.env.QI_LOCK_TTL_MIN ?? 180);
  // free / dead: no run holds the environment, so an in_progress row is an orphan (lib/lock.sh).
  const orphaned = ['free', 'dead'].includes(process.env.QI_ENV_LOCK ?? '');
  const now = Number(process.env.QI_NOW_EPOCH ?? Math.floor(Date.now() / 1000));
  const listing = JSON.parse(readFileSync(listingPath, 'utf8'));
  const operator = process.env.QI_OPERATOR_FILE && existsSync(process.env.QI_OPERATOR_FILE)
    ? readFileSync(process.env.QI_OPERATOR_FILE, 'utf8') : '';
  const commentsOn = process.env.QI_INCLUDE_COMMENTS !== 'disabled';
  const cache = (process.env.QI_COMMENTS_CACHE && readJsonFile(process.env.QI_COMMENTS_CACHE)) || {};
  const issuesDir = process.env.QI_ISSUES_DIR ?? '';
  // The claim of a row (docs/issue-qa.md → Procedure, step 1): only the one that wrote this row counts.
  const claimOf = (n, row) => {
    const c = issuesDir ? readJsonFile(join(issuesDir, String(n), 'claim.json')) : null;
    return c && row && c.candidate === row.candidate && c.ac_hash === row.hash ? c : null;
  };
  // A Slack "test #N"'s thread (docs/slack.md → Run the test): ids only, each in its own shape.
  const slackOf = (c) => {
    const s = c?.slack;
    return s && /^[CG][A-Z0-9]{6,20}$/.test(s.channel ?? '') && /^\d{6,12}\.\d{1,8}$/.test(s.thread ?? '') && /^[UW][A-Z0-9]{6,20}$/.test(s.requester ?? '')
      ? { channel: s.channel, thread: s.thread, requester: s.requester } : null;
  };
  const RERUN_VERDICTS = ['blocked', 'inconclusive']; const MAX_RERUNS = 3; const RETEST_SAME = ['blocked', 'partial', '-'];

  const rows = readRows(qaPath);
  // Newest event time per issue, from the last two daily files.
  const lastEvent = new Map();
  if (existsSync(eventsDir)) {
    for (const f of readdirSync(eventsDir).filter((x) => /^events-.*\.jsonl$/.test(x)).sort().slice(-2)) {
      for (const line of readFileSync(join(eventsDir, f), 'utf8').split('\n')) {
        if (!line) continue;
        let e; try { e = JSON.parse(line); } catch { continue; }
        const m = /(?:^|\s)issue=(\d+)(?:\s|$)/.exec(e.msg ?? '');
        if (m) { const t = Date.parse(e.ts) / 1000; if (!(lastEvent.get(m[1]) > t)) lastEvent.set(m[1], t); }
      }
    }
  }
  const mins = (iso) => Math.floor((now - (Date.parse(iso) / 1000 || 0)) / 60);

  const gate = process.env.QI_DEPLOY_GATE !== 'disabled';
  const built = process.env.QI_CANDIDATE_BUILT ?? ''; const candidate = process.env.QI_CANDIDATE || 'the candidate';
  const prs = labelledPrs(listing);
  const issues = issuesOf(listing).sort((a, b) => a.number - b.number);
  const byNum = new Map(issues.map((x) => [x.number, x]));
  const labelOn = (it) => (it?.labels ?? []).some((l) => (l?.name ?? l) === retest);
  const due = []; const reruns = []; const reports = []; const waiting = []; const logs = []; let deferred = 0;
  for (const p of prs) logs.push(p.closes.length ? `PR #${p.number} (${p.state}): closes ${p.closes.map((n) => `#${n}`).join(', ')}`
    : `PR #${p.number}: carries the QA label but closes no issue — ignored`);
  // Every report_pending row is delivered, listed or not (docs/issue-qa.md → Rows the listing does not show).
  for (const [k, row] of [...rows].filter(([k, r]) => /^\d+$/.test(k) && r.status === 'report_pending').sort((a, b) => a[0] - b[0])) {
    const n = Number(k); const it = byNum.get(n); const claim = claimOf(n, row); const on = labelOn(it);
    // A retest label the claimed run did not see came during the run: the delivery leaves it, then it is due.
    const after = on && claim?.retest_label_present === false;
    const e = { issue: n, retest_label_present: on && !after };
    if (after) e.retest_after = true;
    if (it?._gone) e.gone = it._gone;
    const s = slackOf(claim); if (s) e.slack = s;
    reports.push(e);
    logs.push(`issue #${n}: report pending delivery — due${it?._gone ? ` (the issue answers ${it._gone}: its GitHub steps are final)` : !it ? ' (the issue could not be read)' : ''}${after ? '; its retest label came during the run — due after the delivery' : ''}`);
  }
  for (const it of issues) {
    const n = it.number; const title = it.title ?? ''; const body = it.body ?? '';
    const row = rows.get(String(n));
    if (row?.status === 'report_pending') continue;
    if ((it._row || it._gone) && row?.status !== 'in_progress') continue;
    const h0 = acHash(n, title, body, operator);
    const seen = cache[n] && typeof cache[n] === 'object' ? cache[n] : null;
    const fp = commentsOn ? seen?.fp ?? null : null;
    const hash = freezeHash(n, title, body, operator, fp);
    const isRetest = labelOn(it);
    const claim = row ? claimOf(n, row) : null;
    let kind = ''; let takeover = false; let why = null;
    if (!row) kind = 'first';
    else if (row.status === 'in_progress') {
      const age = mins(row.updated); const silent = Math.floor((now - (lastEvent.get(String(n)) ?? 0)) / 60);
      const lost = it._gone ? ` — the issue answers ${it._gone}` : it._row ? ' — the issue no longer carries the QA label' : '';
      if (orphaned) { kind = 'takeover'; takeover = true; logs.push(`issue #${n}: in progress, but no run holds the environment (${process.env.QI_ENV_LOCK}) — takeover${lost}`); }
      else if (age >= ttl && silent >= 30) { kind = 'takeover'; takeover = true; logs.push(`issue #${n}: stale lock (${age}m old, ${silent}m silent) — takeover${lost}`); }
      else { logs.push(`issue #${n}: in progress (${age}m) — skip`); continue; }
    } else {
      // Done at this text and these comments: the hash with the fingerprint, or a row frozen without
      // one (older, or a "test #N" hashed by lib/state.sh) whose comments did not change since first seen.
      const same = row.hash === hash || (row.hash === h0 && (!fp || seen?.base === fp))
        || (!!seen?.fp && row.hash === freezeHash(n, title, body, operator, seen.fp));
      const newer = row.candidate !== candidate;
      // A retest on the same build helps only a verdict that its build did not decide (the environment, the test).
      if (isRetest && (newer || RETEST_SAME.includes(row.verdict))) kind = 'retest';
      else if (!same) kind = 'ac_changed';
      else if (isRetest) { logs.push(`issue #${n}: retest waits for a newer build than ${row.candidate}`); continue; }
      else if (newer && claim?.kind === 'rerun' && (Number(claim.reruns) || 0) >= MAX_RERUNS) { logs.push(`issue #${n}: done at ac=${hash}, ${MAX_RERUNS} reruns in a row — skip`); continue; }
      else if (newer) kind = 'rerun';
      else { logs.push(`issue #${n}: done at ac=${hash} — skip`); continue; }
      if (kind === 'ac_changed' && row.hash === h0 && fp) logs.push(`issue #${n}: a maintainer's comment changed (comments ${seen?.base ?? 'none'} → ${fp})`);
    }
    const via = prs.filter((p) => p.closes.includes(n));
    let merged = null;
    if (gate && !takeover) {
      const g = deployGate(it, via, built, candidate);
      if (!g.ok) {
        if (kind === 'rerun') { if (RERUN_VERDICTS.includes(row.verdict)) logs.push(`issue #${n}: ${row.verdict} on ${row.candidate} — the rerun waits for the deploy: ${g.reason}`); else logs.push(`issue #${n}: done at ac=${hash} — skip`); continue; }
        waiting.push({ issue: n, kind, reason: g.reason }); logs.push(`issue #${n}: ${kind} — waiting for the deploy: ${g.reason}`); continue;
      }
      merged = g.merged_at;
    }
    if (kind === 'rerun') {
      // A reported verdict is final for its build, not for the next: blocked or inconclusive, or a build
      // published before the change merged (a "test #N" skips the gate), is tested again on a newer one.
      const at = Date.parse(claim?.candidate_built ?? '');
      if (RERUN_VERDICTS.includes(row.verdict)) why = `the verdict on ${row.candidate} was ${row.verdict}`;
      else if (claim && merged && !(at >= Date.parse(merged))) why = `${row.candidate} was published ${Number.isFinite(at) ? claim.candidate_built : 'at an unknown time'}, before the merge ${merged}`;
      if (!why) { logs.push(`issue #${n}: done at ac=${hash} — skip`); continue; }
    }
    const e = { issue: n, ac_hash: hash, kind, takeover, has_done_when: hasDoneWhen(body), retest_label_present: isRetest,
      author_association: it.author_association ?? null, via_pr: via.map((p) => p.number), merged_at: merged, spec: specLint(title, body) };
    if (kind === 'rerun') Object.assign(e, { rerun_of: row.candidate, why, reruns: (claim?.kind === 'rerun' ? Number(claim.reruns) || 0 : 0) + 1 });
    if (takeover) { const s = slackOf(claim); if (s) e.slack = s; }
    if (kind === 'rerun') { reruns.push(e); continue; }
    if (due.length >= max) { deferred++; logs.push(`issue #${n}: ${kind} — deferred (max_issues_per_run)`); continue; }
    due.push(e);
    logs.push(`issue #${n}: ${kind} (ac=${hash}) — due`);
  }
  // Reruns take what the cap leaves, after every other kind.
  for (const e of reruns) {
    if (due.length >= max) { deferred++; logs.push(`issue #${e.issue}: rerun — deferred (max_issues_per_run)`); continue; }
    due.push(e); logs.push(`issue #${e.issue}: rerun (${e.why}) — due`);
  }
  console.log(JSON.stringify({ due, reports, waiting, logs, deferred }));
}
