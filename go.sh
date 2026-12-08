#!/bin/bash
# Build and render a SwapTube project (CPU edition) on macOS or Linux.
#   ./go.sh <ProjectName> <Width> <Height> <Framerate> [-s] [-a] [-x] [-n]
#   -s  smoketest only     -a  no audio     -x  also write sfx/voice tracks     -n  don't open the result
# Example:  ./go.sh MandelbrotDemo 1280 720 30
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(pwd)"

if [ $# -lt 4 ]; then
    sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
fi
PROJECT="$1"; WIDTH="$2"; HEIGHT="$3"; FPS="$4"; shift 4
SMOKE_ONLY=0; AUDIO=1; SFX=0; PLAY=1
for flag in "$@"; do
    case "$flag" in
        -s) SMOKE_ONLY=1 ;;
        -a) AUDIO=0 ;;
        -x) SFX=1 ;;
        -n) PLAY=0 ;;
        *) echo "go.sh: unknown option $flag"; exit 1 ;;
    esac
done
SAMPLERATE=48000

# Libraries from MacPorts (/opt/local) or Homebrew
. "$ROOT/tools/macos_env.sh"
swaptube_export_env
JOBS="$( (sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4) | head -1 )"

SRC="$(find src/Projects -name "$PROJECT.cpp" | head -1)"
if [ -z "$SRC" ]; then echo "go.sh: project '$PROJECT' not found under src/Projects"; exit 1; fi
ACTIVE="src/Projects/.active_project.cpp"
cp "$SRC" "$ACTIVE"

STAMP="$(date +%Y-%m-%d_%H.%M.%S)"
OUT="$ROOT/out/$PROJECT/$STAMP"
IN="$ROOT/media/$PROJECT"
mkdir -p "$OUT" "$IN/latex" build

# LaTeX tool built by setup_macos.sh, sitting next to this folder like upstream expects
export MICROTEX_DIR="${MICROTEX_DIR:-$ROOT/../MicroTeX-master/build}"
[ -x "$MICROTEX_DIR/LaTeX" ] || echo "warning: LaTeX tool not found at $MICROTEX_DIR - LaTeX scenes will fail (run ./setup_macos.sh)"

cleanup() {
    rm -f build/io_in build/io_out "$ACTIVE"
    cp "$SRC" "$OUT/$PROJECT.cpp" 2>/dev/null || true
}
trap cleanup EXIT

echo "=================== COMPILE ==================="
cd build
cmake -G Ninja .. -DCMAKE_BUILD_TYPE=Release
ninja -j "$JOBS"

# swaptube reads/writes io_in/ and io_out/ relative to its working directory
rm -f io_in io_out
ln -s "$IN" io_in
ln -s "$OUT" io_out
COUNTS="$OUT/microblock_counts.txt"

echo "===================== RUN ====================="
./swaptube 320 180 "$FPS" "$SAMPLERATE" smoketest "$AUDIO" "$SFX" "$COUNTS"
if [ "$SMOKE_ONLY" -eq 0 ]; then
    find "$OUT" -mindepth 1 -maxdepth 1 ! -name microblock_counts.txt -exec rm -rf {} +
    ./swaptube "$WIDTH" "$HEIGHT" "$FPS" "$SAMPLERATE" render "$AUDIO" "$SFX" "$COUNTS"
fi
cd "$ROOT"

VIDEO="$OUT/Video.mp4"
echo "Done. Output: $OUT"
if [ "$SMOKE_ONLY" -eq 0 ] && [ "$PLAY" -eq 1 ] && [ -f "$VIDEO" ]; then
    if command -v ffplay >/dev/null 2>&1; then ffplay -autoexit -loglevel error "$VIDEO"
    elif command -v open >/dev/null 2>&1; then open "$VIDEO"
    fi
fi
