# Builds GMPasskeys.dll with CMake (Visual Studio 2022). Usage: build.ps1 [-Root <repo folder>]
param([string]$Root = (Resolve-Path "$PSScriptRoot\..\..").Path, [string]$Tools = $(if ($env:BUILD_TOOLS) { $env:BUILD_TOOLS } else { "C:\SDKs\tools" }))
$ErrorActionPreference = 'Continue'
$cmake = Get-ChildItem "$Tools\cmake*\bin" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if ($cmake) { $env:PATH = "$($cmake.FullName);$env:PATH" }
Set-Location "$Root\source\GMPasskeys_gml\extensions\GMPasskeys\source"
Remove-Item -Recurse -Force out -ErrorAction SilentlyContinue
cmake --preset win-x64-release 2>&1 | Select-Object -Last 4
cmake --build --preset win-x64-release 2>&1 | Select-String -Pattern 'error [A-Z]+[0-9]|warning C|-> |FAILED'
Remove-Item -Recurse -Force out -ErrorAction SilentlyContinue
Get-ChildItem ..\*.dll | ForEach-Object { "$($_.Name) $($_.Length)" }
