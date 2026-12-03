#!/usr/bin/env bash
# Install the user-level tools the WSL OpenCode setup expects.
set -uo pipefail

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }

export PATH="${HOME}/.local/bin:${HOME}/.opencode/bin:${PATH}"

ensure_bash_path() {
  if ! grep -q 'HOME/.local/bin' "${HOME}/.bashrc" 2>/dev/null; then
    printf '\n# user-local tools\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "${HOME}/.bashrc"
  fi
}

install_opencode() {
  if command -v opencode >/dev/null 2>&1; then
    say "OpenCode CLI already installed: $(opencode --version 2>/dev/null | head -1)"
    return 0
  fi
  say "Installing OpenCode CLI"
  curl -fsSL https://opencode.ai/v2/install | bash || {
    warn "OpenCode CLI install failed"
    return 1
  }
}

install_uv() {
  if command -v uvx >/dev/null 2>&1; then
    say "uvx already installed: $(uvx --version 2>/dev/null | head -1)"
    return 0
  fi
  say "Installing uv/uvx"
  curl -LsSf https://astral.sh/uv/install.sh | sh || {
    warn "uv install failed"
    return 1
  }
}

install_playwright_mcp() {
  if command -v playwright-mcp >/dev/null 2>&1; then
    say "playwright-mcp already installed: $(playwright-mcp --version 2>/dev/null | head -1)"
  else
    if ! command -v npm >/dev/null 2>&1; then
      warn "npm is missing; skipping playwright-mcp"
      return 1
    fi
    say "Installing playwright-mcp into ~/.local"
    npm install -g --prefix "${HOME}/.local" @playwright/mcp || {
      warn "playwright-mcp install failed"
      return 1
    }
  fi

  local pw_cli="${HOME}/.local/lib/node_modules/@playwright/mcp/node_modules/playwright/cli.js"
  if [ -f "${pw_cli}" ] && command -v node >/dev/null 2>&1; then
    say "Ensuring Chromium is installed for Playwright"
    node "${pw_cli}" install chromium || warn "Chromium install failed"
  else
    warn "Playwright CLI not found; Chromium was not installed"
  fi
}

install_playwright_libs() {
  local chrome
  chrome="$(find "${HOME}/.cache/ms-playwright" -path '*chrome-headless-shell' -type f 2>/dev/null | head -1)"
  [ -n "${chrome}" ] || return 0
  command -v ldd >/dev/null 2>&1 || return 0

  local dest="${HOME}/.local/lib/playwright-deps"
  local libdir="${dest}/usr/lib/x86_64-linux-gnu"

  # The extracted libraries only resolve when this directory is on the loader
  # path, so check with it set rather than by ldd on its own.
  if [ -d "${libdir}" ] \
    && ! LD_LIBRARY_PATH="${libdir}" ldd "${chrome}" 2>/dev/null | grep -q 'not found'; then
    say "Chromium system libraries already resolved"
    return 0
  fi
  LD_LIBRARY_PATH="${libdir}" ldd "${chrome}" 2>/dev/null | grep -q 'not found' || return 0

  say "Installing missing Chromium libraries into ${dest}"
  local work="${HOME}/.cache/playwright-debs"
  rm -rf "${work}" "${dest}"
  mkdir -p "${work}" "${dest}"

  if command -v apt-get >/dev/null 2>&1 && command -v dpkg-deb >/dev/null 2>&1; then
    (
      cd "${work}" || exit 1
      apt-get download libnspr4 libnss3 libasound2t64 2>/dev/null \
        || apt-get download libnspr4 libnss3=2:3.120-1ubuntu2 libasound2t64=1.2.15.3-1ubuntu1 2>/dev/null \
        || exit 1
      for deb in ./*.deb; do dpkg-deb -x "${deb}" "${dest}"; done
    ) || warn "could not download/extract Chromium libraries; install libnspr4 libnss3 libasound2t64 manually"
  else
    warn "apt-get/dpkg-deb unavailable; Playwright may fail to launch Chromium"
  fi

  if [ -x "${chrome}" ] \
    && ! LD_LIBRARY_PATH="${libdir}" ldd "${chrome}" 2>/dev/null | grep -q 'not found'; then
    say "Chromium system libraries resolved"
  else
    warn "Chromium still reports missing libraries"
  fi
}

ensure_bash_path
install_opencode
install_uv
install_playwright_mcp
install_playwright_libs

say "Tool bootstrap finished"
