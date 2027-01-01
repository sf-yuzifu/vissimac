# Open-source component rebuild and review

Private review only. Neither archive is a public release. `source-candidate.tar`
is a source-only selection of compatibility components for manual review. It
has no Git history, vendor installer, translation assets, application branding
or downloaded archives. It cannot install Vissim. `sources.tar` also includes
pinned upstream source inputs, packaging reference scripts and NVAPI headers.
It is not the complete private application checkout. Do not publish a binary
until the exact corresponding source, notices and all affected rights are verified.

## Review procedure

Use the project root or the unpacked source-only selection. Python 3.9+:

```
python3 -B tools/oss_sources.py --candidate
python3 -B tools/oss_sources.py --fetch
python3 -B tools/oss_sources.py
```

The last command is offline. Only the full project and full review bundle
include the packaging references `tools/build.py` and `tools/audit_app.py`.
Running from the source-only selection omits these references, so the full
archive hash differs. The `--candidate` command itself works offline.
Full review output lives under `private/oss-review/`. Verify the detached
hashes against trusted records before extracting into a new empty directory.
No binary installer or Wine prefix is needed for the following rebuild.
Both scripts expect Apple Silicon macOS, a case-insensitive volume, Xcode
command line tools, Rosetta, Homebrew bison, llvm, lld, freetype, cmake and
the normal system SDK. The source review tar stores the upstream archives at
the paths consumed by the scripts. From its extracted root run:

```
bash scripts/build-extractor.sh
bash scripts/build-wine-core.sh
```

The scripts validate upstream archives, compile static Boost and innoextract,
apply eight ordered Wine patches with dated change notices, compile the Metal
bridge and link the depth adapter. Use fresh trees for every release build.
Compare the results under `private/build-x64` and `private/innoextract` with
the binaries before local signing. SDK, linker and signing differences can
change hashes. `tools/build.py` documents copying, overlay and signing; it
needs the separate private application checkout to build a full installer.
For replacement tests rebuild with the modified sources in a separate tree,
replace the relevant modules in a disposable App copy, re-sign the changed
Mach-O files and then the copy (`codesign --force --sign -`), verify with
`codesign --verify --deep --strict` and test under a separate authorized user.
Do not disable macOS security or replace the installed application.

## DXMT reference inputs

`sources.json` records version, declared license, cache path, URL and SHA-256
of each original source input. Extract `private/oss-cache/dxmt.tar.gz` and
place the contents of `directx.tar.gz` (strip its top directory) under
`include/native/directx` and the included 13 `external/nvapi/*.h` files under
the same relative path in DXMT. Omit the NVIDIA import libraries. The
original NVAPI archive hash identifies the input, not the filtered headers.
See DXMT `.github/workflows/ci.yml`, especially `setup-llvm-darwin` and
`build-gcc-release-x86_64-windows-cross`. `llvm.tar.gz` is LLVM 15.0.7;
`dxmt-wine.tar.gz` is the Wine v8.16-3shain SDK source reference, distinct
from the Wine 11 app runtime. Use the upstream build settings and check the
GCC/MinGW versions and SDK contents against the exact release job. Keep
the upstream license texts. No upstream workflow is executed by this tool.

Open items: verify DXMT binary provenance and independent rebuild, compiler
runtime notices, historical NLS sources, remaining transitive terms and actual
replacement behavior. Raw upstream archives can include their own fixtures
and binary assets. They are restricted to the internal review archive. The
separate project distribution review covers vendor and user permissions.
