#!/bin/bash
# Development only: run from the build tree with Wine Stable 11.0 libraries.
set -euo pipefail
umask 077
export MACOSX_DEPLOYMENT_TARGET=15.0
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
for part in ntdll-rosetta-dr-watchpoint user32-setgestureconfig user32-mnemonics gdiplus-han-font win32u-pingfang private-freetype winemac-surfaces-dock winemac-keys winemac-menu-brand; do
    file="$root/compatibility/wine/wine-11.0-$part.patch"
    # Later winemac patches modify context lines of earlier winemac patches.
    if [[ $part == winemac-surfaces-dock || $part == winemac-keys ]] && patch -d "$src" -p1 -R -f --dry-run -i "$root/compatibility/wine/wine-11.0-winemac-menu-brand.patch" >/dev/null 2>&1; then
        continue
    fi
    if [[ $part == winemac-surfaces-dock ]] && patch -d "$src" -p1 -R -f --dry-run -i "$root/compatibility/wine/wine-11.0-winemac-keys.patch" >/dev/null 2>&1; then
        continue
    fi
    if ! patch -d "$src" -p1 -R -f --dry-run -i "$file" >/dev/null 2>&1; then
        patch -d "$src" -p1 -f -i "$file"
    fi
done
# LGPL 2.1 §2(a): keep a dated notice in every changed source file. Append
# after patching so line numbers and reverse checks stay stable on rebuilds.
notice='/* Modified by vissimac contributors on 2027-01-01. See licenses/NOTICE.txt. */'
for file in "$src"/dlls/{ntdll/unix/signal_x86_64.c,user32/{input,text}.c,gdiplus/{font,graphics}.c,win32u/{font,freetype}.c,winemac.drv/{macdrv.h,window.c,opengl.c,cocoa_app.m,cocoa_main.m}}; do
    test -f "$file"
    grep -Fqx "$notice" "$file" || printf '\n%s\n' "$notice" >> "$file"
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
flags="-O2 -g0 -ffile-prefix-map=$root=. -fdebug-prefix-map=$root=."
wine_make() { make -j5 CFLAGS="$flags" x86_64_CFLAGS="$flags" "$@"; }
wine_make CFLAGS="$flags -I$ft -DHAVE_FT2BUILD_H -DSONAME_LIBFREETYPE=\\\"libfreetype.6.dylib\\\"" dlls/win32u/all
wine_make loader/wine server/wineserver dlls/ntdll/ntdll.so dlls/ntdll/x86_64-windows/ntdll.dll \
    nls/all loader/wine.inf dlls/apisetschema/all dlls/user32/x86_64-windows/user32.dll \
    dlls/gdiplus/x86_64-windows/gdiplus.dll
wine_make dlls/winemac.drv/all include/d3d11.h dlls/user32/x86_64-windows/libuser32.a
metal=$root/compatibility/metal
/usr/bin/clang -arch x86_64 -Iinclude -I"$src/include" -I"$src/dlls/winemac.drv" \
    -D__WINESRC__ -DWINE_UNIX_LIB -fvisibility=hidden -fno-strict-aliasing -fPIC -O2 \
    -c "$metal/metal-view.c" -o metal-view.o
/usr/bin/clang -arch x86_64 -dynamiclib -install_name @rpath/winemac.so -Wl,-rpath,@loader_path/ \
    -o dlls/winemac.drv/winemac.so metal-view.o dlls/winemac.drv/*.o dlls/ntdll/ntdll.so dlls/win32u/win32u.so \
    -framework AppKit -framework Carbon -framework CoreVideo -framework Foundation -framework IOKit \
    -framework Metal -framework OpenGL -framework QuartzCore -framework Security
clang --target=x86_64-w64-windows-gnu -fms-extensions -fno-stack-protector -O2 -ffreestanding \
    -Iinclude -I"$src/include" -I"$src/include/msvcrt" -c "$metal/depth.c" -o depth.obj
lld-link /timestamp:0 /dll /noentry /nodefaultlib /out:d3d11.dll depth.obj \
    dlls/kernel32/x86_64-windows/libkernel32.a dlls/user32/x86_64-windows/libuser32.a
server/wineserver --version
