<div align="center">

# vissimac

**Traffic microsimulation coursework, right on Apple Silicon.**

An unofficial macOS compatibility layer, Wine patchset, and native-feeling graphical launcher for **PTV Vissim 2025 SP16 Student**.

[简体中文](README.zh-CN.md) · [Usage Guide](docs/usage.md) · [Build from Source](docs/build.md) · [Recovery (ZH)](docs/recovery.md) · [Distribution Review](DISTRIBUTION.md)

</div>

![vissimac interchange illustration](packaging/Interchange.jpg)

> [!IMPORTANT]
> **Source-only repository — no public prebuilt DMG is provided.** This repository contains no PTV Vissim installers, student licenses, Microsoft runtimes, Wibu binaries, or third-party translations. You must hold your own valid authorization for any third-party software you install locally.

---

## Why vissimac?

I built **vissimac** as a student whose daily machine is an Apple Silicon Mac. When traffic simulation coursework came up, borrowing a Windows laptop or spinning up a 40 GB virtual machine just to edit a road network felt absurd.

Running PTV Vissim 2025 under stock Wine hits a wall of sharp edges: Rosetta hardware watchpoint crashes, broken macOS OpenGL viewports, blurry WinForms on Retina displays, garbled CJK font fallbacks, awkward Windows shortcuts, and brittle terminal scripts. **vissimac** packages the patches and macOS glue that turned that mess into a calm, native-feeling workflow—and shares the code so classmates on Macs can get their assignments done too.

---

## Highlights

- **Metal-accelerated 2D & 3D rendering**: Combines a custom Wine client surface bridge, a Direct3D 11 staging depth adapter, and DXMT 0.81 to map DirectX 11 onto Apple Metal—keeping both the 2D network editor and 3D vehicle simulation smooth.
- **Feels like a Mac app**:
  - **Native Swift launcher & maintenance assistant**: Handles resumable chunked downloads, SHA-256 verification, environment diagnostics, and safe rollback repairs—no Terminal, Homebrew, or Docker required in day-to-day use.
  - **Retina scaling & PingFang typography**: Patch-level GDI+ / FreeType CJK fallback and HiDPI fixes keep menus, tables, and Chinese text crisp.
  - **macOS keyboard ergonomics**: Scopes `⌘` → `Ctrl` and `⌥` → `Alt` exclusively to the simulation process while preserving native `⌘H` Hide, `⌘M` Minimize, and `⌘Q` Quit.
  - **Finder `.inpx` integration**: Open networks via Finder *Open With → VissiMac*, with `H:` mapped to your coursework folder and `Z:` enabling in-place opens elsewhere.
- **Native CodeMeter bridge**: Talks directly to Wibu's official signed macOS CodeMeter daemon without tampering with licensing.
- **Auditable by design**: Every external download is version- and SHA-256-pinned; offline unit tests, full-history scanning (`make history-check`), and read-only DMG/SPDX 2.3 auditing run automatically.

---

## Under the Hood

```mermaid
flowchart LR
    U["Finder (.inpx) / App Launch"] --> A["VissiMac.app\n(Swift GUI Assistant)"]
    A --> B["Patched Wine 11.0 Core\n(Rosetta 2 · .NET 4.8 · VC++)"]
    B --> C["DirectX 11 → depth.c\n→ DXMT 0.81 → Apple Metal"]
    B --> D["Native macOS Wibu CodeMeter\n(localhost daemon)"]
    B --> E["H: Coursework / Z: Local Files"]
```

Every compatibility fix lives cleanly in [`compatibility/`](compatibility/):

| Component | Path | What it solves |
| :--- | :--- | :--- |
| **Wine 11.0 patchset (8 integrated patches)** | `compatibility/wine/` | Rosetta watchpoint faults, Win32 gesture & menu mnemonics, GDI+ Han font fallback, Win32u PingFang + private FreeType, macOS surface clipping, Dock identity, and scoped Command-key mapping |
| **Metal bridge & D3D11 depth adapter** | `compatibility/metal/` | `metal-view.c` clips and composites child client surfaces; `depth.c` adapts staging depth textures before handing off to `dxmt11.dll` |
| **Lightweight start page & display recovery** | `compatibility/winforms/` | `LiteStart.cs` and `ChineseFonts.cs` provide a lightweight start screen, font setup, and off-screen window recovery when unplugging monitors |
| **Swift launcher & compliance tooling** | `launcher/` · `tools/` | `Community.swift` drives setup, resume, and `⌥ Option` maintenance mode; `oss_audit.py` inspects mounted images and emits SPDX 2.3 SBOMs |

---

## Status & Requirements

### Requirements

| Requirement | Integrated Build (Metal path) | Basic Build (Experimental OpenGL path) |
| :--- | :--- | :--- |
| **Hardware & OS** | Apple Silicon, **macOS 15.0+** (default case-insensitive APFS recommended) | Apple Silicon, macOS 14.0+ |
| **Storage & Network** | At least **12 GiB** free space + internet access | At least 10 GiB free + Homebrew, Wine Stable & Winetricks |
| **Authorization** | Your own valid PTV Vissim 2025 SP16 Student eligibility and applicable runtime rights | Same |

### Verification Scope

- **Verified locally (Apple M3)**: 2D network editing, 3D vehicle rendering and 2D/3D toggling, 3×600 s deterministic Student simulation runs, save/reopen, Finder `.inpx` opening, 32/32 offline unit tests, and isolated fresh-HOME installation audit with stock vendor language files.
- **Still open before any public binary release**: End-to-end validation on a second clean Mac, Developer ID signing and notarization, independent DXMT source rebuild, and third-party redistribution clearances (see [DISTRIBUTION.md](DISTRIBUTION.md)).

---

## Quick Start & Build from Source

> [!TIP]
> Back up important `.inpx` projects before editing: **files opened via Finder save in place**. After installation, quit the app and hold **`⌥ Option`** while opening `VissiMac.app` to access Maintenance mode (check environment, repair with backup, clear installer cache, or export a redacted diagnostic summary).

### 1. Run offline checks and tests

Requires macOS, Git, Python 3.9+, and Xcode Command Line Tools:

```bash
make history-check check
```

### 2. Build the standalone `VissiMac.app` (without bundled Wine core)

```bash
make app
```

### 3. Build the Metal-integrated `VissiMac.app` & `VissiMac.dmg` locally

Requires Xcode Command Line Tools, CMake, bison, LLVM, LLD, and FreeType headers (full instructions in [docs/build.md](docs/build.md)):

```bash
# Build extractor, patched Wine 11.0 core, Metal bridge, and VissiMac.app
make integrated

# Package a local test DMG and run the read-only OSS audit
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
make oss-audit
```

Further reading:
- [Installation, Finder integration & shortcuts](docs/usage.md)
- [Resume, diagnostics & recovery (Chinese)](docs/recovery.md)
- [Open-source component rebuild & review](docs/oss-build.md)
- [Isolated installation audit (Chinese)](docs/install-audit.md)

---

## Repository Layout

```text
vissimac/
├── compatibility/   # Wine 11.0 patches, Metal surface bridge, D3D11 depth adapter & WinForms helpers
├── launcher/        # Native Swift graphical launcher & maintenance assistant (Community.swift)
├── packaging/       # AppKit minimalist traffic-light icon renderer (AppIcon.swift) & DMG artwork
├── scripts/         # Native build scripts, first-run assistant, CodeMeter/Rosetta probes & runtime setup
├── tools/           # App/DMG packagers, full-history scanner, SPDX 2.3 auditor & source archiver
├── tests/           # Offline unit tests (Finder docs, recovery/rollback, packaging & compliance guards)
├── licenses/        # Embedded upstream open-source notices, NOTICE index & SHA256SUMS manifest
└── docs/            # Bilingual usage guides, maintainer build notes, history cleanup & audit logs
```

---

## FAQ

<details>
<summary><strong>Why is there no ready-to-download DMG under Releases?</strong></summary>

Distributing a prebuilt integrated DMG carries LGPL corresponding-source and replaceability obligations (Wine, DXMT, innoextract, Boost), third-party software terms (PTV, Microsoft, Wibu), and Apple notarization requirements. Until every hold in [DISTRIBUTION.md](DISTRIBUTION.md) is resolved, this project publishes compatibility source code only.
</details>

<details>
<summary><strong>Will vissimac touch my system directories or overwrite existing work?</strong></summary>

No. Runtime files and installer caches live inside a dedicated user Application Support folder—never `/usr/local` or `~/.wine`—and environment repairs automatically back up the previous prefix while preserving your coursework directory. Still, always keep backups of `.inpx` projects since Finder opens save in place.
</details>

<details>
<summary><strong>Does it work on Intel Macs or older Vissim releases?</strong></summary>

No. **vissimac** targets **Apple Silicon Macs** and **PTV Vissim 2025 SP16 Student** specifically.
</details>

<details>
<summary><strong>What if a download stalls or displays look off after unplugging a monitor?</strong></summary>

Quit the simulator and hold **`⌥ Option`** while launching `VissiMac.app` to open Maintenance mode. Downloads resume completed 4 MiB chunks automatically, and you can run an environment check, trigger a safe repair, or export a redacted diagnostic report.
</details>

---

## Acknowledgments, License & Legal Notice

### Acknowledgments

Built on the work of [Wine](https://www.winehq.org/), [DXMT](https://github.com/3Shain/dxmt), [innoextract (LordAro fork)](https://github.com/LordAro/innoextract), [Boost](https://www.boost.org/), [python-build-standalone](https://github.com/astral-sh/python-build-standalone), and [7-Zip](https://github.com/ip7z/7zip). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [licenses/NOTICE.txt](licenses/NOTICE.txt) for details.

### License & Disclaimer

- **Original compatibility code** in this repository is licensed under [GNU LGPL-2.1-or-later](LICENSE). Wine patches retain upstream Wine copyrights and LGPL terms. No project license extends to third-party proprietary software, trademarks, artwork, or translations.
- **Unofficial project**: `vissimac` is an independent student project with no affiliation, sponsorship, or endorsement from **PTV Planung Transport Verkehr GmbH**, **Wibu-Systems AG**, **Microsoft**, or **Apple**. Third-party names are used solely to identify compatibility targets.
- **Copyright note**: [Personal study under Article 24(1)(i) of China’s Copyright Law](http://www.npc.gov.cn/npc/c2/c30834/202011/t20201119_308796.html) allows personal study or research of published works under statutory conditions, but **does not automatically authorize online redistribution of third-party software or translations**. Never commit or share activated prefixes, license containers, or coursework.
- Compliance & history records: [DISTRIBUTION.md](DISTRIBUTION.md) · [docs/history.md](docs/history.md)
