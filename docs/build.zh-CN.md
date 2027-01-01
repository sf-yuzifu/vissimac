# 开发者与维护者构建指南

[vissimac](../README.zh-CN.md) · [English](build.md)

运行 `make history-check check` 可在仅有 Python 3.9+、Git 和 Xcode Command Line Tools 的 macOS 环境下执行完整离线测试。`make art` 生成 1×/2× DMG 背景图。`./Start.command --check` 检查本机已有兼容包；`bash scripts/first-run.sh --check` 在不安装、不导入任何组件的前提下探测基础版前置依赖。返回码 `42` 表示 CodeMeter 官方签名验证失败，应立即停止排查。

## 1. 独立基础版安装器（默认 `make app`）

在 Apple Silicon（macOS 14+）、Python 3.9+ 和 Xcode Command Line Tools 环境下，确保 `build/` 目录为空并执行：

```sh
make app
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
```

默认构建会编译 `launcher/Community.swift`（自动根据系统语言切换中英文界面），用 `packaging/AppIcon.swift` 渲染图标，打包 5 个 shell 脚本与 `LICENSE`，并进行本地 ad-hoc 签名。生成的 `build/VissiMac.dmg` 对应实验性 Wine/OpenGL 路线。构建过程不需要本机装有 Wine 前缀或 PTV 文件。输出路径非空时构建脚本会拒绝覆盖，请先移开旧产物。分发任何产物前请参阅 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。

`python3 tools/smoke.py --expect-missing` 用于在未安装 CodeMeter 的机器（如 GitHub Actions runner）上做无副作用冒烟验证；本机已安装验证通过的 CodeMeter 时省略该参数。它会挂载 DMG、复制应用到临时目录、卸载镜像、校验包结构与签名并运行 `--preflight`（在弹出任何 GUI 或下载前退出）。

## 2. Metal 集成版构建（推荐 `make integrated`）

集成版面向 **Apple Silicon · macOS 15.0+**（DXMT 0.81 最低要求）。构建机需要 Xcode Command Line Tools 以及 Homebrew 安装的 `cmake`、`bison`、`llvm`、`lld`、`freetype`。解包器构建脚本会自动下载并校验 Boost 1.93.0 并静态编译所需库。若修改了部署目标或编译参数，请先移开旧的 `private/build-x64` 再重编。

在空的 `build/` 目录下执行：

```sh
make integrated
source private/packaging-env/bin/activate
make dmg
make oss-audit
python3 -B tools/smoke.py
```

- 默认集成包**不包含** `localization/`，新装直接保留官方原始语言文件；根据 macOS 系统语言自动配置中英文界面及默认 Vissim 语言（`CHI` / `ENG`）。
- 运行时 `scripts/portable.sh` 将 `PATH` 限制在 macOS 系统目录，助手自动下载并校验 Wine Stable 11.0_1、独立 CPython 3.12.16 与 7-Zip 26.07 到 `~/Library/Application Support/Vissim Mac Community/Integrated/download`，并安装 .NET 4.8 与 VC++ 2010/2013/2022（x86 & x64）。目标 Mac **无需** Homebrew 或 Winetricks。
- 镜像仅含本地 ad-hoc 签名，未经 Apple Developer ID 签名与公证。

### GitHub Actions 自动构建草稿 DMG

仓库内提供两个手动触发的 Apple Silicon macOS 15 工作流：
- `.github/workflows/integrated.yml`：完整从源码编译、打包、审计并运行 `--expect-missing` 冒烟检查（不发布）。
- `.github/workflows/release.yml`：在干净的 `macos-15` runner 上从零构建集成版 `VissiMac.dmg`、`VissiMac.sha256` 以及 `source-candidate.tar` / `.sha256`，创建 **Draft（草稿）预发布 Release** 供人工检查后再决定是否公开。

## 3. Metal 渲染与仿真验收

`make integrated` 会将 Wine 11 macOS 驱动补丁与自研 Metal 表面桥接（`compatibility/metal/metal-view.c`）和 D3D11 深度暂存适配层（`compatibility/metal/depth.c`）打包进 `VissiMac.app`，并将 `dxmt11.dll` 置于 `WINEDLLPATH` 覆盖层中，避免改动上游 Wine 目录中的原始 `dxgi.dll`。

可使用离线校验工具检查仿真输出 `.fzp` 与重命名保存后的 `.inpx`：

```sh
python3 tools/check_run.py before.inpx saved.inpx run_001.fzp 7 'New link name'
```

## 4. 组件开发与目录说明

- `compatibility/wine/`：针对 `wine-11.0` 的 10 项补丁（集成构建按 `scripts/build-wine-core.sh` 顺序应用其中 9 项，不含 `opengl32-nvx-gpumemory`）。
- `compatibility/metal/`：Wine 客户端表面裁剪桥接（`metal-view.c`）与 D3D11 深度暂存适配层（`depth.c`）。
- `compatibility/winforms/`：`LiteStart.cs`（.NET 4.8 轻量首页与多屏离屏窗口恢复）和 `ChineseFonts.cs`（苹方字体配置）。
- `tools/verify_sp16.py`：面向已有合法 SP16 安装包用户的本地集成校验脚本（需预留约 5 GB 空间，不导入许可也不启动 Vissim）。

## 5. 公开发布正式二进制前的待办事项

在将预编译镜像从测试/草稿升级为正式公开发布前，请确认：核清所有打包依赖的分发条款与对应源码交付（见 [oss-build.zh-CN.md](oss-build.zh-CN.md)）、在另一台完全干净的 Apple Silicon Mac 上完成首次安装/授权/保存重开/3D 仿真全流程实测，以及按需配置 Apple Developer ID 签名与公证。
