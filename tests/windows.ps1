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
