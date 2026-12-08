# SwapTube - Windows 11, CPU rendering

The original swaptube (https://github.com/2swap/swaptube) with every GPU dependency removed. Same
projects, same scenes, same kernels; the CUDA kernels now run as ordinary C++ on all your CPU cores.
No CUDA, ROCm, NVENC or GPU is needed. It is not a website, and there is no installer: you build and run
from source, the way the original does.

## First time
1. Open PowerShell in this folder.
2. `powershell -ExecutionPolicy Bypass -File .\setup_windows.ps1`
   Installs MSYS2 (the compiler and libraries: FFmpeg with x264/x265, cairo, rsvg, ...) and builds the
   headless LaTeX tool into `..\MicroTeX-master\build`. Takes a while; needs internet.

## Rendering
    go.bat <ProjectName>  (or .\go.ps1 ...)
    .\go.ps1 <ProjectName> <Width> <Height> <Framerate> [-s] [-a] [-x] [-NoPlay]
    .\go.ps1 MandelbrotDemo 1280 720 30

Project names are any `.cpp` under `src\Projects` (e.g. the files in `src\Projects\Demos`). `-s` = smoketest
only, `-a` = no audio, `-x` = also write sfx/voice tracks. Output goes to `out\<Project>\<timestamp>\Video.mp4`.
Media for a project goes in `media\<Project>\` (this replaces the old `io_in` symlink).

## Knobs (environment variables)
| Variable | Default | Meaning |
|---|---|---|
| `SWAPTUBE_CODEC` | `libx264` | `libx265` gives 10-bit HEVC (slower, smaller) |
| `SWAPTUBE_CRF` | `18` | quality, lower = better |
| `SWAPTUBE_PRESET` | `veryfast` | x264/x265 preset |
| `SWAPTUBE_THREADS` | all cores | CPU threads used for the compute kernels |
| `MICROTEX_DIR` | `..\MicroTeX-master\build` | where `LaTeX.exe` lives |

Set one with e.g. `$env:SWAPTUBE_THREADS = 8` before `.\go.ps1`. Expect much slower rendering than a GPU for
heavy scenes (raymarched 3D, volumetric fractals). Develop at low resolution, e.g. `.\go.ps1 Proj 640 360 30`.

## What changed from upstream
- `src/Compat/` - CPU implementation of the CUDA runtime pieces used (launches, memory, atomics, `cuComplex`, `thrust::complex`).
- `src/CUDA/*.cu` - launches rewritten to `CPU_LAUNCH(kernel, grid, block)(args)`; compiled as C++. `reverse_conway_kernel` is now two launches and `compute_aabb` no longer uses shared memory/`__syncthreads` (same results, no block barriers on a CPU).
- `src/IO/VideoWriter.cpp` - software x264/x265 encode via libswscale instead of NVENC/VA-API.
- Windows fixes: terminal width, ANSI/UTF-8 console, folder creation, MicroTeX and `pdftocairo` invocation, fd redirection.
- `tools/microtex/` - small headless LaTeX->SVG tool on MicroTeX's cairo backend (stock MicroTeX on Windows builds a GUI-only sample that swaptube cannot drive).
- `tools/port_launches.py` - redo the launch rewrite if you merge newer upstream `src/CUDA` code.
- `CMakeLists.txt` - CPU-only, pkg-config based. `-DSWAPTUBE_NATIVE=OFF` disables `-march=native`.

## Known gaps
- Written and tested on Linux with the same code; the Windows scripts and `_WIN32` code paths have not been run on a real Windows machine.
- `UIDemo` needs an interactive terminal and ffplay. `ConwayDemo` appears to over-read a pixel buffer (harmless on a GPU, a crash on a CPU).
- `__syncthreads`/`__shared__` kernels written in future upstream code will fail to compile on purpose; restructure them as was done for the two above.
