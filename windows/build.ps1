# Builds WordUp.exe with the C# compiler that is part of Windows. Nothing else is needed.
#   build.ps1 <folder to put WordUp.exe in>
param([Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Stop'

$compiler = @('Framework64', 'Framework') |
    ForEach-Object { "$env:WINDIR\Microsoft.NET\$_\v4.0.30319\csc.exe" } |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $compiler) { throw '.NET Framework 4 is missing. Turn it on in Windows Features and try again.' }

New-Item -ItemType Directory -Force $Out | Out-Null
$sources = Get-ChildItem "$PSScriptRoot\src" -Filter *.cs | ForEach-Object { $_.FullName }
& $compiler /nologo /utf8output /codepage:65001 /optimize /target:winexe "/out:$Out\WordUp.exe" `
    /reference:System.dll /reference:System.Core.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll $sources
if ($LASTEXITCODE -ne 0) { throw 'WordUp could not be built.' }
