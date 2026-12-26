import { assert, choice, host, test, type Choice } from "@anomaly/tear/mbt";
import { fileURLToPath } from "node:url";

const IDLE = 0;
const PRESS = 1;
const REPEAT_DELAY_MS = 500;

type Act =
  | { op: "press"; key: number; repeat: boolean; now: number }
  | { op: "motion" }
  | { op: "leave" }
  | { op: "release" };

type Snapshot = {
  kind: number;
  a: number;
  b: number;
  c: number;
  d: number | null;
  releaseKey: boolean;
  flash: number | null;
  applyGeometry: boolean;
  saveConfig: boolean;
};

type Reply = Pick<Snapshot, "releaseKey" | "flash" | "applyGeometry" | "saveConfig">;
type Transition = { snapshot: Snapshot; reply: Reply };

const INITIAL: Snapshot = {
  kind: IDLE, a: 0, b: 0, c: 0, d: 0,
  releaseKey: false, flash: null, applyGeometry: false, saveConfig: false,
};

function eventArgs(action: Act): string[] {
  switch (action.op) {
    case "press":
      return ["0", String(action.key), action.repeat ? "1" : "0", String(action.now), "0"];
    case "motion":
      return ["3", "0", "0", "0", "0"];
    case "leave":
      return ["4", "0", "0", "0", "0"];
    case "release":
      return ["5", "0", "0", "0", "0"];
  }
}

class BloodInteraction {
  snapshot: Snapshot;
  private readonly executable = fileURLToPath(new URL("./interaction_host", import.meta.url));

  constructor() {
    this.snapshot = this.invoke(INITIAL, { op: "motion" }).snapshot;
  }

  private invoke(current: Snapshot, action: Act): Transition {
    const stateArgs = [
      String(current.kind), String(current.a), String(current.b), String(current.c),
      current.d === null ? "-" : String(current.d),
    ];
    const proc = Bun.spawnSync([this.executable, ...stateArgs, ...eventArgs(action)], {
      stdout: "pipe",
      stderr: "pipe",
    });
    if (proc.exitCode !== 0) {
      throw new Error(`interaction_host exited ${proc.exitCode}: ${proc.stderr.toString()}`);
    }
    const fields = proc.stdout.toString().trim().split("|");
    if (fields.length !== 11) {
      throw new Error(`interaction_host returned ${fields.length} fields: ${proc.stdout.toString()}`);
    }
    const number = (value: string) => Number(value);
    const snapshot: Snapshot = {
      kind: number(fields[0]), a: number(fields[1]), b: number(fields[2]),
      c: number(fields[3]), d: fields[4] === "-" ? null : number(fields[4]),
      releaseKey: fields[7] === "1",
      flash: fields[8] === "-" ? null : number(fields[8]),
      applyGeometry: fields[9] === "1",
      saveConfig: fields[10] === "1",
    };
    const reply: Reply = {
      releaseKey: snapshot.releaseKey,
      flash: snapshot.flash,
      applyGeometry: snapshot.applyGeometry,
      saveConfig: snapshot.saveConfig,
    };
    return { snapshot, reply };
  }

  act(action: Act): Reply {
    const result = this.invoke(this.snapshot, action);
    this.snapshot = result.snapshot;
    return result.reply;
  }
}

const interaction = host<BloodInteraction, Act, Reply, Snapshot>({
  open: () => new BloodInteraction(),
  act: (app, action) => app.act(action),
  observe: (app) => app.snapshot,
});

export default test<Act, Record<string, never>, { interaction: typeof interaction }>({
  id: "blood-interaction",
  maxSteps: 10,
  hosts: { interaction },
  state: () => ({}),
  choices(): Choice<Act>[] {
    return [
      choice<Act>({ op: "press", key: 7, repeat: true, now: 100 }, 2),
      choice<Act>({ op: "motion" }),
      choice<Act>({ op: "leave" }),
      choice<Act>({ op: "release" }),
    ];
  },
  act(w, action) {
    w.hosts.interaction.send(action);
  },
  reply(w, sent, reply) {
    const r = reply as Reply;
    assert(!r.releaseKey || r.flash !== null, "release-key-flash");
  },
  check(w) {
    const s = w.snapshots.interaction as Snapshot;
    if (s.kind === PRESS && s.d !== null) {
      assert(s.d === s.b + REPEAT_DELAY_MS, "repeat-deadline", `${s.d} != ${s.b + REPEAT_DELAY_MS}`);
    }
  },
});