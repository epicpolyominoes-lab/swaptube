# Build and render a SwapTube project on Windows (CPU edition).
#   .\go.ps1 <ProjectName> <Width> <Height> <Framerate> [-s] [-a] [-x] [-NoPlay]
#   -s  smoketest only      -a  no audio      -x  also write sfx/voice tracks      -NoPlay  don't open the result
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Project,
    [Parameter(Mandatory = $true, Position = 1)][int]$Width,
    [Parameter(Mandatory = $true, Position = 2)][int]$Height,
    [Parameter(Mandatory = $true, Position = 3)][int]$Fps,
    [switch]$s, [switch]$a, [switch]$x, [switch]$NoPlay
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$env:PATH = 'C:\msys64\ucrt64\bin;' + $env:PATH
$samplerate = 48000
$includeAudio = if ($a) { 0 } else { 1 }
$sfx = if ($x) { 1 } else { 0 }

$src = Get-ChildItem -Path src\Projects -Recurse -Filter "$Project.cpp" | Select-Object -First 1
if (-not $src) { throw "go.ps1: project '$Project' not found under src\Projects" }
$active = 'src\Projects\.active_project.cpp'
Copy-Item $src.FullName $active -Force

$stamp = Get-Date -Format 'yyyy-MM-dd_HH.mm.ss'
$outDir = Join-Path $PSScriptRoot "out\$Project\$stamp"
$inDir = Join-Path $PSScriptRoot "media\$Project"
New-Item -ItemType Directory -Force -Path $outDir, "$inDir\latex", build | Out-Null
$mtx = Join-Path (Split-Path -Parent $PSScriptRoot) 'MicroTeX-master\build'
$env:MICROTEX_DIR = $mtx
if (-not (Test-Path "$mtx\LaTeX.exe")) { Write-Warning "LaTeX tool not found at $mtx - LaTeX scenes will fail. Run setup_windows.ps1." }

try {
    Push-Location build
    Write-Host '=================== COMPILE ==================='
    cmake -G Ninja .. ; if ($LASTEXITCODE) { throw 'cmake failed' }
    ninja ;             if ($LASTEXITCODE) { throw 'build failed' }

    # swaptube reads/writes io_in\ and io_out\ relative to its working directory. Junctions need no admin rights.
    foreach ($j in 'io_in', 'io_out') { if (Test-Path $j) { (Get-Item $j).Delete() } }
    New-Item -ItemType Junction -Path io_out -Target $outDir | Out-Null
    New-Item -ItemType Junction -Path io_in -Target $inDir | Out-Null

    $counts = Join-Path $outDir 'microblock_counts.txt'
    Write-Host '===================== RUN ====================='
    .\swaptube.exe 320 180 $Fps $samplerate smoketest $includeAudio $sfx $counts
    if ($LASTEXITCODE) { throw 'smoketest failed' }

    if (-not $s) {
        Get-ChildItem $outDir | Where-Object Name -ne 'microblock_counts.txt' | Remove-Item -Recurse -Force
        .\swaptube.exe $Width $Height $Fps $samplerate render $includeAudio $sfx $counts
        if ($LASTEXITCODE) { throw 'render failed' }
    }
}
finally {
    foreach ($j in 'io_in', 'io_out') { if (Test-Path $j) { (Get-Item $j).Delete() } }
    Pop-Location
    Remove-Item $active -ErrorAction SilentlyContinue
    Copy-Item $src.FullName (Join-Path $outDir "$Project.cpp") -ErrorAction SilentlyContinue
}

$video = Join-Path $outDir 'Video.mp4'
Write-Host "Done. Output: $outDir"
if (-not $s -and -not $NoPlay -and (Test-Path $video)) { ffplay -autoexit -loglevel error $video }
