// The config every run of scripts/suite.sh uses (`--config qi.config.ts`): the suite's own e2e.config.ts,
// unchanged, plus what belongs to the definition, not to the suite — scripts/suite.sh copies this file
// over work/suite/qi.config.ts before each run, as it does lib/criterion.ts:
//
// - The live feed (docs/catalog.md → The server → Now): each event of the run, as one short JSON line,
//   into QI_LIVE_FILE (`.e2e/runs/<label>/live.jsonl`), so the dashboard shows the test and the step that
//   run now. Only what the dashboard shows: the test's title and file, each step's api, its words (cut to
//   300 characters), its result and time. e2e redacts its own secrets before an event is built; a value of
//   a credential the shell exported (a name with PASSWORD, TOKEN, SECRET or KEY, or E2E_SANDBOX_…) is
//   masked here too, as lib/secrets.mjs masks the run's files after it.
//   A reporter never changes a run's outcome, and it leaves the replay cache valid (e2e docs → Reporters).
// - A run one step at a time (scripts/step.mjs, docs/stepping-through.md): QI_STEP_TIMEOUT_MS is its time
//   limit — a paused step counts in a test's time — and its replay cache is read-only, so what a person
//   did by hand during the run never becomes a recording. A test's own `timeout` still wins.
// - The product for a person (docs/stepping-through.md → The product for you): QI_HAND adds qi/*.e2e.ts
//   to the tests, the test that opens the product signed in and waits.
import { appendFileSync } from 'node:fs';
import type { E2EConfig, Reporter } from 'e2e';
import base from './e2e.config.ts';

const feed = process.env.QI_LIVE_FILE;
const stepMs = Number(process.env.QI_STEP_TIMEOUT_MS) || 0;
const hand = process.env.QI_HAND === '1';

const SECRET = /(^|_)(PASSWORD|TOKEN|SECRET|KEY)|^E2E_SANDBOX_/i;
const secrets = () => Object.entries(process.env)
  .filter(([k, v]) => SECRET.test(k) && typeof v === 'string' && v.length >= 4)
  .flatMap(([, v]) => [v as string, JSON.stringify(v).slice(1, -1), encodeURIComponent(v as string)])
  .sort((a, b) => b.length - a.length);
let masks: string[] | null = null;
const said = (s: unknown, n = 300): string | undefined => {
  if (typeof s !== 'string') return undefined;
  masks ??= secrets();
  return masks.reduce((t, v) => t.split(v).join('***'), s).replace(/[\u0000-\u001f\u007f]/g, ' ').slice(0, n);
};

// One event, as the dashboard needs it; null for an event it does not show.
function slim(e: any): object | null {
  const at = { seq: e.seq, at: e.at, type: e.type };
  switch (e.type) {
    case 'run-started': return at;
    case 'plan': return { ...at, total: e.total };
    case 'test-started': return { ...at, test: e.testId, title: said(e.title, 200), file: said(e.file, 200) };
    case 'step': {
      const p = e.progress ?? {};
      if (p.phase !== 'start' && p.phase !== 'end') return null;
      return { ...at, test: e.testId, phase: p.phase, api: said(p.api, 60), label: said(p.label), status: p.status,
        ms: p.durationMs, index: p.identity?.stepIndex, attempt: p.identity?.attemptIndex };
    }
    case 'test-finished': return { ...at, test: e.result?.test?.id ?? e.result?.id, status: e.result?.status };
    case 'run-finished': return { ...at, status: e.status };
    default: return null;
  }
}
const live: Reporter = {
  name: 'qi-live',
  onEvent(e) {
    if (!feed) return;
    try { const s = slim(e); if (s) appendFileSync(feed, `${JSON.stringify(s)}\n`, { mode: 0o600 }); } catch { /* the feed is never the run */ }
  },
};

const cacheOf = (c: unknown) => (typeof c === 'string' ? { mode: c } : (c && typeof c === 'object' ? c : {}));
export default {
  ...base,
  ...(hand ? { tests: [...(Array.isArray(base.tests) ? base.tests : base.tests ? [base.tests] : ['tests/**/*.e2e.ts']), 'qi/*.e2e.ts'] } : {}),
  reporters: [...(base.reporters ?? ['list']), live],
  ...(stepMs > 0 ? { timeout: stepMs, cache: { ...cacheOf(base.cache), mode: 'read-only' } } : {}),
} satisfies E2EConfig;
