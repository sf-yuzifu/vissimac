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

The default build compiles `Community.swift`, renders the icon from the repository illustration, copies four shell scripts and the license, and signs locally. `build/PTV Vissim 2025.dmg` contains an installer for the experimental Wine/OpenGL path. Building requires no installed wrapper, Windows prefix or PTV files. Running the installer still needs the dependencies and authorization described in the README. Do not overwrite an existing same-named Metal installation. The app refuses to overwrite an existing build; move previous outputs aside first.

`python3 tools/smoke.py --expect-missing` checks a Mac without CodeMeter. Omit the flag on a machine with a verified service. It mounts the DMG, copies the application into a temporary directory, detaches, checks bundle contents and signature and invokes `--preflight`. This exits before GUI prompts, downloads or activation. CI uses a fresh Apple Silicon runner for this check. It does not exercise Gatekeeper, Rosetta installation, admin approval, PTV setup, Student booking or rendering.

## Local Metal front end

Only `python3 tools/build.py --source '/path/to/PTV Vissim 2025.app'` requires an authorized **0.3.2 Mac wrapper**. The tool verifies the bundle and pinned runtime archive, reuses local helpers, icon, DLLs and language deltas, compiles the Swift front end and delta reader, and ad-hoc signs `build/PTV Vissim 2025.app`. It refuses to overwrite an existing output. It never reads a user's installed prefix. This build uses the same data directory as 0.3.2, so close other instances before testing and back up work.

With `ds_store` and `mac_alias` installed in a local Python environment and `SetFile` available, `python3 tools/dmg.py` creates a private test image. Keep the entire `build/` directory out of releases. `make app` does not rebuild Wine, Microsoft or Wibu components from source.

## Component development

For a local integration test with authorization to use SP16, install CMake, Boost and zstd on the build Mac via Homebrew. Run `bash scripts/build-extractor.sh`, place the official `Setup_VISSIM_2025.00-16_x64.exe` in `private/` (or run `bash scripts/fetch16.sh "$PWD/private"`), then run `python3 -B tools/verify_sp16.py`. Allow about 5 GB of free space. This checks the installer hash, extracts fresh files to a temporary directory, checks the program and Student attachment, regenerates four Chinese files and compares all four hashes. It never imports a license or starts Vissim. The extractor targets the build host and is not bundled in the app. Check dependency licenses and deployment targets before distributing any binaries.

* `compatibility/wine/`: seven patches targeting Wine's `wine-11.0` source (`git apply --check` first). `host.py --help` documents relinking inputs. It expects an already patched x86-64 macOS build tree with loader and driver objects. Rebuilding the driver changes the SHA-256 checked by `scripts/run-wine.sh`; review the new artifact before updating that value.
* `compatibility/metal/`: the Wine client surface bridge and the Direct3D staging texture adapter. The adapter loads DXMT under `dxmt11.dll`; GPU depth attachments are left intact. The community OpenGL route does not use them.
* `compatibility/winforms/LiteStart.cs`: .NET Framework 4.8 start page and display recovery. The local packaging path still uses the existing compiled DLL.
* `python3 -B localization/localize.py /path/to/Vissim2025 /path/to/new-output` generates resources from original SP16 `Exe` files. Inputs are verified; already patched dictionaries are unsuitable. Generated dictionaries contain vendor text. Do not publish them.

## Before a public binary release

Resolve redistribution rights for every bundled dependency, prepare matching source and notices, and replace local-only inputs with reproducible builds or authorized vendor downloads. Test a fresh Mac without a prior wrapper or license import, validate genuine Student booking, save/reopen and simulation, then verify Developer ID signing and notarization.
