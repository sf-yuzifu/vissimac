<div align="center">

<h1><img src="packaging/vissimac-icon.svg" alt="VissiMac icon" width="48" height="48" align="absmiddle" />&nbsp;vissimac</h1>

**让 Apple 芯片 Mac 顺滑跑通交通微观仿真作业**

一套为 **PTV Vissim 2025 SP16 学生版** 打造的 macOS 兼容层、Wine 补丁集与全自动中英文图形助手

[English](README.md) · [安装与使用](docs/usage.zh-CN.md) · [故障与维护](docs/recovery.zh-CN.md) · [从源码构建](docs/build.zh-CN.md) · [开源组件重建](docs/oss-build.zh-CN.md) · [第三方声明](THIRD_PARTY_NOTICES.md)

</div>

![vissimac 立交桥插画](packaging/Interchange.jpg)

> [!IMPORTANT]
> **零闭源夹带，按需官方直连**：无论源码还是通过工作流构建的 `VissiMac.dmg`，都**仅包含开源兼容层与启动助手**，不包含任何 PTV Vissim 安装程序、学生许可、Microsoft 运行库、Wibu 二进制或第三方译文。首次运行时，图形助手会在你明确同意各厂商条款后，从官方网站直连下载并 SHA-256 校验所需组件。使用前请确认你已合法取得 PTV Vissim 学生版使用资格。

---

## 为什么会有 vissimac？

我是一名学生，日常主力机是一台 Apple Silicon Mac。做交通仿真课程作业时，不想为了跑仿真再背一台 Windows 电脑，也不想开着动辄几十 GB 的虚拟机听风扇狂转。

普通 Wine 跑 PTV Vissim 2025 会在一堆地方卡壳：Rosetta 下的调试寄存器崩溃、macOS 老旧 OpenGL 导致的 2D/3D 黑屏、WinForms 在 Retina 屏上发虚、中文字体回退乱码、快捷键不顺手、以及每次打开都要敲命令。**vissimac** 把这些坑逐个填平并打包成一个拖进「应用程序」就能用的图形助手——希望让不会写代码的 Mac 同学，也能安安静静做完自己的交通仿真作业。

---

## 核心特性

- **开箱即用的双语图形助手（自动跟随系统语言）**：
  - 原生 Swift 编写，自动识别 macOS 系统语言并在**简体中文 / English**之间切换（涵盖安装向导、进度提示、维护菜单、DMG 界面及 Vissim 默认语言 `CHI` / `ENG`，也支持通过 `VISSIMAC_LANG` 环境变量手动指定）。
  - 支持 4 MiB 分片断点续传、SHA-256 校验、环境自检、安全回滚修复与缓存清理——**日常使用无需终端、Homebrew 或 Docker**。
- **Metal 驱动的 2D / 3D 渲染**：通过 Wine 客户端表面桥接、自研 Direct3D 11 深度暂存适配层与 DXMT 0.81，将渲染管线映射到 Apple Metal；二维路网编辑与三维行车仿真都可正常切换和运行。
- **原生态的 macOS 使用体验**：
  - **Retina 缩放与苹方（PingFang）字体**：补丁级修复 GDI+ / FreeType 中文回退与 HiDPI 缩放，告别糊屏与方块字。
  - **符合 Mac 习惯的快捷键**：仅对仿真进程作用域将 `⌘` 映射为 `Ctrl`、`⌥` 映射为 `Alt`，同时保留 macOS 原生 `⌘H` 隐藏、`⌘M` 最小化、`⌘Q` 退出。
  - **Finder 无缝打开 `.inpx`**：右键工程文件即可通过「打开方式 → VissiMac」启动；自动映射 `H:` 作业目录与 `Z:` 本地路径（原位保存）。
- **直连原生 CodeMeter 许可服务**：对接 macOS 原生 Wibu CodeMeter 守护进程，不绕过、不修改任何授权验证逻辑。
- **可审计的工程边界**：所有外部安装输入均固定版本并强制 SHA-256 校验；离线单测、全历史审查（`make history-check`）与只读镜像审计均纳入自动化检查。

---

## 普通用户如何安装（`VissiMac.dmg`）

不会写代码的同学不需要配置任何开发环境，直接安装 `VissiMac.dmg` 即可：

1. 前往本仓库右侧的 **[Releases](https://github.com/sf-yuzifu/vissimac/releases)** 下载最新版 `VissiMac.dmg`（若当前尚未发布正式镜像，请参考下方「从源码构建」或使用仓库内的 Release 工作流构建）。
2. 双击打开 `VissiMac.dmg`，将 **`VissiMac.app`** 拖入右侧的 **「应用程序（Applications）」** 文件夹。
3. **首次打开（未公证提示处理）**：因为个人学生项目未购买 Apple Developer ID 公证，macOS 首次可能会提示「无法验证开发者」或「已损坏」：
   - **方法 A（图形界面）**：双击或右键 `VissiMac.app` →「打开」；若被拦截，打开 **系统设置 → 隐私与安全性**，滑到底部点击 **「仍要打开」**。
   - **方法 B（一行终端清除下载隔离标记）**：
     ```bash
     xattr -cr /Applications/VissiMac.app
     ```
4. 打开后按图形向导提示操作（需预留 **12 GiB** 空间和联网）：助手会自动引导安装缺少的 Rosetta / CodeMeter，并下载校验运行组件与官方 SP16 安装包。
5. 安装完成后，将作业保存在 `H:`（中文系统对应 `~/PTV Vissim 2025 作业`，英文系统新建对应 `~/VissiMac Projects`）。

> [!TIP]
> 首次运行前请先备份重要 `.inpx` 工程：**通过 Finder 打开的本地文件会原位保存**。退出软件后，**按住 `⌥ Option` 双击 `VissiMac.app`** 即可随时进入「安装与维护」菜单（检查环境、安全修复、清理安装缓存、导出脱敏诊断）。

---

## 工作原理

```mermaid
flowchart LR
    U["Finder (.inpx) / 双击启动"] --> A["VissiMac.app\n(Swift 双语图形助手)"]
    A --> B["私有 Wine 11.0 补丁核心\n(Rosetta 2 · .NET 4.8 · VC++)"]
    B --> C["DirectX 11 → depth.c\n→ DXMT 0.81 → Apple Metal"]
    B --> D["macOS 原生 Wibu CodeMeter\n(localhost 守护进程)"]
    B --> E["H: 作业目录 / Z: 本地工程"]
```

核心兼容改动均以清晰补丁或独立源码形式维护在 [`compatibility/`](compatibility/) 中：

| 模块 | 位置 | 解决的问题 |
| :--- | :--- | :--- |
| **Wine 11.0 补丁集（8 项集成补丁）** | `compatibility/wine/` | Rosetta 硬件观察点崩溃、手势与菜单助记符、GDI+ 中文回退、Win32u 苹方字体与私有 FreeType、macOS 表面裁剪 / Dock 标识 / Command 键映射 |
| **Metal 表面桥接与深度适配层** | `compatibility/metal/` | `metal-view.c` 处理客户端子视图合成；`depth.c` 包装 D3D11 暂存纹理并转交 `dxmt11.dll` |
| **轻量启动页与多屏恢复** | `compatibility/winforms/` | `LiteStart.cs` 与 `ChineseFonts.cs` 提供双语轻量首页、字体配置与外接显示器断开后的窗口拉回 |
| **双语图形助手与构建审计** | `launcher/` · `tools/` | `Community.swift` 负责自动中英文 UI、断点续传、按住 `⌥ Option` 维护模式；`oss_audit.py` 负责只读镜像清单与 SPDX 2.3 生成 |

---

## 当前状态与运行前提

### 环境要求

| 项目 | 集成版（Metal 管线，推荐） | 基础版（实验 OpenGL 管线） |
| :--- | :--- | :--- |
| **芯片与系统** | Apple Silicon，**macOS 15.0+**（建议默认不区分大小写的 APFS） | Apple Silicon，macOS 14.0+ |
| **磁盘与网络** | 预留至少 **12 GiB** 可用空间与联网环境 | 预留至少 10 GiB，需自备 Homebrew / Wine / Winetricks |
| **授权前提** | 本人合法取得的 PTV Vissim 2025 SP16 学生版资格及对应运行环境许可 | 同左 |

### 已验证与未完成范围

- **已在本机实测（Apple M3）**：二维路网编辑、三维车辆渲染与 2D/3D 切换、3×600s 仿真结果逐条一致、工程保存与重开、Finder `.inpx` 打开、离线 33 项单元测试通过（含中英文自动切换）、隔离环境下的默认官方语言包安装审计通过。
- **尚未完成**：另一台完全干净物理 Mac 的端到端实测、Apple Developer ID 正式签名与公证、以及 DXMT 的独立全源码复现验证（详情见 [docs/oss-build.zh-CN.md](docs/oss-build.zh-CN.md)）。

---

## 从源码构建（开发者）

需要 macOS、Git、Python 3.9+ 和 Xcode Command Line Tools：

```bash
# 1. 运行全历史检查与离线单元测试
make history-check check

# 2. 构建基础版 VissiMac.app（不含自编译 Wine 核心）
make app

# 3. 构建 Metal 集成版 VissiMac.app 与 VissiMac.dmg（需安装 cmake/bison/llvm/lld/freetype）
make integrated
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
make oss-audit
```

更多双语文档：
- [安装、Finder 协作与快捷键指南](docs/usage.zh-CN.md)
- [断点续传、维护模式与故障恢复](docs/recovery.zh-CN.md)
- [开发者与维护者构建手册](docs/build.zh-CN.md)
- [开源组件重建与审查指南](docs/oss-build.zh-CN.md)

---

## 仓库结构

```text
vissimac/
├── compatibility/   # Wine 11.0 补丁、Metal 表面桥接、D3D11 深度适配层与 WinForms 辅助模块
├── launcher/        # 原生 Swift 双语图形启动器与安装维护助手 (Community.swift)
├── packaging/       # AppKit 极简信号灯图标渲染器 (AppIcon.swift) 与双语 DMG 背景脚本
├── scripts/         # 源码编译脚本、自动双语首次安装引导、CodeMeter/Rosetta 检查与运行库部署
├── tools/           # App/DMG 打包、历史审查、SPDX 2.3 审计与源码归档工具
├── tests/           # 离线单元测试套件（原生文档、双语切换、恢复回滚、构建校验与合规边界）
├── licenses/        # 第三方开源许可文本、NOTICE 索引与 SHA256SUMS 校验表
└── docs/            # 完整中英文对照文档（使用指南、故障恢复、构建手册与开源重建说明）
```

---

## 常见问题

<details>
<summary><strong>DMG 里面包含 PTV Vissim、微软运行库或破解文件吗？</strong></summary>

**完全不包含。** `VissiMac.dmg`（约 27 MB）里只有本项目的 Swift 启动器、脚本以及开源兼容组件（打补丁的 Wine 11.0 模块、innoextract、DXMT 0.81 与完整开源许可声明）。PTV Vissim、.NET / VC++ 和 Wibu CodeMeter 均由助手在你明确确认后直接从各厂商官方服务器下载并验证 SHA-256，不修改、不绕过任何授权校验。
</details>

<details>
<summary><strong>打开 `VissiMac.app` 时 macOS 提示“无法验证开发者”或“已损坏”怎么办？</strong></summary>

这是个人开源项目未购买 Apple Developer ID（$99/年）公证时的正常 Gatekeeper 提示。请在「系统设置 → 隐私与安全性」底部点击「仍要打开」，或在终端执行 `xattr -cr /Applications/VissiMac.app` 清除下载隔离属性后再双击打开。
</details>

<details>
<summary><strong>这会不会覆盖我的课程作业，或者动到电脑里的其他软件？</strong></summary>

不会。`vissimac` 将私有运行环境与下载缓存隔离在独立应用支持目录下，不写入系统 `/usr/local`，也不修改其他 Wine 配置；修复环境时会自动备份旧环境且保留作业目录。唯一的提醒是：通过 Finder 直接打开外部 `.inpx` 时保存会写回原文件，编辑前建议先留副本。
</details>

<details>
<summary><strong>如何手动切换中文或英文界面？</strong></summary>

默认会自动跟随你的 macOS 系统首选语言切换启动器界面、安装提示与 Vissim 初始界面语言（`CHI` / `ENG`）。如需临时强制指定语言，可在终端传入 `VISSIMAC_LANG=en_US` 或 `VISSIMAC_LANG=zh_CN` 启动；Vissim 软件内部的语言也可以在安装后于菜单设置中自由切换。
</details>

<details>
<summary><strong>支持 Intel Mac 或旧版 Vissim 吗？</strong></summary>

目前仅针对 **Apple Silicon Mac** 与 **PTV Vissim 2025 SP16 学生版** 做了适配和验证，不支持 Intel Mac，也不保证兼容其他 Vissim 版本。
</details>

---

## 致谢、许可与声明

### 致谢

本项目站在以下优秀开源项目的肩膀上：[Wine](https://www.winehq.org/)、[DXMT](https://github.com/3Shain/dxmt)、[innoextract (LordAro fork)](https://github.com/LordAro/innoextract)、[Boost](https://www.boost.org/)、[python-build-standalone](https://github.com/astral-sh/python-build-standalone) 与 [7-Zip](https://github.com/ip7z/7zip)。各组件许可与归属见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [licenses/NOTICE.txt](licenses/NOTICE.txt)。

### 许可与独立性声明

- **本项目原创兼容代码**采用 [GNU LGPL-2.1-or-later](LICENSE) 许可开源；Wine 补丁保留上游作者版权及 LGPL 条款。本项目许可不涵盖任何第三方专有软件、商标、素材或译文。
- **非官方声明**：`vissimac` 是个人学生发起的独立开源兼容工具，与 **PTV Planung Transport Verkehr GmbH**、**Wibu-Systems AG**、**Microsoft** 或 **Apple** 无任何隶属、合作或背书关系。文中提及的第三方产品名称仅用于说明兼容目标。
- **合规提示**：依[《中华人民共和国著作权法》第二十四条第一款第一项](http://www.npc.gov.cn/npc/c2/c30834/202011/t20201119_308796.html)，为个人学习、研究或者欣赏使用他人已经发表的作品，在符合指明作者与作品名称等法定条件时可不经著作权人许可、不向其支付报酬；但**该合理使用例外不当然涵盖在网上公开传播第三方软件或译文**。请勿将本工具用于商业用途，也请勿上传已激活环境、许可容器或课程作业。
