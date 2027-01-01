#!/bin/bash
# Official PTV public setup. Resume whole verified-size parts on the next run.
set -euo pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
name=Setup_VISSIM_2025.00-16_x64.exe
url="https://cgi.ptvgroup.com/visionSetups/Setups/VISSIM/250/$name"
size=1401865552
sha=f6db6d560ebb3b9f63421ace205de392eade1ff1050f6f19477c2c7ca41c6d68
chunk=4194304
script=$(cd "$(dirname "$0")" && pwd)/fetch16.sh
cd "$1"
if [ "${2:-}" = part ]; then
    n=$3
    a=$((n*chunk)); b=$((a+chunk-1)); if [ "$b" -ge "$size" ]; then b=$((size-1)); fi
    f=$(printf '%04d' "$n")
    len=$((b-a+1))
    if [ -f "$f.part" ] && [ "$(stat -f %z "$f.part")" = "$len" ]; then echo "$len"; exit 0; fi
    for delay in 0 3 10; do
        sleep "$delay"
        if curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 300 --speed-limit 2048 --speed-time 40 \
            --max-filesize "$len" --range "$a-$b" -D "$f.headers" -o "$f.tmp" "$url" && \
            grep -Eiq "^Content-Range: bytes $a-$b/$size[[:space:]]*$" "$f.headers" && [ "$(stat -f %z "$f.tmp")" = "$len" ]; then
            mv "$f.tmp" "$f.part"; rm -f "$f.headers"; echo "$len"; exit 0
        fi
    done
    exit 255
fi
valid() { [ -f "$1" ] && [ "$(shasum -a 256 < "$1" | awk '{print $1}')" = "$sha" ]; }
if valid "$name"; then exit 0; fi
mkdir -p chunks
seq 0 $(((size-1)/chunk)) | xargs -n 1 -P 8 /bin/bash "$script" "$PWD/chunks" part |
    while read -r bytes; do
        done_bytes=$((${done_bytes:-0}+bytes))
        echo "PROGRESS:$done_bytes/$size"
    done || exit 27
echo 'PHASE:正在合并并校验 PTV 安装包…'
cat chunks/????.part > "$name.tmp"
if ! valid "$name.tmp"; then rm -f "$name.tmp" chunks/????.part; exit 28; fi
mv "$name.tmp" "$name"
rm -f chunks/????.part
