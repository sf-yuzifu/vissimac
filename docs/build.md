# Maintainer notes

`make check` runs offline tests with Python 3.9+, Git and Xcode Command Line Tools. `make art` renders the 1×/2× TIFFs. `./Start.command --check` checks an existing wrapper if present; `bash scripts/first-run.sh --check` probes the separate community prerequisites without installing or importing anything. Code 42 means signature verification failed. Stop and investigate.

## Local Metal front end

`make app` requires an existing authorized **0.3.2 Mac wrapper** at `/Applications/PTV Vissim 2025.app`. To choose another location, run `python3 tools/build.py --source '/path/to/PTV Vissim 2025.app'`. The tool verifies the bundle and pinned runtime archive, reuses local helpers, icon, DLLs and language deltas, compiles the Swift front end and delta reader, and ad-hoc signs `build/PTV Vissim 2025.app`. It refuses to overwrite an existing output. It never reads a user's installed prefix. A local build uses the same data directory as 0.3.2, so close other instances before testing and back up work.

With `ds_store` and `mac_alias` installed in a local Python environment and `SetFile` available, `python3 tools/dmg.py` creates a private test image. Keep the entire `build/` directory out of releases. `make app` does not rebuild Wine, Microsoft or Wibu components from source.

## Component development

* `compatibility/wine/`: seven patches targeting Wine's `wine-11.0` source (`git apply --check` first). `host.py --help` documents relinking inputs. It expects an already patched x86-64 macOS build tree with loader and driver objects. Rebuilding the driver changes the SHA-256 checked by `scripts/run-wine.sh`; review the new artifact before updating that value.
* `compatibility/metal/`: the Wine client surface bridge and the Direct3D staging texture adapter. The adapter loads DXMT under `dxmt11.dll`; GPU depth attachments are left intact. The community OpenGL route does not use them.
* `compatibility/winforms/LiteStart.cs`: .NET Framework 4.8 start page and display recovery. The local packaging path still uses the existing compiled DLL.
* `python3 -B localization/localize.py /path/to/Vissim2025 /path/to/new-output` generates resources from original SP16 `Exe` files. Inputs are verified; already patched dictionaries are unsuitable. Generated dictionaries contain vendor text. Do not publish them.

## Before a public binary release

Resolve redistribution rights for every bundled dependency, prepare matching source and notices, and replace local-only inputs with reproducible builds or authorized vendor downloads. Test a fresh Mac without a prior wrapper or license import, validate genuine Student booking, save/reopen and simulation, then verify Developer ID signing and notarization. CI performs source checks only.
