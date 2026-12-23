# Installs, updates or removes WordUp on Windows 10 and 11.
#
#   From the web:      irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1 | iex
#   From a clone:      powershell -ExecutionPolicy Bypass -File install.ps1
#   Pick the AI too:   powershell -ExecutionPolicy Bypass -File install.ps1 codex
#   Remove:            powershell -ExecutionPolicy Bypass -File install.ps1 uninstall
#
# macOS and Linux have their own installer, install.sh.
param([string]$Choice = '')

$repo = if ($env:WORDUP_REPO) { $env:WORDUP_REPO } else { 'BeratUlualan/wordup' }
if ($PSScriptRoot -and (Test-Path "$PSScriptRoot\windows\install.ps1")) {
    & "$PSScriptRoot\windows\install.ps1" $Choice
}
else {
    # Run from the web: fetch the whole project first.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $work = Join-Path ([IO.Path]::GetTempPath()) ('wordup-' + [Guid]::NewGuid())
    New-Item -ItemType Directory $work | Out-Null
    try {
        Write-Host 'Downloading WordUp...'
        Invoke-WebRequest "https://github.com/$repo/archive/refs/heads/main.zip" -OutFile "$work\wordup.zip" -UseBasicParsing
        Expand-Archive "$work\wordup.zip" $work
        $script = (Get-ChildItem $work -Directory | Select-Object -First 1).FullName + '\windows\install.ps1'
        # A new process, so that this works whatever the script policy of this one is.
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script $Choice
    }
    finally { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}
