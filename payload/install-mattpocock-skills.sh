#!/usr/bin/env bash
# Install / refresh Matt Pocock's skills (github.com/mattpocock/skills) into the
# OpenCode harness.
#
# What it does
#   1. Ensures a vendor clone of the repo at a pinned tag (default v1.3.1).
#   2. Generates managed copies of every skill under ~/.config/opencode/skills/.
#   3. Injects `metadata.opencode/autoinvoke: "false"` into the skills we demote to
#      user-invoked (they duplicate existing harness skills).
#   4. Because OpenCode v2.0.29 does NOT expose skills as slash commands, writes a
#      thin command wrapper in ~/.config/opencode/commands/ for every user-invoked
#      skill so the human can reach it as /<name>.
#   5. Records what it owns in two manifests so a re-run replaces only its own files
#      and never touches superpowers symlinks or the *-category-pointer skills.
#
# Re-run any time; to move to a newer upstream tag, bump PIN and re-run.
set -euo pipefail

REPO_URL="https://github.com/mattpocock/skills.git"
PIN="v1.3.1"

BASE="${HOME}/.config/opencode"
VENDOR="${BASE}/vendor/mattpocock-skills"

mkdir -p "${BASE}/vendor" "${BASE}/skills" "${BASE}/commands"

# 1. Vendor clone at the pin.
if [ -d "${VENDOR}/.git" ]; then
  git -C "${VENDOR}" fetch --quiet --tags --depth 1 origin || true
  if ! git -C "${VENDOR}" checkout --quiet --detach "${PIN}" 2>/dev/null; then
    rm -rf "${VENDOR}"
    git clone --quiet --depth 1 --branch "${PIN}" "${REPO_URL}" "${VENDOR}"
  fi
else
  git clone --quiet --depth 1 --branch "${PIN}" "${REPO_URL}" "${VENDOR}"
fi

# 2-5. Copy, transform, wrap, record.
exec python3 - "${VENDOR}" "${BASE}" <<'PY'
import json, re, shutil, subprocess, sys
from pathlib import Path

vendor = Path(sys.argv[1])
base = Path(sys.argv[2])
dest = base / "skills"
cmddir = base / "commands"
vdir = base / "vendor"
skill_manifest = vdir / "mattpocock-manifest.txt"
cmd_manifest = vdir / "mattpocock-commands.txt"

# Model-invoked upstream skills we demote to user-invoked because they duplicate
# existing harness skills (see OPENCODE-NOTES.md).
DEMOTE = {"tdd", "code-review", "diagnosing-bugs", "research"}


def read_manifest(p):
    if not p.exists():
        return []
    return [l.strip() for l in p.read_text().splitlines()
            if l.strip() and not l.startswith("#")]


# Remove only what we previously installed.
for name in read_manifest(skill_manifest):
    shutil.rmtree(dest / name, ignore_errors=True)
for name in read_manifest(cmd_manifest):
    (cmddir / f"{name}.md").unlink(missing_ok=True)


def split_frontmatter(text):
    if not text.startswith("---\n"):
        raise ValueError("missing frontmatter")
    end = text.index("\n---", 3)
    front = text[4:end]          # text[0:4] == "---\n"
    body = text[end + 4:]        # starts at the newline after the closing fence
    return front, body


def value(front, key):
    m = re.search(rf'^{re.escape(key)}:[ \t]*(.+?)[ \t]*$', front, re.M)
    return m.group(1).strip().strip('"') if m else None


dest.mkdir(parents=True, exist_ok=True)
cmddir.mkdir(parents=True, exist_ok=True)

installed, auto, wrapped = [], [], []
for bucket in ("engineering", "productivity"):
    bdir = vendor / "skills" / bucket
    for d in sorted(p for p in bdir.iterdir() if p.is_dir()):
        sm = d / "SKILL.md"
        if not sm.exists():
            continue
        name = d.name
        front, body = split_frontmatter(sm.read_text())

        have = value(front, "name")
        if have != name:
            sys.exit(f"ERROR: frontmatter name {have!r} != folder {name!r} in {d}")

        already_useronly = bool(
            re.search(r'^disable-model-invocation:[ \t]*true[ \t]*$', front, re.M))
        useronly = already_useronly or name in DEMOTE

        target = dest / name
        shutil.rmtree(target, ignore_errors=True)
        shutil.copytree(d, target)

        # Inject the demotion flag for model-invoked skills we want user-only.
        if name in DEMOTE and not already_useronly:
            lines = front.splitlines()
            if re.search(r'^metadata:[ \t]*$', front, re.M):
                i = next(i for i, l in enumerate(lines) if l.strip() == "metadata:")
                lines.insert(i + 1, '  opencode/autoinvoke: "false"')
            else:
                lines += ["metadata:", '  opencode/autoinvoke: "false"']
            (target / "SKILL.md").write_text("---\n" + "\n".join(lines) + "\n---" + body)

        installed.append(name)
        if useronly:
            desc = value(front, "description") or name
            (cmddir / f"{name}.md").write_text(
                "---\ndescription: " + json.dumps(desc) + "\n---\n"
                f"Load the `{name}` skill with the skill tool and follow its instructions exactly.\n")
            wrapped.append(name)
        else:
            auto.append(name)

try:
    sha = subprocess.check_output(
        ["git", "-C", str(vendor), "rev-parse", "HEAD"], text=True).strip()
except Exception:
    sha = "unknown"

skill_manifest.write_text(
    f"# mattpocock/skills @ {sha}\n" + "\n".join(installed) + "\n")
cmd_manifest.write_text(
    "# command wrappers for user-invoked mattpocock skills\n"
    + "\n".join(wrapped) + "\n")

print(f"vendor:            {vendor} @ {sha[:12]}")
print(f"skills installed:  {len(installed)}")
print(f"auto-firing:       {len(auto)}  -> {', '.join(sorted(auto))}")
print(f"user-invoked:      {len(wrapped)} (command wrappers in {cmddir})")
print("Restart OpenCode to re-read skills/commands.")
PY
