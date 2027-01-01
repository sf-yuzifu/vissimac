#!/bin/bash
# SP03 takes a user-selected installer; SP16 downloads the official setup into a private cache.
set -euo pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
res=$(cd "$(dirname "$0")" && pwd)
target=$1
setup=$2
work=$3
check() { [ "$(/usr/bin/shasum -a 256 < "$1" | awk '{print $1}')" = "$2" ]; }
[ ! -e "$target" ] && [ ! -L "$target" ] || exit 22
mkdir -p "$(dirname "$target")"
version=sp03
if [ -f "$res/fetch16.sh" ]; then
    version=sp16
    cache="$(dirname "$target")/SP16-download"
    mkdir -p "$cache"
    if [ -z "$setup" ]; then
        /bin/bash "$res/fetch16.sh" "$cache"
        setup="$cache/Setup_VISSIM_2025.00-16_x64.exe"
    fi
    check "$setup" f6db6d560ebb3b9f63421ace205de392eade1ff1050f6f19477c2c7ca41c6d68 || exit 21
else
    check "$setup" 16e969bb984c84a5e3eb56aa102521b774974039957674d3249a0497ca791d2a || exit 21
fi
stage=$(mktemp -d "${target}.install.XXXXXXXX")
export WINEPREFIX="$stage/prefix" WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=0 WINEDLLOVERRIDES='winemenubuilder.exe=d'
cleanup() {
    if [ -d "$stage" ]; then
        if [ -x "$stage/wine-install/bin/wineserver" ]; then "$stage/wine-install/bin/wineserver" -k || true; fi
        rm -rf "$stage"
    fi
}
trap cleanup EXIT
cd "$stage"
check "$res/runtime.tar.gz" "$(cat "$res/runtime.sha256")" || exit 23
tar -xzf "$res/runtime.tar.gz" || exit 23
account=$(id -un)
[[ $account =~ ^[a-zA-Z0-9_.-]+$ && "$account" != . && "$account" != .. ]] || exit 24
mkdir -p logs app prefix/dosdevices prefix/drive_c/windows/temp prefix/drive_c/ProgramData/CodeMeter \
    prefix/drive_c/users/Public/Documents "prefix/drive_c/users/$account"/{AppData/Local/Temp,AppData/Roaming,Documents,Desktop,Downloads}
ln -s ../drive_c prefix/dosdevices/c:
ln -s / prefix/dosdevices/z:
mkdir -p "$work"
ln -s "$work" prefix/dosdevices/h:
ln -s "$work" work
guid=$(uuidgen)
sed -i '' -e "s/__NEW_USER__/$account/g" -e "s/__NEW_MACHINE__/$guid/g" prefix/*.reg
printf '%s\r\n' "$(stat -f %m wine-install/share/wine/wine.inf)" > prefix/.update-timestamp
if [ "$version" = sp16 ]; then
    "$res/../Helpers/innoextract" -s -I 'code$GetAppDir$' -d extracted "$setup" > logs/unpack.log 2>&1 || { tail -8 logs/unpack.log; exit 25; }
else
# Z: is Wine's macOS filesystem mapping. Quote the entire path, including Unicode and spaces.
wine="$stage/wine-install/bin/wine"
"$wine" "$stage/inno/innoextract.exe" -s -I 'code$GetAppDir$' -d extracted "Z:${setup//\//\\}" > logs/unpack.log 2>&1 || { tail -8 logs/unpack.log; exit 25; }
# The .NET optimization services may remain resident after innoextract exits.
# Stop only this temporary install prefix before renaming its directory.
"$stage/wine-install/bin/wineserver" -k || true
"$stage/wine-install/bin/wineserver" -w
# Wine records the staging directory for Marlett and Symbol during extraction.
suffix=${stage##*.install.}
sed -i '' "s/\\.install\\.$suffix//g" prefix/system.reg prefix/user.reg
fi
mv 'extracted/code$GetAppDir$' app/Vissim2025
cd app/Vissim2025/Exe
if [ "$version" = sp16 ]; then
    check VISSIM250.exe 987d6b51260a3dc8d6191b3087db0770b351dcc659119231f63bcd72466703a8 || exit 25
else
    check VISSIM250.exe 993566ebd70b4f33d87a2d54f33ffd713dead5e59118e83c5280ce5338606a66 || exit 25
fi
license=(VissimStudent.*)
[ "${#license[@]}" -eq 1 ] && [ -s "${license[0]}" ] || exit 25
# Restore Student install mode; the actual license is supplied and checked by PTV/CodeMeter.
touch uniinstallation.bin
sed -i '' 's/zoom2D="nan(ind)"/zoom2D="1"/g' defaults.layx
sed -i '' '/<managedLanes writeFile="false"\/>/d' defaults.inpx
check defaults.layx f0499c172aadd33cc528056d7efbceb301c12f6f1d5b68d433549a2c4312533b || exit 26
if [ "$version" = sp16 ]; then
    check defaults.inpx 1f3cb090ebd66e351a222394fce5e17b94cee003160b94951b5b9d9f03b5f9d4 || exit 26
else
    check defaults.inpx 069d024f4c0927dbf7d43a1b544248385377eac07f833ce973778ca7eb094271 || exit 26
fi
cd "$stage"
rm -rf extracted
cp wine-install/lib/wine/x86_64-windows/{dxmt11,winemetal,dxgi,d3d11,d3d10core}.dll prefix/drive_c/windows/system32/
cd "$stage/app/Vissim2025"
check Exe/lfzaban2.dll 73747a819b8941c79744c23ba976feb0e82954de420ed38df65c922ee6c313f4 || exit 26
"$res/../Helpers/Apply" Exe/lfzaban2.dll "$res/lfzaban2.dll.delta" || exit 26
check Exe/lfzaban2.dll 5970c3abb4e3373168b7cdfe31033ec9c2f3e03afc8571826f3ed0a34d60d066 || exit 26
check Exe/lfzaban3.dll 3174699758b7f13646c3db94974396155125e7d2fdffd6d88449c86d559e2867 || exit 26
"$res/../Helpers/Apply" Exe/lfzaban3.dll "$res/lfzaban3.dll.delta" || exit 26
check Exe/lfzaban3.dll b2745709178d210c673d7689089f6e0606b5e5fd1ebed3274e568f1b768d839d || exit 26
check Exe/vissig_literals.txt 7edff9b1c50a5ae4e75ce2c151f3f49f831301c3552ccd1fb52af4ab545bbb60 || exit 26
"$res/../Helpers/Apply" Exe/vissig_literals.txt "$res/vissig_literals.txt.delta" || exit 26
check Exe/vissig_literals.txt 4a74d7ac1942792a1cb2a618a0945f86643d70f84959228041550a954325fb81 || exit 26
check Exe/KeyPlus.txt 9e433ff7bc6184d6c3adf29009e14e8df07e9b6911d3ba5fbf3fea0d92901002 || exit 26
"$res/../Helpers/Apply" Exe/KeyPlus.txt "$res/KeyPlus.txt.delta" || exit 26
check Exe/KeyPlus.txt 3a6df4ce0afa420f1b4d7ec727e25ad9e75a20841c958b1dd9567fe3955f03df || exit 26
rm -f 'Doc/Fra/Vissim 2025 - Guide d’installation.pdf'
rm -f 'Doc/Fra/VAP - Manuel.pdf'
rm -f 'Doc/Fra/VisVAP - Manuel.pdf'
rm -f Doc/Fra/CodeMeter_AdminManual_en.pdf
rm -f Doc/Fra/ReleaseNotes_Vissim_ENG.pdf
rm -f 'Doc/Fra/Vissim 2025 - What'"'"'s new.pdf'
rm -f Doc/Fra/aixzellent_EmissionModel.pdf
rm -f 'Doc/Fra/Vissim 2025 - Manual.pdf'
rm -f 'Doc/Fra/Vissim 2020 - Manuel.pdf'
rm -f Doc/Fra/attribute.xlsx
rm -f 'Doc/Fra/Vissim 2025 - COM Intro.pdf'
rm -f 'Doc/Deu/VAP - Handbuch.pdf'
rm -f 'Doc/Deu/Vissim 2025 - Installationsanleitung.pdf'
rm -f Doc/Deu/LISA+_OMTC.pdf
rm -f Doc/Deu/aixzellent_Emissionsmodell.pdf
rm -f 'Doc/Deu/Vissim 2025 - Was ist neu.pdf'
rm -f Doc/Deu/ReleaseNotes_Vissim_DEU.pdf
rm -f Doc/Deu/CodeMeter_AdminManual_de.pdf
rm -f 'Doc/Deu/Vissim 2025 - Handbuch.pdf'
rm -f Doc/Deu/attribute.xlsx
rm -f 'Doc/Deu/Vissim 2025 - COM Intro.pdf'
rm -f 'Doc/Deu/VisVAP - Handbuch.pdf'
rm -f 'Doc/Other/Vissim - Manual - RUS.pdf'
rm -f 'Doc/Other/Vissim - Manual - ITA.PDF'
rm -f 'Doc/Other/Vissim - Manual - POL.PDF'
rm -f 'Doc/Other/Vissim - Manual - JAP.pdf'
rm -f Exe/fr-FR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/de-DE/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/pl-PL/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/es-ES/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/ru-RU/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/ja-JP/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/pt-BR/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/pt-BR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/it-IT/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/tr-TR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f Exe/pl/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/ja/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/it/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/cs/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/ru/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/de/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/ko/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/fr/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/es/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/tr/Microsoft.VisualStudio.TestPlatform.TestFramework.resources.dll
rm -f Exe/UserMessageDe.ini
rm -f Exe/UserMessageEs.ini
rm -f Exe/UserMessageJa.ini
rm -f Exe/UserMessageRu.ini
rm -f IFC2INPX/fr-FR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/de-DE/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/pl-PL/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/es-ES/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/ru-RU/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/ja-JP/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/pt-BR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/it-IT/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/tr-TR/PTVGroup.Vision.CommonDialogs.Data.resources.dll
rm -f IFC2INPX/de/PtvIfcConverter.resources.dll
rm -f IFC2INPX/de/IFC2INPX_GUI.resources.dll
rm -f IFC2INPX/UserMessageDe.ini
rm -f IFC2INPX/UserMessageEs.ini
rm -f IFC2INPX/UserMessageJa.ini
rm -f IFC2INPX/UserMessageRu.ini
rm -f Data/StartPage/index_deu.html
check Exe/VISSIM250.exe.config 4598562ad0b56b3733b1a9693f22f43dc1943ce7f37ab7876b90bb7663cd8d1c || exit 26
"$res/../Helpers/Apply" Exe/VISSIM250.exe.config "$res/VISSIM250.exe.config.delta" || exit 26
check Exe/VISSIM250.exe.config d37799158067f2b84ff237d3c0741e4a7c4501be95d40bbfb0c2b999dfece85b || exit 26
cp "$res/d3d11.dll" Exe/d3d11.dll
cp "$res/LiteStart.dll" Exe/LiteStart.dll
cd "$stage"
touch ".$version-ready"
[ ! -e "$target" ] || exit 22
mv "$stage" "$target"
if [ "$version" = sp16 ] && [ "$setup" = "$cache/Setup_VISSIM_2025.00-16_x64.exe" ]; then rm -f "$setup"; fi
