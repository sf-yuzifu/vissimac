#!/bin/bash
# Finder entry; never run the installer or Wine as root.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin
installed=''
for candidate in '/Applications/VissiMac.app' '/Applications/PTV Vissim 2025.app'; do
    if [ -d "$candidate" ]; then installed="$candidate"; break; fi
done
if [ -n "$installed" ]; then
    case "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$installed/Contents/Info.plist")" in
        local.vissimac.community|local.vissim2025.student.mac|local.vissim2025.student.community) ;;
        *) echo 'Unexpected application ID'; exit 1 ;;
    esac
    codesign --verify --deep --strict "$installed"
    if [ "${1:-}" = --check ]; then echo 'Existing app verified'; exit 0; fi
    exec open "$installed"
fi
exec /bin/bash scripts/first-run.sh "$@"
