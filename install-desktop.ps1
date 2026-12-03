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
# Write the payload to a temporary file with LF line endings. Passing a
# multi-line string through wsl.exe or its stdin corrupts the script.
$bashScript = $bashScript.Replace("`r`n", "`n").Replace("`r", "`n")
$tempScript = Join-Path $env:TEMP ("kp-opencode-setup-wsl-{0}.sh" -f [guid]::NewGuid())
[System.IO.File]::WriteAllText(
    $tempScript,
    $bashScript,
    (New-Object System.Text.UTF8Encoding($false))
)
$drive = $tempScript.Substring(0, 1).ToLowerInvariant()
$wslScript = "/mnt/$drive/" + $tempScript.Substring(3).Replace("\", "/")

Write-Host "==> Running the WSL installer in '$Distro'" -ForegroundColor Cyan
$exitCode = 1
try {
    & wsl.exe -d $Distro -- bash $wslScript
    $exitCode = $LASTEXITCODE
}
finally {
    Remove-Item -Force $tempScript -ErrorAction SilentlyContinue
}

if ($exitCode -ne 0) {
    throw "WSL installer failed with exit code $exitCode"
}

Write-Host ""
Write-Host "Done. Open a new WSL terminal, then run 'opencode' inside a project." -ForegroundColor Green
