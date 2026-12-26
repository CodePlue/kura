#!/usr/bin/env bash
set -euo pipefail

# Kura Linux uninstaller
# Set PURGE=1 to also remove user config, learned history, and cached models.

PREFIX="${PREFIX:-${HOME}/.local}"
APP_ID="io.github.codeplue.Kura"

rm -f "${PREFIX}/bin/kura" "${PREFIX}/bin/kura-voice"
rm -rf "${PREFIX}/share/kura"
rm -f "${PREFIX}/share/applications/${APP_ID}.desktop"
rm -f "${PREFIX}/share/metainfo/${APP_ID}.metainfo.xml"
for sz in 16 32 48 64 128 256 512; do
    rm -f "${PREFIX}/share/icons/hicolor/${sz}x${sz}/apps/${APP_ID}.png"
done
rm -f "${PREFIX}/share/icons/hicolor/scalable/apps/${APP_ID}.svg"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${PREFIX}/share/applications" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "${PREFIX}/share/icons/hicolor" >/dev/null 2>&1 || true
fi

if [[ "${PURGE:-0}" == "1" ]]; then
    rm -rf "${XDG_CONFIG_HOME:-$HOME/.config}/kura"
    rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/kura"
    rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/kura"
    echo "Kura and all user data removed."
else
    echo "Kura uninstalled. User settings and models were kept in:"
    echo "  ${XDG_CONFIG_HOME:-$HOME/.config}/kura"
    echo "  ${XDG_DATA_HOME:-$HOME/.local/share}/kura"
    echo "(Re-run with PURGE=1 to delete user data.)"
fi
