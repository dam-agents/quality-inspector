// The preparation of the product (docs/stepping-in.md → The preparation): the one-time set-up a
// person does once per installation — a model provider to connect, a first-run wizard, a tour to
// close — that every test needs before it can reach its criteria. tests/auth.setup.e2e.ts runs it
// for each role right after the sign-in, before it saves the role's session, so it runs once per
// run, on the baseline and on the candidate alike.
//
// Agent-maintained, and only by the operator's word: a step comes here when the operator accepts a
// step-in proposal (`accept M-<k>`, proposal `prepare`). Each step is idempotent — it acts only when
// its screen shows: "If <when>: <then>. Otherwise do nothing." A step never types a credential of its
// own: its params come from the closed list below, which the harness exports (scripts/suite.sh).

type Ctx = {
  agent: { act(instruction: string, options?: { params?: Record<string, string> }): Promise<unknown> };
  app: { open(path: string): Promise<unknown> };
};

type Param = 'model_key' | 'model_base_url' | 'model_kind';

export type Step = {
  id: string;            // the proposal that brought it: 'M-4'
  role: string;          // the role that does it: 'owner'
  page?: string;         // where it starts, a path of the product; '/' when left out
  when: string;          // what the screen shows when the step is due
  then: string;          // what to do; a param by its name in braces: {model_key}
  params?: Param[];
};

// The values a step may use: the model connection lent to the product (lend_model), as its
// placeholder — never a key (docs/profile-contract.md → The `bin/` contract).
const PARAMS: Record<Param, string | undefined> = {
  model_key: process.env.QI_MODEL_KEY,
  model_base_url: process.env.QI_MODEL_BASE_URL,
  model_kind: process.env.QI_MODEL_KIND,
};

export const STEPS: Step[] = [
];

export async function prepare(role: string, ctx: Ctx): Promise<void> {
  for (const step of STEPS.filter((s) => s.role === role)) {
    const params: Record<string, string> = {};
    for (const p of step.params ?? []) {
      const v = PARAMS[p];
      if (!v) throw new Error(`${step.id}: the preparation needs ${p}, and the harness gives none (lend_model?)`);
      params[p] = v;
    }
    await ctx.app.open(step.page ?? '/');
    await ctx.agent.act(`If ${step.when}: ${step.then}. Otherwise do nothing.`, step.params?.length ? { params } : undefined);
  }
}
