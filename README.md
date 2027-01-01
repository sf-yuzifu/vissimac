# Vissim for Mac

[简体中文](README.zh-CN.md) · [Build notes](docs/build.md) · [Licensing](THIRD_PARTY_NOTICES.md)

Unofficial compatibility tools for **PTV Vissim 2025 SP16 Student** on Apple Silicon. This source preview does not include Vissim, a Windows runtime, a license, or a public Metal installer. You need your own authorization from PTV or your school.

I’m a student who needs Vissim for traffic simulation coursework and uses a Mac. I started this project to complete my assignments on my own computer and share the compatibility fixes with classmates facing the same problem.

[Article 24(1)(i) of China’s Copyright Law](http://www.npc.gov.cn/npc/c2/c30834/202011/t20201119_308796.html) allows personal study, research or enjoyment of published works without permission or payment, subject to attribution, normal use and protection of the rights holder’s legitimate interests. This exception does not automatically cover publishing third-party software or translations online.

**Distribution on hold.** See the [release review](DISTRIBUTION.md). The bundled translations and installation changes need rights review. Both .NET Framework installers require an applicable Windows license; use under Wine is unresolved. Keep the repository history and local images private pending clearance.

![Interchange illustration](packaging/Interchange.jpg)

## Start here

**Integrated test DMG (`make integrated`):** targets Apple Silicon and macOS 15.0+ (DXMT 0.81), with default case-insensitive APFS recommended. Copy the app to its own local directory and open it. Allow 12 GiB and internet access. The assistant downloads verified private copies of Wine, Python and 7-Zip and installs Microsoft runtimes after consent. No Terminal, Homebrew, Winetricks or manual Wine setup is needed. Rosetta and CodeMeter require system approval if missing. Student license import requires separate confirmation. Keep any existing same-named Metal app intact. See the [installation audit](docs/install-audit.md).

On first launch, use automatic installation or select the official SP16 setup. To check the environment, rebuild it with a backup, remove cached installers or export a diagnostic summary, quit Vissim and hold **Option** while opening the integrated app. See [recovery instructions (Chinese)](docs/recovery.md).

**Finder:** use Open With → PTV Vissim 2025 for one `.inpx` at a time. Set a default in Get Info only if desired. Files outside the coursework folder open in place via Wine's existing Z: mapping. Back up the project and keep its companion files together. If Vissim is already running, save before switching. For a change in display scale, reopen the app on the target screen.

### Legacy source entry

The source ZIP contains no built app. See [build notes](docs/build.md). The following prerequisites apply to `Start.command` and the basic `make app` build.

1. Use **Code → Download ZIP**, extract it, and review `Start.command` and `scripts/first-run.sh`. On macOS 14+ open **Start.command** in Finder. This is a shell script; Terminal opens. If macOS blocks it, verify the source and follow your institution's policy. Never disable Gatekeeper.
2. If the compatible Mac wrapper is already in Applications, the entry checks its identifier and local signature, then requests a normal launch. Ad-hoc signing does not authenticate a publisher.
3. **New machine?** The alternative installer is experimental. It needs Rosetta, [Homebrew](https://brew.sh/), Wine Stable and Winetricks. It prompts before installing missing dependencies or downloading the official setup. Allow 10 GB and an internet connection. Wibu’s system service requires administrator approval. Follow vendor prompts, choose Student and the default installation folder. Do not run the script with sudo.

You can place `Setup_VISSIM_2025.00-16_x64.exe` in Downloads to reuse the matching official installer. The script verifies SHA-256. Save copies of coursework to `H:` and check the mapping before relying on it. Older Vissim versions may not open SP16 saves.

## What has been tested?

The integrated build defaults to DirectX 11 through DXMT 0.81 and Metal. Open the network editor, use its 2D/3D button and start the simulation. Local Student tests covered 2D, moving 3D vehicles, a 60-second run and returning to 2D. Quit before opening the upgraded app. No GPTK installation is required. A clean-machine test remains outstanding. The basic build uses stock Wine and OpenGL. The installations use separate prefixes and share the coursework folder when H: is available.

Community files: `~/Library/Application Support/Vissim Mac Community`. If a crash left an empty `running` lock directory, first confirm Wine, setup and Vissim have stopped before removing that empty directory. For CodeMeter errors, verify the official [Wibu runtime](https://www.wibu.com/us/support/user/downloads-user-software.html). Never reset activation data to troubleshoot. Report only redacted errors, macOS version and chip.

This project is independent of PTV Group and Wibu-Systems. See [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
