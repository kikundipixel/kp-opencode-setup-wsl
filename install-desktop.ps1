param(
    [string]$Distro = "",
    [string]$RepoUrl = "https://github.com/kikundipixel/kp-opencode-setup-wsl.git"
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($Distro)) {
    $Distro = if ($env:WSL_DISTRO) { $env:WSL_DISTRO } else { "Ubuntu" }
}

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "wsl.exe was not found. Install WSL2 and an Ubuntu distribution first."
}

$bashScript = @'
set -euo pipefail

REPO_URL="__REPO_URL__"
INSTALL_DIR="$HOME/.local/share/kp-opencode-setup-wsl"

mkdir -p "$(dirname "$INSTALL_DIR")"
if [ -d "$INSTALL_DIR/.git" ]; then
    echo "==> Updating WSL overlay"
    git -C "$INSTALL_DIR" pull --ff-only
else
    echo "==> Cloning WSL overlay"
    git clone "$REPO_URL" "$INSTALL_DIR"
fi

"$INSTALL_DIR/install-wsl.sh"
'@

$bashScript = $bashScript.Replace("__REPO_URL__", $RepoUrl)
# The script is passed through wsl.exe, so CRLF line endings from the
# PowerShell file would break the bash parser.
$bashScript = $bashScript.Replace("`r`n", "`n").Replace("`r", "`n")

Write-Host "==> Running the WSL installer in '$Distro'" -ForegroundColor Cyan
& wsl.exe -d $Distro -- bash -lc $bashScript
if ($LASTEXITCODE -ne 0) {
    throw "WSL installer failed with exit code $LASTEXITCODE"
}

Write-Host ""
Write-Host "Done. Open a new WSL terminal, then run 'opencode' inside a project." -ForegroundColor Green
