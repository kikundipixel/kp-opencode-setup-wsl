#!/usr/bin/env bash
# WSL/desktop installer with a vendored kp-opencode-setup snapshot.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_URL="${KP_UPSTREAM_URL:-https://github.com/kikundipixel/kp-opencode-setup.git}"
PAYLOAD_DIR="${KP_PAYLOAD_DIR:-}"
if [ -z "${PAYLOAD_DIR}" ]; then
  if [ -d "${SCRIPT_DIR}/payload" ]; then
    PAYLOAD_DIR="${SCRIPT_DIR}/payload"
  else
    PAYLOAD_DIR="${KP_REPO_DIR:-${HOME}/.local/share/kp-opencode-setup}"
  fi
fi
TARGET="${KP_CONFIG_DIR:-${HOME}/.config/opencode}"
SYSTEMD_DIR="${HOME}/.config/systemd/user"
SKIP_TOOLS=0
REFRESH=0
BACKUP=""

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: ./install-wsl.sh [options]

  --skip-tools     Install only the configuration, not CLI/MCP tooling.
  --target DIR     Install configuration somewhere other than ~/.config/opencode.
  --repo-dir DIR   Use a different payload directory.
  --refresh        Update the vendored payload from upstream before installing.
  -h, --help       Show this help.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --skip-tools) SKIP_TOOLS=1; shift ;;
    --target) TARGET="${2:?--target needs a directory}"; shift 2 ;;
    --repo-dir|--payload-dir) PAYLOAD_DIR="${2:?$1 needs a directory}"; shift 2 ;;
    --refresh) REFRESH=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done

for cmd in python3 curl; do
  command -v "$cmd" >/dev/null 2>&1 || die "missing prerequisite: $cmd"
done

say "WSL OpenCode installer"
say "  upstream: ${UPSTREAM_URL}"
say "  payload:  ${PAYLOAD_DIR}"
say "  target:   ${TARGET}"

if [ "${REFRESH}" -eq 1 ]; then
  say "Refreshing vendored payload from upstream"
  "${SCRIPT_DIR}/scripts/update-payload.sh" "${PAYLOAD_DIR}"
elif [ ! -d "${PAYLOAD_DIR}" ]; then
  command -v git >/dev/null 2>&1 || die "missing prerequisite: git"
  say "Fetching upstream snapshot"
  mkdir -p "$(dirname "${PAYLOAD_DIR}")"
  git clone --depth 1 "${UPSTREAM_URL}" "${PAYLOAD_DIR}"
else
  say "Using vendored snapshot"
fi

for required in opencode.json skills agents commands; do
  [ -e "${PAYLOAD_DIR}/${required}" ] || die "payload is missing ${required}"
done

if [ -e "${TARGET}" ]; then
  BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
  say "Backing up existing config to ${BACKUP}"
  mv "${TARGET}" "${BACKUP}"
fi
mkdir -p "${TARGET}" "${SYSTEMD_DIR}"

say "Copying payload"
ITEMS=(
  AGENTS.md README.md opencode.json model-policy.env pstack-models.md mcp.json
  package.json package-lock.json agents commands docs scripts skills
  skill-libraries vendor state check-model-price.sh install-mattpocock-skills.sh
  refresh-superpowers-skills.sh
)
for item in "${ITEMS[@]}"; do
  [ -e "${PAYLOAD_DIR}/${item}" ] || die "missing payload item: ${item}"
  cp -a "${PAYLOAD_DIR}/${item}" "${TARGET}/${item}"
done

if [ -n "${BACKUP}" ] && [ -f "${BACKUP}/service.json" ]; then
  cp "${BACKUP}/service.json" "${TARGET}/service.json"
  say "Restored service.json from the previous install"
else
  cp "${PAYLOAD_DIR}/service.json.example" "${TARGET}/service.json"
  warn "service.json is a placeholder — set a real local password before use"
fi

say "Applying WSL adaptations"
python3 "${SCRIPT_DIR}/scripts/adapt-wsl.py" "${TARGET}" "${HOME}"

say "Marking shell scripts executable"
find "${TARGET}" -type f -name '*.sh' -exec chmod +x {} +

say "Copying systemd units"
cp "${PAYLOAD_DIR}"/systemd-user/* "${SYSTEMD_DIR}/" 2>/dev/null || true
if systemctl --user is-system-running >/dev/null 2>&1; then
  systemctl --user daemon-reload || true
  systemctl --user enable --now free-model-watch.timer reap-idle-playwright.timer \
    || warn "could not enable systemd timers"
else
  warn "systemd user bus unavailable; units copied but inactive"
fi

if [ "${SKIP_TOOLS}" -eq 1 ]; then
  warn "skipping OpenCode CLI, Playwright and uv installation (--skip-tools)"
else
  "${SCRIPT_DIR}/scripts/install-tools.sh" || warn "tool installation did not complete"
fi

cat > "${TARGET}/WSL-SETUP-NOTES.md" <<'EOF'
# WSL port notes

Installed from `kikundipixel/kp-opencode-setup-wsl` (vendored snapshot of
`kikundipixel/kp-opencode-setup`, 2026-11-23) on this machine.

## What was installed
- Full vendored payload in `~/.config/opencode`.
- OpenCode CLI in `~/.opencode/bin` (installed by the installer when absent).
- `playwright-mcp` with Chromium, and `uv`/`uvx` in `~/.local/bin`.
- Plugins from the payload's `opencode.json` are installed by OpenCode on first run.

## Adaptations made for this machine
- `__HOME__` placeholders rewritten to the current home directory.
- CRLF converted to LF; shell scripts marked executable.
- `lsp.pylsp` removed: `/snap/bin/pylsp` does not exist in WSL.
- systemd user units copied, but not enabled when no user bus is available.
- `service.json` is a placeholder unless a previous install had one.
- Model ids remapped because `opencode-go/*` is not in the default CLI catalog:
  - `opencode-go/deepseek-v4.1-flash` -> `opencode/deepseek-v4.1-flash-free`
  - `opencode-go/beam-free` -> `opencode/big-pickle`
  Restore the original ids after authenticating OpenCode Go if preferred.
- Local MCP commands use absolute user-level paths; Playwright receives an
  `LD_LIBRARY_PATH` for the libraries WSL does not provide.

## To start using it
1. Open a new WSL terminal so PATH changes apply.
2. Set the password in `~/.config/opencode/service.json`.
3. Optional: export `NVIDIA_API_KEY` for the `nvidia/*` models.
4. Run `opencode` inside a project.
5. If systemd is enabled in WSL:
   `systemctl --user daemon-reload && systemctl --user enable --now free-model-watch.timer reap-idle-playwright.timer`

## Known gaps
- `opencode mcp list` may report no servers even when they connect; use `/mcps`
  in a session or `~/.local/share/opencode/log/opencode.log`.
- FHIR tools need a local endpoint at `http://127.0.0.1:8787/fhir`.
- The free-model watch and Playwright reaper only run when their timers are active.
EOF

printf '\n'
say "Done"
printf '  agents:   %s\n' "$(find "${TARGET}/agents" -maxdepth 1 -type f | wc -l)"
printf '  commands: %s\n' "$(find "${TARGET}/commands" -maxdepth 1 -type f | wc -l)"
printf '  skills:   %s\n' "$(find "${TARGET}/skills" -type f | wc -l)"
printf '  vault:    %s files\n' "$(find "${TARGET}/skill-libraries" -type f | wc -l)"
printf '  total:    %s files\n' "$(find "${TARGET}" -type f | wc -l)"
[ -z "${BACKUP}" ] || printf '  backup:   %s\n' "${BACKUP}"
printf '\nNext: open a new WSL terminal, then run `opencode` inside a project.\n'
