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

# Right after a program ends, Windows can hold its folder for a moment.
function Move-Folder([string]$From, [string]$To) {
    for ($i = 1; ; $i++) {
        try { Move-Item -LiteralPath $From -Destination $To; return }
        catch { if ($i -ge 10) { throw }; Start-Sleep -Milliseconds 500 }
    }
}

# The version before the last update stays in app.old.
if ($Choice -eq 'rollback') {
    if (-not (Test-Path "$data\app.old")) { Write-Host 'There is no earlier version to go back to.'; exit 1 }
    Stop-WordUp
    if (Test-Path "$data\app.new") { Remove-Item "$data\app.new" -Recurse -Force }
    Move-Folder $app "$data\app.new"
    Move-Folder "$data\app.old" $app
    Move-Folder "$data\app.new" "$data\app.old"
    Start-Process $exe
    $version = if (Test-Path "$app\VERSION") { (Get-Content "$app\VERSION" -Raw).Trim() } else { 'before 1.1' }
    Write-Host "Back to version $version. Run this again to undo."
    return
}

# ---- Files. Everything in app\ is replaced (the old one stays in app.old), and the settings next to it stay.
# Put the new version together next to the old one, and only switch once it runs.
Write-Host 'Building WordUp...'
$new = Join-Path $data 'app.new'
if (Test-Path $new) { Remove-Item $new -Recurse -Force }
try {
    & "$PSScriptRoot\build.ps1" $new
    Copy-Item "$source\shared", "$source\VERSION", "$PSScriptRoot\connect.ps1" $new -Recurse
    $check = Start-Process "$new\WordUp.exe" '--providers' -Wait -PassThru -NoNewWindow -RedirectStandardOutput "$data\check.txt"
    $works = $check.ExitCode -eq 0 -and (Select-String -Path "$data\check.txt" -Pattern '^custom\|' -Quiet)
    Remove-Item "$data\check.txt"
    if (-not $works) { throw 'The new version does not run here.' }
}
catch {
    if (Test-Path $new) { Remove-Item $new -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Host "$($_.Exception.Message) Nothing was changed."
    exit 1
}
Stop-WordUp
if (Test-Path "$data\app.old") { Remove-Item "$data\app.old" -Recurse -Force }
try {
    if (Test-Path $app) { Move-Folder $app "$data\app.old" }
    Move-Folder $new $app
}
catch {
    if (-not (Test-Path $app) -and (Test-Path "$data\app.old")) { Move-Folder "$data\app.old" $app }
    if (Test-Path $exe) { Start-Process $exe }
    Write-Host "The update failed, so the earlier version stays. $($_.Exception.Message)"
    exit 1
}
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

# ---- Pick the AI: from the command line, else keep the current one if it is connected, else ask.
$providers = (Invoke-WordUp '--providers').Text -split "`r?`n" | ForEach-Object {
    $id, $name, $installed = $_ -split '\|'
    [pscustomobject]@{ Id = $id; Name = $name; Installed = $installed -eq '1' }
}
if (-not $Choice -and (Test-Path "$data\provider.txt")) {
    # An earlier try may have stopped before it was connected, so don't lead back to the same problem.
    $kept = (Get-Content "$data\provider.txt" -Raw).Trim()
    if ($providers | Where-Object { $_.Id -eq $kept -and $_.Installed }) { $Choice = $kept }
}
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
    Write-Host 'It should print only the answer.'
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
    Write-Host 'To try again or to choose another AI, right-click WordUp in the notification area and open the settings.'
    exit 1
}
Invoke-WordUp '--models' | Out-Null
Write-Host "  Before: $sample"
Write-Host "  After:  $($result.Text)"
Write-Host "Done. This is WordUp $((Get-Content "$app\VERSION" -Raw).Trim())."
Write-Host '  Select text and press Ctrl+Alt+Shift+R.'
Write-Host '  If an app ignores that, copy the text and press Ctrl+Alt+Shift+C.'
Write-Host '  To change the AI, the language or the style, press the gear in the popup.'
