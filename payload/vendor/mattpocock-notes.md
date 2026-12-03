# Matt Pocock skills — OpenCode install notes

Installed by `~/.config/opencode/install-mattpocock-skills.sh`.
Vendor clone: `~/.config/opencode/vendor/mattpocock-skills` (pinned tag `v1.3.1`).
Manifests (what the installer owns): `mattpocock-manifest.txt`, `mattpocock-commands.txt`.

## Invocation model

Matt's skills split into *user-invoked* (`disable-model-invocation: true`) and
*model-invoked*. OpenCode v2.0.29 reads `disable-model-invocation` and
`metadata.opencode/autoinvoke`; it does **not** implement `metadata.opencode/slash`,
so the installer also writes a thin command wrapper per user-invoked skill.

- **Auto-firing (7)** — appear in the model's `<available_skills>`:
  `prototype`, `domain-modeling`, `codebase-design`, `pr`, `wizard`, `grilling`,
  `writing-for-agents`.
- **User-invoked (20)** — hidden from the model; reach them by typing `/<name>`:
  `ask-matt`, `grill-with-docs`, `triage`, `improve-codebase-architecture`,
  `setup-matt-pocock-skills`, `to-spec`, `to-tickets`, `implement`, `implement-spec`,
  `wayfinder`, `retro`, `grill-me`, `handoff`, `teach`, `to-questionnaire`, `wait-what`,
  and the four we demoted: `tdd`, `code-review`, `diagnosing-bugs`, `research`.

## Demoted skills (why the four are user-only)

These duplicate skills already in the harness, so they are kept out of auto-selection to
avoid mushy routing. Each still loads by exact name when another skill calls it
(e.g. `implement` calls `tdd` and `code-review`), and each is reachable as `/tdd` etc.

| mattpocock | overlaps |
| --- | --- |
| `tdd` | superpowers `test-driven-development` |
| `code-review` | `requesting-code-review` / `receiving-code-review` |
| `diagnosing-bugs` | `systematic-debugging` |
| `research` | the `librarian` agent / research library |

## Sub-agent mapping

Matt's skills say "sub-agent" generically. On OpenCode:

- Fact-finding dispatches (`grilling`) → the `subagent` tool with `agent: "explore"`.
- `code-review` issues **two parallel** sub-agents (Standards + Spec) → two `subagent`
  calls in the same turn.
- `codebase-design`'s DESIGN-IT-TWICE → parallel `subagent` calls, one per design.

## Refresh / update

- Same tag, latest copy: re-run the installer (idempotent).
- Newer tag: edit `PIN="v1.3.1"` in the installer, then re-run. The installer replaces
  only the skills and wrappers named in its manifests; superpowers symlinks and the
  `*-category-pointer` skills are never touched.

## Uninstall

```
for n in $(grep -v '^#' ~/.config/opencode/vendor/mattpocock-manifest.txt); do rm -rf ~/.config/opencode/skills/"$n"; done
for n in $(grep -v '^#' ~/.config/opencode/vendor/mattpocock-commands.txt); do rm -f ~/.config/opencode/commands/"$n".md; done
rm -rf ~/.config/opencode/vendor/mattpocock-skills ~/.config/opencode/vendor/mattpocock-*.txt
```

## Per-repo setup (run on demand — NOT part of the install)

`/setup-matt-pocock-skills` runs **in whichever repo you are working in** and:

- writes `docs/agents/issue-tracker.md`, `docs/agents/domain.md`, and (if the `triage`
  skill is installed) `docs/agents/triage-labels.md`;
- adds an `## Agent skills` block to that repo's `CLAUDE.md` or `AGENTS.md`;
- may create tracker labels via `gh` / `glab`.

These files are project policy — **commit them** in the target repo. Never run it from the
installer.

## Licence

Upstream is MIT; the `LICENSE` file is retained in the vendor clone.
