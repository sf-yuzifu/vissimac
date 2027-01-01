<div align="center">

# vissimac

**让 Apple 芯片 Mac 顺滑跑通交通微观仿真作业**

一套为 **PTV Vissim 2025 SP16 学生版** 打造的 macOS 兼容层、Wine 补丁集与原生感图形助手

[English](README.md) · [安装与使用](docs/usage.zh-CN.md) · [从源码构建](docs/build.md) · [故障与维护](docs/recovery.md) · [分发审查](DISTRIBUTION.md)

</div>

![vissimac 立交桥插画](packaging/Interchange.jpg)

> [!IMPORTANT]
> **仅提供源码与自建脚本，暂不提供公开预编译 DMG。** 本仓库不包含任何 PTV Vissim 安装程序、学生许可、Microsoft 运行库、Wibu 二进制或第三方译文。使用本工具前，请确保你已通过合法渠道取得相应软件的使用资格。

---

## 为什么会有 vissimac？

我是一名学生，日常主力机是一台 Apple Silicon Mac。做交通仿真课程作业时，不想为了跑仿真再背一台 Windows 电脑，也不想开着动辄几十 GB 的虚拟机听风扇狂转。

普通 Wine 跑 PTV Vissim 2025 会在一堆地方卡壳：Rosetta 下的调试寄存器崩溃、macOS 老旧 OpenGL 导致的 2D/3D 黑屏、WinForms 在 Retina 屏上发虚、中文字体回退乱码、快捷键不顺手、以及每次打开都要敲命令。**vissimac** 就是把这些坑逐个填平之后整理出来的一套自研兼容层与图形启动器——希望让同样用 Mac 的同学，也能安安静静做完自己的交通仿真作业。

---

## 核心特性

- **Metal 驱动的 2D / 3D 渲染**：通过 Wine 客户端表面桥接、自研 Direct3D 11 深度暂存适配层与 DXMT 0.81，将渲染管线映射到 Apple Metal；二维路网编辑与三维行车仿真都可正常切换和运行。
- **原生态的 macOS 使用体验**：
  - **图形化安装与维护助手**：原生 Swift 编写，支持分片断点续传、SHA-256 校验、环境自检、一键修复与安全回滚——日常使用无需终端、Homebrew 或 Docker。
  - **Retina 缩放与苹方（PingFang）字体**：补丁级修复 GDI+ / FreeType 中文回退与 HiDPI 缩放，告别糊屏与方块字。
  - **符合 Mac 习惯的快捷键**：仅对仿真进程作用域将 `⌘` 映射为 `Ctrl`、`⌥` 映射为 `Alt`，同时保留 macOS 原生 `⌘H` 隐藏、`⌘M` 最小化、`⌘Q` 退出。
  - **Finder 无缝打开 `.inpx`**：右键工程文件即可通过「打开方式 → VissiMac」启动；自动映射 `H:` 作业目录与 `Z:` 本地路径（原位保存）。
- **直连原生 CodeMeter 许可服务**：对接 macOS 原生 Wibu CodeMeter 守护进程，不绕过、不修改任何授权验证逻辑。
- **可审计的工程边界**：所有外部安装输入均固定版本并强制 SHA-256 校验；离线单测、历史审查（`make history-check`）与只读镜像审计均纳入自动化检查。

---

## 工作原理

```mermaid
flowchart LR
    U["Finder (.inpx) / 双击启动"] --> A["VissiMac.app\n(Swift 图形助手)"]
    A --> B["私有 Wine 11.0 补丁核心\n(Rosetta 2 · .NET 4.8 · VC++)"]
    B --> C["DirectX 11 → depth.c\n→ DXMT 0.81 → Apple Metal"]
    B --> D["macOS 原生 Wibu CodeMeter\n(localhost 守护进程)"]
    B --> E["H: 作业目录 / Z: 本地工程"]
```

核心兼容改动均以清晰补丁或独立源码形式维护在 [`compatibility/`](compatibility/) 中：

| 模块 | 位置 | 解决的问题 |
| :--- | :--- | :--- |
| **Wine 11.0 补丁集（8 项集成补丁）** | `compatibility/wine/` | Rosetta 硬件观察点崩溃、手势与菜单助记符、GDI+ 中文回退、Win32u 苹方字体与私有 FreeType、macOS 表面裁剪/Dock 标识/Command 键映射 |
| **Metal 表面桥接与深度适配层** | `compatibility/metal/` | `metal-view.c` 处理客户端子视图合成；`depth.c` 包装 D3D11 暂存纹理并转交 `dxmt11.dll` |
| **轻量启动页与多屏恢复** | `compatibility/winforms/` | `LiteStart.cs` 与 `ChineseFonts.cs` 提供轻量首页、字体配置与外接显示器断开后的窗口拉回 |
| **原生图形助手与构建审计** | `launcher/` · `tools/` | `Community.swift` 负责进度、断点续传、按住 `⌥ Option` 维护模式；`oss_audit.py` 负责只读镜像清单与 SPDX 2.3 生成 |

---

## 当前状态与运行前提

### 环境要求

| 项目 | 集成版（Metal 管线） | 基础版（实验 OpenGL 管线） |
| :--- | :--- | :--- |
| **芯片与系统** | Apple Silicon，**macOS 15.0+**（建议默认不区分大小写的 APFS） | Apple Silicon，macOS 14.0+ |
| **磁盘与网络** | 预留至少 **12 GiB** 可用空间与联网环境 | 预留至少 10 GiB，需自备 Homebrew / Wine / Winetricks |
| **授权前提** | 本人合法取得的 PTV Vissim 2025 SP16 学生版资格及对应运行环境许可 | 同左 |

### 已验证与未完成范围

- **已在本机实测（Apple M3）**：二维路网编辑、三维车辆渲染与 2D/3D 切换、3×600s 仿真结果逐条一致、工程保存与重开、Finder `.inpx` 打开、离线 32 项单元测试通过、独立空 HOME/前缀下的默认官方语言包隔离安装审计通过。
- **尚未完成**：另一台完全干净物理 Mac 的端到端验收、Apple Developer ID 正式签名与公证、以及公开发布预编译 DMG 所需的第三方分发授权审查（详情见 [DISTRIBUTION.md](DISTRIBUTION.md)）。

---

## 快速开始与从源码构建

> [!TIP]
> 首次运行前请先备份重要 `.inpx` 工程：**通过 Finder 打开的本地文件会原位保存**。安装完成后，退出软件并**按住 `⌥ Option` 双击 `VissiMac.app`** 即可呼出「安装与维护」菜单（检查环境、安全修复、清理安装缓存、导出脱敏诊断）。

### 1. 运行离线校验与测试

需要 macOS、Git、Python 3.9+ 和 Xcode Command Line Tools：

```bash
make history-check check
```

### 2. 构建基础版 `VissiMac.app`（不含自编译 Wine 核心）

```bash
make app
```

### 3. 构建 Metal 集成测试版 `VissiMac.app` 与 `VissiMac.dmg`

完整本地构建需要 Xcode Command Line Tools、CMake、bison、LLVM、LLD 与 FreeType（详细步骤与依赖见 [docs/build.md](docs/build.md)）：

```bash
# 编译解包器、打补丁构建 Wine 核心并打包 VissiMac.app
make integrated

# 在隔离 Python 环境中打包本地测试 DMG 并执行只读审计
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
make oss-audit
```

更多说明：
- [安装、Finder 协作与快捷键指南](docs/usage.zh-CN.md)
- [断点续传、环境诊断与故障恢复](docs/recovery.md)
- [开源组件重建与审查包指南](docs/oss-build.md)
- [隔离安装审计记录](docs/install-audit.md)

---

## 仓库结构

```text
vissimac/
├── compatibility/   # Wine 11.0 补丁、Metal 表面桥接、D3D11 深度适配层与 WinForms 辅助模块
├── launcher/        # 原生 Swift 图形启动器与安装维护助手 (Community.swift)
├── packaging/       # AppKit 极简信号灯图标渲染器 (AppIcon.swift) 与 DMG 背景合成脚本
├── scripts/         # 源码编译脚本、首次安装引导、原生 CodeMeter/Rosetta 检查与运行库部署
├── tools/           # 打包构建、DMG 制作、历史审查、SPDX 2.3 审计与源码归档工具
├── tests/           # 离线单元测试套件（原生文档、恢复回滚、构建校验与合规边界）
├── licenses/        # 第三方开源许可文本、NOTICE 索引与 SHA256SUMS 校验表
└── docs/            # 中英文使用文档、构建手册、恢复说明、历史清理与审计记录
```

---

## 常见问题

<details>
<summary><strong>为什么不直接在 GitHub Releases 提供现成的 DMG 下载？</strong></summary>

打包后的集成镜像同时涉及开源组件（Wine / DXMT / innoextract / Boost）的完整对应源码交付与可替换性验证，以及 PTV、Microsoft、Wibu 等第三方软件的许可边界与 Apple 公证。在这些问题全部落地前，项目只公开独立兼容层源码，不对外分发预编译镜像。详见 [DISTRIBUTION.md](DISTRIBUTION.md)。
</details>

<details>
<summary><strong>这会不会覆盖我的课程作业，或者动到电脑里的其他软件？</strong></summary>

不会。`vissimac` 将私有运行环境与下载缓存隔离在独立应用支持目录下，不写入系统 `/usr/local`，也不修改其他 Wine 配置；修复环境时也会自动备份旧环境且保留作业目录。唯一的提醒是：通过 Finder 直接打开外部 `.inpx` 时保存会写回原文件，编辑前建议先留副本。
</details>

<details>
<summary><strong>支持 Intel Mac 或旧版 Vissim 吗？</strong></summary>

目前仅针对 **Apple Silicon Mac** 与 **PTV Vissim 2025 SP16 学生版** 做了适配和验证，不支持 Intel Mac，也不保证兼容其他 Vissim 版本。
</details>

<details>
<summary><strong>升级系统、外接显示器或下载中断后异常怎么办？</strong></summary>

先退出仿真窗口，再**按住 `⌥ Option` 打开 `VissiMac.app`** 进入维护面板：可运行「检查环境」、「修复环境」或导出不含账号/路径/许可信息的脱敏诊断摘要。完整排错步骤见 [docs/recovery.md](docs/recovery.md)。
</details>

---

## 致谢、许可与声明

### 致谢

本项目站在以下优秀开源项目的肩膀上：[Wine](https://www.winehq.org/)、[DXMT](https://github.com/3Shain/dxmt)、[innoextract (LordAro fork)](https://github.com/LordAro/innoextract)、[Boost](https://www.boost.org/)、[python-build-standalone](https://github.com/astral-sh/python-build-standalone) 与 [7-Zip](https://github.com/ip7z/7zip)。各组件许可与归属见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [licenses/NOTICE.txt](licenses/NOTICE.txt)。

### 许可与独立性声明

- **本项目原创兼容代码**采用 [GNU LGPL-2.1-or-later](LICENSE) 许可开源；Wine 补丁保留上游作者版权及 LGPL 条款。本项目许可不涵盖任何第三方专有软件、商标、素材或译文。
- **非官方声明**：`vissimac` 是个人学生发起的独立开源兼容工具，与 **PTV Planung Transport Verkehr GmbH**、**Wibu-Systems AG**、**Microsoft** 或 **Apple** 无任何隶属、合作或背书关系。文中提及的第三方产品名称仅用于说明兼容目标。
- **合规提示**：依[《中华人民共和国著作权法》第二十四条第一款第一项](http://www.npc.gov.cn/npc/c2/c30834/202011/t20201119_308796.html)，为个人学习、研究或者欣赏使用他人已经发表的作品，在符合指明作者与作品名称等法定条件时可不经著作权人许可、不向其支付报酬；但**该合理使用例外不当然涵盖在网上公开传播第三方软件或译文**。请勿将本工具用于商业用途，也请勿上传已激活环境、许可容器或课程作业。
- 审查与历史清理记录：[DISTRIBUTION.md](DISTRIBUTION.md) · [docs/history.md](docs/history.md)
