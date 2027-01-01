#!/bin/bash
# Maintainer tool only. Never install into a system prefix.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
mkdir -p private
stage=$(mktemp -d "$PWD/private/extractor.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
commit=e8960a05eef5ea218bf05a1e23adc3f688c3d5b5
curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 \
    "https://codeload.github.com/LordAro/innoextract/tar.gz/$commit" -o "$stage/source.tar.gz"
test "$(shasum -a 256 < "$stage/source.tar.gz" | awk '{print $1}')" = 7d3a3b59a3aa086bd5aad0b3a2f46992ebb976efcb7ac8192eafbff915dd3b1c
tar -xzf "$stage/source.tar.gz" -C "$stage"
mkdir "$stage/static"
ln -s "$(brew --prefix zstd)/lib/libzstd.a" "$stage/static/libzstd.a"
cmake -S "$stage/innoextract-$commit" -B "$stage/build" -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DCMAKE_BUILD_TYPE=Release -DBoost_USE_STATIC_LIBS=ON "-DCMAKE_EXE_LINKER_FLAGS=-L\"$stage/static\""
cmake --build "$stage/build" -j 4
tool="$stage/build/innoextract"
otool -L "$tool" | awk 'NR>1 && $1 !~ /^\/(usr\/lib|System\/Library)\// {print; bad=1} END {exit bad}'
codesign --force --sign - "$tool"
codesign --verify --strict "$tool"
mv "$tool" private/innoextract
