# Vissim for Mac

[简体中文](README.zh-CN.md) · [Build notes](docs/build.md) · [Licensing](THIRD_PARTY_NOTICES.md)

Unofficial compatibility tools for **PTV Vissim 2025 SP16 Student** on Apple Silicon. This source preview does not include Vissim, a Windows runtime, a license, or a public Metal installer. You need your own authorization from PTV or your school.

![Interchange illustration](packaging/Interchange.jpg)

## Start here

Developers can [build the standalone app and DMG](docs/build.md) without an older wrapper. The ad-hoc signed installer uses the experimental OpenGL path below and still downloads prerequisites and the official setup. Keep any existing same-named Metal app intact.

1. Use **Code → Download ZIP**, extract it, and review `Start.command` and `scripts/first-run.sh`. On macOS 14+ open **Start.command** in Finder. This is a shell script; Terminal opens. If macOS blocks it, verify the source and follow your institution's policy. Never disable Gatekeeper.
2. If the compatible Mac wrapper is already in Applications, the entry checks its identifier and local signature, then requests a normal launch. Ad-hoc signing does not authenticate a publisher.
3. **New machine?** The alternative installer is experimental. It needs Rosetta, [Homebrew](https://brew.sh/), Wine Stable and Winetricks. It prompts before installing missing dependencies or downloading the official setup. Allow 10 GB and an internet connection. Wibu’s system service requires administrator approval. Follow vendor prompts, choose Student and the default installation folder. Do not run the script with sudo.

You can place `Setup_VISSIM_2025.00-16_x64.exe` in Downloads to reuse the matching official installer. The script verifies SHA-256. Save copies of coursework to `H:` and check the mapping before relying on it. Older Vissim versions may not open SP16 saves.

## What has been tested?

The previous local Metal wrapper ran on an M3, macOS 27.3, Wine 11 and DXMT 0.81. Its tested workflow includes a Chinese Student UI, 2D/3D rendering, a 60-second simulation and save/reopen. **The new community installer uses stock Wine and OpenGL. It has not passed a clean-machine test and does not install the Metal patches or custom localization.** Homebrew may provide a newer Wine. The native and community installations use separate prefixes. The community path shares the coursework folder when H: is available.

Community files: `~/Library/Application Support/Vissim Mac Community`. If a crash left an empty `running` lock directory, first confirm Wine, setup and Vissim have stopped before removing that empty directory. For CodeMeter errors, verify the official [Wibu runtime](https://www.wibu.com/us/support/user/downloads-user-software.html). Never reset activation data to troubleshoot. Report only redacted errors, macOS version and chip.

This project is independent of PTV Group and Wibu-Systems. See [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
