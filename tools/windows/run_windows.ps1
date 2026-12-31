# Builds the demo with Igor on Windows (a copy of the project) and runs the self-test or takes the demo's pictures.
#   powershell -ExecutionPolicy Bypass -File tools\windows\run_windows.ps1 -Work <folder> [-Shots] [-Project <folder of the .yyp>] [-NoBuild] [-Yyc]
param([string]$Work = "$env:TEMP\gmpasskeys", [string]$Project = '', [int]$Seconds = 300, [switch]$Shots, [switch]$NoBuild, [switch]$Yyc, [int]$Jobs = 4)
$ErrorActionPreference = 'Continue'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $Project) { $Project = "$repo\source\GMPasskeys_gml" }
$out = "$Work\out"; $bin = "$Work\bin"
New-Item -ItemType Directory -Force $Work, $out | Out-Null
Get-ChildItem $out -File -ErrorAction SilentlyContinue | Remove-Item -Force
$rtRoot = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes'
$rt = (Get-ChildItem $rtRoot -Directory -Filter 'runtime-*' | Sort-Object { [version]($_.Name -replace 'runtime-', '') } -Descending | Select-Object -First 1).FullName
$runner = Join-Path $rt 'windows\x64\Runner.exe'
if (-not $NoBuild) {
    $igor = Join-Path $rt 'bin\igor\windows\x64\Igor.exe'
    $uf = Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'licence.plist') } | Select-Object -First 1
    "runtime: $(Split-Path $rt -Leaf)"
    $copy = "$Work\project"
    # a fresh cache every time: a cached build can run old code
    Remove-Item -Recurse -Force "$Work\cache", "$Work\temp", $bin, "$Work\game.zip", $copy -ErrorAction SilentlyContinue
    robocopy $Project $copy /MIR /NFL /NDL /NJH /NJS /NP | Out-Null

    New-Item -ItemType Directory -Force $bin | Out-Null
    if ($Yyc) {
        # native code needs the C++ compiler. Its place goes into a user folder of our own; the licence is read where it is
        $vc = Get-ChildItem "$env:ProgramFiles\Microsoft Visual Studio\*\*\Common7\Tools\VsDevCmd.bat", "${env:ProgramFiles(x86)}\Microsoft Visual Studio\*\*\Common7\Tools\VsDevCmd.bat" -ErrorAction SilentlyContinue | Select-Object -Last 1
        if (-not $vc) { 'no Visual Studio with C++ here'; exit 1 }
        $env:VSCMD_START_DIR = '.'   # else Visual Studio's script goes to another folder and Igor's solution isn't found
        New-Item -ItemType Directory -Force "$Work\user" | Out-Null
        [IO.File]::WriteAllText("$Work\user\local_settings.json", (@{ 'machine.Platform Settings.Windows.visual_studio_path' = $vc.FullName } | ConvertTo-Json))
    }
    $who = if ($Yyc) { "--uf=$Work\user", "--lf=$($uf.FullName)\licence.plist" } else { "--uf=$($uf.FullName)" }
    Push-Location $Work
    & $igor "-j=$Jobs" "--project=$copy\GMPasskeys.yyp" "--rp=$rt" $who "--cache=$Work\cache" "--temp=$Work\temp" "--of=$bin\game.win" "--tf=$Work\game.zip" "-r=$(if ($Yyc) { 'YYC' } else { 'VM' })" -- windows PackageZip *> "$out\igor.log"
    Pop-Location
    if (-not (Test-Path "$Work\game.zip")) { 'COMPILE FAILED'; Select-String -Path "$out\igor.log" -Pattern 'error' | Select-Object -First 30 | ForEach-Object { $_.Line }; Get-Content "$out\igor.log" -Tail 12; exit 1 }
    'build ok'
    Expand-Archive "$Work\game.zip" -DestinationPath $bin -Force
}
$save = Join-Path $env:LOCALAPPDATA 'GMPasskeys'
Get-ChildItem $save -Filter 'gmpasskeys_*' -ErrorAction SilentlyContinue | Remove-Item -Force -Recurse
$arg = if ($Shots) { '-shots' } else { '-autotest' }
if ($Yyc) { $exe = (Get-ChildItem $bin -Filter *.exe | Select-Object -First 1).FullName; $with = $arg } else { $exe = $runner; $with = "-game `"$bin\data.win`" $arg" }
$p = Start-Process -FilePath $exe -ArgumentList $with -WorkingDirectory $bin -PassThru -RedirectStandardOutput "$out\runner.log" -RedirectStandardError "$out\runner_err.log"
$null = $p.Handle   # keeps the exit code readable
if (-not $p.WaitForExit($Seconds * 1000)) { $p.Kill(); 'TIMEOUT' }
"exit code: $($p.ExitCode)"
Get-ChildItem $save -Filter 'gmpasskeys_*' -ErrorAction SilentlyContinue | Copy-Item -Destination $out -Recurse -Force
Select-String -Path "$out\runner.log" -Pattern 'ERROR|exception|unhandled|shots done' -Context 0, 8 | Select-Object -First 4 | ForEach-Object { $_.ToString() }
if (Test-Path "$out\gmpasskeys_autotest_log.txt") { Get-Content "$out\gmpasskeys_autotest_log.txt" } elseif (-not $Shots) { Get-Content "$out\runner.log" -Tail 30 }
