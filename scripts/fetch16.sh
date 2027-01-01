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
script=$(cd "$(dirname "$0")" && pwd)/${0##*/}
[[ ! -L $1 ]] || exit 22
cd "$1"
paused() { [[ -n ${VISSIM_PAUSE:-} && -f $VISSIM_PAUSE ]]; }
if [ "${2:-}" = part ]; then
    paused && exit 255
    n=$3
    a=$((n*chunk)); b=$((a+chunk-1)); if [ "$b" -ge "$size" ]; then b=$((size-1)); fi
    f=$(printf '%04d' "$n")
    len=$((b-a+1))
    for suffix in part headers tmp; do
        [[ ! -L $f.$suffix && ( ! -e $f.$suffix || -f $f.$suffix ) ]] || exit 255
    done
    if [ -f "$f.part" ] && [ "$(stat -f %z "$f.part")" = "$len" ]; then echo "$len"; exit 0; fi
    rm -f "$f.tmp" "$f.headers"
    for delay in 0 3 10; do
        paused && exit 255
        if (( delay )); then echo 'RETRY:PTV' >&2; fi
        sleep "$delay"
        curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 300 --speed-limit 2048 --speed-time 40 \
            --max-filesize "$len" --range "$a-$b" -D "$f.headers" -o "$f.tmp" "$url" &
        pid=$!
        if [[ -n ${VISSIM_PAUSE:-} ]]; then
            while kill -0 "$pid" 2>/dev/null; do
                if paused; then kill "$pid" 2>/dev/null || :; wait "$pid" || :; exit 255; fi
                sleep 1
            done
        fi
        if wait "$pid" && \
            grep -Eiq "^Content-Range: bytes $a-$b/$size[[:space:]]*$" "$f.headers" && [ "$(stat -f %z "$f.tmp")" = "$len" ]; then
            mv "$f.tmp" "$f.part"; rm -f "$f.headers"; echo "$len"; exit 0
        fi
    done
    exit 1
fi
for file in "$name" "$name.tmp" chunks; do [[ ! -L $file ]] || exit 22; done
[[ ! -d $name && ! -d $name.tmp ]] || exit 22
valid() { [ -f "$1" ] && [ "$(shasum -a 256 < "$1" | awk '{print $1}')" = "$sha" ]; }
if valid "$name"; then exit 0; fi
paused && exit 29
echo 'PTV:begin'
mkdir -p chunks
last=$(((size-1)/chunk))
download() {
    seq 0 "$last" | xargs -n 1 -P "$1" /bin/bash "$script" "$PWD/chunks" part |
    while read -r bytes; do
        done_bytes=$((${done_bytes:-0}+bytes))
        echo "PROGRESS:$done_bytes/$size"
    done
}
if ! download 8; then
    paused && exit 29
    if [[ ${VISSIMAC_LANG:-} == zh* || ${VISSIMAC_LANG:-} == ZH* ]]; then
        echo 'PHASE:部分分片下载失败，正在降低并发重试…'
    else
        echo 'PHASE:Some chunks failed, retrying with lower concurrency…'
    fi
    download 2 || { paused && exit 29; exit 27; }
fi
paused && exit 29
if [[ ${VISSIMAC_LANG:-} == zh* || ${VISSIMAC_LANG:-} == ZH* ]]; then
    echo 'PHASE:正在合并并校验 PTV 安装包…'
else
    echo 'PHASE:Assembling and verifying PTV installer…'
fi
parts=()
for ((i=0;i<=last;i++)); do
    printf -v part 'chunks/%04d.part' "$i"
    [[ -f $part && ! -L $part ]] || exit 27
    parts+=("$part")
done
rm -f "$name.tmp"
cat "${parts[@]}" > "$name.tmp" || exit 26
if ! valid "$name.tmp"; then rm -f "$name.tmp" "${parts[@]}"; exit 28; fi
mv "$name.tmp" "$name"
rm -f "${parts[@]}"
