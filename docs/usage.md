# Installation and usage

[vissimac](../README.md) · [简体中文](usage.zh-CN.md)

## Start here

**Integrated DMG (`VissiMac.dmg`):** targets Apple Silicon and **macOS 15.0+** (DXMT 0.81), with default case-insensitive APFS recommended.

1. Open `VissiMac.dmg` and drag `VissiMac.app` into **Applications** (keep any existing installation intact).
2. **First launch (ad-hoc signature / Gatekeeper):** right-click `VissiMac.app` → **Open**. If macOS blocks it, open **System Settings → Privacy & Security** and click **Open Anyway**, or clear quarantine once in Terminal: `xattr -cr /Applications/VissiMac.app`.
3. Allow **12 GiB** of free space and internet access. The launcher automatically matches your macOS language (English or Simplified Chinese). After consent, it downloads verified private copies of Wine, Python, and 7-Zip and installs Microsoft runtimes under `~/Library/Application Support/Vissim Mac Community/Integrated`. No Terminal, Homebrew, Winetricks, or manual Wine setup is needed. Rosetta and CodeMeter require system approval if missing. Student license import requires separate confirmation.

On first launch, choose **Automatic Setup** or **Choose Local Installer…** for the official SP16 setup. To check the environment, rebuild it with a backup, remove cached installers, or export a diagnostic summary, quit Vissim and hold **⌥ Option** while opening `VissiMac.app`. See [Installation, Resume & Recovery](recovery.md).

**Finder:** use *Open With → VissiMac* for one `.inpx` at a time. Set a default in Get Info only if desired. Drive `H:` maps to your projects folder (`~/VissiMac Projects` on English macOS, or `~/PTV Vissim 2025 作业` on Chinese macOS or if that folder already exists). Files outside that folder open in place via Wine's existing `Z:` mapping—**saves write back to the original file**. Back up the project and keep its companion files (`.layx`, backgrounds, signals) together. If Vissim is already running, save before switching. For a change in display scale, reopen the app on the target screen.

### Legacy source entry

The source ZIP contains no built app. See [build notes](build.md). The following prerequisites apply to `Start.command` and the basic `make app` build.

1. Use **Code → Download ZIP**, extract it, and review `Start.command` and `scripts/first-run.sh`. On macOS 14+ open **Start.command** in Finder. This is a shell script; Terminal opens. If macOS blocks it, verify the source and follow your institution's policy. Never disable Gatekeeper globally.
2. If the compatible Mac wrapper is already in Applications, the entry checks its identifier and local signature, then requests a normal launch. Ad-hoc signing checks integrity only and does not authenticate a publisher.
3. **New machine?** The alternative installer is experimental. It needs Rosetta, [Homebrew](https://brew.sh/), Wine Stable, and Winetricks. It prompts before installing missing dependencies or downloading the official setup. Allow 10 GB and an internet connection. Wibu’s system service requires administrator approval. Follow vendor prompts, choose Student, and keep the default installation folder. Do not run the script with `sudo`.

You can place `Setup_VISSIM_2025.00-16_x64.exe` in Downloads to reuse the matching official installer. The script verifies SHA-256. Save copies of coursework to `H:` and check the mapping before relying on it. Older Vissim versions may not open SP16 saves.

## What has been tested?

The integrated build defaults to DirectX 11 through DXMT 0.81 and Metal. Open the network editor, use its 2D/3D button, and start the simulation. Local Student tests covered 2D, moving 3D vehicles, 60-second and 3×600-second runs, and returning to 2D. Quit before opening an upgraded app. No GPTK installation is required. A clean-machine test on a second Mac remains outstanding. The basic build uses stock Wine and OpenGL.

Community files live in `~/Library/Application Support/Vissim Mac Community`. If a crash left an empty `running` lock directory in the basic route, first confirm Wine, setup, and Vissim have stopped before removing that empty directory. For CodeMeter errors, verify the official [Wibu runtime](https://www.wibu.com/us/support/user/downloads-user-software.html). Never reset activation data to troubleshoot. Report only redacted errors, macOS version, and chip.

This project is independent of PTV Group and Wibu-Systems. See [LICENSE](../LICENSE) and [third-party notices](../THIRD_PARTY_NOTICES.md).
