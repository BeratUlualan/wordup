# Installs, updates or removes WordUp on Windows 10 and 11.
#
#   From the web:      irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1 | iex
#   From a clone:      powershell -ExecutionPolicy Bypass -File install.ps1
#   Pick the AI too:   powershell -ExecutionPolicy Bypass -File install.ps1 codex
#   Go back:           powershell -ExecutionPolicy Bypass -File install.ps1 rollback    to the version before the last update
#   Remove:            powershell -ExecutionPolicy Bypass -File install.ps1 uninstall
#
# From the web, you get the latest release. $env:WORDUP_VERSION = '1.1.0' picks one, 'main' the newest code.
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
        $version = if ($env:WORDUP_VERSION) { $env:WORDUP_VERSION } else { 'latest' }
        $url = "https://github.com/$repo/releases/" + $(if ($version -eq 'latest') { 'latest/download' } else { "download/v$version" })
        $sums = $null
        if ($version -ne 'main') {
            try { Invoke-WebRequest "$url/SHA256SUMS" -OutFile "$work\SHA256SUMS" -UseBasicParsing; $sums = Get-Content "$work\SHA256SUMS" }
            catch { if ($version -ne 'latest') { throw "There is no version $version." } }     # no release yet
        }
        if ($sums) {
            Invoke-WebRequest "$url/wordup.zip" -OutFile "$work\wordup.zip" -UseBasicParsing
            $sum = (Get-FileHash "$work\wordup.zip" -Algorithm SHA256).Hash.ToLower()
            if ($sums -notcontains "$sum  wordup.zip") { throw "The download doesn't match its checksum. Nothing was changed. Try again later." }
        }
        else { Invoke-WebRequest "https://github.com/$repo/archive/refs/heads/main.zip" -OutFile "$work\wordup.zip" -UseBasicParsing }
        Expand-Archive "$work\wordup.zip" "$work\files"
        $script = (Get-ChildItem "$work\files" -Directory | Select-Object -First 1).FullName + '\windows\install.ps1'
        # A new process, so that this works whatever the script policy of this one is.
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script $Choice
    }
    finally { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}
