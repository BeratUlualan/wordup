# The installer for Windows. Run ..\install.ps1, not this file.
param([string]$Choice = '')
$ErrorActionPreference = 'Stop'

$source = Split-Path $PSScriptRoot
$data = if ($env:WORDUP_DIR) { $env:WORDUP_DIR } else { Join-Path $env:LOCALAPPDATA 'WordUp' }
$app = Join-Path $data 'app'
$exe = Join-Path $app 'WordUp.exe'
$links = @(
    (Join-Path ([Environment]::GetFolderPath('Startup')) 'WordUp.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'WordUp.lnk'))

function Stop-WordUp {
    # Not the full path: Windows can write the same folder in a short and a long way.
    Get-Process WordUp -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*\app\WordUp.exe' } | ForEach-Object {
        $_ | Stop-Process -Force
        $_.WaitForExit(5000) | Out-Null
    }
}

if ($Choice -eq 'uninstall') {
    Stop-WordUp
    Remove-Item $links -ErrorAction SilentlyContinue
    if (Test-Path $data) { Remove-Item $data -Recurse -Force }
    Write-Host 'Removed.'
    return
}

# ---- Files. Everything in app\ is replaced, and the settings next to it stay.
Write-Host 'Building WordUp...'
Stop-WordUp
if (Test-Path $app) { Remove-Item $app -Recurse -Force }
& "$PSScriptRoot\build.ps1" $app
Copy-Item "$source\shared" $app -Recurse
Copy-Item "$PSScriptRoot\connect.ps1" $app
New-Item -ItemType Directory -Force "$data\models" | Out-Null
if (-not (Test-Path "$data\style.txt")) { Copy-Item "$app\shared\styles\normal.txt" "$data\style.txt" }
if (-not (Test-Path "$data\models\claude.txt")) { Set-Content "$data\models\claude.txt" 'haiku' }

$shell = New-Object -ComObject WScript.Shell
foreach ($path in $links) {
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = $exe
    $link.Description = 'Rewrites selected text with your AI subscription'
    $link.Save()
}

# WordUp.exe has a window, so PowerShell only waits for it and gets its output through a file.
function Invoke-WordUp([string]$Arguments, [string]$Text = '') {
    $files = 'in', 'out', 'err' | ForEach-Object { Join-Path $data "install-$_.txt" }
    [IO.File]::WriteAllText($files[0], $Text)
    $process = Start-Process $exe $Arguments -Wait -PassThru -NoNewWindow `
        -RedirectStandardInput $files[0] -RedirectStandardOutput $files[1] -RedirectStandardError $files[2]
    $answer = [IO.File]::ReadAllText($files[1]).Trim()
    Remove-Item $files
    [pscustomobject]@{ Ok = $process.ExitCode -eq 0; Text = $answer }
}

# ---- Pick the AI: from the command line, else keep the current one, else ask.
$providers = (Invoke-WordUp '--providers').Text -split "`r?`n" | ForEach-Object {
    $id, $name, $installed = $_ -split '\|'
    [pscustomobject]@{ Id = $id; Name = $name; Installed = $installed -eq '1' }
}
if (-not $Choice -and (Test-Path "$data\provider.txt")) { $Choice = (Get-Content "$data\provider.txt" -Raw).Trim() }
if (-not $Choice) {
    Write-Host 'Which AI subscription do you want to use?'
    for ($i = 0; $i -lt $providers.Count; $i++) {
        $note = if ($providers[$i].Installed) { '' } else { '  (not connected yet)' }
        Write-Host "  $($i + 1)) $($providers[$i].Name)$note"
    }
    $number = 0
    if ([int]::TryParse((Read-Host 'Type a number'), [ref]$number) -and $number -ge 1 -and $number -le $providers.Count) {
        $Choice = $providers[$number - 1].Id
    }
}
$provider = $providers | Where-Object { $_.Id -eq $Choice }
if (-not $provider) { Write-Host "That isn't one of the choices. Run this again."; exit 1 }
Set-Content "$data\provider.txt" $Choice

if ($Choice -eq 'custom' -and -not (Test-Path "$data\custom.txt")) {
    Write-Host 'Type the command to run. It gets the prompt on stdin.'
    Write-Host 'Example for a model on your own computer: ollama run llama3.2'
    [IO.File]::WriteAllText("$data\custom.txt", (Read-Host 'Command'))
}

# ---- Test it, and sign in if that is what is missing.
$sample = 'do we have any jira stories that we need to work on them?'
function Test-Rewrite {
    Write-Host 'Testing a rewrite...'
    Invoke-WordUp '--print' $sample
}
$result = if ($provider.Installed) { Test-Rewrite } else { $null }
if (-not ($result -and $result.Ok) -and $Choice -ne 'custom') {
    $answer = 'y'     # connect.ps1 asks before it installs anything
    if ($result) { Write-Host "  $($result.Text)"; $answer = Read-Host 'Sign in now? [y/N]' }
    if ($answer -match '^(y|yes)$') {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$app\connect.ps1" -Stay
        if ($LASTEXITCODE -eq 0) { $result = Test-Rewrite }
    }
}
Start-Process $exe     # waits in the notification area
if (-not ($result -and $result.Ok)) {
    Write-Host 'Installed, but not working yet:'
    Write-Host $(if ($result) { "  $($result.Text)" } else { '  Not connected.' })
    Write-Host 'Fix that and run this again, or pick another AI, for example: install.ps1 codex'
    exit 1
}
Invoke-WordUp '--models' | Out-Null
Write-Host "  Before: $sample"
Write-Host "  After:  $($result.Text)"
Write-Host 'Done.'
Write-Host '  Select text and press Ctrl+Alt+Shift+R.'
Write-Host '  If an app ignores that, copy the text and press Ctrl+Alt+Shift+C.'
Write-Host '  To change the AI, the language or the style, press the gear in the popup.'
