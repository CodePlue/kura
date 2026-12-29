#!/usr/bin/env bash
set -euo pipefail

# Kura Linux installer
# Supports:
#   1. Local install from repo or extracted release bundle:
#        ./packaging/linux/install.sh
#   2. One-line remote install from latest GitHub Release:
#        curl -fsSL https://raw.githubusercontent.com/CodePlue/kura/main/packaging/linux/install.sh | bash
#   3. System-wide install:
#        sudo PREFIX=/usr/local ./packaging/linux/install.sh

REPO="${KURA_REPO:-CodePlue/kura}"
PREFIX="${PREFIX:-${XDG_DATA_HOME:+$(dirname "$XDG_DATA_HOME")}}"
if [[ -z "${PREFIX}" || "${PREFIX}" == "/" ]]; then
    PREFIX="${HOME}/.local"
fi

BIN_DIR="${PREFIX}/bin"
DATA_DIR="${PREFIX}/share/kura/data"
APP_DIR="${PREFIX}/share/applications"
META_DIR="${PREFIX}/share/metainfo"
ICON_ROOT="${PREFIX}/share/icons/hicolor"
APP_ID="io.github.codeplue.Kura"

TMP_DIR=""
cleanup() {
    if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT

find_local_root() {
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
    for cand in \
        "$script_dir" \
        "$(cd "$script_dir/../.." 2>/dev/null && pwd || true)" \
        "$(pwd)"; do
        if [[ -n "$cand" && ( -x "$cand/kura" || -x "$cand/osk" ) && -d "$cand/data" ]]; then
            echo "$cand"
            return 0
        fi
    done
    return 1
}

SRC_ROOT=""
if SRC_ROOT="$(find_local_root)"; then
    echo "Installing Kura from local directory: $SRC_ROOT"
else
    ARCH="$(uname -m)"
    if [[ "$ARCH" != "x86_64" ]]; then
        echo "error: prebuilt Kura releases are currently only available for x86_64 (detected: ${ARCH})." >&2
        echo "To build from source with Blood:" >&2
        echo "  git clone https://github.com/${REPO}.git && cd kura" >&2
        echo "  blood build osk.cli.main --release --opt 3 --lto thin -o ./kura" >&2
        echo "  ./packaging/linux/install.sh" >&2
        exit 1
    fi
    echo "Downloading latest Kura release from github.com/${REPO}..."
    TMP_DIR="$(mktemp -d)"
    URL="https://github.com/${REPO}/releases/latest/download/kura-linux-x86_64.tar.gz"
    curl -fsSL "$URL" -o "${TMP_DIR}/kura.tar.gz"
    tar -xzf "${TMP_DIR}/kura.tar.gz" -C "${TMP_DIR}"
    if [[ -x "${TMP_DIR}/kura" ]]; then
        SRC_ROOT="${TMP_DIR}"
    elif [[ -x "${TMP_DIR}/kura/kura" ]]; then
        SRC_ROOT="${TMP_DIR}/kura"
    else
        echo "error: downloaded archive did not contain kura binary" >&2
        exit 1
    fi
fi

KURA_BIN="${SRC_ROOT}/kura"
if [[ ! -x "$KURA_BIN" && -x "${SRC_ROOT}/osk" ]]; then
    KURA_BIN="${SRC_ROOT}/osk"
fi

mkdir -p "$BIN_DIR" "$DATA_DIR" "$APP_DIR" "$META_DIR"

install -m 755 "$KURA_BIN" "${BIN_DIR}/kura"

if [[ -f "${SRC_ROOT}/bin/kura-voice" ]]; then
    install -m 755 "${SRC_ROOT}/bin/kura-voice" "${BIN_DIR}/kura-voice"
elif [[ -f "${SRC_ROOT}/kura-voice" ]]; then
    install -m 755 "${SRC_ROOT}/kura-voice" "${BIN_DIR}/kura-voice"
else
    cat > "${BIN_DIR}/kura-voice" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
exec "${SELF_DIR}/kura" --voice-daemon "$@"
EOF
    chmod 755 "${BIN_DIR}/kura-voice"
fi

# Install dictionary, n-gram, and Chime prediction data (including subdirectories)
cp -a "${SRC_ROOT}/data/." "${DATA_DIR}/"

# Install FreeDesktop entry & AppStream metadata
DESKTOP_SRC="${SRC_ROOT}/packaging/linux/${APP_ID}.desktop"
[[ -f "${SRC_ROOT}/${APP_ID}.desktop" ]] && DESKTOP_SRC="${SRC_ROOT}/${APP_ID}.desktop"
if [[ -f "$DESKTOP_SRC" ]]; then
    install -m 644 "$DESKTOP_SRC" "${APP_DIR}/${APP_ID}.desktop"
fi

META_SRC="${SRC_ROOT}/packaging/linux/${APP_ID}.metainfo.xml"
[[ -f "${SRC_ROOT}/${APP_ID}.metainfo.xml" ]] && META_SRC="${SRC_ROOT}/${APP_ID}.metainfo.xml"
if [[ -f "$META_SRC" ]]; then
    install -m 644 "$META_SRC" "${META_DIR}/${APP_ID}.metainfo.xml"
fi

# Install hicolor icons (all standard PNG sizes + scalable SVG)
ICON_SRC_DIR="${SRC_ROOT}/assets/icons"
[[ -d "${SRC_ROOT}/icons" ]] && ICON_SRC_DIR="${SRC_ROOT}/icons"
if [[ -d "$ICON_SRC_DIR" ]]; then
    for sz in 16 32 48 64 128 256 512; do
        if [[ -f "${ICON_SRC_DIR}/kura-${sz}.png" ]]; then
            mkdir -p "${ICON_ROOT}/${sz}x${sz}/apps"
            install -m 644 "${ICON_SRC_DIR}/kura-${sz}.png" "${ICON_ROOT}/${sz}x${sz}/apps/${APP_ID}.png"
        fi
    done
    if [[ -f "${ICON_SRC_DIR}/kura.svg" ]]; then
        mkdir -p "${ICON_ROOT}/scalable/apps"
        install -m 644 "${ICON_SRC_DIR}/kura.svg" "${ICON_ROOT}/scalable/apps/${APP_ID}.svg"
    fi
fi

# Install optional systemd user unit template for kura-voice
SERVICE_SRC="${SRC_ROOT}/packaging/linux/kura-voice.service"
[[ -f "${SRC_ROOT}/kura-voice.service" ]] && SERVICE_SRC="${SRC_ROOT}/kura-voice.service"
SERVICE_DST="${PREFIX}/share/kura/kura-voice.service"
if [[ -f "$SERVICE_SRC" ]]; then
    install -m 644 "$SERVICE_SRC" "$SERVICE_DST"
fi

# Refresh desktop and icon caches so Kura appears immediately in system searches
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$ICON_ROOT" >/dev/null 2>&1 || true
fi

# Restart running kura-voice systemd user service so the new binary takes effect immediately
if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet kura-voice.service 2>/dev/null; then
    echo "Restarting kura-voice.service..."
    systemctl --user restart kura-voice.service || true
fi

# Runtime shared library check
if command -v ldd >/dev/null 2>&1; then
    MISSING_LIBS="$(ldd "${BIN_DIR}/kura" 2>/dev/null | awk '/not found/ {print $1}' | tr '\n' ' ' | sed 's/ *$//')"
    if [[ -n "$MISSING_LIBS" ]]; then
        echo "" >&2
        echo "Warning: missing runtime shared libraries: ${MISSING_LIBS}" >&2
        echo "Install the corresponding system packages for your distro:" >&2
        echo "  Debian/Ubuntu: sudo apt install libpulse0 libcairo2 libpango-1.0-0 libpangocairo-1.0-0 libxkbcommon0 libsqlite3-0" >&2
        echo "  Fedora:        sudo dnf install pulseaudio-libs cairo pango libxkbcommon sqlite-libs" >&2
        echo "  Arch:          sudo pacman -S libpulse cairo pango libxkbcommon sqlite" >&2
    fi
fi

echo ""
echo "Kura installed successfully!"
echo "  Binary:   ${BIN_DIR}/kura"
echo "  Voice:    ${BIN_DIR}/kura-voice"
echo "  Data:     ${DATA_DIR}"
echo "  Desktop:  ${APP_DIR}/${APP_ID}.desktop"
if [[ -f "$SERVICE_DST" ]]; then
    echo "  Service:  ${SERVICE_DST}"
    echo "  Autostart voice (optional): mkdir -p ~/.config/systemd/user && cp \"${SERVICE_DST}\" ~/.config/systemd/user/ && systemctl --user enable --now kura-voice.service"
fi
echo "  Config:   ${XDG_CONFIG_HOME:-$HOME/.config}/kura"

if [[ -e /dev/uinput && ! -w /dev/uinput ]]; then
    echo ""
    echo "Tip: /dev/uinput exists but is not writable; for compositors without virtual-keyboard-v1, grant access via your 'input' group or a udev rule."
fi

case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
        echo ""
        echo "Note: ${BIN_DIR} is not currently in your PATH."
        echo "Add it to your shell profile:"
        echo "  export PATH=\"${BIN_DIR}:\$PATH\""
        ;;
esac
