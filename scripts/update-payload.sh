#!/usr/bin/env bash
# Refresh the vendored payload from the upstream repository.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_URL="${KP_UPSTREAM_URL:-https://github.com/kikundipixel/kp-opencode-setup.git}"
DEST="${1:-${SCRIPT_DIR}/../payload}"
CACHE="${KP_PAYLOAD_CACHE:-${HOME}/.cache/kp-opencode-setup-upstream}"

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

for cmd in git tar; do
  command -v "$cmd" >/dev/null 2>&1 || die "missing prerequisite: $cmd"
done

[ -n "${DEST}" ] && [ "${DEST}" != "/" ] || die "refusing to replace ${DEST}"

say "Updating upstream cache at ${CACHE}"
if [ -d "${CACHE}/.git" ]; then
  git -C "${CACHE}" pull --ff-only
else
  rm -rf "${CACHE}"
  mkdir -p "$(dirname "${CACHE}")"
  git clone --depth 1 "${UPSTREAM_URL}" "${CACHE}"
fi

for required in opencode.json skills agents commands; do
  [ -e "${CACHE}/${required}" ] || die "upstream checkout is missing ${required}"
done

say "Replacing vendored payload at ${DEST}"
rm -rf "${DEST}"
mkdir -p "${DEST}"
(
  cd "${CACHE}"
  git archive --format=tar HEAD
) | (
  cd "${DEST}"
  tar -xf -
)

say "Payload refreshed"
printf '  agents:   %s\n' "$(find "${DEST}/agents" -maxdepth 1 -type f | wc -l)"
printf '  commands: %s\n' "$(find "${DEST}/commands" -maxdepth 1 -type f | wc -l)"
printf '  skills:   %s files\n' "$(find "${DEST}/skills" -type f | wc -l)"
printf '  vault:    %s files\n' "$(find "${DEST}/skill-libraries" -type f | wc -l)"
printf '  total:    %s files\n' "$(find "${DEST}" -type f | wc -l)"
