# Installs WordUp on this computer with a stand-in AI, tests it and removes it again.
# Meant for a clean machine such as a GitHub runner:  powershell -File tests\windows.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$temp = Join-Path "$env:LOCALAPPDATA\Temp" ('wordup-test-' + [Guid]::NewGuid())
New-Item -ItemType Directory "$temp\bin" | Out-Null
$env:WORDUP_DIR = "$temp\data"
$env:Path = "$temp\bin;$env:Path"

# The stand-in AI: a batch file, like the tools that npm installs, that starts a small program.
# It repeats the text it was asked to rewrite.
Set-Content "$temp\fake.cs" @'
using System; using System.IO; using System.Text;
class Fake {
    static void Main(string[] args) {
        var utf8 = new UTF8Encoding(false);
        using (var output = new StreamWriter(Console.OpenStandardOutput(), utf8)) {
            if (args[0] == "debug") { output.Write("{\"models\":[{\"slug\":\"one\",\"visibility\":\"list\"},{\"slug\":\"secret\",\"visibility\":\"hide\"}]}"); return; }
            if (args[0] != "exec") return;
            string[] lines = new StreamReader(Console.OpenStandardInput(), utf8).ReadToEnd().Trim().Split('\n');
            output.WriteLine("answer to " + lines[lines.Length - 2]);
        }
    }
}
'@
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo "/out:$temp\bin\fake.exe" "$temp\fake.cs"
Set-Content "$temp\bin\codex.cmd" '@"%~dp0fake.exe" %*'

$failed = $false
function Test($What, $Got, $Expected) {
    if ($Got -ceq $Expected) { Write-Host "ok    $What" }
    else { Write-Host "::error::$What. Got: $Got. Expected: $Expected"; Write-Host "WRONG $What`n      got:      $Got`n      expected: $Expected"; $script:failed = $true }
}
try {
    & "$root\install.ps1" codex
    Test 'keeps the choice' (Get-Content "$env:WORDUP_DIR\provider.txt") 'codex'
    Test 'lists the models' (Get-Content "$env:WORDUP_DIR\model-lists\codex.txt") 'one'
    $words = -join ([char[]](0x15F, 0x75, 0x20, 0x22, 0x69, 0x15F, 0x22))     # letters outside ASCII, and quotes
    [IO.File]::WriteAllText("$temp\in.txt", $words)
    $p = Start-Process "$env:WORDUP_DIR\app\WordUp.exe" '--print' -Wait -PassThru -NoNewWindow -RedirectStandardInput "$temp\in.txt" -RedirectStandardOutput "$temp\out.txt"
    Test 'rewrites' ([IO.File]::ReadAllText("$temp\out.txt").Trim()) "answer to $words"
    Test 'succeeds' $p.ExitCode 0
    Test 'waits for the shortcuts' (@(Get-Process WordUp -ErrorAction SilentlyContinue).Count) 1
    # Your own style is used, and an update keeps it and the version before it.
    New-Item -ItemType Directory -Force "$env:WORDUP_DIR\styles" | Out-Null
    [IO.File]::WriteAllText("$env:WORDUP_DIR\styles.tsv", "my-1`tMine`n")
    [IO.File]::WriteAllText("$env:WORDUP_DIR\styles\my-1.txt", "Write like a pirate.`n")
    & "$root\install.ps1" codex
    Test 'keeps the version before' (Test-Path "$env:WORDUP_DIR\app.old\WordUp.exe") $true
    Test 'keeps your styles' (Get-Content "$env:WORDUP_DIR\styles\my-1.txt") 'Write like a pirate.'
    & "$root\install.ps1" rollback
    Test 'goes back' ((Test-Path "$env:WORDUP_DIR\app\WordUp.exe") -and (Test-Path "$env:WORDUP_DIR\app.old\WordUp.exe")) $true

    # The parts that need Windows itself, called inside the program.
    $code = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes("$env:WORDUP_DIR\app\WordUp.exe"))
    $any = [Reflection.BindingFlags]'Static, Instance, Public, NonPublic'
    function Method($Type, $Name) { $code.GetType("WordUp.$Type").GetMethod($Name, $any) }

    # The same examples as tests/changes.sh
    $between = Method 'Changes' 'Between'
    foreach ($line in [IO.File]::ReadAllLines("$root\tests\changes.tsv", [Text.Encoding]::UTF8)) {
        if ($line.StartsWith('#')) { continue }
        $old, $new, $expected = $line.Replace('\n', "`n") -split "`t"
        $parts = $between.Invoke($null, @([string]$old, [string]$new))
        $got = if ($null -eq $parts) { 'none' } else {
            -join ($parts | ForEach-Object {
                $kind = [string]$_.GetType().GetField('Kind', $any).GetValue($_); $text = $_.GetType().GetField('Text', $any).GetValue($_)
                if ($kind -eq ' ') { $text } else { "[$kind$text]" } })
        }
        Test "changes: $old" $got $expected
    }

    # What is typed into a result keeps its indentation and blank lines, and the spaces that were around the text.
    foreach ($typed in "one`n`n        two", "`n    one", 'one') {
        $version = $code.CreateInstance('WordUp.Version')
        $version.GetType().GetField('Text', $any).SetValue($version, "  x`n")
        (Method 'Version' 'Type').Invoke($version, @([string]$typed))
        $expected = $(if ($typed[0] -eq "`n") { '' } else { '  ' }) + "$typed`n"
        Test 'keeps typed spaces' ($version.GetType().GetField('Text', $any).GetValue($version)) $expected
    }

    # The clipboard comes back with all its formats.
    Add-Type -AssemblyName System.Windows.Forms
    $clip = [Windows.Forms.Clipboard]
    $data = New-Object Windows.Forms.DataObject
    $data.SetText('plain words')
    $data.SetText('{\rtf1 {\b bold} words}', 'Rtf')
    $data.SetText('Version:0.9 <b>bold</b> words', 'Html')
    $data.SetData('WordUp test', (New-Object IO.MemoryStream (, [byte[]](1, 2, 3, 250))))
    $clip::SetDataObject($data, $true)
    $saved = (Method 'SavedClipboard' 'Keep').Invoke($null, @())
    $clip::SetText('borrowed')
    (Method 'SavedClipboard' 'PutBack').Invoke($saved, @())
    Test 'clipboard: text' ($clip::GetText()) 'plain words'
    Test 'clipboard: formatted text' ($clip::GetText('Rtf')) '{\rtf1 {\b bold} words}'
    Test 'clipboard: web text' ($clip::GetText('Html')) 'Version:0.9 <b>bold</b> words'
    $bytes = $clip::GetData('WordUp test')
    Test 'clipboard: data of an app' ($(if ($bytes) { $bytes.ToArray()[0..3] -join ' ' })) '1 2 3 250'

    # Stopping a tool also stops what it started.
    $shell = Start-Process cmd.exe '/c ping -n 60 127.0.0.1 > nul' -PassThru -WindowStyle Hidden
    $arguments = New-Object object[] 1
    $arguments[0] = $shell.PSObject.BaseObject      # the process itself, without PowerShell's wrapper
    $job = $code.GetType('WordUp.Job').GetConstructors($any)[0].Invoke($arguments)
    Test 'stops a tool' ((Method 'Job' 'Stop').Invoke($job, @())) $true
    Test 'the tool has ended' ($shell.WaitForExit(5000)) $true

    # The windows open and stay open.
    foreach ($arguments in '--text hello', '--settings') {
        $w = Start-Process "$env:WORDUP_DIR\app\WordUp.exe" $arguments -PassThru
        Start-Sleep 4
        Test "opens $arguments" $w.HasExited $false
        $w | Stop-Process -Force -ErrorAction SilentlyContinue
    }
}
catch {
    # GitHub shows lines that start with ::error:: on the page of the run.
    Write-Host "::error::$($_.Exception.Message) $($_.InvocationInfo.PositionMessage -replace '\s+', ' ')"
    $failed = $true
}
finally {
    & "$root\install.ps1" uninstall
    Test 'uninstalls' (Test-Path $env:WORDUP_DIR) $false
    Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failed) { exit 1 }
Write-Host 'All passed.'
