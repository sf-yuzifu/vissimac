#!/bin/bash
# Offline reconstruction of the v0.81 x86_64 release inputs. No system changes.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
out="$root/private/dxmt-rebuild"
case ${1:-} in
    prepare)
        test ! -e "$out"
        python3 -B - <<'PY'
from tools.oss_sources import acquire, SOURCES, ROOT
for key in ('DXMT','LLVM','DirectX-Headers','DXMT-Wine-SDK'):
    acquire(ROOT/'private',SOURCES[key],False)
PY
        mkdir "$out"
        unpack() {
            mkdir -p "$out/$2"
            tar -xzf "$root/private/oss-cache/$1.tar.gz" --strip-components 1 -C "$out/$2"
        }
        unpack dxmt .
        unpack directx include/native/directx
        mkdir -p "$out/external/nvapi"
        headers=(external/nvapi/*.h)
        test "${#headers[@]}" = 13
        cp "${headers[@]}" "$out/external/nvapi/"
        unpack dxmt-wine toolchains/wine-src
        unpack llvm toolchains/llvm-project
        test -f "$out/toolchains/llvm-project/llvm/CMakeLists.txt"
        test -f "$out/include/native/directx/d3d11.h"
        touch "$out/.prepared"
        ;;
    build)
        cd "$out"
        test -f .prepared
        test -x toolchains/wine/bin/winebuild || { echo 'Supply the reviewed v8.16-3shain SDK under toolchains/wine' >&2; exit 1; }
        for tool in ninja cmake x86_64-w64-mingw32-g++ meson; do command -v "$tool"; done
        test "$(meson --version)" = 1.10.0
        xcodebuild -version | grep -Fx 'Xcode 16.1'
        cmake -B toolchains/llvm-darwin-build -S toolchains/llvm-project/llvm \
            -DCMAKE_INSTALL_PREFIX="$out/toolchains/llvm-darwin" -DCMAKE_OSX_ARCHITECTURES=x86_64 \
            -DLLVM_HOST_TRIPLE=x86_64-apple-darwin -DLLVM_ENABLE_ASSERTIONS=On -DLLVM_ENABLE_ZSTD=Off \
            -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS=-D_LIBCPP_KEEP_TRANSITIVE_INCLUDES_LLVM23 \
            -DLLVM_TARGETS_TO_BUILD='' -DLLVM_BUILD_TOOLS=Off -DLLVM_INCLUDE_BENCHMARKS=Off \
            -DBUG_REPORT_URL=https://github.com/3Shain/dxmt -DPACKAGE_VENDOR=DXMT \
            -DLLVM_VERSION_PRINTER_SHOW_HOST_TARGET_INFO=Off -G Ninja
        cmake --build toolchains/llvm-darwin-build
        cmake --install toolchains/llvm-darwin-build
        meson setup --cross-file build-win64.txt -Denable_nvapi=true -Denable_nvngx=true \
            -Dnative_llvm_path=toolchains/llvm-darwin -Dwine_install_path=toolchains/wine \
            build --buildtype release --prefix "$out/install" --strip
        meson compile -C build
        meson install -C build
        ;;
    *) echo 'From an extracted full review archive: bash scripts/rebuild-dxmt.sh prepare|build' >&2; exit 2 ;;
esac
