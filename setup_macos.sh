#!/bin/bash
# One-time setup for SwapTube (CPU edition) on macOS (Apple Silicon or Intel), using MacPorts or Homebrew.
# Installs the libraries and builds the headless LaTeX tool.   chmod +x setup_macos.sh go.sh && ./setup_macos.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/tools/macos_env.sh"
swaptube_find_prefix

if ! xcode-select -p >/dev/null 2>&1; then
    echo "The Xcode command line tools (the C++ compiler) are not installed. Run:  xcode-select --install"
    echo "then run this script again."
    exit 1
fi

case "$SWAPTUBE_PM" in
macports)
    echo "== Using MacPorts at $SWAPTUBE_PREFIX. Installing packages (this takes a while; sudo will ask for your password)..."
    sudo port -N selfupdate
    # ffmpeg's +gpl2 variant (libx264 support) is on by default in MacPorts
    sudo port -N install cmake ninja pkgconfig ffmpeg cairo librsvg glib2 libpng gdk-pixbuf2 poppler fontconfig tinyxml2
    # The LaTeX tool uses MicroTeX's cairo backend, which needs the older cairomm 1.0 / pangomm 1.4 APIs.
    # (MacPorts' plain 'cairomm' and 'pangomm' ports are the newer APIs and will not do.)
    sudo port -N install cairomm-1.0 pangomm-1.4 || echo "note: could not install cairomm-1.0 / pangomm-1.4 - LaTeX scenes will not work"
    ;;
homebrew)
    echo "== Using Homebrew at $SWAPTUBE_PREFIX. Installing packages (this takes a while)..."
    brew install cmake ninja pkg-config ffmpeg cairo librsvg glib libpng gdk-pixbuf poppler fontconfig tinyxml2
    brew install cairomm@1.14 pangomm@2.46 || echo "note: could not install cairomm@1.14 / pangomm@2.46 - LaTeX scenes will not work"
    for f in cairomm@1.14 pangomm@2.46 glibmm@2.66 libsigc++@2; do      # versioned formulae are keg-only
        if brew --prefix "$f" >/dev/null 2>&1; then
            export PKG_CONFIG_PATH="$(brew --prefix "$f")/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
        fi
    done
    ;;
*)
    echo "Neither MacPorts nor Homebrew was found. Install MacPorts from https://www.macports.org (or Homebrew"
    echo "from https://brew.sh) and run this script again."
    exit 1
    ;;
esac
swaptube_export_env

# (captured first: "grep -q" closing the pipe early would make 'set -o pipefail' report a false failure)
ENCODERS="$(ffmpeg -hide_banner -encoders 2>/dev/null || true)"
case "$ENCODERS" in
    *libx264*) ;;
    *)
        echo "warning: this ffmpeg has no libx264 encoder; videos would fail to encode."
        [ "$SWAPTUBE_PM" = "macports" ] && echo "         try:  sudo port install ffmpeg +gpl2"
        ;;
esac

# MicroTeX (LaTeX in videos) lives next to this folder, like upstream expects: ../MicroTeX-master
MTX="$HERE/../MicroTeX-master"
if [ ! -x "$MTX/build/LaTeX" ]; then
    echo "== Building the headless LaTeX tool..."
    [ -f "$MTX/src/latex.cpp" ] || git clone --depth 1 https://github.com/NanoMichael/MicroTeX.git "$MTX"
    cmake -S "$HERE/tools/microtex" -B "$MTX/build" -G Ninja -DMICROTEX_SRC="$MTX" -DCMAKE_BUILD_TYPE=Release
    ninja -C "$MTX/build"
fi
echo
echo "Setup finished. Try:  ./go.sh MandelbrotDemo 1280 720 30"
