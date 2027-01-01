#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
umask 077
t=$(mktemp -d "$1/Wibu.XXXXXXXX")
cleanup() {
    if [ -d "$t/volume" ]; then hdiutil detach "$t/volume" || return; fi
    rm -rf "$t"
}
trap cleanup EXIT
url='https://www.wibu.com/us/support/user/downloads-user-software/file/download/18699.html?tx_wibudownloads_downloadlist%5BdirectDownload%5D=directDownload&cHash=888a5429f6b9c5e706792487431eda70'
curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 900 --retry 2 -o "$t/cm.dmg" "$url"
test "$(shasum -a 256 < "$t/cm.dmg" | awk '{print $1}')" = 737bcae2fa4eec3b9a4d3f090ad79225a04224a0f63a95f09c3ad6306bb669c5
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$t/volume" "$t/cm.dmg"
pkg="$t/volume/CmInstall.pkg"
sig=$(pkgutil --check-signature "$pkg")
grep -Fq 'Developer ID Installer: WIBU-SYSTEMS AG (2SE7W37452)' <<<"$sig"
grep -Fq 'trusted by the Apple notary service' <<<"$sig"
open -W "$pkg"
