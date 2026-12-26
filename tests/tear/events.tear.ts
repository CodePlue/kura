import { assert, choice, host, test, type Choice } from "@anomaly/tear/mbt";
import { fileURLToPath } from "node:url";

type Act = {
  op: "replace";
  word: string;
  partial: string;
  typed: string;
  shift: boolean;
  caps: boolean;
  capacity: number;
};

type Reply = { some: boolean; erase: number; count: number };
type Snapshot = Reply & { capacity: number };

class BloodEvents {
  snapshot: Snapshot = { some: false, erase: 0, count: 0, capacity: 0 };
  private readonly executable = fileURLToPath(new URL("./events_host", import.meta.url));

  act(action: Act): Reply {
    const proc = Bun.spawnSync([
      this.executable, action.word, action.partial, action.typed,
      action.shift ? "1" : "0", action.caps ? "1" : "0", String(action.capacity),
    ], { stdout: "pipe", stderr: "pipe" });
    if (proc.exitCode !== 0) {
      throw new Error(`events_host exited ${proc.exitCode}: ${proc.stderr.toString()}`);
    }
    const fields = proc.stdout.toString().trim().split("|");
    if (fields.length !== 3) {
      throw new Error(`events_host returned ${fields.length} fields: ${proc.stdout.toString()}`);
    }
    const some = fields[0] === "1";
    const reply: Reply = {
      some,
      erase: some ? Number(fields[1]) : 0,
      count: some ? Number(fields[2]) : 0,
    };
    this.snapshot = { ...reply, capacity: action.capacity };
    return reply;
  }
}

const events = host<BloodEvents, Act, Reply, Snapshot>({
  open: () => new BloodEvents(),
  act: (app, action) => app.act(action),
  observe: (app) => app.snapshot,
});

function zeroCapacity(): Act {
  return { op: "replace", word: "a", partial: "a", typed: "a", shift: false, caps: false, capacity: 0 };
}
function enoughCapacity(): Act {
  return { ...zeroCapacity(), capacity: 8 };
}

export default test<Act, Record<string, never>, { events: typeof events }>({
  id: "blood-replace-word",
  maxSteps: 6,
  hosts: { events },
  state: () => ({}),
  choices(): Choice<Act>[] {
    return [choice<Act>(zeroCapacity(), 3), choice<Act>(enoughCapacity())];
  },
  act(w, action) {
    w.hosts.events.send(action);
  },
  reply(w, sent, reply) {
    const r = reply as Reply;
    assert(!r.some || r.count > 0, "replace-result-has-space");
  },
  check(w) {
    const s = w.snapshots.events as Snapshot;
    assert(!s.some || s.count <= s.capacity, "replace-output-bound");
  },
});