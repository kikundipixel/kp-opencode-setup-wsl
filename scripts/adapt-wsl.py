#!/usr/bin/env python3
"""Apply WSL/desktop adaptations to an installed kp-opencode-setup payload."""

from __future__ import annotations

import json
import pathlib
import sys

TEXT_SUFFIXES = {
    ".sh",
    ".md",
    ".json",
    ".jsonc",
    ".env",
    ".service",
    ".timer",
    ".txt",
    ".example",
}

MODEL_MAP = {
    "opencode-go/deepseek-v4.1-flash": "opencode/deepseek-v4.1-flash-free",
    "opencode-go/beam-free": "opencode/big-pickle",
}


def normalise(root: pathlib.Path, home: str) -> None:
    for path in root.rglob("*"):
        if not path.is_file() or path.suffix not in TEXT_SUFFIXES:
            continue
        try:
            raw = path.read_bytes()
            text = raw.decode("utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        updated = (
            text.replace("__HOME__", home)
            .replace("\r\n", "\n")
            .replace("\r", "\n")
        )
        if updated.encode("utf-8") != raw:
            path.write_bytes(updated.encode("utf-8"))


def remap_models(root: pathlib.Path) -> None:
    targets = [root / "model-policy.env", *sorted((root / "agents").glob("*.md"))]
    for path in targets:
        if not path.is_file():
            continue
        text = path.read_text(encoding="utf-8")
        updated = text
        for old, new in MODEL_MAP.items():
            updated = updated.replace(old, new)
        if updated != text:
            path.write_text(updated, encoding="utf-8")


def adapt_config(root: pathlib.Path, home: str) -> None:
    path = root / "opencode.json"
    cfg = json.loads(path.read_text(encoding="utf-8"))

    # The snapshot targets a Linux machine with snap; WSL has no such path.
    cfg.pop("lsp", None)

    servers = cfg.get("mcp", {}).get("servers", {})
    if "playwright" in servers:
        playwright = servers["playwright"]
        playwright["command"][0] = f"{home}/.local/bin/playwright-mcp"
        playwright.setdefault("environment", {})["LD_LIBRARY_PATH"] = (
            f"{home}/.local/lib/playwright-deps/usr/lib/x86_64-linux-gnu"
        )
    if "fhir" in servers:
        servers["fhir"]["command"][0] = f"{home}/.local/bin/uvx"

    # The upstream snapshot's opencode-go ids are not in a fresh catalog.
    cfg["model"] = "opencode/deepseek-v4.1-flash-free"
    cfg["small_model"] = "opencode/deepseek-v4.1-flash-free"

    path.write_text(json.dumps(cfg, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: adapt-wsl.py <config-dir> <home>", file=sys.stderr)
        return 2
    root = pathlib.Path(sys.argv[1])
    home = sys.argv[2]
    normalise(root, home)
    remap_models(root)
    adapt_config(root, home)
    print(f"applied WSL adaptations to {root}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
