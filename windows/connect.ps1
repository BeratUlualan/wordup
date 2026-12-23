# Installs the chosen AI's own tool, after asking, and signs in. Runs in a PowerShell window.
#   connect.ps1 [-Stay]     -Stay: used by the installer, which keeps its own window
param([switch]$Stay)

$data = if ($env:WORDUP_DIR) { $env:WORDUP_DIR } else { "$env:LOCALAPPDATA\WordUp" }
$id = (Get-Content "$data\provider.txt" -Encoding UTF8 | Select-Object -First 1).Trim()
$row = Get-Content "$PSScriptRoot\shared\providers.tsv" -Encoding UTF8 | Where-Object { $_.StartsWith("$id`t") }
$null, $name, $command, $login, $null, $install, $note = $row -split "`t"

function Update-Path {
    $env:Path = @($env:Path, [Environment]::GetEnvironmentVariable('Path', 'User'), [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        "$env:USERPROFILE\.local\bin", "$env:APPDATA\npm", "$env:LOCALAPPDATA\agy\bin", "$env:LOCALAPPDATA\cursor-agent",
        "$env:USERPROFILE\.grok\bin", "$env:USERPROFILE\.kimi-code\bin", "$env:LOCALAPPDATA\Programs\Ollama") -join ';'
}

# A model on this computer needs no sign-in, but it has to be downloaded once.
function Get-LocalModel {
    $starter = 'gemma4'
    $list = & cmd.exe /c 'ollama list 2>nul'
    if ($LASTEXITCODE -ne 0) {
        Start-Process ollama -ArgumentList 'serve' -WindowStyle Hidden
        for ($i = 0; $i -lt 10 -and $LASTEXITCODE -ne 0; $i++) { Start-Sleep 2; $list = & cmd.exe /c 'ollama list 2>nul' }
    }
    if (@($list | Select-Object -Skip 1 | Where-Object { $_ -and $_ -notmatch 'cloud|embed' }).Count -gt 0) { return $true }
    Write-Host "Ollama needs a model. `"$starter`" is a good start for a computer with 16 GB of memory (download: 7 to 10 GB)."
    if ((Read-Host 'Download it now? [y/N]') -notmatch '^(y|yes)$') { Write-Host 'To get another one:  ollama pull <name>   (see ollama.com/library)'; return $false }
    & cmd.exe /c "ollama pull $starter" | Out-Host
    return $LASTEXITCODE -eq 0
}

# Some tools are installed with npm, which comes with Node.js.
function Test-Node {
    if (-not (Get-Command npm -ErrorAction SilentlyContinue) -or -not (Get-Command node -ErrorAction SilentlyContinue)) { return $false }
    return "$(& node --version)" -match '^v(\d+)' -and [int]$Matches[1] -ge 20
}

function Connect-Provider {
    if ($command -eq '-') { Write-Host 'Your own command has no sign-in here. Set it up yourself.'; return $false }
    Update-Path
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        if ($install.StartsWith('npm ') -and -not (Test-Node)) {
            Write-Host "$name first needs Node.js 20 or newer, a free program that isn't on this computer yet, or is too old."
            Write-Host '  1. Download the LTS version from https://nodejs.org and install it.'
            Write-Host "  2. Then connect $name again."
            if ($id -eq 'gemini') {
                Write-Host 'This choice is only for a Gemini license from your company. With a Google account of your own, choose'
                Write-Host '"Google AI (Gemini)" instead. It doesn''t need Node.js.'
            }
            return $false
        }
        Write-Host "To use $name, this computer needs the maker's own free tool, `"$command`"."
        Write-Host "It installs with the maker's command:  $install"
        if ((Read-Host 'Install it now? [y/N]') -notmatch '^(y|yes)$') { Write-Host 'Not installed.'; return $false }
        # The maker's installer may end its process, so give it one of its own.
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command $install | Out-Host
        Update-Path
        if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
            Write-Host "`"$command`" wasn't found after the install. Open a new window and run the WordUp installer again."
            return $false
        }
    }
    if ($command -eq 'ollama') { return Get-LocalModel }
    Write-Host "Your browser will open. Sign in with your normal $name account."
    if ($note -ne '-') { Write-Host $note }
    & cmd.exe /c $login | Out-Host
    return $LASTEXITCODE -eq 0
}

$ok = Connect-Provider
if (-not $Stay) {
    if ($ok) { Write-Host "`nDone. Press Retry or your shortcut."; Start-Sleep 3 }
    else { Read-Host "`nPress Enter to close this window" | Out-Null }
}
if (-not $ok) { exit 1 }
