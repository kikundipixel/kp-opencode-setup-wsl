# Global rules (personal)

Applies to every OpenCode session. Keep it short — anything long belongs in a skill or in a
project's own `AGENTS.md`.

## Interview / grilling flows: do not implement early

When a flow is *interviewing me* to build shared understanding — `grilling`, `grill-me`,
`grill-with-docs`, or the question rounds inside `triage` / `retro` — do **not** start
implementing, scaffolding, or editing files until I explicitly say the understanding is shared.

The failure this guards against: a model that "finishes" the interview by writing a short
summary **plus a first implementation**. That is not a finished interview. Ask the next round
of questions instead, and stop.

## Model policy

**One source:** `~/.config/opencode/model-policy.env` holds every model id in this setup.
Read it **at dispatch time** — a policy snapshotted at session start goes stale the moment a
model goes free or a price changes.

- **Dispatched subagent** → `DISPATCH_MODEL` from that file. Always — including where a skill
  says *"dispatch on the most capable available model"* (the SDD whole-branch review,
  architecture/design work), and including subagents spawned by pstack playbooks. A dispatch that
  inherits a strong primary agent's model is a bug, not a default; pstack's sonnet/opus/fable
  defaults are Claude aliases and do not apply on OpenCode.
- **Strong seat** — `Socrates - Deep Interrogator` and `Asclepius - Diagnostician` —
  → `STRONG_MODEL`. The strong seat is for the primary agents you talk to, not for delegated work.
- **Harness default and implementation work** → `HARNESS_MODEL` / `IMPLEMENT_MODEL`, and every implementation session opened through OpenChamber's `session.create` uses `IMPLEMENT_AGENT` (`Sisyphus - ultraworker`). OpenChamber falls back to `build` when no agent is passed, so pass it explicitly.

Every dispatch uses `DISPATCH_MODEL` from that file. An ad-hoc substitute is how reviews end
up spread across four different models.

`DISPATCH_MODEL` is a cost substitution, justified only while it is $0. Check before relying
on it:

```bash
~/.config/opencode/check-model-price.sh              # exits 1 once it stops being free
~/.config/opencode/scripts/check-model-alignment.sh   # live routing vs this policy
```

When the free model stops being $0, set `DISPATCH_MODEL` and `STRONG_MODEL` to
`FALLBACK_MODEL` **in that one file**. Nothing else names a model.

A daily user timer (`free-model-watch.timer`) checks every id this file names: routable, and
still $0 for the keys listed in `FREE_SEATS`. When it notifies, the fix is the same one edit —
point the offending key at `FALLBACK_MODEL` here. Run it by hand with
`~/.config/opencode/scripts/free-model-watch.sh --check` (`--scan` lists new free ids).
Design record: `~/.config/opencode/docs/free-model-watch.md`.

## PM / Dev handoff (Matt Skills + pstack)

The Matt Skills commands (`/wayfinder`, `/grill-with-docs`, `/to-spec`, `/to-tickets`) are the PM
phase; the `pstack-poteto-mode` skill is the Dev phase. Full protocol:
`~/.config/opencode/docs/pstack-matt-handoff.md`.

- PM plans; Dev implements, debugs and reviews. Never write implementation code during a PM phase.
- Announce "PM phase complete — ready for Dev" and stop. Start the Dev phase only when I ask.
  Say "Dev phase complete — ready for PM" when finished.
- Hybrid authority: Dev may challenge a ticket with runtime evidence, but must stop and ask
  before crossing its scope. Never silently expand.
- During Dev, load `pstack-poteto-mode`; its principles and playbooks are the technical standard.
  Do not substitute hand-written conventions.
- Model routing follows `~/.config/opencode/model-policy.env`. The pstack sheet only disables
  auto-routing.

## Resource limits (8 GiB laptop)

Cap PStack review fan-out at **2 concurrent subagents** by default. Raise it only if I ask
explicitly. Each extra subagent session opens a local `playwright-mcp` browser that leaks RAM
until `reap-idle-playwright.timer` clears it, and swap fills fast on this machine.
