#!/bin/bash
# Finder entry; never run the installer or Wine as root.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin
installed='/Applications/PTV Vissim 2025.app'
if [ -d "$installed" ]; then
    test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$installed/Contents/Info.plist")" = local.vissim2025.student.mac || { echo 'Unexpected application ID'; exit 1; }
    codesign --verify --deep --strict "$installed"
    if [ "${1:-}" = --check ]; then echo 'Existing app verified'; exit 0; fi
    exec open "$installed"
fi
exec /bin/bash scripts/first-run.sh "$@"
