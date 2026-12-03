#!/usr/bin/env bash
# Install this OpenCode snapshot into a fresh machine.
# The live ~/.config/opencode is backed up, never deleted.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${HOME}/.config/opencode"
SYSTEMD_DIR="${HOME}/.config/systemd/user"
BACKUP=""

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }

say "OpenCode setup installer"
say "  source: ${REPO_DIR}"
say "  target: ${TARGET}"

if [ ! -d "${REPO_DIR}/skills" ] || [ ! -f "${REPO_DIR}/opencode.json" ]; then
  echo "This does not look like the kp-opencode-setup repo." >&2
  exit 1
fi

# 1. Back up whatever is there.
if [ -e "${TARGET}" ]; then
  BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
  say "Backing up existing config to ${BACKUP}"
  mv "${TARGET}" "${BACKUP}"
fi
mkdir -p "${TARGET}"

# 2. Copy the payload.
say "Copying config, agents, commands, skills, vault, scripts and docs"
for item in AGENTS.md opencode.json model-policy.env pstack-models.md mcp.json \
            package.json package-lock.json agents commands docs scripts skills \
            skill-libraries vendor state; do
  cp -a "${REPO_DIR}/${item}" "${TARGET}/${item}"
done

# 3. Restore the local secret (or create an obvious placeholder).
if [ -n "${BACKUP}" ] && [ -f "${BACKUP}/service.json" ]; then
  cp "${BACKUP}/service.json" "${TARGET}/service.json"
  say "Restored service.json from the previous install"
else
  cp "${REPO_DIR}/service.json.example" "${TARGET}/service.json"
  warn "service.json created from placeholder — set your real password before use"
fi

# 4. Replace the portable __HOME__ placeholder with this machine's home.
say "Rewriting __HOME__ placeholders to ${HOME}"
python3 - "${TARGET}" "${HOME}" <<'PY'
import pathlib, sys
root, home = pathlib.Path(sys.argv[1]), sys.argv[2]
exts = {'.sh', '.md', '.json', '.jsonc', '.env', '.service', '.timer', '.txt'}
for path in root.rglob('*'):
    if not path.is_file() or path.suffix not in exts:
        continue
    try:
        text = path.read_text(encoding='utf-8')
    except (UnicodeDecodeError, OSError):
        continue
    if '__HOME__' in text:
        path.write_text(text.replace('__HOME__', home), encoding='utf-8')
PY

# 5. Executable bits.
find "${TARGET}" -type f -name '*.sh' -exec chmod +x {} +

# 6. Install the systemd user timers that back the RAM / model-watch automation.
say "Installing systemd user timers"
if command -v systemctl >/dev/null 2>&1; then
  mkdir -p "${SYSTEMD_DIR}"
  cp "${REPO_DIR}"/systemd-user/* "${SYSTEMD_DIR}/"
  systemctl --user daemon-reload || warn "systemctl --user daemon-reload failed"
  systemctl --user enable --now free-model-watch.timer reap-idle-playwright.timer \
    || warn "could not enable timers — start them manually once your user bus is available"
else
  warn "systemctl not found; units are in ${REPO_DIR}/systemd-user but were not installed"
fi

say "Done."
printf '\n'
printf 'Next steps:\n'
printf '  1. Set the password in %s/service.json\n' "${TARGET}"
printf '  2. Export NVIDIA_API_KEY (the nvidia provider in opencode.json reads it from the env).\n'
printf '  3. Run `gh auth login` and `opencode` once so plugins install and config is validated.\n'
printf '  4. Check timers: systemctl --user list-timers | grep -E "free-model-watch|reap-idle-playwright"\n'
printf '\n'
if [ -n "${BACKUP}" ]; then
  printf 'Previous config kept at: %s\n' "${BACKUP}"
fi
