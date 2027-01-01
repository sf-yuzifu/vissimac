# Vissim for Mac

[English](README.md) · [构建说明](docs/build.md) · [第三方许可](THIRD_PARTY_NOTICES.md)

面向 Apple 芯片 Mac 的 **PTV Vissim 2025 SP16 学生版**非官方兼容工具。仓库提供源码，未包含 Vissim、Windows 运行库、激活数据或可公开下载的 Metal 安装包。请先确认本人具有学校或 PTV 授予的使用资格。

![立交桥插画](packaging/Interchange.jpg)

## 如何开始

集成版最低部署目标为 **Apple 芯片、macOS 15.0**（DXMT 0.81 要求），预留至少 12 GiB。建议使用默认不区分大小写的 APFS。请参阅[新机审计记录](docs/install-audit.md)了解验证范围和仍需实测的项目。

**集成测试镜像（`make integrated`）**：将 `PTV Vissim 2025.app` 从镜像拖到本地独立文件夹，双击打开。首次运行需联网并预留 12 GB。确认条款后，助手会下载并校验 Wine、Python、7-Zip 和微软运行库，存放在 `~/Library/Application Support/Vissim Mac Community/Integrated`。无需终端、Homebrew、Winetricks 或手动配置 Wine。缺少 Rosetta 或 CodeMeter 时请按提示批准系统安装；学生许可导入另行确认。仅有本地签名，请勿覆盖已有同名 Metal 版。

首次打开可选「自动安装」或「选择本地安装包」。以后请退出 Vissim，按住 **⌥ Option** 打开 App，进入「安装与维护」。详见[安装、断点续传与故障恢复](docs/recovery.md)。

### 源码入口（旧的实验流程）

GitHub 源码 ZIP 不含集成应用。开发者可[从源码构建 App 和 DMG](docs/build.md)。直接运行源码中的 `Start.command` 或使用 `make app` 生成的基础版，仍有以下依赖：

1. 在 GitHub 选择 **Code → Download ZIP**，解压。确认来源并检查 `Start.command` 和 `scripts/first-run.sh` 后，在 Finder 双击 **Start.command**。它会打开终端窗口。若 macOS 阻止执行，请按学校的安全策略处理，不要关闭系统安全功能。
2. 如果「应用程序」中已有本项目的兼容版本，脚本会检查标识与本地签名，再请求正常打开应用。本地签名只能检查完整性。
3. **首次使用的 Mac** 会进入实验性安装流程。需要 macOS 14 以上、Rosetta、[Homebrew](https://brew.sh/)、联网及至少 10 GB 可用空间。缺少 Homebrew 时需先按官网说明安装。脚本会询问是否安装 Wine Stable、Winetricks 和所需依赖。Wibu 官方安装器需要管理员批准，安装后请重新双击入口。不要用 sudo 运行脚本。
4. 按厂商提示安装，选择学生版及默认目录。已有官方 `Setup_VISSIM_2025.00-16_x64.exe` 可放在「下载」目录，脚本会校验 SHA-256；否则从 PTV 获取约 1.4 GB 安装文件。

## 哪些功能可以使用？

集成版默认使用 DirectX 11 → DXMT 0.81 → Metal。打开工程后，进入「路网编辑器」，点击工具栏的「2D/3D」切换视图，再点击运行。已在本机学生版验证二维全网、三维车辆、60 秒仿真及切回二维。已有集成版退出后打开新 App 即可升级，无需安装 GPTK。尚未在另一台新机上完成验收。基础版仍使用标准 Wine 和 OpenGL。

实验安装目录为 `~/Library/Application Support/Vissim Mac Community`，与旧版分离。若 H: 未被占用，会映射到 `~/PTV Vissim 2025 作业`。请先用副本验证保存和重开，旧版软件可能无法打开 SP16 保存的文件。

若异常退出后提示已有任务，确认安装器、Wine 和 Vissim 都已退出，再移除实验目录中的空 `running` 目录。若报签名错误，请通过 [Wibu 官方网站](https://www.wibu.com/us/support/user/downloads-user-software.html) 核查安装。请勿重置许可。报告问题时请先移除序列号、账号、作业和本机路径。

本项目与 PTV Group、Wibu-Systems 无隶属关系。源码授权见 [LICENSE](LICENSE)。
