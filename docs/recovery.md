# Installation, Resume & Recovery

[vissimac](../README.md) · [简体中文](recovery.zh-CN.md)

Applies to the integrated Metal `VissiMac.app` / `VissiMac.dmg` on **Apple Silicon Macs running macOS 15.0 or later**. Copy `VissiMac.app` to `Applications` (or a local folder) before opening it, and do not overwrite an existing installation. Because ad-hoc builds are not notarized by Apple, see [Usage Guide](usage.md) for opening the app on first launch.

## First-Time Setup

1. Ensure at least **12 GiB** of free disk space and open `VissiMac.app`.
   - **Automatic Setup** reuses verified cached packages and any official `Setup_VISSIM_2025.00-16_x64.exe` already in `Downloads`.
   - **Choose Local Installer…** lets you pick the official SP16 installer from another folder. VissiMac verifies its SHA-256 on a copy before importing and will never overwrite an already valid cached installer.
2. Follow the prompts to review and accept Apple Rosetta, Wibu CodeMeter, and vendor terms. Even if you supply the PTV installer locally, other missing runtimes still require an internet connection. Student license import asks for separate confirmation—never copy license files from another Mac.
3. Download speed is estimated from recent bytes written; the PTV installer updates per completed 4 MiB chunk. When resuming existing chunks, initial speed/ETA estimates may fluctuate. Verification, extraction, and runtime installers show indeterminate progress.
4. Click **Pause Setup** and wait for confirmation. In-progress steps such as Microsoft runtime installers finish before pausing. Reopen `VissiMac.app` to resume: completed 4 MiB PTV chunks are preserved, though other interrupted single downloads may restart. System installers (Rosetta/CodeMeter) must be completed in their own windows. Never manually delete the runtime folder while setup is running.
5. Save your projects to drive `H:` (`~/VissiMac Projects` on English macOS, or `~/PTV Vissim 2025 作业` on Chinese macOS or if that folder already exists) and keep separate backups of important `.inpx` files. After the first successful run exits, you can choose whether to keep or clear downloaded installer caches.

## Maintenance Mode (Hold `⌥ Option` on Launch)

Quit Vissim first, then hold **`⌥ Option`** while opening `VissiMac.app` until **Install & Maintenance** appears. You can also enter Maintenance mode directly from any error dialog.

- **Check Environment**: Verifies Rosetta, signed native CodeMeter service, private tools, .NET CLR, required VC++ DLLs, SP16 executable SHA-256, and Student product listing. Never imports licenses; final license validity is determined by PTV.
- **Repair Environment**: Redeploys the private runtime with default settings (internet may be required). Your `H:` projects folder is never moved. The previous `C:` drive, registry, and private tools are backed up under `~/Library/Application Support/Vissim Mac Community/Integrated/pre-repair-backup.*/environment/` (or `修复前备份.*/environment/` on Chinese macOS). Recover any files previously saved on `C:` from `prefix/drive_c` inside that backup. Backups can take several GiB and are not auto-deleted.
- **Clear Installer Cache**: Removes only the 12 known downloaded installer packages for the current version (up to ~1.8 GB). Incomplete chunks, backups, runtime, and projects are preserved. Future repairs may need to download those installers again.
- **Export Diagnostics**: Writes only macOS version, stage, exit code, UI language, and fixed component presence flags. Export from the error dialog to capture failure details, or from Maintenance mode for a current inventory. Never share raw logs, serial numbers, accounts, or `.inpx` projects publicly.

## Common Error Codes & Interruptions

- **Download interrupted (`27`)**: Check your network and retry. Campus networks that throttle parallel connections trigger an automatic lower-concurrency retry, or you can pick a locally downloaded official SP16 installer.
- **Checksum mismatch (`21`, `28`)**: Verify the installer version and source. If assembled PTV chunks fail verification, the corrupted chunks are cleared so the next run downloads fresh parts.
- **Incomplete components (`23`) / Low disk space (`26`) / Already running (`75`)**: Run **Check Environment** then **Repair Environment** for `23`; free up at least 12 GiB for `26`; quit any running Vissim or setup session for `75`.
- **Failed rebuild / Rollback (`32`)**: If a repair fails before verification completes, VissiMac automatically restores the previous environment on the next launch (using `.restore`). Partial failed files may be moved aside to `incomplete-repair.*` (or `未完成修复.*`). If rollback itself exits `32`, leave `.restore` intact, check disk space, and export diagnostics.
- **CodeMeter signature, port, service, or license errors (`40`–`44`)**: Verify the official [Wibu CodeMeter macOS Runtime](https://www.wibu.com/us/support/user/downloads-user-software.html), or contact your institution / PTV. Rebuilding the private runtime will not fix system service or licensing issues—never reset license data.
