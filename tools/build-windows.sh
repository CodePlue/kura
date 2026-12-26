#!/usr/bin/env bash
set -euo pipefail

# Cross-compile a self-contained release Windows x64 osk.exe from Linux using
# xwin's official Microsoft MSVC static CRT + Windows SDK import libraries
# (zero VCRUNTIME140.dll / VC++ Redistributable requirement on Windows).

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK_DIR="${XWIN_SPLAT_DIR:-$HOME/.cache/xwin-sdk/splat}"

if [[ ! -d "$SDK_DIR/crt/lib/x86_64" ]]; then
    echo "error: Windows SDK splat not found at $SDK_DIR" >&2
    echo "Run xwin first: xwin --accept-license --arch x86_64 --sdk-version 10.0.22621 splat --output \"$SDK_DIR\"" >&2
    exit 1
fi

STATIC_DIR="$HOME/.cache/xwin-sdk/static-crt"
mkdir -p "$STATIC_DIR"
ln -sf "$SDK_DIR/crt/lib/x86_64/libcmt.lib" "$STATIC_DIR/msvcrt.lib"
ln -sf "$SDK_DIR/crt/lib/x86_64/libvcruntime.lib" "$STATIC_DIR/vcruntime.lib"
ln -sf "$SDK_DIR/sdk/lib/ucrt/x86_64/libucrt.lib" "$STATIC_DIR/ucrt.lib"

OUT="${1:-$ROOT/osk.exe}"
export LIB="$STATIC_DIR;$SDK_DIR/crt/lib/x86_64;$SDK_DIR/sdk/lib/um/x86_64;$SDK_DIR/sdk/lib/ucrt/x86_64"

cd "$ROOT"
blood build osk.cli.main --target windows-x64 --release --opt 3 --lto thin -o "$OUT"
ls -lh "$OUT"
