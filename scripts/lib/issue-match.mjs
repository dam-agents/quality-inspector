// issue-match.mjs — which issues of the target repository may already tell of a problem the agent found
// (skills/create-issue → Research): its words against each issue's title and body, and the agent's own
// hidden found-marker (`<!-- <marker_prefix>-found refs="<ref>; <ref>" build=<b> -->`, scripts/issue-draft.mjs
// writes it, scripts/github.sh create-issue checks it) naming the same ref. Pure, no I/O; issue-draft.mjs
// feeds it github.sh issues-all and prs. Deterministic: the agent then reads the strong matches' comments
// and judges each one.
//
// - The words: the problem's own texts (its title, the criterion's Then, the pages it opens), normalized as
//   the Change radar does (lib/radar-match.mjs → norm: case, accents and punctuation do not count), each of
//   at least 3 characters, not a common word or a number, each once, at most MAX_WORDS.
// - A word counts in a text when it stands there as a whole word. Per issue: 1 for each word in its title,
//   0.6 for one only in its body, over the number of words (0–1, two decimals).
// - The agent's own issue for one of the refs is a match of score 1, whatever its words.
// - Strong (a duplicate, or one that came back): the own issue, or a score of at least STRONG with at least
//   2 words. Related: a score of at least RELATED with at least 2 words. At most MAX of each, best first.

import { norm } from './radar-match.mjs';

export const STRONG = 0.6;
export const RELATED = 0.3;
export const MAX = 5;
export const MAX_WORDS = 12;

const STOP = new Set(('the and for with that this from into onto when then than they them their there these those '
  + 'what which who whom whose where while will would should could shall can cannot not are was were been being has have '
  + 'had does did doing done its it\'s his her hers our ours your yours you she him all any each every some such only '
  + 'own same other more most less very also just too but nor yet out off over under again once here why how about above '
  + 'below after before between both few until upon via per page user users shows show shown see sees seen still one two '
  + 'new old now get gets got set sets use used uses using make makes made test tests check checks given open opens').split(' '));

// The problem's words: normalized, whole, each once, the first ones first.
export function wordsOf(texts, max = MAX_WORDS) {
  const out = [];
  for (const w of norm((Array.isArray(texts) ? texts : [texts]).filter(Boolean).join(' ')).split(' ')) {
    if (w.length < 3 || /^\d+$/.test(w) || STOP.has(w) || out.includes(w)) continue;
    out.push(w);
    if (out.length >= max) break;
  }
  return out;
}

const escRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// The refs the agent's own found-marker in a body names, or [] — one marker per body, the first.
export function markerRefs(body, prefix = 'quality-inspector') {
  const m = new RegExp(`<!--\\s*${escRe(prefix || 'quality-inspector')}-found refs="([^"]{1,2000})"`).exec(String(body ?? ''));
  return m ? m[1].split(';').map((r) => r.trim().replace(/\s+/g, ' ')).filter(Boolean) : [];
}

// One issue against the words: {score, hits: [word], title_hits}.
export function scoreOf(issue, words) {
  if (!words.length) return { score: 0, hits: [], title_hits: 0 };
  const t = ` ${norm(issue?.title)} `, b = ` ${norm(issue?.body)} `;
  let sum = 0, inTitle = 0; const hits = [];
  for (const w of words) {
    if (t.includes(` ${w} `)) { sum += 1; inTitle++; hits.push(w); } else if (b.includes(` ${w} `)) { sum += 0.6; hits.push(w); }
  }
  return { score: Math.round((sum / words.length) * 100) / 100, hits, title_hits: inTitle };
}

// matchIssues(<issues-all items>, {words, refs, prefix, exclude: [<n>]})
//   -> {strong: [match], related: [match]}, match = {number, title, state, state_reason, url, assignees, score, own, why}
export function matchIssues(issues, { words = [], refs = [], prefix = 'quality-inspector', exclude = [] } = {}) {
  const skip = new Set(exclude.map(Number));
  const all = [];
  for (const i of Array.isArray(issues) ? issues : []) {
    if (!i || !Number.isInteger(i.number) || skip.has(i.number)) continue;
    const own = markerRefs(i.body, prefix).filter((r) => refs.includes(r));
    const s = scoreOf(i, words);
    const base = { number: i.number, title: String(i.title ?? '').slice(0, 200), state: i.state === 'closed' ? 'closed' : 'open',
      state_reason: typeof i.state_reason === 'string' ? i.state_reason : null, url: typeof i.url === 'string' ? i.url : null,
      assignees: Array.isArray(i.assignees) ? i.assignees.filter((a) => typeof a === 'string') : [] };
    if (own.length) all.push({ ...base, score: 1, own: true, why: `Quality Inspector opened it for ${own.join(', ')}` });
    else if (s.hits.length >= 2 && s.score >= RELATED) {
      all.push({ ...base, score: s.score, own: false, why: `${s.hits.length} of ${words.length} words (${s.hits.join(', ')}), ${s.title_hits} in the title` });
    }
  }
  all.sort((a, b) => b.score - a.score || b.number - a.number);
  const strong = all.filter((m) => m.own || m.score >= STRONG);
  return { strong: strong.slice(0, MAX), related: all.filter((m) => !strong.includes(m)).slice(0, MAX) };
}

// The decision of the research, first that holds:
//   duplicate      — a strong match is open: the problem is already told
//   in_progress    — an open pull request closes the source issue or a match, or its text matches strongly
//   not_reproduced — runs by hand after the bad result, none failed
//   deliberate     — a newer requirement, an open maintenance proposal of the test, or a match closed as not planned
//   unsearched     — the issues or the pull requests were not readable, or not all of them were read (`unread`
//                    says what): an issue or a pull request about the problem can be in the part not read
//   reappeared     — a strong match was closed as completed: the problem came back
//   clear          — none of these
export function decide({ duplicates = [], in_progress = [], deliberate = [], repro = null, unread = [] } = {}) {
  const open = duplicates.filter((d) => d.state === 'open');
  if (open.length) return { decision: 'duplicate', reason: `#${open[0].number} is open and tells of the same problem` };
  const pr = in_progress.find((x) => x.kind === 'pr' && x.state === 'open');
  if (pr) return { decision: 'in_progress', reason: `the open pull request #${pr.number} works on it` };
  if (repro && repro.runs > 0 && repro.failed === 0) return { decision: 'not_reproduced', reason: `${repro.runs} run${repro.runs > 1 ? 's' : ''} by hand passed: the problem did not occur again` };
  if (deliberate.length) return { decision: 'deliberate', reason: `${deliberate[0].ref}: the behaviour may be intended` };
  if (unread.length) return { decision: 'unsearched', reason: `${unread.join('; ')}: an issue or a pull request about this problem can exist` };
  const back = duplicates.find((d) => d.state === 'closed' && (d.state_reason ?? 'completed') === 'completed');
  if (back) return { decision: 'reappeared', reason: `#${back.number} was closed as completed, and the problem came back` };
  return { decision: 'clear', reason: 'no issue, pull request or decision tells of this problem' };
}
