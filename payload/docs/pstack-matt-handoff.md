# PM / Dev handoff: Matt Skills + pstack

This file is the full protocol. The short pointer in `~/.config/opencode/AGENTS.md` is authoritative for precedence; this file is the detail.

## Roles

- PM (Matt Skills): decides when. Owns scope, sequencing, specs and tickets.
- Dev (pstack): decides how. Owns implementation, debugging and review through pstack's principles and playbooks.

## PM phase

Commands: `/wayfinder`, `/grill-with-docs`, `/to-spec`, `/to-tickets`.
Prerequisite: run `/setup-matt-pocock-skills` once inside the target repo before `/to-spec` or `/to-tickets`.
Rules: plan only; do not write implementation code. Dev advises on feasibility.
For interview commands, announce the handoff only after I say the understanding is shared.

### Sequence (verified 2026-11-23, tibikatech/fhir-bridge-v1)

1. `/grill-with-docs` — dispatches `grilling` + `domain-modeling`; produces the glossary and ADRs. Do not hand off at the end of grilling.
2. `/to-spec` — propose the test seams, get confirmation, then publish the spec with the `ready-for-agent` label.
3. `/to-tickets` — draft tracer-bullet slices with blocking edges, quiz me on granularity and edges, then publish one issue per ticket.
4. Commit and push the resulting glossary/ADRs.
5. Link every published issue to the session — see **Tracker publication** below.
6. Announce the handoff and stop. The handoff comes only after the spec and all tickets are published and linked; announcing it at the end of grilling is premature.

### Tracker publication (GitHub)

Verified on the first end-to-end run; issues #1–#12 in `tibikatech/fhir-bridge-v1` were linked retroactively after the Session sidebar came up empty.

- Issues created with `gh issue create` are **not** attached to the OpenChamber session automatically. After publishing a spec or tickets, call `session.link` for **every** issue: action `session.link`, `parameters.link = {url, title, kind: "issue", identifier: "#N"}`. Publication is incomplete until every issue is linked.
- Verify each canonical triage label exists on the tracker before publishing. A repo may document all five while the tracker has only the defaults; create any missing one first with `gh label create` (the run had to create `ready-for-agent` before publication succeeded).
- GitHub native blocking edges need the blocker's **numeric database id**, not its issue number: `gh api repos/OWNER/REPO/issues/N --jq .id`, then set the edge with `POST .../issues/CHILD/dependencies/blocked_by -F issue_id=<id>`.

End with: "PM phase complete — ready for Dev".

## Dev phase

Triggers: `/implement`, `/implement-spec`, `/tdd`, `/improve-codebase-architecture`, `/diagnosing-bugs`, `/code-review`. Matt's `/handoff` is a separate conversation-summary skill and does not trigger the PM/Dev switch.
Action: load the `pstack-poteto-mode` skill with the `skill` tool (ID `pstack-poteto-mode`). It selects a playbook and routes to `pstack-how`, `pstack-why`, `pstack-architect`, `pstack-arena`, `pstack-tdd` and other `pstack-*` skills as needed. Invoke by name; do not assume a `/pstack:poteto-mode` slash command until verified in this harness.
Rules: pstack's principles and playbooks are the technical standard. Do not substitute hand-written conventions.
End with: "Dev phase complete — ready for PM".

## Hybrid authority

Runtime evidence can overturn a ticket's technical approach. Record the disagreement and its evidence in the reply. Crossing the ticket's scope boundary requires an explicit stop-and-ask before continuing. Never silently expand.

## Precedence

`~/.config/opencode/AGENTS.md` (including the no-implementation-during-interviews rule) and `~/.config/opencode/model-policy.env` take precedence over pstack role-model defaults. pstack-driven dispatches use DISPATCH_MODEL from `model-policy.env`; pstack's sonnet/opus/fable defaults are Claude aliases and do not apply on OpenCode. Parent-model inheritance is forbidden.

## Harness caveats

- `reflect`'s transcript finder is Claude-specific: use `opencode session export <id> > <file>` from the session directory instead.
- A Claude `subagent_type` names a role, not an OpenCode agent ID. Choose an available agent and put the absolute path to `poteto-mode/SKILL.md` in its brief.
- Auto-routing is disabled via `session hook: off`; Dev must be invoked explicitly at handoff. The off-switch reads `$XDG_CONFIG_HOME/opencode/pstack-models.md` (default `~/.config/opencode/pstack-models.md`) and fails open to routing enabled when that file is missing, so keep the sheet in place and re-check it after any config-path change.
