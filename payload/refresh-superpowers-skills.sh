#!/usr/bin/env bash
# Re-point the superpowers skill symlinks in ~/.config/opencode/skills at the
# newest installed copy. The plugin lives in a version/install-hashed cache
# directory, so after `opencode plugin update` (or any superpowers update) the
# existing symlinks dangle. Run this to refresh them.
#
# Why this exists: OpenCode's plugin registers the superpowers skills only at
# runtime. OpenChamber builds its skill list from OpenCode's /api/skill with a
# short timeout and falls back to a disk scan; a dangling/absent symlink means
# the fallback (and OpenCode's own disk discovery) loses those skills.
set -euo pipefail

DEST="${HOME}/.config/opencode/skills"
CACHE_ROOT="${HOME}/.cache/opencode/npm"

mkdir -p "$DEST"

# Newest superpowers package 'skills' dir across git cache installs.
src="$(find "$CACHE_ROOT" -maxdepth 7 -type d -path '*node_modules/superpowers/skills' -printf '%T@ %p\n' 2>/dev/null \
  | sort -nr | head -n1 | cut -d' ' -f2-)"

if [ -z "${src:-}" ] || [ ! -d "$src" ]; then
  echo "refresh-superpowers-skills: no superpowers skills dir found under $CACHE_ROOT" >&2
  exit 1
fi

echo "source: $src"

# Drop previous links that point into the superpowers cache (handles renames
# and a changed target after an update).
for link in "$DEST"/*; do
  [ -L "$link" ] || continue
  target="$(readlink "$link" || true)"
  case "$target" in
    *node_modules/superpowers/skills/*) rm -f "$link" ;;
  esac
done

count=0
for d in "$src"/*/; do
  [ -f "${d}SKILL.md" ] || continue
  name="$(basename "$d")"
  ln -sfn "$d" "$DEST/$name"
  count=$((count + 1))
done

echo "linked ${count} superpowers skill(s) into $DEST"
