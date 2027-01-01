#!/bin/bash
# Sourced by the integrated installer only. Use the macOS system tools until
# the pinned packages are verified. No global package manager or shell profile.
portable_paths() {
    export PATH=/usr/bin:/bin:/usr/sbin:/sbin
    unset PYTHONPATH PYTHONHOME WINELOADER WINEDLLPATH WINEARCH WINELOADERNOEXEC WINEPATH
    unset DYLD_LIBRARY_PATH DYLD_FRAMEWORK_PATH DYLD_FALLBACK_LIBRARY_PATH DYLD_INSERT_LIBRARIES
    unset PERL5LIB PERL5OPT BASH_ENV ENV CDPATH
    export PYTHONNOUSERSITE=1 MVK_CONFIG_LOG_LEVEL=0
    cache="$base/download"
    tools="$base/tools-11.0-1"
    python="$tools/python/bin/python3"
    export WINE="$tools/Wine Stable.app/Contents/Resources/wine/bin/wine"
    export WINESERVER="${WINE%/*}/wineserver"
    export VISSIM_WINE_LIB="${WINE%/bin/wine}/lib/wine"
    export VISSIM_7ZIP="$tools/7zip/7zz"
}

install_space() {
    local free
    free=$(df -Pk "$base" | awk 'END {print $4}') || return 26
    [[ $free =~ ^[0-9]+$ ]] && (( free >= 12*1024*1024 )) || return 26
}

verified_download() {
    local name=$1 sha=$2 url=$3 file="$cache/$1" tmp
    [ ! -L "$file" ] || return 21
    if [ -f "$file" ] && [ "$(shasum -a 256 < "$file" | awk '{print $1}')" = "$sha" ]; then return 0; fi
    tmp=$(mktemp "$cache/part.XXXXXXXX") || return 27
    if ! curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 25 --max-time 1200 --retry 3 --retry-all-errors -o "$tmp" "$url"; then
        rm -f "$tmp"; echo "Download failed: $name" >&2; return 27
    fi
    if [ "$(shasum -a 256 < "$tmp" | awk '{print $1}')" != "$sha" ]; then
        rm -f "$tmp"; echo "SHA-256 mismatch: $name" >&2; return 21
    fi
    mv "$tmp" "$file"
}

portable_tools() (
    set -eu
    [ ! -L "$tools" ] && [ ! -L "$cache" ] || exit 22
    mkdir -p "$cache"
    if [ ! -e "$tools" ]; then
        echo 'PHASE:正在下载并校验 Wine 11.0…'
        verified_download wine.tar.xz b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388 \
            'https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-macos-x64.tar.xz'
        echo 'PHASE:正在准备应用专用的 Python 和 7-Zip…'
        verified_download python.tar.gz 608715a9847420a9928bdf8d2fb8138b85fdd688880a5f957c25513160597255 \
            'https://github.com/astral-sh/python-build-standalone/releases/download/20261215/cpython-3.12.16%2B20261215-aarch64-apple-darwin-install_only_stripped.tar.gz'
        verified_download 7zip.tar.xz c3278c141c50d4dbd3a6e884a88ef25802f1b64bdbdd49ee1525c180c58cf400 \
            'https://github.com/ip7z/7zip/releases/download/26.07/7z2607-mac.tar.xz'
        stage=$(mktemp -d "$base/unpack.XXXXXXXX")
        trap 'rm -rf "$stage"' EXIT
        mkdir "$stage/7zip"
        tar -xf "$cache/wine.tar.xz" -C "$stage"
        tar -xf "$cache/python.tar.gz" -C "$stage"
        tar -xf "$cache/7zip.tar.xz" -C "$stage/7zip"
        [ -x "$stage/Wine Stable.app/Contents/Resources/wine/bin/wine" ]
        [ -x "$stage/python/bin/python3" ] && [ -x "$stage/7zip/7zz" ] || exit 23
        mv "$stage" "$tools"
    fi
    [ "$("$WINE" --version)" = wine-11.0 ] || exit 23
    "$python" -I -B -c 'import hashlib, pathlib, subprocess, tempfile, xml.etree.ElementTree'
    "$VISSIM_7ZIP" i >/dev/null
)

wine_builtin() {
    [ -f "$1" ] && [ "$(dd if="$1" bs=1 skip=64 count=16 2>/dev/null)" = 'Wine builtin DLL' ]
}

portable_vc() (
    set -eu
    local_dir=$(mktemp -d "$WINEPREFIX/drive_c/vc.XXXXXXXX")
    trap 'rm -rf "$local_dir"' EXIT
    export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
    for dll in msvcp100 msvcr100 vcomp100 atl100 atl120 msvcp120 msvcr120 vcomp120 concrt140 msvcp140 msvcp140_1 msvcp140_2 msvcp140_atomic_wait msvcp140_codecvt_ids vcamp140 vccorlib140 vcomp140 vcruntime140 vcruntime140_1; do
        "$WINE" reg add 'HKCU\Software\Wine\DllOverrides' /v "$dll" /d native,builtin /f >/dev/null
    done
    while read -r id sha url; do
        echo "PHASE:正在安装 Microsoft Visual C++ ${id}…"
        verified_download "$id.exe" "$sha" "$url"
        cp "$cache/$id.exe" "$local_dir/$id.exe"
        # VC2013 MSI may leave Wine's higher-version placeholder in place.
        if [[ $id == 2013-* ]]; then
            dir=system32
            if [[ $id == 2013-x86 ]]; then dir=syswow64; fi
            for dll in msvcp120 msvcr120 vcomp120; do
                path="$WINEPREFIX/drive_c/windows/$dir/$dll.dll"
                if wine_builtin "$path"; then mv "$path" "$local_dir/$dir-$dll.dll"; fi
            done
        fi
        "$WINE" "C:\\${local_dir##*/}\\$id.exe" /q /norestart </dev/null || { rc=$?; [ "$rc" = 194 ] || exit "$rc"; }
    done <<'PACKAGES'
2010-x86 31d32fa39d52cac9a765a43660431f7a127eee784b54b2f5e2af3e2b763a1af8 https://download.microsoft.com/download/5/B/C/5BC5DBB3-652D-4DCE-B14A-475AB85EEF6E/vcredist_x86.exe
2010-x64 2fddbc3aaaab784c16bc673c3bae5f80929d5b372810dbc28649283566d33255 https://download.microsoft.com/download/A/8/0/A80747C3-41BD-45DF-B505-E9710D2744E0/vcredist_x64.exe
2013-x86 89f4e593ea5541d1c53f983923124f9fd061a1c0c967339109e375c661573c17 https://download.microsoft.com/download/0/5/6/056dcda9-d667-4e27-8001-8a0c6971d6b1/vcredist_x86.exe
2013-x64 20e2645b7cd5873b1fa3462b99a665ac8d6e14aae83ded9d875fea35ffdd7d7e https://download.microsoft.com/download/0/5/6/056dcda9-d667-4e27-8001-8a0c6971d6b1/vcredist_x64.exe
2022-x86 0c09f2611660441084ce0df425c51c11e147e6447963c3690f97e0b25c55ed64 https://download.visualstudio.microsoft.com/download/pr/ced55bd0-7b56-4221-832d-ba87f2f40e8c/0C09F2611660441084CE0DF425C51C11E147E6447963C3690F97E0B25C55ED64/VC_redist.x86.exe
2022-x64 cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b https://download.visualstudio.microsoft.com/download/pr/ced55bd0-7b56-4221-832d-ba87f2f40e8c/CC0FF0EB1DC3F5188AE6300FAEF32BF5BEEBA4BDD6E8E445A9184072096B713B/VC_redist.x64.exe
PACKAGES
    for dir in system32 syswow64; do
        for dll in msvcr100 msvcr120 msvcp120 vcomp120 msvcp140 vcruntime140; do
            path="$WINEPREFIX/drive_c/windows/$dir/$dll.dll"
            if [ ! -s "$path" ] || wine_builtin "$path"; then echo "Missing native runtime: $dir/$dll" >&2; exit 23; fi
        done
    done
    "$WINE" winecfg -v win10
    "$WINESERVER" -w
)
