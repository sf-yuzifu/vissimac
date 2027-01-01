<div align="center">

<h1><img src="packaging/vissimac-icon.svg" alt="VissiMac icon" width="48" height="48" align="absmiddle" />&nbsp;vissimac</h1>

**Traffic microsimulation coursework, right on Apple Silicon.**

An unofficial macOS compatibility layer, Wine patchset, and bilingual native Swift launcher for **PTV Vissim 2025 SP16 Student**.

[简体中文](README.zh-CN.md) · [Usage Guide](docs/usage.md) · [Recovery](docs/recovery.md) · [Build from Source](docs/build.md) · [OSS Rebuild](docs/oss-build.md) · [Third-Party Notices](THIRD_PARTY_NOTICES.md)

</div>

![vissimac interchange illustration](packaging/Interchange.jpg)

> [!IMPORTANT]
> **Zero proprietary payloads bundled**: Both this repository and any workflow-built `VissiMac.dmg` contain **only open-source compatibility code and the graphical launcher**—no PTV Vissim installers, student licenses, Microsoft runtimes, Wibu binaries, or third-party translations. On first launch, the assistant downloads and SHA-256-verifies vendor components directly from official servers after your explicit consent. Make sure you hold valid PTV Vissim Student eligibility before use.

---

## Why vissimac?

I built **vissimac** as a student whose daily machine is an Apple Silicon Mac. When traffic simulation coursework came up, borrowing a Windows laptop or spinning up a 40 GB virtual machine just to edit a road network felt absurd.

Running PTV Vissim 2025 under stock Wine hits a wall of sharp edges: Rosetta hardware watchpoint crashes, broken macOS OpenGL viewports, blurry WinForms on Retina displays, garbled CJK font fallbacks, awkward Windows shortcuts, and brittle terminal scripts. **vissimac** packages the fixes into a drag-to-Applications Mac app so students who do not write code can finish their coursework smoothly too.

---

## Highlights

- **Automatic Bilingual Experience (English / 简体中文)**:
  - Native Swift launcher automatically detects your macOS system language and switches between **English** and **Simplified Chinese** across setup prompts, progress status, Maintenance mode, DMG artwork, and initial Vissim UI language (`ENG` / `CHI`). You can also override it via `VISSIMAC_LANG=en_US` or `zh_CN`.
  - Supports 4 MiB resumable chunked downloads, SHA-256 verification, environment checks, safe rollback repairs, and cache cleanup—**no Terminal, Homebrew, or Docker required in everyday use**.
- **Metal-accelerated 2D & 3D rendering**: Combines a custom Wine client surface bridge, a Direct3D 11 staging depth adapter, and DXMT 0.81 to map DirectX 11 onto Apple Metal—keeping both the 2D network editor and 3D vehicle simulation smooth.
- **Feels like a Mac app**:
  - **Retina scaling & PingFang typography**: Patch-level GDI+ / FreeType CJK fallback and HiDPI fixes keep menus, tables, and text crisp.
  - **macOS keyboard ergonomics**: Scopes `⌘` → `Ctrl` and `⌥` → `Alt` exclusively to the simulation process while preserving native `⌘H` Hide, `⌘M` Minimize, and `⌘Q` Quit.
  - **Finder `.inpx` integration**: Open networks via Finder *Open With → VissiMac*, with `H:` mapped to your projects folder and `Z:` enabling in-place opens elsewhere.
- **Native CodeMeter bridge**: Talks directly to Wibu's official signed macOS CodeMeter daemon without tampering with licensing.
- **Auditable by design**: Every external download is version- and SHA-256-pinned; offline unit tests, full-history scanning (`make history-check`), and read-only DMG/SPDX 2.3 auditing run automatically.

---

## Easy Install for Mac Users (`VissiMac.dmg`)

No coding tools required:

1. Download the latest `VissiMac.dmg` from **[Releases](https://github.com/sf-yuzifu/vissimac/releases)** (if no release is published yet, see *Build from Source* below or run the repository's Release workflow).
2. Open `VissiMac.dmg` and drag **`VissiMac.app`** into **Applications**.
3. **First launch (macOS Gatekeeper notice)**: Because this independent student project is ad-hoc signed rather than notarized with a paid Apple Developer ID, macOS may initially warn that the developer cannot be verified or the app cannot be opened:
   - **Option A (GUI)**: Right-click `VissiMac.app` → **Open**. If blocked, open **System Settings → Privacy & Security**, scroll to the bottom, and click **Open Anyway**.
   - **Option B (Terminal)**: Clear the download quarantine flag once:
     ```bash
     xattr -cr /Applications/VissiMac.app
     ```
4. Follow the graphical assistant (allow **12 GiB** of free space and internet access). It prompts before installing Rosetta or CodeMeter and verifies every downloaded component by SHA-256.
5. Save projects to drive `H:` (`~/VissiMac Projects` on English macOS, or `~/PTV Vissim 2025 作业` on Chinese macOS).

> [!TIP]
> Back up important `.inpx` projects before editing: **files opened via Finder save in place**. After installation, quit Vissim and hold **`⌥ Option`** while opening `VissiMac.app` to open Maintenance mode (check environment, repair with backup, clear installer cache, or export a redacted diagnostic summary).

---

## Under the Hood

```mermaid
flowchart LR
    U["Finder (.inpx) / App Launch"] --> A["VissiMac.app\n(Bilingual Swift GUI Assistant)"]
    A --> B["Patched Wine 11.0 Core\n(Rosetta 2 · .NET 4.8 · VC++)"]
    B --> C["DirectX 11 → depth.c\n→ DXMT 0.81 → Apple Metal"]
    B --> D["Native macOS Wibu CodeMeter\n(localhost daemon)"]
    B --> E["H: Projects / Z: Local Files"]
```

Every compatibility fix lives cleanly in [`compatibility/`](compatibility/):

| Component | Path | What it solves |
| :--- | :--- | :--- |
| **Wine 11.0 patchset (8 integrated patches)** | `compatibility/wine/` | Rosetta watchpoint faults, Win32 gesture & menu mnemonics, GDI+ Han font fallback, Win32u PingFang + private FreeType, macOS surface clipping, Dock identity, and scoped Command-key mapping |
| **Metal bridge & D3D11 depth adapter** | `compatibility/metal/` | `metal-view.c` clips and composites child client surfaces; `depth.c` adapts staging depth textures before handing off to `dxmt11.dll` |
| **Lightweight start page & display recovery** | `compatibility/winforms/` | `LiteStart.cs` and `ChineseFonts.cs` provide a bilingual lightweight start screen, font setup, and off-screen window recovery when unplugging monitors |
| **Bilingual Swift launcher & auditing** | `launcher/` · `tools/` | `Community.swift` drives auto-localized setup, resume, and `⌥ Option` maintenance mode; `oss_audit.py` inspects mounted images and emits SPDX 2.3 SBOMs |

---

## Status & Requirements

### Requirements

| Requirement | Integrated Build (Metal path, recommended) | Basic Build (Experimental OpenGL path) |
| :--- | :--- | :--- |
| **Hardware & OS** | Apple Silicon, **macOS 15.0+** (default case-insensitive APFS recommended) | Apple Silicon, macOS 14.0+ |
| **Storage & Network** | At least **12 GiB** free space + internet access | At least 10 GiB free + Homebrew, Wine Stable & Winetricks |
| **Authorization** | Your own valid PTV Vissim 2025 SP16 Student eligibility and applicable runtime rights | Same |

### Verification Scope

- **Verified locally (Apple M3)**: 2D network editing, 3D vehicle rendering and 2D/3D toggling, 3×600 s deterministic Student simulation runs, save/reopen, Finder `.inpx` opening, 33/33 offline unit tests (including automatic bilingual switching), and isolated fresh-HOME installation audit with stock vendor language files.
- **Still open**: End-to-end validation on a second clean Mac, Apple Developer ID signing and notarization, and independent full-source DXMT rebuild verification (see [docs/oss-build.md](docs/oss-build.md)).

---

## Build from Source (Developers)

Requires macOS, Git, Python 3.9+, and Xcode Command Line Tools:

```bash
# 1. Run full-history review and offline unit tests
make history-check check

# 2. Build the basic standalone VissiMac.app (no bundled Wine core)
make app

# 3. Build the Metal-integrated VissiMac.app & VissiMac.dmg (requires cmake/bison/llvm/lld/freetype)
make integrated
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
make oss-audit
```

Further bilingual documentation:
- [Installation, Finder integration & shortcuts](docs/usage.md)
- [Resume, maintenance mode & recovery](docs/recovery.md)
- [Maintainer build guide](docs/build.md)
- [Open-source component rebuild & review](docs/oss-build.md)

---

## Repository Layout

```text
vissimac/
├── compatibility/   # Wine 11.0 patches, Metal surface bridge, D3D11 depth adapter & WinForms helpers
├── launcher/        # Native Swift bilingual launcher & maintenance assistant (Community.swift)
├── packaging/       # AppKit minimalist traffic-light icon renderer (AppIcon.swift) & bilingual DMG artwork
├── scripts/         # Native build scripts, auto-bilingual first-run assistant, CodeMeter/Rosetta probes
├── tools/           # App/DMG packagers, full-history scanner, SPDX 2.3 auditor & source archiver
├── tests/           # Offline unit tests (Finder docs, bilingual switching, recovery/rollback & compliance guards)
├── licenses/        # Embedded upstream open-source notices, NOTICE index & SHA256SUMS manifest
└── docs/            # Complete English & Chinese guides (usage, recovery, build & OSS rebuild)
```

---

## FAQ

<details>
<summary><strong>Does `VissiMac.dmg` bundle PTV Vissim, Microsoft runtimes, or license bypasses?</strong></summary>

**No.** `VissiMac.dmg` (~27 MB) contains only this project's Swift launcher, scripts, and open-source compatibility binaries (patched Wine 11.0 modules, innoextract, DXMT 0.81, and full open-source notices). PTV Vissim, .NET / VC++, and Wibu CodeMeter are downloaded directly from official vendor URLs onto your Mac with SHA-256 verification after your consent, without modifying licensing checks.
</details>

<details>
<summary><strong>Why does macOS say VissiMac cannot be verified or is damaged?</strong></summary>

This is normal macOS Gatekeeper behavior for an independent open-source app signed ad-hoc without a paid Apple Developer ID ($99/year). Use **System Settings → Privacy & Security → Open Anyway**, or run `xattr -cr /Applications/VissiMac.app` once in Terminal.
</details>

<details>
<summary><strong>Will vissimac touch my system directories or overwrite existing work?</strong></summary>

No. Runtime files and installer caches live inside a dedicated user Application Support folder—never `/usr/local` or `~/.wine`—and environment repairs automatically back up the previous prefix while preserving your projects directory. Still, always keep backups of `.inpx` projects since Finder opens save in place.
</details>

<details>
<summary><strong>How do I switch between English and Chinese?</strong></summary>

VissiMac automatically follows your macOS primary language for the launcher UI, setup prompts, and initial Vissim language (`ENG` / `CHI`). You can override it at launch with `VISSIMAC_LANG=en_US` or `VISSIMAC_LANG=zh_CN`, and change Vissim's internal language anytime inside its preferences.
</details>

<details>
<summary><strong>Does it work on Intel Macs or older Vissim releases?</strong></summary>

No. **vissimac** targets **Apple Silicon Macs** and **PTV Vissim 2025 SP16 Student** specifically.
</details>

---

## Acknowledgments, License & Legal Notice

### Acknowledgments

Built on the work of [Wine](https://www.winehq.org/), [DXMT](https://github.com/3Shain/dxmt), [innoextract (LordAro fork)](https://github.com/LordAro/innoextract), [Boost](https://www.boost.org/), [python-build-standalone](https://github.com/astral-sh/python-build-standalone), and [7-Zip](https://github.com/ip7z/7zip). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [licenses/NOTICE.txt](licenses/NOTICE.txt) for details.

### License & Disclaimer

- **Original compatibility code** in this repository is licensed under [GNU LGPL-2.1-or-later](LICENSE). Wine patches retain upstream Wine copyrights and LGPL terms. No project license extends to third-party proprietary software, trademarks, artwork, or translations.
- **Unofficial project**: `vissimac` is an independent student project with no affiliation, sponsorship, or endorsement from **PTV Planung Transport Verkehr GmbH**, **Wibu-Systems AG**, **Microsoft**, or **Apple**. Third-party names are used solely to identify compatibility targets.
- **Copyright note**: [Personal study under Article 24(1)(i) of China’s Copyright Law](http://www.npc.gov.cn/npc/c2/c30834/202011/t20201119_308796.html) allows personal study or research of published works under statutory conditions, but **does not automatically authorize online redistribution of third-party software or translations**. Never commit or share activated prefixes, license containers, or coursework.
