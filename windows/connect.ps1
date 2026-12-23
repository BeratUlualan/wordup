# Installs the chosen AI's own tool, after asking, and signs in. Runs in a PowerShell window.
#   connect.ps1 [-Stay]     -Stay: used by the installer, which keeps its own window
param([switch]$Stay)

$data = if ($env:WORDUP_DIR) { $env:WORDUP_DIR } else { "$env:LOCALAPPDATA\WordUp" }
$id = (Get-Content "$data\provider.txt" -Encoding UTF8 | Select-Object -First 1).Trim()
$row = Get-Content "$PSScriptRoot\shared\providers.tsv" -Encoding UTF8 | Where-Object { $_.StartsWith("$id`t") }
$null, $name, $command, $login, $null, $install, $note = $row -split "`t"

function Update-Path {
    $env:Path = @($env:Path, [Environment]::GetEnvironmentVariable('Path', 'User'), [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        "$env:USERPROFILE\.local\bin", "$env:APPDATA\npm", "$env:LOCALAPPDATA\agy\bin", "$env:LOCALAPPDATA\cursor-agent") -join ';'
}

function Connect-Provider {
    if ($command -eq '-') { Write-Host 'Your own command has no sign-in here. Set it up yourself.'; return $false }
    Update-Path
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        Write-Host "To use your $name subscription, this computer needs the maker's own free tool, `"$command`"."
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
