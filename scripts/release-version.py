#!/usr/bin/env python3
"""Set Kura's release version in source and packaging manifests."""

from datetime import date
from pathlib import Path
import re
import sys

SEMVER = re.compile(r"^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$")


def fail(message):
    raise SystemExit(f"release-version: {message}")


def replace_version(path, pattern, version):
    text = path.read_text(encoding="utf-8")
    updated, count = re.subn(
        pattern,
        lambda match: match.group(1) + version + match.group(2),
        text,
        count=1,
    )
    if count != 1:
        fail(f"could not find the version in {path}")
    path.write_text(updated, encoding="utf-8")


def main():
    if len(sys.argv) not in (2, 3):
        fail("usage: release-version.py VERSION [ROOT]")

    raw_version = sys.argv[1]
    version = raw_version[1:] if raw_version.startswith("v") else raw_version
    if not SEMVER.fullmatch(version):
        fail(f"expected a semantic version like 0.2.1, got '{raw_version}'")

    root = (
        Path(sys.argv[2]).resolve()
        if len(sys.argv) == 3
        else Path(__file__).resolve().parent.parent
    )
    platform = root / "src/platform/platform.blood"
    package = root / "package.blood"
    windows_installer = root / "packaging/windows/install.ps1"
    metainfo = root / "packaging/linux/io.github.codeplue.Kura.metainfo.xml"

    replace_version(
        platform,
        r'(pub const APP_VERSION:\s*str\s*=\s*")[^"]+(")',
        version,
    )
    replace_version(
        package,
        r'(?m)^(\s*version:\s*")[^"]+(")',
        version,
    )
    replace_version(
        windows_installer,
        r"(\$AppVersion\s*=\s*')[^']+(')",
        version,
    )

    metadata = metainfo.read_text(encoding="utf-8")
    if not re.search(rf'<release version="{re.escape(version)}"', metadata):
        marker = "  <releases>\n"
        if marker not in metadata:
            fail(f"could not find the releases section in {metainfo}")
        entry = (
            f'    <release version="{version}" date="{date.today().isoformat()}">\n'
            "      <description>\n"
            f"        <p>Release {version}.</p>\n"
            "      </description>\n"
            "    </release>\n"
        )
        metadata = metadata.replace(marker, marker + entry, 1)
        metainfo.write_text(metadata, encoding="utf-8")

    checks = [
        (platform, r'pub const APP_VERSION:\s*str\s*=\s*"([^"]+)"'),
        (package, r'(?m)^\s*version:\s*"([^"]+)"'),
        (windows_installer, r"\$AppVersion\s*=\s*'([^']+)'"),
        (metainfo, r'<release version="([^"]+)"'),
    ]
    detected = []
    for path, pattern in checks:
        match = re.search(pattern, path.read_text(encoding="utf-8"))
        if not match:
            fail(f"could not verify the version in {path}")
        detected.append(match.group(1))

    if set(detected) != {version}:
        fail(f"version mismatch after update: {detected}")
    print(f"Release version set to {version}")


if __name__ == "__main__":
    main()