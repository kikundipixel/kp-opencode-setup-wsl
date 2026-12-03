# kp-opencode-setup-wsl

A self-contained WSL/desktop install of
[kikundipixel/kp-opencode-setup](https://github.com/kikundipixel/kp-opencode-setup).

The upstream repository remains the source of truth. Its payload is vendored
under [`payload/`](payload) so this repository can be browsed, searched and
installed without cloning anything else.

## What is included

`payload/` is a full snapshot of the upstream setup:

- 14 agents and 21 commands
- 238 active skills and the 4,397-file skill vault
- `opencode.json`, MCP configuration, model policy and docs
- systemd units and helper scripts

The installer adds the WSL-specific pieces: dependency bootstrap, path and
line-ending fixes, MCP command paths, missing Chromium libraries, and model-id
mapping.

## Install from WSL

```bash
git clone https://github.com/kikundipixel/kp-opencode-setup-wsl.git \
  ~/.local/share/kp-opencode-setup-wsl
~/.local/share/kp-opencode-setup-wsl/install-wsl.sh
```

The installer copies `payload/` into `~/.config/opencode` after backing up any
existing config, then installs the OpenCode CLI, Playwright MCP with Chromium,
and `uv`/`uvx` into `~/.local`.

## Install from Windows desktop

Run the PowerShell bootstrap:

```powershell
git clone https://github.com/kikundipixel/kp-opencode-setup-wsl.git
.\kp-opencode-setup-wsl\install-desktop.ps1
```

Or, from an existing clone:

```powershell
.\install-desktop.ps1
```

Set `WSL_DISTRO` if your distribution is not named `Ubuntu`:

```powershell
$env:WSL_DISTRO = "Ubuntu-24.04"
.\install-desktop.ps1
```

If PowerShell blocks the script:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-desktop.ps1
```

## Options

```text
./install-wsl.sh [--skip-tools] [--target DIR] [--repo-dir DIR] [--refresh]

  --skip-tools     Install only the configuration, not CLI/MCP tooling.
  --target DIR     Install configuration somewhere other than ~/.config/opencode.
  --repo-dir DIR   Use a different payload directory.
  --refresh        Update the vendored payload from upstream before installing.
```

## Refresh the vendored snapshot

When upstream changes, pull the new payload into this repository and commit it:

```bash
~/.local/share/kp-opencode-setup-wsl/scripts/update-payload.sh
```

Or refresh during an install:

```bash
~/.local/share/kp-opencode-setup-wsl/install-wsl.sh --refresh
```

The updater clones or pulls upstream into `~/.cache/kp-opencode-setup-upstream`
and replaces `payload/` with that snapshot, excluding `.git`.

## What the installer changes for WSL

1. Rewrites `__HOME__` placeholders and converts CRLF to LF.
2. Removes the `/snap/bin/pylsp` LSP block, which does not exist in WSL.
3. Points local MCP commands at `~/.local/bin` and sets the Playwright
   `LD_LIBRARY_PATH`.
4. Remaps stale `opencode-go/*` model ids to currently routable free seats.
5. Copies systemd units, enabling them only when a user bus exists.
6. Installs missing Chromium system libraries into `~/.local/lib/playwright-deps`
   without requiring root.
7. Writes `~/.config/opencode/WSL-SETUP-NOTES.md` with the exact adaptations.

## Model ids

The upstream snapshot uses `opencode-go/deepseek-v4.1-flash` and
`opencode-go/beam-free`. Those ids are not available in a fresh OpenCode CLI
catalog unless the OpenCode Go provider is authenticated. The installer maps
them to free seats:

| Upstream | WSL install |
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

- `opencode mcp list` in OpenCode v2.4.4 may print “No MCP servers configured”
  even when the servers connect. Use `/mcps` inside a session or the log at
  `~/.local/share/opencode/log/opencode.log`.
- The installed `WSL-SETUP-NOTES.md` records what was changed on the machine.
