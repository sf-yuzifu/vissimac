#!/bin/bash
# Development only: run from the build tree with Wine Stable 11.0 libraries.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root=$PWD
mkdir -p private
cd private
export PATH="$(brew --prefix bison)/bin:$(brew --prefix llvm)/bin:$(brew --prefix lld)/bin:$PATH"
export CC='/usr/bin/clang -arch x86_64' CXX='/usr/bin/clang++ -arch x86_64'
src=$PWD/wine-wine-11.0
build=$PWD/build-x64
if [ ! -f wine11.tar.gz ]; then
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 https://codeload.github.com/wine-mirror/wine/tar.gz/refs/tags/wine-11.0 -o wine11.tar.gz.tmp
    mv wine11.tar.gz.tmp wine11.tar.gz
fi
test "$(shasum -a 256 < wine11.tar.gz | awk '{print $1}')" = f09e8153aa46a581d2b56a5b1363b04832070b9409d9244a68cf482b243ff14a
if [ ! -d "$src" ]; then
    tar -xzf wine11.tar.gz
fi
for part in ntdll-rosetta-dr-watchpoint user32-setgestureconfig user32-mnemonics gdiplus-han-font win32u-pingfang private-freetype; do
    file="$root/compatibility/wine/wine-11.0-$part.patch"
    if ! patch -d "$src" -p1 -R -f --dry-run -i "$file" >/dev/null 2>&1; then
        patch -d "$src" -p1 -f -i "$file"
    fi
done
mkdir -p "$build"
cd "$build"
if [ ! -f Makefile ]; then
    "$src/configure" --build=x86_64-apple-darwin --host=x86_64-apple-darwin \
        --enable-archs=x86_64 --with-mingw=clang --disable-tests --without-freetype
fi
# Only headers are needed on the build host. The x86_64 library is supplied
# by the verified Wine archive and loaded from its private path at runtime.
ft=$(brew --prefix freetype)/include/freetype2
test -f "$ft/ft2build.h"
make -j5 CFLAGS="-O2 -I$ft -DHAVE_FT2BUILD_H -DSONAME_LIBFREETYPE=\\\"libfreetype.6.dylib\\\"" dlls/win32u/all
make -j5 loader/wine server/wineserver dlls/ntdll/ntdll.so dlls/ntdll/x86_64-windows/ntdll.dll \
    nls/all loader/wine.inf dlls/apisetschema/all dlls/user32/x86_64-windows/user32.dll \
    dlls/gdiplus/x86_64-windows/gdiplus.dll
server/wineserver --version
