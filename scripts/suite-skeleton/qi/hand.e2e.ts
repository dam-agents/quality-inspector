import { test } from '@e2e-dev/web';
import { existsSync } from 'node:fs';

// The product for a person (docs/stepping-through.md → The product for you): the page QI_HAND_PATH of
// the nested product, signed in as QI_HAND_ROLE through the session the sign-in setup saved, live in
// the Browser Panel. Then it only waits — no step, no check — until the person gives the product back
// (scripts/suite.sh back writes QI_HAND_BACK) or the hold ends. The run records nothing: no video, no
// trace, no replay. Part of the definition: scripts/suite.sh copies it into work/suite/qi/ before a run,
// and qi.config.ts lists qi/ only for this run (QI_HAND=1), so no other run ever selects it.
const role = process.env.QI_HAND_ROLE || 'owner';

test('the product for a person', { session: role }, async ({ app }) => {
  await app.open(process.env.QI_HAND_PATH || '/');
  const back = process.env.QI_HAND_BACK ?? '';
  const until = Date.now() + Math.max(60_000, (Number(process.env.QI_STEP_TIMEOUT_MS) || 3_600_000) - 60_000);
  while (Date.now() < until && !(back && existsSync(back))) await new Promise((ok) => setTimeout(ok, 1000));
});
