#!/bin/bash
# Independent, experimental route for Macs without the packaged Metal edition.
set -euo pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
if [ -z "${VISSIMAC_LANG:-}" ]; then
    _pref=$(defaults read -g AppleLanguages 2>/dev/null | awk -F'"' '/"/{print $2; exit}' || true)
    case "${_pref:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}}" in
        zh*|ZH*) VISSIMAC_LANG=zh_CN ;;
        *) VISSIMAC_LANG=en_US ;;
    esac
fi
export VISSIMAC_LANG
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
tr_msg() {
    if [[ ${VISSIMAC_LANG:-en_US} == zh* || ${VISSIMAC_LANG:-en_US} == ZH* ]]; then
        printf '%s' "$1"
    else
        printf '%s' "$2"
    fi
}
scripts=$(cd "$(dirname "$0")" && pwd)
base="$HOME/Library/Application Support/Vissim Mac Community"
if [ -d "$scripts/engine" ]; then
    base="$base/Integrated"
    source "$scripts/portable.sh"
    portable_paths
else
    export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
fi
export WINEPREFIX="$base/prefix" WINEDEBUG=-all WINEDLLOVERRIDES='winemenubuilder.exe=d'
wine='/Applications/Wine Stable.app/Contents/Resources/wine/bin/wine'
setup=Setup_VISSIM_2025.00-16_x64.exe
expected=f6db6d560ebb3b9f63421ace205de392eade1ff1050f6f19477c2c7ca41c6d68
exe_hash=987d6b51260a3dc8d6191b3087db0770b351dcc659119231f63bcd72466703a8
if [ "${1:-}" = --preflight ]; then
    exec /bin/bash "$scripts/native.sh" "$HOME" check
fi
if [ "${1:-}" = --check ]; then
    if [ -d "$scripts/engine" ]; then
        test -x "$python" && test -x "$WINE" && test -x "$VISSIM_7ZIP" || exit 23
        exec /bin/bash "$scripts/native.sh" "$HOME" check
    fi
    test -x "$wine" && command -v winetricks && arch -x86_64 /usr/bin/true || exit 1
    exec /bin/bash "$scripts/native.sh" "$HOME" check
fi
ask() {
    local reply cancel_btn
    cancel_btn=$(tr_msg '取消' 'Cancel')
    reply=$(osascript - "$1" "$2" "$cancel_btn" <<'APPLESCRIPT'
on run argv
    try
        display dialog (item 1 of argv) with title "VissiMac" buttons {item 3 of argv, item 2 of argv} default button 2 cancel button 1
    on error number -128
        return "cancel"
    end try
end run
APPLESCRIPT
    ) || exit 1
    if [ "$reply" = cancel ]; then exit 0; fi
}
die() { ask "$1" "$(tr_msg '关闭' 'Close')" || :; exit 1; }
[[ $EUID != 0 && $(uname -m) == arm64 ]] || die "$(tr_msg '请使用 Apple 芯片 Mac 的普通账户运行。' 'Please run as a regular user on an Apple Silicon Mac.')"
mode=${1:-start}
if [ -d "$scripts/engine" ]; then
    echo "PHASE:$(tr_msg '正在检查安装目录和系统组件…' 'Checking installation directory and system components…')"
    [[ ! -L $base && ! -L ${base%/*} ]] || exit 22
    mkdir -p "$base"
    for entry in prefix tools-11.0-1 download download/chunks .ready .runtime .install.lock .restore .ui-version .display-dpi; do
        [[ ! -L $base/$entry ]] || exit 22
    done
    [ ! -e "$base/running" ] || exit 75
    exec 9>>"$base/.install.lock"
    /usr/bin/lockf -s -t 0 9 || exit 75
    exe="$WINEPREFIX/drive_c/Program Files/Vissim2025/Exe/Vissim250.exe"
    rollback || exit 32
    if [[ $mode == clean ]]; then check_install || exit 23; clean_downloads; exit 0; fi
    if [[ $mode == diagnose ]]; then
        arch -x86_64 /usr/bin/true || exit 39
        /bin/bash "$scripts/native.sh" "$base" check
        check_tools && check_install || exit 23
        /bin/bash "$scripts/native.sh" "${exe%/*}" community-check
        exit 0
    fi
    if [[ $mode == repair || ! -f $base/.ready ]]; then install_space; fi
fi
if ! arch -x86_64 /usr/bin/true; then
    ask "$(tr_msg \
        '运行 Windows 组件需要 Apple Rosetta。请先阅读 https://www.apple.com/legal/sla/ 中适用的许可条款。点击「同意并安装」将向 Apple 确认你已阅读并同意 Rosetta 许可，并通过系统软件更新安装。' \
        'Apple Rosetta is required to run Windows components. Please review the applicable license terms at https://www.apple.com/legal/sla/. Clicking Agree & Install confirms to Apple that you accept the Rosetta license and installs it via macOS Software Update.')" \
        "$(tr_msg '同意并安装' 'Agree & Install')"
    echo "PHASE:$(tr_msg '正在通过 Apple 软件更新安装 Rosetta…' 'Installing Rosetta via Apple Software Update…')"
    /usr/sbin/softwareupdate --install-rosetta --agree-to-license || die "$(tr_msg 'Rosetta 安装失败，请检查网络及系统更新权限。' 'Rosetta installation failed. Please check your network and macOS Software Update permissions.')"
    arch -x86_64 /usr/bin/true || die "$(tr_msg 'Rosetta 尚未就绪，请重新打开应用。' 'Rosetta is not ready yet. Please reopen VissiMac.')"
fi
test ! -L "$base" && test ! -L "$WINEPREFIX" || die "$(tr_msg '运行目录不能是符号链接。' 'The runtime directory cannot be a symlink.')"
mkdir -p "$base"
if [ ! -d "$scripts/engine" ]; then
    mkdir "$base/running" 2>/dev/null || die "$(tr_msg '已有安装或运行任务。若上次异常退出，请先查看 README。' 'Another setup or simulation session is already running. If the previous run crashed, see the README.')"
    trap 'rmdir "$base/running"' EXIT
fi
if /bin/bash "$scripts/native.sh" "$base" check; then :; else
    rc=$?
    [ "$rc" != 42 ] || die "$(tr_msg 'CodeMeter 官方签名验证失败。请从 Wibu 官网核对并修复安装，不要重置许可。' 'CodeMeter official signature verification failed. Please verify and repair from Wibu’s website without resetting licenses.')"
    [ "$rc" = 40 ] || die "$(tr_msg "CodeMeter 检查失败（${rc}）。请检查本机服务，不要重置许可。" "CodeMeter check failed (${rc}). Please inspect the local service without resetting licenses.")"
    ask "$(tr_msg \
        '需要 macOS CodeMeter。将从 Wibu 下载并验证官方安装器，请按系统提示批准安装。' \
        'macOS CodeMeter is required. VissiMac will download and verify the official Wibu installer; please approve the system installation when prompted.')" \
        "$(tr_msg '下载并安装' 'Download & Install')"
    echo "PHASE:$(tr_msg '正在准备 CodeMeter，请按系统安装器提示操作…' 'Preparing CodeMeter, please follow the system installer…')"
    /bin/bash "$scripts/codemeter.sh" "$base" || die "$(tr_msg '无法校验或打开安装器，请从 Wibu 官网安装 macOS Runtime。' 'Could not verify or open the installer. Please install the macOS Runtime from Wibu’s website.')"
    /bin/bash "$scripts/native.sh" "$base" check || die "$(tr_msg 'CodeMeter 服务尚未就绪，完成安装后请重新打开应用。' 'The CodeMeter service is not ready yet. Finish installation and reopen VissiMac.')"
fi
if [ ! -d "$scripts/engine" ]; then
if [ ! -x "$wine" ] || ! command -v winetricks >/dev/null; then
    if ! command -v brew >/dev/null; then
        ask "$(tr_msg \
            '实验安装需要 Homebrew 管理 Wine 和 Winetricks。请按官网说明安装后重新打开。' \
            'The experimental route requires Homebrew to manage Wine and Winetricks. Please install Homebrew and reopen VissiMac.')" \
            "$(tr_msg '打开 Homebrew 官网' 'Open Homebrew Website')"
        open https://brew.sh/; exit 0
    fi
    ask "$(tr_msg \
        '将使用 Homebrew 安装缺少的 Wine Stable 和 Winetricks。实验路径使用 OpenGL，未通过全新设备验收。' \
        'Missing Wine Stable and Winetricks will be installed via Homebrew. This experimental path uses OpenGL and has not completed clean-Mac validation.')" \
        "$(tr_msg '继续' 'Continue')"
    if [ ! -x "$wine" ]; then brew install --cask wine-stable; fi
    if ! command -v winetricks >/dev/null; then brew install winetricks; fi
fi
test -x "$wine" || die "$(tr_msg '未找到 /Applications/Wine Stable.app。' '/Applications/Wine Stable.app was not found.')"
export WINE="$wine" WINESERVER="${wine%/*}/wineserver"
export PATH="${wine%/*}:$PATH"
fi
if [ -d "$scripts/engine" ]; then
    if [[ $mode == repair || ! -f $base/.ready ]]; then
        ask "$(tr_msg \
            '请确认你有学生版使用资格，并已阅读和同意 PTV、Wibu 和 Microsoft 的适用条款。将下载 Wine、Python、7-Zip、PTV SP16 与微软组件，在应用专用目录静默安装 .NET 和 VC++。请预留 12 GiB。' \
            'Please confirm your Student edition eligibility and that you accept the applicable PTV, Wibu, and Microsoft terms. VissiMac will download Wine, Python, 7-Zip, PTV SP16, and Microsoft runtimes, installing .NET and VC++ silently into a private directory. Allow 12 GiB free space.')" \
            "$(tr_msg '同意并安装' 'Agree & Install')"
        checkpoint
        mkdir -p "$cache"
        if [[ -n ${2:-} ]]; then
            echo "PHASE:$(tr_msg '正在校验所选 SP16 安装包…' 'Verifying selected SP16 installer…')"
            import_setup "$2"
        fi
        if [[ $mode == repair ]]; then
            trap 'rc=$?; trap - EXIT; rollback || exit 32; exit "$rc"' EXIT
            begin_repair
        fi
    elif ! check_install || [[ ! -d $tools ]]; then
        exit 23
    fi
    echo "PHASE:$(tr_msg '正在检查专用运行工具…' 'Checking private runtime tools…')"
    portable_tools
    if [ ! -f "$base/.ready" ]; then
        checkpoint
        if [ ! -f "$cache/$setup" ] && [ -f "$HOME/Downloads/$setup" ]; then
            echo "PHASE:$(tr_msg '正在检查「下载」中的 PTV 安装包…' 'Checking Downloads for PTV installer…')"
            if [ "$(shasum -a 256 < "$HOME/Downloads/$setup" | awk '{print $1}')" = "$expected" ]; then
                import_setup "$HOME/Downloads/$setup"
            fi
        fi
        echo "PHASE:$(tr_msg '正在校验或下载 PTV 官方安装包（约 1.4 GB）…' 'Verifying or downloading official PTV installer (~1.4 GB)…')"
        # Run a snapshot: an in-place application update must not shift bash's file offset.
        fetch=$(mktemp "$base/fetch.XXXXXXXX")
        cp "$scripts/fetch16.sh" "$fetch"
        rc=0; /bin/bash "$fetch" "$cache" || rc=$?
        rm -f "$fetch"
        [[ $rc == 0 ]] || exit "$rc"
        checkpoint
        fx=dotNetFx40_Full_x86_x64.exe
        echo "PHASE:$(tr_msg '正在下载并校验 Microsoft .NET 组件…' 'Downloading and verifying Microsoft .NET components…')"
        verified_download "$fx" 65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f "https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/$fx"
        if [ ! -f "$base/.runtime" ] || ! check_runtime; then
            echo "PHASE:$(tr_msg '正在安装 .NET Framework 4.8…' 'Installing .NET Framework 4.8…')"
            /bin/bash "$scripts/dotnet48.sh" "$cache"
            checkpoint
            portable_vc
            touch "$base/.runtime"
        fi
        checkpoint
        echo "PHASE:$(tr_msg '正在部署 Wine 兼容组件、字体和首页…' 'Deploying Wine compatibility modules, fonts, and start page…')"
        "$python" -I -B "$scripts/tools/prepare_lab.py"
        touch "$base/.ready"
        check_install || { rm -f "$base/.ready"; exit 23; }
        if [[ $mode == repair ]]; then
            checkpoint
            backup=$(mktemp -d "$base/$(tr_msg '修复前备份' 'pre-repair-backup').XXXXXXXX")
            mv "$base/.restore" "$backup/environment"
            trap - EXIT
        fi
        echo 'INSTALLED:ok'
    fi
else
find_app() {
    exe=''
    if [ -d "$WINEPREFIX/drive_c/Program Files" ]; then
        exe=$(find "$WINEPREFIX/drive_c/Program Files" -type f -iname VISSIM250.exe -print -quit)
    fi
}
find_app
if [ -z "$exe" ]; then
    ask "$(tr_msg \
        '此为实验性 OpenGL 安装。请确认你有学生版使用资格。将下载官方 SP16（约 1.4 GB）和 Microsoft 运行库。请预留 10 GB，按各厂商提示安装，选择学生版并使用默认目录。已有 EXE 可放在「下载」目录。' \
        'This is an experimental OpenGL setup. Confirm your Student edition eligibility. Official SP16 (~1.4 GB) and Microsoft runtimes will be downloaded. Allow 10 GB, follow vendor prompts, choose Student edition, and keep default paths. Existing installers in Downloads are reused.')" \
        "$(tr_msg '继续' 'Continue')"
    mkdir -p "$base/download"
    source_exe="$HOME/Downloads/$setup"
    if [ ! -f "$source_exe" ]; then
        /bin/bash "$scripts/fetch16.sh" "$base/download" || die "$(tr_msg 'PTV 下载失败。请重试或将官方 SP16 安装程序放入「下载」。' 'PTV download failed. Retry or place the official SP16 installer in Downloads.')"
        source_exe="$base/download/$setup"
    fi
    [ "$(shasum -a 256 < "$source_exe" | awk '{print $1}')" = "$expected" ] || die "$(tr_msg 'SP16 安装文件校验失败。' 'SP16 installer checksum mismatch.')"
    ask "$(tr_msg \
        '将从 Microsoft 下载并静默安装 .NET Framework 4.8。请先阅读 https://www.microsoft.com/en-us/UseTerms ，仅在同意适用许可条款后继续。' \
        'VissiMac will download and silently install Microsoft .NET Framework 4.8. Please review https://www.microsoft.com/en-us/UseTerms and continue only if you agree.')" \
        "$(tr_msg '同意并安装' 'Agree & Install')"
    /bin/bash "$scripts/dotnet48.sh" "$base/download" || die "$(tr_msg '.NET 4.8 安装或验证失败。请检查安装目录的 prefix/drive_c/install48.log.html。' '.NET 4.8 installation or verification failed. Inspect prefix/drive_c/install48.log.html in the runtime directory.')"
    winetricks vcrun2010 vcrun2013 vcrun2022 win10 || die "$(tr_msg 'Microsoft VC++ 运行库安装未完成。请查看启动日志。' 'Microsoft VC++ runtime installation did not complete. Check the setup log.')"
    export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
    "$wine" "$source_exe" || die "$(tr_msg '官方安装程序未完成。' 'The official installer did not finish.')"
    find_app
fi
fi
[ -n "$exe" ] && [ "$(shasum -a 256 < "$exe" | awk '{print $1}')" = "$exe_hash" ] || die "$(tr_msg '未找到对应的 SP16 主程序，请检查默认安装目录。' 'Matching SP16 executable was not found. Check the default installation directory.')"
[ -f "${exe%/*}/uniinstallation.bin" ] || die "$(tr_msg '请在官方安装器中确认学生版安装选项。' 'Please verify that the Student edition option was selected in the official installer.')"
if /bin/bash "$scripts/native.sh" "${exe%/*}" community-check; then :; else
    rc=$?
    [ "$rc" = 44 ] || die "$(tr_msg "学生许可检查失败（${rc}）。请核对本机 CodeMeter 服务。" "Student license check failed (${rc}). Please check the local CodeMeter service.")"
    ask "$(tr_msg \
        '本机未列出 Vissim 学生许可。仅在已获授权时继续。将由 macOS CodeMeter 导入官方 SP16 随附的学生许可，许可可能绑定本机。' \
        'No Vissim Student license is listed locally. Continue only if authorized. macOS CodeMeter will import the bundled official SP16 Student license, which may bind to this Mac.')" \
        "$(tr_msg '确认导入' 'Confirm Import')"
    /bin/bash "$scripts/native.sh" "${exe%/*}" community-import || die "$(tr_msg '学生许可未能确认。请联系学校或 PTV，不要重置许可。' 'Student license could not be confirmed. Contact your institution or PTV without resetting licenses.')"
fi
if [ -d "$HOME/PTV Vissim 2025 作业" ] || [[ ${VISSIMAC_LANG:-en_US} == zh* || ${VISSIMAC_LANG:-en_US} == ZH* ]]; then
    work_dir="$HOME/PTV Vissim 2025 作业"
else
    work_dir="$HOME/VissiMac Projects"
fi
mkdir -p "$work_dir"
drive="$WINEPREFIX/dosdevices/h:"
if [ ! -e "$drive" ] && [ ! -L "$drive" ]; then ln -s "$work_dir" "$drive"; fi
if [ -d "$scripts/engine" ]; then
    echo "PHASE:$(tr_msg '正在启动 PTV Vissim 学生版，请将作业保存至 H: …' 'Launching PTV Vissim Student — save your projects to H: …')"
    "$python" -I -B "$scripts/tools/prepare_lab.py" --launch
    exit 0
fi
if [ ! -f "$base/.configured" ]; then
    key='HKCU\Software\PTV AG\VISION\VISSIM\250\Properties'
    vissim_lang=$(tr_msg 'CHI' 'ENG')
    "$wine" reg add "$key" /v GraphicDriverName /d 'OpenGL 3.0' /f
    "$wine" reg add "$key" /v Language1Code /d "$vissim_lang" /f
    "$wine" reg add 'HKCU\Software\Wine\AppDefaults\VISSIM250.exe\Mac Driver' /v LeftCommandIsCtrl /d y /f
    touch "$base/.configured"
fi
cd "${exe%/*}"
export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
"$wine" "$exe"
