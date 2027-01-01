# Vissim for Mac

[English](README.md) · [构建说明](docs/build.md) · [第三方许可](THIRD_PARTY_NOTICES.md)

面向 Apple 芯片 Mac 的 **PTV Vissim 2025 SP16 学生版**非官方兼容工具。仓库提供源码，未包含 Vissim、Windows 运行库、激活数据或可公开下载的 Metal 安装包。请先确认本人具有学校或 PTV 授予的使用资格。

![立交桥插画](packaging/Interchange.jpg)

## 如何开始

开发者可[从源码构建独立 App 和 DMG](docs/build.md)，无需旧版应用。生成的安装助手走下述实验性 OpenGL 流程，仍需下载运行库和官方安装程序。仅有本地签名，请勿覆盖已有同名 Metal 版。

1. 在 GitHub 选择 **Code → Download ZIP**，解压。确认来源并检查 `Start.command` 和 `scripts/first-run.sh` 后，在 Finder 双击 **Start.command**。它会打开终端窗口。若 macOS 阻止执行，请按学校的安全策略处理，不要关闭系统安全功能。
2. 如果「应用程序」中已有本项目的兼容版本，脚本会检查标识与本地签名，再请求正常打开应用。本地签名只能检查完整性。
3. **首次使用的 Mac** 会进入实验性安装流程。需要 macOS 14 以上、Rosetta、[Homebrew](https://brew.sh/)、联网及至少 10 GB 可用空间。缺少 Homebrew 时需先按官网说明安装。脚本会询问是否安装 Wine Stable、Winetricks 和所需依赖。Wibu 官方安装器需要管理员批准，安装后请重新双击入口。不要用 sudo 运行脚本。
4. 按厂商提示安装，选择学生版及默认目录。已有官方 `Setup_VISSIM_2025.00-16_x64.exe` 可放在「下载」目录，脚本会校验 SHA-256；否则从 PTV 获取约 1.4 GB 安装文件。

## 哪些功能可以使用？

此前本机 Metal 版在 M3、macOS 27.3、Wine 11、DXMT 0.81 下验证过中文界面、二维和三维显示、60 秒仿真与存盘重开。**公开源码的新装路径使用标准 Wine 和 OpenGL，尚未通过新机完整验收，不会自动获得 Metal 补丁和增强汉化。** Homebrew 安装的 Wine 版本可能变化。

实验安装目录为 `~/Library/Application Support/Vissim Mac Community`，与旧版分离。若 H: 未被占用，会映射到 `~/PTV Vissim 2025 作业`。请先用副本验证保存和重开，旧版软件可能无法打开 SP16 保存的文件。

若异常退出后提示已有任务，确认安装器、Wine 和 Vissim 都已退出，再移除实验目录中的空 `running` 目录。若报签名错误，请通过 [Wibu 官方网站](https://www.wibu.com/us/support/user/downloads-user-software.html) 核查安装。请勿重置许可。报告问题时请先移除序列号、账号、作业和本机路径。

本项目与 PTV Group、Wibu-Systems 无隶属关系。源码授权见 [LICENSE](LICENSE)。
