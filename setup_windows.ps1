# One-time setup for SwapTube (CPU edition) on Windows 11.
# Installs MSYS2 (if missing), the compiler and libraries via pacman, and builds the headless LaTeX tool.
# Run from a normal PowerShell:   powershell -ExecutionPolicy Bypass -File .\setup_windows.ps1
$ErrorActionPreference = 'Stop'
$msys = 'C:\msys64'

if (-not (Test-Path "$msys\usr\bin\bash.exe")) {
    Write-Host '== Installing MSYS2 with winget...'
    winget install --id MSYS2.MSYS2 -e --accept-source-agreements --accept-package-agreements
    if (-not (Test-Path "$msys\usr\bin\bash.exe")) {
        throw "MSYS2 not found at $msys after install. Install it from https://www.msys2.org to C:\msys64 and re-run."
    }
}

function Invoke-Msys([string]$cmd) {
    $env:MSYSTEM = 'UCRT64'
    $env:CHERE_INVOKING = '1'
    & "$msys\usr\bin\bash.exe" -lc $cmd
    if ($LASTEXITCODE -ne 0) { throw "MSYS2 command failed: $cmd" }
}

Write-Host '== Updating MSYS2 and installing packages (this takes a while)...'
try { Invoke-Msys 'pacman -Syu --noconfirm --disable-download-timeout' } catch { Write-Host 'Core update finished; continuing.' }   # first run may end early after a core update
Invoke-Msys 'pacman -Syu --noconfirm --disable-download-timeout'
$p = 'mingw-w64-ucrt-x86_64-'
$pkgs = @('gcc','cmake','ninja','pkgconf','ffmpeg','cairo','librsvg','glib2','libpng','gdk-pixbuf2',
          'poppler','cairomm','pangomm','fontconfig','tinyxml2') | ForEach-Object { $p + $_ }
# Mirrors can be slow; pacman aborts the whole install if one download stalls, so disable its
# low-speed timeout and retry (already-downloaded packages are cached, so retries resume).
$installCmd = 'pacman -S --needed --noconfirm --disable-download-timeout git ' + ($pkgs -join ' ')
$ok = $false
for ($try = 1; $try -le 5 -and -not $ok; $try++) {
    try { Invoke-Msys $installCmd; $ok = $true }
    catch { Write-Host "Package install attempt $try failed (usually a slow mirror). Retrying..." }
}
if (-not $ok) { throw 'Package install kept failing. Check your connection and re-run setup_windows.ps1; downloads resume.' }

# MicroTeX (LaTeX in videos) lives next to the swaptube folder, like upstream expects: ..\MicroTeX-master
$root = Split-Path -Parent $PSScriptRoot
$here = $PSScriptRoot
$mtx = Join-Path $root 'MicroTeX-master'
if (-not (Test-Path (Join-Path $mtx 'build\LaTeX.exe'))) {
    Write-Host '== Building the headless LaTeX tool...'
    if (-not (Test-Path (Join-Path $mtx 'src\latex.cpp'))) {
        Invoke-Msys "git clone --depth 1 https://github.com/NanoMichael/MicroTeX.git '$($mtx -replace '\\','/')'"
    }
    $mtxU = $mtx -replace '\\','/'
    $hereU = $here -replace '\\','/'
    Invoke-Msys "cmake -S '$hereU/tools/microtex' -B '$mtxU/build' -G Ninja -DMICROTEX_SRC='$mtxU' && ninja -C '$mtxU/build'"
}
Write-Host ''
Write-Host 'Setup finished. Try:  .\go.ps1 MandelbrotDemo 1280 720 30'
