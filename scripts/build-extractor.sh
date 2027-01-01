#!/bin/bash
# Maintainer tool only. Never install into a system prefix.
set -euo pipefail
umask 077
export MACOSX_DEPLOYMENT_TARGET=15.0
cd "$(dirname "$0")/.."
mkdir -p private
stage=$(mktemp -d "$PWD/private/extractor.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
commit=e8960a05eef5ea218bf05a1e23adc3f688c3d5b5
if [ -f private/inno.tar.gz ]; then
    cp private/inno.tar.gz "$stage/source.tar.gz"
else
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 \
        "https://codeload.github.com/LordAro/innoextract/tar.gz/$commit" -o "$stage/source.tar.gz"
fi
test "$(shasum -a 256 < "$stage/source.tar.gz" | awk '{print $1}')" = 7d3a3b59a3aa086bd5aad0b3a2f46992ebb976efcb7ac8192eafbff915dd3b1c
tar -xzf "$stage/source.tar.gz" -C "$stage"
# Host Homebrew bottles can contain objects built for a newer macOS than
# DXMT's deployment target, even when the final binary advertises 15.0.
archive=$PWD/private/boost-1.93.0.tar.xz
if [ ! -f "$archive" ]; then
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 \
        https://github.com/boostorg/boost/releases/download/boost-1.93.0/boost-1.93.0-b2-nodocs.tar.xz -o "$stage/boost.tar.xz"
    mv "$stage/boost.tar.xz" "$archive"
fi
test "$(shasum -a 256 < "$archive" | awk '{print $1}')" = 1baff5ff15cf3a36b09711761b2487bab4ad8a32b752419e60ea0c99ee04320f
tar -xf "$archive" -C "$stage"
boost=$stage/boost-1.93.0
(
    cd "$boost"
    ./bootstrap.sh --with-toolset=clang --with-libraries=iostreams,filesystem,date_time,program_options
    ./b2 -j4 --ignore-site-config --user-config=/dev/null toolset=clang link=static variant=release \
        -sNO_ZSTD=1 -sNO_LZMA=1 cxxflags=-mmacosx-version-min=15.0 stage
)
cmake -S "$stage/innoextract-$commit" -B "$stage/build" -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DCMAKE_BUILD_TYPE=Release -DBoost_USE_STATIC_LIBS=ON -DBoost_NO_SYSTEM_PATHS=ON \
    -DBoost_NO_BOOST_CMAKE=ON -DBOOST_ROOT="$boost" -DBOOST_LIBRARYDIR="$boost/stage/lib" \
    -DCMAKE_POLICY_DEFAULT_CMP0167=OLD -DCMAKE_SKIP_RPATH=ON
cmake --build "$stage/build" -j 4
tool="$stage/build/innoextract"
otool -L "$tool" | awk 'NR>1 && $1 !~ /^\/(usr\/lib|System\/Library)\// {print; bad=1} END {exit bad}'
codesign --force --sign - "$tool"
codesign --verify --strict "$tool"
mv "$tool" private/innoextract
