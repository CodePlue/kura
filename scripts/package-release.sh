#!/usr/bin/env bash
set -euo pipefail

# Build and package release archives for both Linux x86_64 and Windows x86_64
# ready to attach to a GitHub Release for one-click auto-updates.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${1:-$ROOT/dist}"
mkdir -p "$DIST"

cd "$ROOT"

echo "==> Running Blood unit tests..."
blood test

echo "==> Building Linux x86_64 release binary..."
LINUX_STAGE="$(mktemp -d)"
WIN_STAGE="$(mktemp -d)"
trap 'rm -rf "$LINUX_STAGE" "$WIN_STAGE"' EXIT

blood build osk.cli.main --release --opt 3 --lto thin -o "$LINUX_STAGE/kura"
"$LINUX_STAGE/kura" --selftest
VER="$("$LINUX_STAGE/kura" --version | awk '{print $2}')"
echo "==> Packaging Kura v${VER} for Linux x86_64..."

cp "$ROOT/bin/kura-voice" "$LINUX_STAGE/kura-voice"
chmod 755 "$LINUX_STAGE/kura" "$LINUX_STAGE/kura-voice"
cp -r "$ROOT/data" "$LINUX_STAGE/data"
mkdir -p "$LINUX_STAGE/icons"
cp "$ROOT/assets/icons/"*.png "$ROOT/assets/icons/kura.svg" "$LINUX_STAGE/icons/"
cp "$ROOT/packaging/linux/io.github.codeplue.Kura.desktop" "$LINUX_STAGE/"
cp "$ROOT/packaging/linux/io.github.codeplue.Kura.metainfo.xml" "$LINUX_STAGE/"
cp "$ROOT/packaging/linux/kura-voice.service" "$LINUX_STAGE/"
cp "$ROOT/packaging/linux/install.sh" "$ROOT/packaging/linux/uninstall.sh" "$LINUX_STAGE/"
chmod 755 "$LINUX_STAGE/install.sh" "$LINUX_STAGE/uninstall.sh"
cp "$ROOT/LICENSE" "$ROOT/README.md" "$LINUX_STAGE/"

tar -C "$LINUX_STAGE" -czf "$DIST/kura-linux-x86_64.tar.gz" .

if [[ -d "${XWIN_SPLAT_DIR:-$HOME/.cache/xwin-sdk/splat}/crt/lib/x86_64" ]]; then
    echo "==> Cross-compiling Windows x86_64 release binary..."
    "$ROOT/scripts/build-windows.sh" "$WIN_STAGE/kura.exe"
    cp "$WIN_STAGE/kura.exe" "$DIST/kura-windows-x86_64.exe"
    cp "$ROOT/bin/kura-voice.cmd" "$WIN_STAGE/kura-voice.cmd"
    cp -r "$ROOT/data" "$WIN_STAGE/data"
    cp "$ROOT/assets/icons/kura.ico" "$WIN_STAGE/kura.ico"
    cp "$ROOT/packaging/windows/install.ps1" "$ROOT/packaging/windows/uninstall.ps1" "$WIN_STAGE/"
    cp "$ROOT/LICENSE" "$ROOT/README.md" "$WIN_STAGE/"

    echo "==> Packaging Kura v${VER} for Windows x86_64..."
    python3 -c '
import os, sys, zipfile
src, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for root, _, files in os.walk(src):
        for fn in sorted(files):
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, src)
            zf.write(full, rel)
' "$WIN_STAGE" "$DIST/kura-windows-x86_64.zip"
else
    echo "warning: xwin SDK not found; skipping Windows archive" >&2
fi

(cd "$DIST" && sha256sum kura-* > SHA256SUMS.txt)
echo "==> Release artifacts ready in $DIST:"
ls -lh "$DIST"
cat "$DIST/SHA256SUMS.txt"
