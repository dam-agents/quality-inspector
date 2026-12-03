#!/usr/bin/env node
// knowledge.mjs — the product knowledge register, work/KNOWLEDGE.md (docs/knowledge.md): what the product
// should do for its user, why, on whose word (an issue, a pull request's text, a scenario, the operator) and
// how that changed — and what the product did when someone last looked. A newer requirement never edits a
// rule: it adds one that supersedes it, so the chain is the rule's history. The register is updated from what
// the product really does (a test's result, the agent's own look), never from what a text claims: a text
// gives the requirement, the product gives the reality, and a difference is a defect.
//
//   node knowledge.mjs learn --topic-file <p> --statement-file <p> --source <src> [--why-file <p>] [--quote-file <p>]
//        [--supersedes K-k]… [--test <ref>]…
//     -> {"id", "topic", "superseded": [], "outdated_tests": []}   a requirement: a new current rule, reality unknown
//   node knowledge.mjs saw --topic-file <p> --statement-file <p> --build <b> --ref <seen> [--supersedes K-k]…
//     -> {"id", "topic"}        a behaviour the product shows that no requirement asks for: state unspecified, matches
//   node knowledge.mjs observe <K-k> --reality matches|differs --build <b> --ref <seen>      -> {"id", "reality", "was"}
//   node knowledge.mjs observe --verdicts <file> --build <b> [--rest-passed] [--not-run <ref>]…
//     -> {"observed": [{id, test, reality}], "conflicts_new": [], "skipped": []}
//   node knowledge.mjs link <K-k> --test <ref>… | unlink <K-k> --test <ref>…   -> {"id", "tests"}
//   node knowledge.mjs confirm <K-k>     an unspecified behaviour is intended: a current rule of the operator's word
//   node knowledge.mjs retire <K-k>      the rule no longer holds, with nothing in its place     (both: direct session only)
//   node knowledge.mjs list [--topic <id>] [--all]   -> {"topics": [{id, name, rules: []}]}   (--all: superseded and retired too)
//   node knowledge.mjs history <K-k>     -> {"id", "chain": []}   the rule's versions, oldest first
//   node knowledge.mjs status            -> {"conflicts", "outdated", "still_old", "unasked", "untested"}
//   node knowledge.mjs check             -> {"ok", "problems": [], "counts": {}}   the audit's `knowledge` check
//   node knowledge.mjs unasked --diff <ui-diff.json> --changes <changes.json> [--iface <iface-diff.json>]
//     -> {"unasked": [{kind, name, where}], "asked": <n>}   the UI and interface additions of a build that no
//        completed issue of the window, no rule and no feature names: leads for `saw`, never a rule by themselves
//
// <src>: `#<n>` (an issue), `PR #<n>` (the Change radar's sanitized text: never with --quote-file, docs/radar.md),
// `S-<k>` (a scenario: never with --quote-file, its request stays off the page), `P-<slug>` (a profile scenario), `operator`. <ref> (a test): `#N AC-k`, `#N IN-k`, `S-k AC-j`,
// `P-<slug> AC-j`. <seen>: a test ref (also `#N EX-k`), `R-<n>` (a run), or `look` (the agent looked at the product).
// Every words file is the call's own `mktemp /tmp/quality-inspector-words.XXXXXX` written with a file tool (an
// issue's words may hold a quote), removed once read (lib/words.mjs). A statement is one sentence a user can
// check (10–300 characters); the topic is the user's name for that part of the product (2–60); why and quote at
// most 300. `--supersedes` takes a current or unspecified rule: it becomes superseded, and its tests stay on it —
// each one that the new rule does not take is `outdated` (a test of an old version of the requirement).
// `observe --verdicts` reads an issue's, a scenario's or a night's verdicts file (docs/reporting.md): each judged
// criterion sets the reality of every rule that lists it — verified, passed, inconclusive, unchanged, relearned or
// healed: matches; failed or regression: differs; anything else: no change. --rest-passed (a night): every rule's
// test of a `regression`-tier file the file does not name — unchanged — matches, but the --not-run ones (drift).
// Every write holds the register's mutex (lib/mutex.mjs). Exit 2: usage or a malformed value, the file left as it
// was; exit 1: locked.

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { BUILD_RE, ID_RE, MAX_TESTS, SEEN_RE, SOURCE_RE, TEST_RE, cell, chain, fileOf, limits, load, nextId, problems, save, status, topicId, FILE } from './lib/knowledge.mjs';
import { withMutex } from './lib/mutex.mjs';
import { WORK as work, now, read, sh, tableRows } from './lib/util.mjs';
import { takeWords } from './lib/words.mjs';

class Usage extends Error {}
const die = (msg) => { throw new Usage(msg); };
const out = (o) => console.log(JSON.stringify(o));
const [cmd, ...args] = process.argv.slice(2);
const flag = (name) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : null; };
const flags = (name) => args.flatMap((a, i) => (a === name ? [args[i + 1]] : []));
const locked = (fn) => withMutex(`${FILE}.lock`, fn);
const words = (name, { need = true } = {}) => {
  const p = flag(name); if (!p) return need ? die(`${name} <path> is required`) : null;
  try { return takeWords(p, 'words'); } catch (e) { return die(e.message); }
};
const idArg = () => { const id = args[0]; if (!ID_RE.test(id ?? '')) die(`usage: knowledge.mjs ${cmd} <K-k>`); return id; };
const find = (rules, id) => rules.find((r) => r.id === id) ?? die(`no ${id} in work/KNOWLEDGE.md`);
const operatorOnly = (what) => { if (sh('direct_session && echo yes') !== 'yes') die(`${what} is the operator's, in the direct session only`); };
const tests = () => {
  const list = flags('--test').map((t) => cell(t));
  for (const t of list) if (!TEST_RE.test(t)) die(`--test "${t}" is not "#N AC-k", "#N IN-k", "S-k AC-j" or "P-<slug> AC-j"`);
  return [...new Set(list)];
};
const build = () => { const b = flag('--build'); if (!BUILD_RE.test(b ?? '')) die('--build <build> is required'); return b; };
const seen = () => { const r = cell(flag('--ref')); if (!SEEN_RE.test(r)) die('--ref is a test ("#N AC-k", "#N EX-k", "S-k AC-j", "P-<slug> AC-j"), a run (R-<n>) or look'); return r; };
const topicOf = (rules, raw) => {
  const name = cell(raw, limits.topic); const id = topicId(name);
  if (name.length < 2 || !id) die('the topic is the user\'s name for that part of the product, 2 to 60 characters');
  return rules.find((r) => topicId(r.topic) === id)?.topic ?? name; // one topic, one spelling: the first one stays
};
const statementOf = (raw) => { const s = cell(raw, limits.statement); if (s.length < 10) die('the statement is one sentence a user can check, 10 to 300 characters'); return s; };
function supersede(rules, ids, by) {
  const done = [];
  for (const id of ids) {
    if (!ID_RE.test(id ?? '')) die('--supersedes takes K-<k>');
    const old = find(rules, id);
    if (!['current', 'unspecified'].includes(old.state)) die(`${id} is ${old.state}: only a current or unspecified rule is superseded`);
    old.state = 'superseded'; done.push(old);
  }
  return done.flatMap((o) => o.tests.filter((t) => !by.tests.includes(t)));
}
const view = (r) => ({ ...r, reality_build: r.reality_build === '-' ? null : r.reality_build, reality_ref: r.reality_ref === '-' ? null : r.reality_ref,
  reality_utc: r.reality_utc === '-' ? null : r.reality_utc, why: r.why === '-' ? null : r.why, quote: r.quote === '-' ? null : r.quote });
function setReality(r, reality, b, ref) { const was = r.reality; Object.assign(r, { reality, reality_build: b, reality_ref: ref, reality_utc: now() }); return was; }

// The verdict words of docs/reporting.md and docs/triage.md, as a reality.
const MATCHES = new Set(['verified', 'passed', 'inconclusive', 'unchanged', 'relearned', 'healed']);
const DIFFERS = new Set(['failed', 'regression']);

function main() {
  switch (cmd) {
    case 'learn': {
      const source = cell(flag('--source'));
      if (!SOURCE_RE.test(source) || source === 'observed') die('--source is #<n>, PR #<n>, S-<k>, P-<slug> or operator');
      const statement = statementOf(words('--statement-file'));
      const why = cell(words('--why-file', { need: false }), limits.why) || '-';
      const quote = cell(words('--quote-file', { need: false }), limits.quote) || '-';
      if (source.startsWith('PR ') && quote !== '-') die('a pull request\'s text is never quoted: write the rule in your own words (docs/radar.md)');
      if (/^S-/.test(source) && quote !== '-') die('a scenario request is never quoted: its words stay off the page (docs/catalog.md)');
      const rawTopic = words('--topic-file'); const t = tests(); const sup = flags('--supersedes');
      if (t.length > MAX_TESTS) die(`at most ${MAX_TESTS} tests a rule`);
      if (source.startsWith('PR ') && t.length) die('a rule of a pull request\'s text has no test of its own: its text never enters a test (docs/radar.md)');
      locked(() => {
        const rules = load(); const topic = topicOf(rules, rawTopic);
        const same = rules.find((r) => r.state === 'current' && r.source === source && r.statement.toLowerCase() === statement.toLowerCase());
        if (same) die(`${same.id} already holds this statement of ${source}: link a test to it, or supersede it`);
        const id = nextId(rules);
        const rule = { id, topic, statement, why, source, quote, state: 'current', supersedes: sup, reality: 'unknown', reality_build: '-', reality_ref: '-', reality_utc: '-', tests: t, added_utc: now() };
        const outdated = supersede(rules, sup, rule);
        rules.push(rule); save(rules);
        out({ id, topic, superseded: sup, outdated_tests: [...new Set(outdated)] });
      });
      break;
    }
    case 'saw': {
      const statement = statementOf(words('--statement-file')); const rawTopic = words('--topic-file');
      const b = build(); const ref = seen(); const sup = flags('--supersedes');
      locked(() => {
        const rules = load(); const topic = topicOf(rules, rawTopic);
        const same = rules.find((r) => r.state === 'unspecified' && r.statement.toLowerCase() === statement.toLowerCase());
        if (same) { setReality(same, 'matches', b, ref); save(rules); out({ id: same.id, topic: same.topic, again: true }); return; }
        const id = nextId(rules);
        const rule = { id, topic, statement, why: '-', source: 'observed', quote: '-', state: 'unspecified', supersedes: sup, reality: 'matches', reality_build: b, reality_ref: ref, reality_utc: now(), tests: [], added_utc: now() };
        supersede(rules, sup, rule);
        rules.push(rule); save(rules);
        out({ id, topic });
      });
      break;
    }
    case 'observe': {
      if (flag('--verdicts')) { observeVerdicts(); break; }
      const id = idArg(); const reality = flag('--reality');
      if (!['matches', 'differs'].includes(reality)) die('--reality is matches or differs');
      const b = build(); const ref = seen();
      locked(() => {
        const rules = load(); const r = find(rules, id);
        if (r.state === 'retired') die(`${id} is retired`);
        const was = setReality(r, reality, b, ref); save(rules);
        out({ id, reality, was });
      });
      break;
    }
    case 'link': case 'unlink': {
      const id = idArg(); const t = tests(); if (!t.length) die('--test <ref> is required');
      locked(() => {
        const rules = load(); const r = find(rules, id);
        if (r.state === 'retired') die(`${id} is retired`);
        if (cmd === 'link' && r.source.startsWith('PR ')) die('a rule of a pull request\'s text has no test of its own (docs/radar.md)');
        r.tests = cmd === 'link' ? [...new Set([...r.tests, ...t])] : r.tests.filter((x) => !t.includes(x));
        if (r.tests.length > MAX_TESTS) die(`at most ${MAX_TESTS} tests a rule`);
        save(rules); out({ id, tests: r.tests });
      });
      break;
    }
    case 'confirm': case 'retire': {
      const id = idArg(); operatorOnly(cmd);
      locked(() => {
        const rules = load(); const r = find(rules, id);
        if (cmd === 'confirm') {
          if (r.state !== 'unspecified') die(`${id} is ${r.state}: only an unspecified behaviour is confirmed`);
          // The behaviour stays as seen; from now on it is the operator's requirement.
          Object.assign(r, { state: 'current', source: 'operator' });
        } else {
          if (!['current', 'unspecified'].includes(r.state)) die(`${id} is ${r.state}`);
          r.state = 'retired';
        }
        save(rules); out({ id, state: r.state, source: r.source });
      });
      break;
    }
    case 'list': {
      const all = args.includes('--all'); const only = flag('--topic');
      const topics = new Map();
      for (const r of load()) {
        if (!all && !['current', 'unspecified'].includes(r.state)) continue;
        const tid = topicId(r.topic); if (only && tid !== only) continue;
        if (!topics.has(tid)) topics.set(tid, { id: tid, name: r.topic, rules: [] });
        topics.get(tid).rules.push(view(r));
      }
      out({ topics: [...topics.values()].sort((a, b) => a.name.localeCompare(b.name)) });
      break;
    }
    case 'history': {
      const id = idArg(); const rules = load(); find(rules, id);
      out({ id, chain: chain(rules, id).map(view) });
      break;
    }
    case 'status': out(status(load())); break;
    case 'check': {
      let rules = []; const probs = [];
      try { rules = load(); } catch (e) { probs.push(e.message); }
      probs.push(...problems(rules));
      const s = status(rules);
      out({ ok: !probs.length, problems: probs, counts: Object.fromEntries(Object.entries(s).map(([k, v]) => [k, v.length])),
        rules: rules.filter((r) => r.state === 'current').length });
      break;
    }
    case 'unasked': unasked(); break;
    default: die('usage: knowledge.mjs learn|saw|observe|link|unlink|confirm|retire|list|history|status|check|unasked');
  }
}

function observeVerdicts() {
  const path = flag('--verdicts'); const b = build();
  let v; try { v = JSON.parse(readFileSync(path, 'utf8')); } catch { die(`${path}: not a verdicts file`); }
  const subject = (ac) => (ac.issue != null ? `#${ac.issue}` : ac.scenario ?? (v.mode === 'regression' ? null : v.issue != null ? `#${v.issue}` : v.scenario ?? null));
  const results = new Map();
  for (const ac of Array.isArray(v?.acs) ? v.acs : []) {
    const s = subject(ac); if (!s || !/^(AC|IN)-\d{1,3}$/.test(ac?.id ?? '')) continue;
    const ref = `${s} ${ac.id}`; if (!TEST_RE.test(ref)) continue;
    const reality = MATCHES.has(ac.verdict) ? 'matches' : DIFFERS.has(ac.verdict) ? 'differs' : null;
    results.set(ref, reality);
  }
  const notRun = new Set(flags('--not-run').map((x) => cell(x)));
  const tiers = new Map(tableRows(read(join(work, 'SUITE.md'))).map(([t, , tier]) => [t, tier]));
  locked(() => {
    const rules = load(); const observed = []; const fresh = []; const skipped = new Set();
    const rest = args.includes('--rest-passed');
    for (const r of rules.filter((x) => x.state !== 'retired')) {
      const seenNow = [];
      for (const t of r.tests) {
        let reality = results.has(t) ? results.get(t) : undefined;
        if (reality === undefined && rest && !notRun.has(t) && !notRun.has(t.split(' ')[0]) && tiers.get(fileOf(t)) === 'regression') reality = 'matches';
        if (reality === null) skipped.add(t);
        if (reality) seenNow.push([t, reality]);
      }
      // A rule two tests check: one that fails decides it.
      const [t, reality] = seenNow.find(([, x]) => x === 'differs') ?? seenNow[0] ?? [];
      if (!reality) continue;
      const was = setReality(r, reality, b, t);
      observed.push({ id: r.id, test: t, reality });
      if (reality === 'differs' && was !== 'differs' && r.state === 'current') fresh.push(r.id);
    }
    save(rules);
    out({ observed, conflicts_new: fresh, skipped: [...skipped] });
  });
}

function unasked() {
  const load1 = (p, need) => { if (!p) return need ? die(`${need} <path> is required`) : null; try { return JSON.parse(readFileSync(p, 'utf8')); } catch { return die(`${p}: not JSON`); } };
  const diff = load1(flag('--diff'), '--diff'); const changes = load1(flag('--changes'), '--changes'); const iface = load1(flag('--iface'));
  const texts = [];
  for (const i of changes?.issues ?? []) texts.push(`${i.title ?? ''}\n${i.spec ?? ''}`);
  for (const r of load()) if (r.state !== 'retired') texts.push(`${r.statement}\n${r.quote}`);
  for (const [, name, aliases] of tableRows(read(join(work, 'FEATURES.md')))) texts.push(`${name ?? ''}\n${aliases ?? ''}`);
  const hay = texts.join('\n');
  const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const named = (name) => new RegExp(`(?<![\\p{L}\\p{N}])${esc(name).replace(/\s+/g, '\\s+')}(?![\\p{L}\\p{N}])`, 'iu').test(hay);
  const items = [];
  for (const p of diff?.pages_added ?? []) items.push({ kind: 'page', name: String(p), where: String(p), words: String(p).split(/[/:_-]+/).filter((w) => w.length >= 3) });
  for (const a of diff?.added ?? []) items.push({ kind: a.kind, name: String(a.name ?? ''), where: (a.routes ?? []).join(', ') });
  for (const c of iface?.commands_added ?? []) items.push({ kind: 'command', name: String(c.command ?? ''), where: 'cli' });
  for (const f of iface?.flags_added ?? []) items.push({ kind: 'flag', name: String(f.flag ?? '').replace(/^-+/, ''), where: `cli ${f.command ?? ''}`.trim() });
  for (const e of iface?.endpoints_added ?? []) items.push({ kind: 'endpoint', name: String(e.endpoint ?? ''), where: 'api', words: String(e.endpoint ?? '').split(/[\s/{}:_-]+/).filter((w) => w.length >= 3 && !/^(get|put|post|patch|delete|api|v\d+)$/i.test(w)) });
  const left = []; let asked = 0;
  for (const it of items) {
    const name = cell(it.name, 120); if (name.length < 3) continue;
    const hit = it.words ? it.words.some(named) : named(name);
    if (hit) asked++; else left.push({ kind: it.kind, name, where: cell(it.where, 200) });
  }
  out({ unasked: left.slice(0, 40), more: Math.max(0, left.length - 40), asked });
}

try { main(); } catch (e) {
  if (e instanceof Usage) { console.error(`knowledge.mjs: ${e.message}`); process.exit(2); }
  if (/stays locked/.test(e.message)) { console.error(`knowledge.mjs: ${e.message}`); process.exit(1); }
  if (/header changed/.test(e.message)) { console.error(`knowledge.mjs: ${e.message}`); process.exit(2); }
  throw e;
}
