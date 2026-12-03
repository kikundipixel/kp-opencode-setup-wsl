# kp-opencode-setup

A portable snapshot of a tuned **OpenCode** setup. Clone it on a new laptop, run
one installer, and get back the same agents, PM/Lead Dev workflow, RAM-conscious
Playwright/subagent automation, and full skill vault.

- **Repository:** `kikundipixel/kp-opencode-setup` (private)
- **Snapshot taken:** 2026-11-23
- **Source machine layout:** `~/.config/opencode` plus two user systemd timers

---

## What is in this repo

| Path | What it gives you |
|---|---|
| `AGENTS.md` | Global operating rules, incl. the PM/Dev handoff protocol and the 2-subagent RAM cap |
| `opencode.json` | Model routing, MCP servers (Playwright / Context7 / grep.app / Exa / FHIR), plugins, NVIDIA provider |
| `agents/` | Custom agents — Metis, Prometheus, Momus, Atlas, Socrates, Asclepius, Sisyphus, etc. |
| `commands/` | Custom slash commands (including the Matt/Ask-Matt commands) |
| `skills/` | Active skills and category pointers. Superpowers symlinks were **dereferenced into real copies** so they survive a clone. |
| `skill-libraries/` | The full vault (~4,400 files, 60+ categories). The category-pointer skills index this directory. |
| `scripts/` | `reap-idle-playwright.sh`, `free-model-watch.sh`, plus skill install/refresh helpers |
| `docs/` | `pstack-matt-handoff.md`, `free-model-watch.md` |
| `model-policy.env` | Single source of truth for every model id; read at dispatch time |
| `pstack-models.md` | pstack runtime settings (session hook off) |
| `systemd-user/` | The two timers that make the RAM/model automation actually run |
| `service.json.example` | Placeholder for the one local secret — **never commit the real file** |
| `install.sh` | One-command installer |

**Not included:** `node_modules/` (recreated by OpenCode on first run), machine-generated
state/logs, config backups, and the real `service.json`.

---

## Prerequisites on the new laptop

1. **OpenCode CLI** installed and on `PATH` (the free-model watch unit expects
   `~/.opencode/bin` or `~/.local/bin`).
2. **GitHub CLI** (`gh`) if you want to clone/authenticate with the account.
3. **systemd user session** (`systemd --user` running) for the two timers. Without it,
   the installer still copies everything; you just start the timers later.
4. **Python 3** — used by `install.sh` for path rewriting.
5. An `NVIDIA_API_KEY` in your environment if you use the NVIDIA provider.

---

## Install on a fresh laptop

### 1. Authenticate as `kikundipixel`

```bash
gh auth login
# If you have more than one account:
gh auth switch --user kikundipixel
```

### 2. Clone the repo

HTTPS via `gh`:

```bash
gh repo clone kikundipixel/kp-opencode-setup \
  "${HOME}/.local/share/kp-opencode-setup"
```

Or SSH (only works if this laptop's SSH key is registered on `kikundipixel`):

```bash
git clone git@github.com:kikundipixel/kp-opencode-setup.git \
  "${HOME}/.local/share/kp-opencode-setup"
```

> **Note:** On the source laptop the SSH key belongs to a *different* GitHub
> account (`tibikatech`), which is why pushes from there use the `kikundipixel`
> HTTPS token. On the new laptop, decide which SSH key you want attached to
> `kikundipixel` and use the matching clone method.

### 3. Run the installer

```bash
cd "${HOME}/.local/share/kp-opencode-setup"
./install.sh
```

The installer:
1. Moves any existing `~/.config/opencode` to a timestamped `.backup.<date>` directory.
2. Copies config, agents, commands, skills, the full skill vault, scripts, docs and
   the state placeholder into `~/.config/opencode`.
3. Restores `service.json` from the backup if one existed; otherwise creates one
   from `service.json.example` with an obvious placeholder.
4. Rewrites every `__HOME__` placeholder in the repo to your real home directory.
5. Marks all shell scripts executable.
6. Copies the two systemd units into `~/.config/systemd/user`, reloads, and
   enables/starts both timers.

Nothing is deleted — your previous setup remains in the backup directory.

### 4. Post-install checklist

```bash
# 1. Set your real service password (the repo only ships a placeholder).
nano "${HOME}/.config/opencode/service.json"

# 2. Export the provider key used by opencode.json.
export NVIDIA_API_KEY='...'      # put this in your shell profile

# 3. Let OpenCode install plugins from opencode.json and validate the config.
opencode

# 4. Confirm both timers are active.
systemctl --user list-timers | grep -E 'free-model-watch|reap-idle-playwright'

# 5. Confirm the skill vault landed.
ls "${HOME}/.config/opencode/skill-libraries" | wc -l
ls "${HOME}/.config/opencode/skills" | wc -l
```

If `gh` needs to be usable inside OpenCode sessions, run `gh auth login` once as
well — authentication is per machine and is intentionally not stored in this repo.

---

## What the RAM optimisation actually does

Three pieces work together:

- **Idle Playwright reaper.** `scripts/reap-idle-playwright.sh` is run every
  15 minutes by `systemd-user/reap-idle-playwright.timer` and kills idle
  `playwright-mcp` browser processes. Each dispatched subagent opens its own
  browser, which leaks memory until reaped.
- **Subagent fan-out cap.** `AGENTS.md` caps PStack review fan-out at **2
  concurrent subagents** by default. Raise it only on request.
- **Lean MCP settings.** `opencode.json` starts Playwright headless on `--port 0`,
  with bounded action/navigation timeouts, and uses `--snapshot-mode full` with
  `--image-responses allow`.

Related but separate: `scripts/free-model-watch.sh` +
`systemd-user/free-model-watch.timer` run daily to check that every model id in
`model-policy.env` is still routable and still `$0`. Its state files live in
`~/.config/opencode/state/` and are generated locally.

**Do not run `refresh-superpowers-skills.sh` during a fresh install.** That helper
re-points Superpowers skills at the machine's plugin cache and is meant for *after*
an `opencode plugin update`. This repo ships real directory copies specifically so
the skills work before any plugin cache exists.

---

## What the PM / Lead Dev optimisation needs

- The handoff protocol is documented in `docs/pstack-matt-handoff.md` and
  summarised in `AGENTS.md`: PM plans via the Matt Skills commands
  (`/wayfinder`, `/grill-with-docs`, `/to-spec`, `/to-tickets`); Dev implements,
  debugs and reviews under `pstack-poteto-mode`.
- Announce **"PM phase complete — ready for Dev"** and **"Dev phase complete —
  ready for PM"** at the boundaries.
- The custom agents (`Metis`, `Prometheus`, `Momus`, `Atlas`, `Socrates`,
  `Asclepius`, `Sisyphus`, …) live in `agents/`.
- `pstack-*` skills and the category pointers live in `skills/`; the individual
  skills they point at live in `skill-libraries/`.
- Model routing is centralised in `model-policy.env`. Edit a model id **there**,
  not in individual agent files, and verify with
  `scripts/check-model-alignment.sh`.

---

## Secrets policy

- `service.json` is real, local, and **gitignored**. Only `service.json.example`
  is committed, with a placeholder password.
- `opencode.json` does **not** contain a literal API key. The NVIDIA provider uses
  `{env:NVIDIA_API_KEY}`, so the key stays in your shell environment.
- `gh` tokens, SSH keys and OAuth sessions stay in the OS keyring / `~/.ssh` and
  are never part of this repo.
- Before committing anything, check for leaked values:

```bash
grep -rInE '(gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|nvapi-[A-Za-z0-9_-]{20,})' .
```

If the repo is ever made public, rotate the password in `service.json` first.

---

## Syncing changes back to the repo

The live `~/.config/opencode` is deliberately **not** a git working tree. To
publish a change, copy the edited files into your clone, sanitise them, then
commit:

```bash
REPO="${HOME}/.local/share/kp-opencode-setup"
cp "${HOME}/.config/opencode/AGENTS.md"        "$REPO/AGENTS.md"
cp "${HOME}/.config/opencode/opencode.json"    "$REPO/opencode.json"
# ...repeat for any changed files/directories...

# Replace machine-specific home paths with the portable placeholder.
grep -rlZ "${HOME}" "$REPO" --include='*.md' --include='*.json' --include='*.sh' \
  --include='*.env' --include='*.txt' --include='*.service' --include='*.timer' \
  | xargs -0 -r sed -i "s|${HOME}|__HOME__|g"

cd "$REPO"
git add -A
git commit -m "describe the change"
```

Pushing from a machine whose SSH key is not attached to `kikundipixel` requires
the account's HTTPS token:

```bash
TOKEN="$(gh auth token --user kikundipixel)"
git -C "$REPO" remote set-url origin \
  "https://x-access-token:${TOKEN}@github.com/kikundipixel/kp-opencode-setup.git"
git -C "$REPO" push
git -C "$REPO" remote set-url origin \
  "https://github.com/kikundipixel/kp-opencode-setup.git"
```

The last command removes the token from `.git/config` immediately after the push.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `opencode` reports a bad `instructions` path | A `__HOME__` placeholder survived the installer. Re-run `./install.sh`, or grep the target dir for `__HOME__`. |
| Superpowers skills missing | The plugin cache was refreshed and broke the copies. Run `refresh-superpowers-skills.sh` (only after `opencode plugin update`). |
| Timers not listed | `systemctl --user daemon-reload && systemctl --user enable --now free-model-watch.timer reap-idle-playwright.timer`. Requires a user bus. |
| Playwright processes piling up | Check `systemctl --user status reap-idle-playwright.timer`; run `scripts/reap-idle-playwright.sh` manually. |
| Push rejected as `tibikatech` | The SSH key is the wrong account. Use the HTTPS-token push recipe above. |
| `service.json` contains `REPLACE_WITH…` | Expected after install. Set your real password. |
