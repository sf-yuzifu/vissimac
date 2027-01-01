# Licensing and distribution

Original compatibility code in this repository is available under LGPL-2.1-or-later (see `LICENSE`). Wine patches retain Wine contributors’ copyrights and LGPL terms. The independently generated interchange illustration is provided under the same terms. Product names identify the software supported; no affiliation or endorsement is implied.

* [Wine 11.0](https://github.com/wine-mirror/wine/tree/wine-11.0): apply the patches against this tag. Keep upstream notices when redistributing modified Wine, and make corresponding source and build instructions available under the applicable LGPL terms.
* The integrated assistant fetches [Gcenx Wine builds](https://github.com/Gcenx/macOS_Wine_builds), [Astral standalone Python](https://github.com/astral-sh/python-build-standalone) and [7-Zip](https://github.com/ip7z/7zip) directly from upstream releases. Their bundled libraries and notices remain subject to the respective upstream terms. Keep the downloaded archives and extracted tools out of release artifacts.
* [DXMT 0.81](https://github.com/3Shain/dxmt/tree/v0.81): the private integrated build includes selected x86_64 libraries from the pinned upstream release. See `licenses/DXMT.txt` and `LICENSE`. Keep the corresponding source, dependency notices and build instructions available for any redistribution. The bridge and depth adapter are separate source files.
* [innoextract](https://github.com/dscharrer/innoextract) and its dependencies have their own terms. A local rebuild preserves notices from the supplied application.
* PTV software, manuals, original dictionaries, icons, Microsoft components, Wibu software, activation data and prepared Wine prefixes are **not** licensed by this repository. Obtain authorized copies from the vendors. The local build is for personal testing. Do not publish its artifacts without reviewing all redistribution rights and source obligations.

PTV and Wibu decide license eligibility. Never commit assignments, registry exports, diagnostic logs, machine identifiers, or license containers.
