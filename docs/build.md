# Maintainer notes

`make check` runs offline tests with Python 3.9+, Git and Xcode Command Line Tools. `make art` renders the 1×/2× TIFFs. `./Start.command --check` checks an existing wrapper if present; `bash scripts/first-run.sh --check` probes the separate community prerequisites without installing or importing anything. Code 42 means signature verification failed. Stop and investigate.

## Standalone installer (default)

On Apple Silicon with macOS 14+, Python 3.9+ and Xcode Command Line Tools, start with an empty `build/` and run:

```sh
make app
python3 -m venv private/packaging-env
source private/packaging-env/bin/activate
python3 -m pip install ds_store==1.3.1 mac_alias==2.2.2
make dmg
```

The default build compiles `Community.swift`, renders the icon with `packaging/AppIcon.swift`, copies five shell scripts and the license, and signs locally. `build/PTV Vissim 2025.dmg` contains an installer for the experimental Wine/OpenGL path. Building requires no installed wrapper, Windows prefix or PTV files. Running the installer still needs the dependencies and authorization described in the README. Do not overwrite an existing same-named Metal installation. The app refuses to overwrite an existing build; move previous outputs aside first. See the [distribution review](../DISTRIBUTION.md) before sharing any artifacts.

`python3 tools/smoke.py --expect-missing` checks a Mac without CodeMeter. Omit the flag on a machine with a verified service. It mounts the DMG, copies the application into a temporary directory, detaches, checks bundle contents and signature and invokes `--preflight`. This exits before GUI prompts, downloads or activation. CI uses a fresh Apple Silicon runner for this check. It does not exercise Gatekeeper, Rosetta installation, admin approval, PTV setup, Student booking or rendering.

## Local Metal front end

Only `python3 tools/build.py --source '/path/to/PTV Vissim 2025.app'` requires an authorized **0.3.2 Mac wrapper**. The tool verifies the bundle and pinned runtime archive, reuses local helpers, icon, DLLs and language deltas, compiles the Swift front end and delta reader, and ad-hoc signs `build/PTV Vissim 2025.app`. It refuses to overwrite an existing output. It never reads a user's installed prefix. This build uses the same data directory as 0.3.2, so close other instances before testing and back up work.

With `ds_store` and `mac_alias` installed in a local Python environment and `SetFile` available, `python3 tools/dmg.py` creates a private test image. Keep the entire `build/` directory out of releases. `make app` does not rebuild Wine, Microsoft or Wibu components from source.

## Integrated GUI build (private testing)

The integrated app targets macOS 15.0 on Apple Silicon. Maintainers need Xcode Command Line Tools, CMake, bison, LLVM, LLD and FreeType headers. The extractor build downloads and verifies Boost 1.93.0 and compiles its required static libraries. After changing the deployment target or compiler flags, move the old `private/build-x64` directory aside before rebuilding. Both the build and copied-image smoke test run `tools/audit_app.py` with developer tools. See [installation audit](install-audit.md).

Use `make integrated` instead of `make app` in a fresh build directory, then `make dmg` and `python3 tools/smoke.py` in the packaging environment above. This target builds the extractor and Wine components described below and packages their required files, including dereferenced Wine NLS data. It uses the same app name as the previous builds. Keep it in a separate folder.

From Build 13, the repository and the default integrated package omit `localization/` (ignored by `.gitignore`). Fresh installs keep the vendor's original language files. An existing installation keeps its current files. For authorized local testing with all four optional inputs placed in `localization/`, use `python3 -B tools/build.py --integrated --local-translations` after building the native components, with an empty output path. Both configurations share the same runtime location; test fresh installations under an isolated account. Neither configuration has distribution clearance.

At runtime `scripts/portable.sh` restricts PATH to macOS system directories. The assistant downloads Wine Stable 11.0_1, standalone CPython 3.12.16 and 7-Zip 26.07 into `~/Library/Application Support/Vissim Mac Community/Integrated/download`, checks SHA-256 and stages the tools in `tools-11.0-1`. It installs .NET 4.8 and both architectures of VC++ 2010, 2013 and 2022 in the private prefix. Homebrew and Winetricks are unnecessary on the target Mac. Building from source still requires development tools. Allow 12 GB for setup. Verified cached downloads can be reused after interruption.

Rosetta and native macOS CodeMeter require user approval when missing. License import is a separate consent step. Finder Open With and the launcher executable accept a single existing `.inpx`. The app maps `~/PTV Vissim 2025 作业` to H: and uses the existing Z: root mapping for other local documents. Edits save in place. Test with a copy and its companion files. Finder registration is alternate, preserving existing defaults. The image has no Developer ID signature or notarization. Do not distribute the local image.

### Metal acceptance

`make integrated` builds the Wine 11 macOS driver with the child surface bridge and compiles the D24S8 staging adapter using LLVM and LLD. Packaging verifies the SHA-256 of the upstream DXMT 0.81 archive before extracting selected x86_64 files into `engine/metal`. This directory precedes the private Wine libraries only for the graphics launch. Each integrated launch selects DirectX 11 in its own prefix. The basic installer remains on OpenGL.

Verify the copied app with `tools/smoke.py`. In the licensed Student session check for `D3D_FEATURE_LEVEL_11_0`, `D24S8 readback via R24G8_TYPELESS` with `status=00000000`, and `metal_view=` in the launch log. Switch the editor to 3D, compare moving vehicles in two frames, verify `SIMEND` and the vehicle records, then return to 2D. Use the same inputs and seed to compare the `$VEHICLE:` section with a baseline. Driver loading alone does not establish rendering or simulation correctness.

### PingFang typography

The integrated build needs FreeType headers on the build Mac (`brew install freetype`). At runtime the patched win32u loads the x86_64 FreeType library from the private Wine package. The target Mac supplies PingFang SC. `ChineseFonts.cs` sets 9 pt menus, messages, icons and status text and a 10 pt caption, enables grayscale smoothing and uses font linking for Latin controls. Pixel rounding can change the reported size slightly. Vissim controls with explicit fonts retain their own sizes.

The launcher samples the screen under the pointer at startup. The 1× profile uses 120 DPI and Medium; the 2× profile uses Wine Retina mode, 192 DPI and Regular. Both request Semibold for bold UI text. Relaunch after changing displays. `VISSIM_SCREEN_INDEX=0` selects the primary screen for diagnostics. An existing integrated prefix updates on the next launch without downloading setup again.

### First-run acceptance

On a clean Apple Silicon machine, copy the integrated app from the image, eject it and start it under a standard account. Use a separate test account with no `Integrated` directory or cached setup. Keep existing licenses intact. Verify cancellation before each system change and confirm that no prefix is created. Test both the network path and a verified SP16 setup in Downloads. The integrated installer checks for 12 GiB free before preparing its private runtime. The PTV progress bar counts completed ranges, including reused ranges. It can pause during slow requests and while the final digest is calculated. A bad final digest discards the cached ranges.

After a network error, choose **重试** to restart the assistant and reuse complete downloads. **显示日志** selects the log in Finder. Redact local paths and license details before sharing. `.install.lock` may remain on disk: its existence does not indicate an active task. The OS releases the lock when its last holder exits. Never delete this file to force concurrent installs. Prior builds used a `running` directory; close those builds first.

Record the Student window title, loaded library paths, a saved/reopened edit and an FZP from a completed run. Reopen the app without network access to check reuse. CI simulates cancellation and malformed caches; these checks do not establish a successful first installation on real hardware.

### Verify an edit and simulation

Use disposable copies in a new directory. Save a baseline before editing. Rename a link in Quick View, save, quit, relaunch and inspect the field again. On a copy of the saved file enable Vehicle Record file output with SIMSEC, NO, LANE\\LINK\\NO and POS, then run to the configured end. Use a newly generated FZP from that run:

```sh
python3 tools/check_run.py before.inpx saved.inpx run_001.fzp 7 'New link name'
```

The checker compares link and input IDs, checks the rename, and counts vehicles moving more than one metre on a single link. It expects traffic through the last simulation step. It cannot verify file provenance or the reopened GUI. Keep local test networks and outputs outside Git.

## Component development

### Isolated Student startup test (maintainers only)

This separate OpenGL experiment uses Wine Stable 11.0 libraries, Rosetta, native CodeMeter with an existing Student entitlement, Xcode Command Line Tools, Homebrew bison/llvm/lld, 7z, Winetricks and the extractor below. Use a fresh checkout without spaces in the build path. Keep `private/` local. The default DMG does not deploy this source-built Wine core. Stock Wine 11 exited before opening the editor in the isolated SP16 test.

After reviewing and accepting the applicable vendor terms, put the official SP16 setup and Microsoft's [original .NET 4.0 installer](https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/dotNetFx40_Full_x86_x64.exe) in `private/`. Only the two CLR loaders are extracted from 4.0. The .NET 4.8 script downloads and silently installs the runtime. Use a new `private/direct48` directory and run from the repository root:

```sh
bash scripts/build-extractor.sh
bash scripts/build-wine-core.sh
(
  set -eu
  mkdir private/direct48
  export HOME="$PWD/private/direct48" WINEPREFIX="$PWD/private/direct48/prefix"
  export WINE='/Applications/Wine Stable.app/Contents/Resources/wine/bin/wine'
  export WINESERVER="${WINE%/*}/wineserver" PATH="${WINE%/*}:$PATH"
  export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 WINEDLLOVERRIDES='winemenubuilder.exe=d'
  bash scripts/dotnet48.sh "$HOME/download"
  winetricks vcrun2010 vcrun2013 vcrun2022 win10
  "$WINESERVER" -w
  export WINEDLLPATH="${WINE%/bin/wine}/lib/wine"
  private/build-x64/loader/wine cmd /c ver
  private/build-x64/server/wineserver -w
)
python3 -B tools/prepare_lab.py
python3 -B tools/prepare_lab.py --launch
```

Preparation writes to the lab prefix, including the official SP16 Wibu client, optional local language files when `localization/` is present, and a locally compiled LiteStart. It never imports a license. Close the test instance before preparing it again. Test only with disposable files. The development path has no coursework drive setup, Metal deployment, or release signing.

For a local integration test with authorization to use SP16, run `bash scripts/build-extractor.sh`, place the official `Setup_VISSIM_2025.00-16_x64.exe` in `private/` (or run `bash scripts/fetch16.sh "$PWD/private"`), then run `python3 -B tools/verify_sp16.py`. Allow about 5 GB of free space. This checks the installer hash, extracts fresh files to a temporary directory, checks the program and Student attachment, and—when optional local `localization/` inputs are present—also regenerates four Chinese files and compares all four hashes. It never imports a license or starts Vissim. Only the integrated app bundles the extractor. Check dependency licenses and deployment targets before distributing any binaries.

* `compatibility/wine/`: nine patches targeting Wine's `wine-11.0` source. The integrated build applies eight, excluding `opengl32-nvx-gpumemory`. Use `scripts/build-wine-core.sh` for patch order and checks; the menu key patch follows the Dock patch. `host.py --help` documents relinking inputs. It expects an already patched x86-64 macOS build tree with loader and driver objects. Rebuilding the driver changes the SHA-256 checked by `scripts/run-wine.sh`; review the new artifact before updating that value.
* `compatibility/metal/`: the Wine client surface bridge and the Direct3D staging texture adapter. The adapter loads DXMT under `dxmt11.dll`; GPU depth attachments are left intact. The community OpenGL route does not use them.
* `compatibility/winforms/LiteStart.cs`: .NET Framework 4.8 start page and display recovery. The local packaging path still uses the existing compiled DLL.
* Optional local-only `localization/localize.py` (not included in this repository): if you maintain authorized local inputs under the ignored `localization/` directory, generated dictionaries contain vendor text. Do not publish them.

## Before a public binary release

Resolve redistribution rights for every bundled dependency, prepare matching source and notices, and replace local-only inputs with reproducible builds or authorized vendor downloads. Test a fresh Mac without a prior wrapper or license import, validate genuine Student booking, save/reopen and simulation, then verify Developer ID signing and notarization.
