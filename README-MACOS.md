# SwapTube - macOS, CPU rendering

The same CPU port as the Windows one: the original swaptube (https://github.com/2swap/swaptube) with every GPU
dependency removed. The CUDA kernels run as ordinary C++ across all your CPU cores. No CUDA, no Metal, no GPU
needed. Works on Apple Silicon and Intel Macs. You build and run from source; nothing is installed system-wide
except the MacPorts (or Homebrew) packages.

## First time
1. Open Terminal in this folder.
2. If you downloaded the zip, clear the "downloaded from the internet" flag so macOS lets the scripts run:
       xattr -dr com.apple.quarantine .
       chmod +x setup_macos.sh go.sh
3. Install the C++ compiler tools if you don't have them (`xcode-select --install`). You also need a package
   manager: **MacPorts** (https://www.macports.org) or Homebrew (https://brew.sh). The scripts use MacPorts if
   it is installed, otherwise Homebrew.
4. Run `./setup_macos.sh`. With MacPorts it runs `sudo port install ...` (it will ask for your password) for
   cmake, ninja, pkgconfig, ffmpeg, cairo, librsvg, glib2, libpng, gdk-pixbuf2, poppler, fontconfig, tinyxml2,
   plus `cairomm-1.0` and `pangomm-1.4` for the LaTeX tool, then builds that tool into
   `../MicroTeX-master/build`. Takes a while; needs internet.

## Rendering
    ./go.sh <ProjectName> <Width> <Height> <Framerate> [-s] [-a] [-x] [-n]
    ./go.sh MandelbrotDemo 1280 720 30

Project names are any `.cpp` under `src/Projects`. `-s` = smoketest only, `-a` = no audio, `-x` = also write
sfx/voice tracks, `-n` = don't open the result. Output goes to `out/<Project>/<timestamp>/Video.mp4`.
Media for a project goes in `media/<Project>/`. `go.sh` also works on Linux.

## Knobs (environment variables)
| Variable | Default | Meaning |
|---|---|---|
| `SWAPTUBE_CODEC` | `libx264` | `libx265` gives 10-bit HEVC (slower, smaller) |
| `SWAPTUBE_CRF` | `18` | quality, lower = better |
| `SWAPTUBE_PRESET` | `veryfast` | x264/x265 preset |
| `SWAPTUBE_THREADS` | all cores | CPU threads used for the compute kernels |
| `MICROTEX_DIR` | `../MicroTeX-master/build` | where the `LaTeX` tool lives |

Example: `SWAPTUBE_THREADS=6 ./go.sh FractalJourney 1920 1080 30`.

## What differs from the Windows port
- `go.sh` / `setup_macos.sh` replace the PowerShell scripts, and `tools/macos_env.sh` points the compiler and
  pkg-config at `/opt/local` (MacPorts) or the Homebrew prefix, which Apple's toolchain doesn't search by itself.
- Worker threads are created with an explicit 64 MB stack (macOS gives secondary threads only 512 KB by default).
- Three source fixes that Apple's clang/libc++ require and GCC let slide: a missing `#include <map>`
  (`RubiksGraphScene.cpp`), a narrowing conversion (`BeaverIndividualScene.cpp`) and a variable-length array with
  an initialiser (`BeaverTNF3DScene.cpp`).
- Live-preview pipe uses `popen` mode "w" (macOS rejects "wb"); CMake skips `-march=native` on Apple Silicon.

## Known gaps
- Developed and checked on Linux, not on a real Mac (see below for exactly what was checked). Expect that the
  first run on your Mac might need a small fix; send me the error text.
- LaTeX scenes need the older C++ bindings: MacPorts ports `cairomm-1.0` and `pangomm-1.4` (Homebrew:
  `cairomm@1.14`, `pangomm@2.46`). MacPorts' plain `cairomm` and `pangomm` ports are newer APIs and don't work.
  If setup says it couldn't install them, everything except LaTeX scenes still works.
- ffmpeg needs libx264 (MacPorts: the `+gpl2` variant, which is on by default). Setup warns if it's missing.
- `Space.cpp`, `OldSpace.cpp` and `Demos/Beaver3DDemo.cpp` don't compile (they are broken upstream, on any
  compiler). `UIDemo` needs an interactive terminal and ffplay.
