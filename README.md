# kp-opencode-setup-wsl

A thin WSL/desktop overlay for
[kikundipixel/kp-opencode-setup](https://github.com/kikundipixel/kp-opencode-setup).

The upstream repository remains the single source of truth for agents, commands,
skills, the skill vault, model policy and documentation. This repository adds the
WSL-specific installer, tool bootstrap and adaptations needed to run that setup
from a Windows desktop through WSL2.

## Why an overlay

- No duplicated 66 MB skill vault.
- Upstream changes flow in with one `git pull` when the installer runs.
- WSL fixes stay separate from the portable Linux snapshot.

## What the installer does

1. Clones or updates the upstream snapshot into
   `~/.local/share/kp-opencode-setup`.
2. Backs up any existing `~/.config/opencode` before replacing it.
3. Copies the full payload into `~/.config/opencode`.
4. Rewrites `__HOME__` placeholders and converts CRLF to LF.
5. Removes the `/snap/bin/pylsp` LSP block, which does not exist in WSL.
6. Points the local MCP commands at user-level installs and sets the Playwright
   library path.
7. Remaps stale `opencode-go/*` model ids to currently routable free seats.
8. Copies the systemd units, but only enables them when a user bus exists.
9. Installs the OpenCode CLI, Playwright MCP with Chromium, and `uv`/`uvx`.
10. Writes `~/.config/opencode/WSL-SETUP-NOTES.md` with the exact adaptations and
    remaining manual steps.

## Requirements

- Windows 10/11 with WSL2 and a Linux distribution (Ubuntu recommended).
- `git`, `python3`, `curl` and `node`/`npm` inside WSL.
- Internet access for the upstream clone, OpenCode CLI, Playwright Chromium and
  `uv` downloads.

The installer does not need root. It extracts the few Chromium system libraries
WSL lacks into `~/.local/lib/playwright-deps` instead of calling `apt`.

## Install from WSL

```bash
git clone https://github.com/kikundipixel/kp-opencode-setup-wsl.git \
  ~/.local/share/kp-opencode-setup-wsl
~/.local/share/kp-opencode-setup-wsl/install-wsl.sh
```

Then open a new WSL terminal and run:

```bash
cd /path/to/your/project
opencode
```

## Install from Windows desktop

Run the PowerShell bootstrap:

```powershell
.\install-desktop.ps1
```

It clones or updates this repository inside WSL and runs `install-wsl.sh`.
Set `WSL_DISTRO` if your distribution is not named `Ubuntu`:

```powershell
$env:WSL_DISTRO = "Ubuntu-24.04"
.\install-desktop.ps1
```

If PowerShell blocks the script, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-desktop.ps1
```

## Options

```text
./install-wsl.sh [--skip-tools] [--target DIR] [--repo-dir DIR]

  --skip-tools     Install only the configuration, not CLI/MCP tooling.
  --target DIR     Install configuration somewhere other than ~/.config/opencode.
  --repo-dir DIR   Use a different upstream checkout.
```

## Model ids

The upstream snapshot uses `opencode-go/deepseek-v4.1-flash` and
`opencode-go/beam-free`. Those ids are not available in a fresh OpenCode CLI
catalog unless the OpenCode Go provider is authenticated. The installer therefore
maps them to free seats:

| Upstream | WSL overlay |
|---|---|
| `opencode-go/deepseek-v4.1-flash` | `opencode/deepseek-v4.1-flash-free` |
| `opencode-go/beam-free` | `opencode/big-pickle` |

If you authenticate OpenCode Go, restore the original ids in
`~/.config/opencode/model-policy.env`, `opencode.json` and `agents/*.md`.

## Manual post-install steps

1. Set the password in `~/.config/opencode/service.json`.
2. Optionally export `NVIDIA_API_KEY` for the `nvidia/*` models.
3. A local FHIR endpoint is expected at `http://127.0.0.1:8787/fhir`; without it,
   the FHIR MCP tools fail.
4. systemd timers only run in a WSL distribution with systemd enabled. The units
   are copied but not enabled by default.

## Notes

- The installed copy of `WSL-SETUP-NOTES.md` records what was changed on the
  machine.
- `opencode mcp list` in OpenCode v2.4.4 may print “No MCP servers configured”
  even when the servers connect. Use `/mcps` inside a session or the log at
  `~/.local/share/opencode/log/opencode.log`.
