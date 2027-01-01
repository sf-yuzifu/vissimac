#!/bin/bash
# Run only in the dedicated community prefix after user confirmation.
set -euo pipefail
umask 077
: "${WINEPREFIX:?}" "${WINE:?}"
cache=$1
file=ndp48-x86-x64-allos-enu.exe
sha=95889d6de3f2070c07790ad6cf2000d33d9a1bdfc6a381725ab82ab1c314fd53
url="https://download.visualstudio.microsoft.com/download/pr/7afca223-55d2-470a-8edc-6a1739ae3252/abd170b4b0ec15ad0222a809b761a036/$file"
export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
ready() {
    local value
    value=$("$WINE" reg query 'HKLM\Software\Microsoft\NET Framework Setup\NDP\v4\Full' /v Release |
        awk '$1=="Release" && $2=="REG_DWORD" {print $3}' | tr -d '\r') || return 1
    [[ $value =~ ^0x[0-9a-fA-F]+$ ]] && (( value >= 528040 )) &&
        "$WINE" 'C:\windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /help >/dev/null
}
roots() {
    "$WINE" reg add 'HKLM\Software\Microsoft\.NETFramework' /v InstallRoot /d 'C:\windows\Microsoft.NET\Framework64\' /reg:64 /f
    "$WINE" reg add 'HKLM\Software\Microsoft\.NETFramework' /v InstallRoot /d 'C:\windows\Microsoft.NET\Framework\' /reg:32 /f
}
if [ -f "$WINEPREFIX/system.reg" ] && ready; then roots; exit 0; fi
mkdir -p "$cache"
if [ -f "$(dirname "$0")/portable.sh" ] && [ -d "$(dirname "$0")/engine" ]; then
    source "$(dirname "$0")/portable.sh"
    verified_download "$file" "$sha" "$url"
fi
if [ ! -f "$cache/$file" ]; then
    tmp=$(mktemp "$cache/dotnet.XXXXXXXX")
    trap 'rm -f "$tmp"' EXIT
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 --max-time 900 -o "$tmp" "$url"
    [ "$(shasum -a 256 < "$tmp" | awk '{print $1}')" = "$sha" ] || exit 21
    mv "$tmp" "$cache/$file"
fi
[ "$(shasum -a 256 < "$cache/$file" | awk '{print $1}')" = "$sha" ] || exit 21
export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree,mshtml='
if [ ! -f "$WINEPREFIX/system.reg" ]; then "$WINE" wineboot -i; fi
"$WINE" winecfg -v win7
stage=$(mktemp -d "$WINEPREFIX/drive_c/net48.XXXXXXXX")
trap 'rm -rf "$stage"; "$WINE" winecfg -v win10' EXIT
cp "$cache/$file" "$stage/setup48.exe"
WINEDLLOVERRIDES='winemenubuilder.exe=d;fusion=b;mshtml=' "$WINE" "C:\\${stage##*/}\\setup48.exe" /q /norestart /log 'C:\install48.log'
export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
roots
ready
