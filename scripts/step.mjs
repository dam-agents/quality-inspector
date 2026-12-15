#!/usr/bin/env node
// step.mjs — a test of the suite, one step at a time, live in the Browser Panel (docs/stepping-through.md).
// scripts/suite.sh is its entry (`suite.sh step`, `suite.sh go`); it runs the real test with the real
// runner: e2e's own `run`, the suite's config, its sign-in and preparation. The test's worker starts
// with the Node inspector (NODE_OPTIONS=--inspect-brk on loopback, port 0): this script attaches to it
// and puts a breakpoint on each step of the test — each line of the test's body that starts with
// `await` (also `const x = await …`, `return await …`), and the line that ends the body. e2e compiles
// the file with an inline source map: a step's line goes through it to the compiled line. e2e never
// kills a worker that has a debugger attached, so a paused step waits for the person; the run's time
// limit is the hold's (qi.config.ts, QI_STEP_TIMEOUT_MS).
//
//   node step.mjs run --dir <step dir> --suite <suite dir> --file <tests/x.e2e.ts> [--title <title>]
//                     [--to <k>] -- <e2e run args…>
//        runs it in the foreground (suite.sh step runs it as a background task) and keeps
//        <step dir>/state.json current; reads one command at a time from <step dir>/cmd:
//          next      go on to the next step and stop there
//          to <k>    go on and stop at step k (or the first step after it that runs)
//          on        go on to the end of the test without a stop
//          stop      end the run now
//   node step.mjs steps <file> [<title>]   the steps of a test as JSON [{k, line, code}] (no run)
//   node step.mjs send <step dir> <command> write one command (checked as above); exit 2 when it is not one
//
// state.json: {seq, kind:"step", label, file, title, status: starting|running|paused|ended, at: k|null,
// steps:[{k, line, code}], since, paused_at, ended: {status, code}|null, error|null}. `seq` grows at every
// change. The steps' code is the test's own code in work/suite/ (never the product's); a value goes in a
// test only as a param by its name, so the code holds none.
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

// ------------------------------------------------------------------ the steps of a test (pure)
const STEP = /^\s*(?:await\s|(?:const|let|var)\s[^=]+=\s*await\s|return\s+await\s)/;
// The test's call: test('<title>', …) or test.only/skip(…); the title in ', " or `.
const CALL = /\btest(?:\.only|\.skip)?\(\s*(['"`])((?:\\.|(?!\1).)*)\1/g;
const unescape = (s) => s.replace(/\\(.)/g, '$1');

// The index of the brace that closes the one at `open`, skipping strings, template literals and comments.
function closing(src, open) {
  let depth = 0;
  for (let i = open; i < src.length; i++) {
    const c = src[i], n = src[i + 1];
    if (c === '/' && n === '/') { i = src.indexOf('\n', i); if (i < 0) return -1; continue; }
    if (c === '/' && n === '*') { i = src.indexOf('*/', i + 2); if (i < 0) return -1; i += 1; continue; }
    if (c === '"' || c === "'" || c === '`') {
      for (i += 1; i < src.length && src[i] !== c; i++) if (src[i] === '\\') i += 1;
      continue;
    }
    if (c === '{') depth += 1;
    else if (c === '}') { depth -= 1; if (depth === 0) return i; }
  }
  return -1;
}
const lineAt = (src, i) => src.slice(0, i).split('\n').length; // 1-based

// [{k, line, code, end?}] — the steps of the test titled `title` (the file's only test when none is
// given), in the order of the file, then the line that ends its body ({end: true}). null: no such test.
export function stepsOf(src, title = null) {
  const text = String(src ?? '');
  const calls = [...text.matchAll(CALL)].map((m) => ({ title: unescape(m[2]), at: m.index + m[0].length }));
  const tests = calls.filter((c) => !/\.setup\(\s*$/.test(text.slice(Math.max(0, c.at - 200), c.at)));
  const pick = title == null ? (tests.length === 1 ? tests[0] : null) : tests.find((c) => c.title === title);
  if (!pick) return null;
  const arrow = text.slice(pick.at).search(/=>\s*\{/);
  if (arrow < 0) return null;
  const open = pick.at + arrow + text.slice(pick.at + arrow).indexOf('{');
  const close = closing(text, open);
  if (close < 0) return null;
  const first = lineAt(text, open), last = lineAt(text, close), lines = text.split('\n');
  const out = [];
  for (let l = first + 1; l < last; l++) if (STEP.test(lines[l - 1])) out.push({ k: out.length + 1, line: l, code: lines[l - 1].trim().slice(0, 240) });
  out.push({ k: out.length + 1, line: last, code: 'the end of the test', end: true });
  return out;
}

// ------------------------------------------------------------------ source maps (pure)
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
function vlq(str) {
  const out = []; let shift = 0, value = 0;
  for (const ch of str) {
    const d = B64.indexOf(ch); if (d < 0) return null;
    value += (d & 31) << shift;
    if (d & 32) { shift += 5; continue; }
    out.push(value & 1 ? -(value >>> 1) : value >>> 1); value = 0; shift = 0;
  }
  return out;
}
// The map's segments: [{gl, gc, src, ol, oc}] (all 0-based), in the order of the compiled code.
export function segments(map) {
  const out = []; let src = 0, ol = 0, oc = 0;
  String(map?.mappings ?? '').split(';').forEach((line, gl) => {
    let gc = 0;
    for (const s of line.split(',')) {
      if (!s) continue;
      const v = vlq(s); if (!v || !v.length) continue;
      gc += v[0];
      if (v.length >= 4) { src += v[1]; ol += v[2]; oc += v[3]; out.push({ gl, gc, src, ol, oc }); }
    }
  });
  return out;
}
// The compiled place {lineNumber, columnNumber} (0-based) of a 1-based source line: the first segment of
// that line in the compiled code. null: the line has no code.
export function compiledAt(segs, line) {
  const hit = segs.filter((s) => s.ol === line - 1 && s.src === 0);
  if (!hit.length) return null;
  hit.sort((a, b) => a.gl - b.gl || a.gc - b.gc);
  return { lineNumber: hit[0].gl, columnNumber: hit[0].gc };
}
export function inlineMap(url) {
  const m = /^data:application\/json(?:;charset=[^;,]+)?;base64,(.+)$/.exec(String(url ?? ''));
  if (!m) return null;
  try { return JSON.parse(Buffer.from(m[1], 'base64').toString('utf8')); } catch { return null; }
}

// ------------------------------------------------------------------ commands
export const COMMAND = /^(?:next|on|stop|to [1-9]\d{0,3})$/;

// ------------------------------------------------------------------ the run
const args = process.argv.slice(2);
const opt = (name) => { const i = args.indexOf(name); return i >= 0 && i + 1 < args.length ? args[i + 1] : null; };
const utc = () => new Date().toISOString().replace(/\.\d+Z$/, 'Z');
const alive = (pid) => { try { process.kill(pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } };
const writeJson = (f, v) => { writeFileSync(`${f}.tmp`, JSON.stringify(v), { mode: 0o600 }); renameSync(`${f}.tmp`, f); };

async function run() {
  const dir = resolve(opt('--dir') ?? ''), suite = resolve(opt('--suite') ?? ''), file = opt('--file');
  const title = opt('--title'), to = Number(opt('--to') ?? 0) || 0;
  const rest = args.includes('--') ? args.slice(args.indexOf('--') + 1) : [];
  if (!dir || !suite || !file) { console.error('step: run needs --dir, --suite and --file'); process.exit(2); }
  const steps = stepsOf(readFileSync(join(suite, file), 'utf8'), title);
  if (!steps) { console.error(`step: ${file} has no test${title ? ` titled “${title}”` : ' of its own (name it with --title)'}`); process.exit(2); }
  mkdirSync(dir, { recursive: true });
  // One run at a time: two would read the same commands.
  try {
    const old = JSON.parse(readFileSync(join(dir, 'state.json'), 'utf8'));
    if (old.status !== 'ended' && Number.isInteger(old.pid) && alive(old.pid)) { console.error(`step: a run one step at a time runs already (${old.file}, process ${old.pid}) — suite.sh go stop ends it`); process.exit(1); }
  } catch { /* none */ }
  const st = { seq: 0, kind: 'step', label: opt('--label') ?? null, file, title, status: 'starting', at: null, steps: steps.map(({ k, line, code }) => ({ k, line, code })),
    since: utc(), paused_at: null, ended: null, error: null, pid: process.pid };
  const save = (patch = {}) => { Object.assign(st, patch); st.seq += 1; writeJson(join(dir, 'state.json'), st); };
  rmSync(join(dir, 'cmd'), { force: true });
  save();

  // What the person asked for: stop at step `want` (0: at no step; Infinity: at none, to the end).
  let want = to > 0 ? to : 1;
  const bin = JSON.parse(readFileSync(join(suite, 'node_modules/e2e/package.json'), 'utf8')).bin;
  const cli = join(suite, 'node_modules/e2e', typeof bin === 'string' ? bin : bin.e2e);
  const child = spawn(process.execPath, [cli, 'run', ...rest], {
    cwd: suite, stdio: ['ignore', 'pipe', 'pipe'],
    env: { ...process.env, NODE_OPTIONS: `${process.env.NODE_OPTIONS ?? ''} --inspect-brk=127.0.0.1:0`.trim() } });
  const links = new Set();
  let paused = null; // {send, k}
  let finished = false, stopped = false;
  const feed = process.env.QI_LIVE_FILE || null;

  const resume = async () => { const p = paused; paused = null; if (p) { save({ status: 'running', at: p.k, paused_at: null }); await p.send('Debugger.resume'); } };
  const handle = async (cmd) => {
    if (cmd === 'stop') { stopped = true; child.kill('SIGTERM'); setTimeout(() => child.kill('SIGKILL'), 10_000).unref(); return; }
    if (cmd === 'on') { want = Infinity; for (const l of links) await l.send('Debugger.setBreakpointsActive', { active: false }).catch(() => {}); }
    else if (cmd === 'next') want = (paused?.k ?? st.at ?? 0) + 1;
    else if (cmd.startsWith('to ')) want = Number(cmd.slice(3));
    await resume();
  };
  const timer = setInterval(() => {
    // The test ended: let its worker go. An inspector still attached keeps a worker alive for e2e's
    // grace time (about 30 s) after the last test, so the run would end that much later.
    if (!finished && feed && existsSync(feed)) {
      let text = ''; try { text = readFileSync(feed, 'utf8'); } catch { /* not yet */ }
      if (text.split('\n').some((l) => l.includes('"type":"test-finished"') && l.includes(`"test":"${file}::`) && !l.includes('"status":"skipped"'))) {
        finished = true; paused = null;
        for (const l of links) l.close();
        save({ status: 'running', paused_at: null });
      }
    }
    const f = join(dir, 'cmd');
    if (!existsSync(f)) return;
    let cmd = ''; try { cmd = readFileSync(f, 'utf8').trim(); } catch { return; }
    rmSync(f, { force: true });
    if (!COMMAND.test(cmd)) return;
    if (!paused && cmd !== 'stop' && cmd !== 'on') return; // a step runs: the command waits for its stop
    handle(cmd).catch((e) => save({ error: String(e?.message ?? e).slice(0, 300) }));
  }, 250);

  const attach = (url) => {
    const ws = new WebSocket(url);
    let seq = 0; const pend = new Map(); const ours = new Map(); // breakpointId -> k
    const send = (method, params = {}) => new Promise((ok, no) => {
      if (ws.readyState !== 1) { no(new Error('the inspector is gone')); return; }
      const id = ++seq; pend.set(id, { ok, no }); ws.send(JSON.stringify({ id, method, params }));
    });
    const link = { send, close: () => { try { ws.close(); } catch { /* gone */ } } };
    const scripts = new Map(), placed = new Set(); // scriptId -> {url, map}; scripts with our stops
    const isOurs = (url) => typeof url === 'string' && url.startsWith('file://') && url.split('?')[0].endsWith(`/${file}`);
    // The stops in one load of the test file. A compiled file (the suite's .ts) names its source map
    // inline, and its stops go in while the file waits before its first line (the instrumentation stop
    // below), so none comes late; a file run as it is (no map) keeps its lines.
    const place = async (scriptId) => {
      const sc = scripts.get(scriptId); if (!sc || placed.has(scriptId)) return; placed.add(scriptId);
      const map = inlineMap(sc.map), segs = map ? segments(map) : null;
      for (const s of steps) {
        const at = segs ? compiledAt(segs, s.line) : { lineNumber: s.line - 1, columnNumber: 0 }; if (!at) continue;
        const r = await send('Debugger.setBreakpoint', { location: { scriptId, ...at } }).catch(() => null);
        if (r?.breakpointId) ours.set(r.breakpointId, s.k);
      }
      if (want === Infinity) await send('Debugger.setBreakpointsActive', { active: false }).catch(() => {});
    };
    ws.onmessage = async (ev) => {
      let m; try { m = JSON.parse(ev.data); } catch { return; }
      if (m.id && pend.has(m.id)) { const p = pend.get(m.id); pend.delete(m.id); return m.error ? p.no(new Error(m.error.message)) : p.ok(m.result); }
      if (m.method === 'Debugger.scriptParsed' && isOurs(m.params.url)) {
        scripts.set(m.params.scriptId, { url: m.params.url, map: m.params.sourceMapURL || null });
        if (!m.params.sourceMapURL) await place(m.params.scriptId);
      }
      if (m.method === 'Debugger.paused' && m.params.reason === 'instrumentation') {
        const id = m.params.data?.scriptId;
        if (id && scripts.has(id)) await place(id);
        await send('Debugger.resume').catch(() => {});
        return;
      }
      if (m.method === 'Debugger.paused') {
        const k = (m.params.hitBreakpoints ?? []).map((b) => ours.get(b)).find((x) => x != null);
        if (k == null || k < want) { if (k != null) save({ status: 'running', at: k }); await send('Debugger.resume').catch(() => {}); return; }
        paused = { send, k };
        save({ status: 'paused', at: k, paused_at: utc() });
      }
    };
    ws.onopen = async () => {
      links.add(link);
      try {
        await send('Runtime.enable'); await send('Debugger.enable');
        await send('Debugger.setInstrumentationBreakpoint', { instrumentation: 'beforeScriptWithSourceMapExecution' });
      } catch { /* a process that ended */ }
      await send('Runtime.runIfWaitingForDebugger').catch(() => {});
    };
    ws.onclose = () => { links.delete(link); if (paused?.send === send) paused = null; };
  };
  const read = (stream, out) => {
    let buf = '';
    stream.on('data', (d) => {
      buf += String(d); let i;
      while ((i = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, i); buf = buf.slice(i + 1);
        const m = /Debugger listening on (ws:\/\/127\.0\.0\.1:\d+\/[\w-]+)/.exec(line);
        if (m) { attach(m[1]); continue; }
        // A process that ended waits for its inspector to let go: let it go (none of them stops in a step).
        if (/^Waiting for the debugger to disconnect/.test(line.trim())) { if (!paused) for (const l of links) l.close(); continue; }
        if (/^(For help, see|Debugger attached|Waiting for the debugger)/.test(line.trim())) continue;
        out.write(`${line}\n`);
      }
    });
  };
  read(child.stdout, process.stdout); read(child.stderr, process.stderr);
  save({ status: 'running' });
  const code = await new Promise((ok) => child.on('exit', (c, sig) => ok(c ?? (sig ? 130 : 1))));
  clearInterval(timer);
  let status = stopped ? 'stopped' : code === 0 ? 'passed' : 'failed';
  const oi = rest.indexOf('--output'), output = oi >= 0 && rest[oi + 1] ? rest[oi + 1] : '.e2e';
  if (!stopped) try { status = JSON.parse(readFileSync(join(suite, output, 'report.json'), 'utf8')).run?.status ?? status; } catch { /* none */ }
  save({ status: 'ended', paused_at: null, ended: { status, code } });
  process.exit(code);
}

if (process.argv[1] && import.meta.url === new URL(`file://${resolve(process.argv[1])}`).href) {
  const what = args[0];
  if (what === 'run') await run();
  else if (what === 'steps') {
    const s = stepsOf(readFileSync(args[1], 'utf8'), args[2] ?? null);
    if (!s) { console.error('step: no such test in the file'); process.exit(1); }
    console.log(JSON.stringify(s.map(({ k, line, code }) => ({ k, line, code }))));
  } else if (what === 'send') {
    const [, dir, ...words] = args; const cmd = words.join(' ').trim();
    if (!dir || !COMMAND.test(cmd)) { console.error('step: a command is next, to <k>, on or stop'); process.exit(2); }
    writeFileSync(join(dir, 'cmd.tmp'), `${cmd}\n`, { mode: 0o600 }); renameSync(join(dir, 'cmd.tmp'), join(dir, 'cmd'));
  } else { console.error('usage: step.mjs run … | steps <file> [<title>] | send <dir> <command>'); process.exit(2); }
}
