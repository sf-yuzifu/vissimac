# 开源组件重建与审查指南

[vissimac](../README.zh-CN.md) · [English](oss-build.md)

本指南说明如何从固定哈希的上游源码独立重建 `vissimac` 集成包中的全部开源二进制组件，并生成确定性的源码归档（`source-candidate.tar` 与 `sources.tar`）。其中 `source-candidate.tar` 仅包含兼容层源码、补丁与许可文本，不含 Git 历史、厂商安装程序、品牌素材或下载缓存；`sources.tar` 额外打包了校验过的上游源码归档与构建参考脚本。

## 1. 生成审查包与独立重建（Wine + innoextract + Boost）

在仓库根目录（需要 Python 3.9+）运行：

```sh
python3 -B tools/oss_sources.py --candidate
python3 -B tools/oss_sources.py --fetch
python3 -B tools/oss_sources.py
```

输出位于 `private/oss-review/`（被 `.gitignore` 忽略）。重建过程不需要任何 PTV 安装器或 Wine 前缀，仅需 Apple Silicon Mac（默认不区分大小写的 APFS）、Xcode Command Line Tools、Rosetta 以及 Homebrew 安装的 `bison`、`llvm`、`lld`、`freetype`、`cmake`。解包源码后执行：

```sh
bash scripts/build-extractor.sh
bash scripts/build-wine-core.sh
```

脚本会逐一校验上游源码 SHA-256，静态编译 Boost 与 `innoextract`，按顺序应用 8 项 Wine 11.0 补丁（附变更说明），编译 Metal 表面桥接并链接 D3D11 深度适配层。输出位于 `private/build-x64` 与 `private/innoextract`。

如需进行 LGPL 可替换性验证：在独立目录重新编译修改后的模块，替换到一个一次性复制出的 `VissiMac.app` 副本中，对改动的 Mach-O 文件与整个 App 副本重新执行本地签名（`codesign --force --sign -`），用 `codesign --verify --deep --strict` 校验后再在隔离用户下实测。切勿关闭 macOS 系统安全机制或直接覆盖日常使用的应用。

## 2. 绑定特定镜像的私有源码包

在完整默认检出且存在对应 `build/VissiMac.dmg` 的状态下，可运行：

```sh
python3 -B tools/oss_sources.py --image <DMG_SHA256>
```

该命令会挂载并校验镜像（拒绝含增强译文的构建），并将默认启动器、WinForms 模块、图标素材、脚本与包含每个文件摘要的 `image.json` 打包到私有审查归档中。此归档仅供本地审计存档，切勿上传至公开仓库。

## 3. DXMT 源码重建参考

在解包完整归档后，执行 `bash scripts/rebuild-dxmt.sh prepare` 可校验并展开 DXMT 0.81、DirectX 头文件与筛选后的 13 个 NVAPI 头文件到 `private/dxmt-rebuild/`。

在 `private/dxmt-rebuild/toolchains/wine/` 下放入经独立核验的 x86_64 [Wine v8.16-3shain SDK](https://github.com/3Shain/wine/releases/tag/v8.16-3shain)（含 `bin/winebuild` 与 `lib/wine`），并准备好 Xcode 16.1（通过 `DEVELOPER_DIR` 指定）、Meson 1.10.0、Ninja、CMake 与 Homebrew `mingw-w64` GCC 后，运行：

```sh
bash scripts/rebuild-dxmt.sh build
```

所有上游归档的版本、声明许可、URL 和 SHA-256 均记录在 `sources.json` 与 `tools/oss_sources.py` 中。在发布正式二进制前，仍需独立复核 DXMT 源码重建一致性、编译器运行时声明、Wine NLS 来源以及所有传递依赖的许可文本。
