#!/bin/bash
# Independent, experimental route for Macs without the packaged Metal edition.
set -euo pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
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
    local reply
    reply=$(osascript - "$1" "$2" <<'APPLESCRIPT'
on run argv
    try
        display dialog (item 1 of argv) with title "Vissim for Mac" buttons {"取消", item 2 of argv} default button 2 cancel button 1
    on error number -128
        return "cancel"
    end try
end run
APPLESCRIPT
    ) || exit 1
    if [ "$reply" = cancel ]; then exit 0; fi
}
die() { ask "$1" '关闭' || :; exit 1; }
[[ $EUID != 0 && $(uname -m) == arm64 ]] || die '请使用 Apple 芯片 Mac 的普通账户运行。'
mode=${1:-start}
if [ -d "$scripts/engine" ]; then
    echo 'PHASE:正在检查安装目录和系统组件…'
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
    ask '运行 Windows 组件需要 Apple Rosetta。请先阅读 https://www.apple.com/legal/sla/ 中适用的许可条款。点击「同意并安装」将向 Apple 确认你已阅读并同意 Rosetta 许可，并通过系统软件更新安装。' '同意并安装'
    echo 'PHASE:正在通过 Apple 软件更新安装 Rosetta…'
    /usr/sbin/softwareupdate --install-rosetta --agree-to-license || die 'Rosetta 安装失败，请检查网络及系统更新权限。'
    arch -x86_64 /usr/bin/true || die 'Rosetta 尚未就绪，请重新打开应用。'
fi
test ! -L "$base" && test ! -L "$WINEPREFIX" || die '运行目录不能是符号链接。'
mkdir -p "$base"
if [ ! -d "$scripts/engine" ]; then
    mkdir "$base/running" 2>/dev/null || die '已有安装或运行任务。若上次异常退出，请先查看 README。'
    trap 'rmdir "$base/running"' EXIT
fi
if /bin/bash "$scripts/native.sh" "$base" check; then :; else
    rc=$?
    [ "$rc" != 42 ] || die 'CodeMeter 官方签名验证失败。请从 Wibu 官网核对并修复安装，不要重置许可。'
    [ "$rc" = 40 ] || die "CodeMeter 检查失败（${rc}）。请检查本机服务，不要重置许可。"
    ask '需要 macOS CodeMeter。将从 Wibu 下载并验证官方安装器，请按系统提示批准安装。' '下载并安装'
    echo 'PHASE:正在准备 CodeMeter，请按系统安装器提示操作…'
    /bin/bash "$scripts/codemeter.sh" "$base" || die '无法校验或打开安装器，请从 Wibu 官网安装 macOS Runtime。'
    /bin/bash "$scripts/native.sh" "$base" check || die 'CodeMeter 服务尚未就绪，完成安装后请重新打开应用。'
fi
if [ ! -d "$scripts/engine" ]; then
if [ ! -x "$wine" ] || ! command -v winetricks >/dev/null; then
    if ! command -v brew >/dev/null; then
        ask '实验安装需要 Homebrew 管理 Wine 和 Winetricks。请按官网说明安装后重新打开。' '打开 Homebrew 官网'
        open https://brew.sh/; exit 0
    fi
    ask '将使用 Homebrew 安装缺少的 Wine Stable 和 Winetricks。实验路径使用 OpenGL，未通过全新设备验收。' '继续'
    if [ ! -x "$wine" ]; then brew install --cask wine-stable; fi
    if ! command -v winetricks >/dev/null; then brew install winetricks; fi
fi
test -x "$wine" || die '未找到 /Applications/Wine Stable.app。'
export WINE="$wine" WINESERVER="${wine%/*}/wineserver"
export PATH="${wine%/*}:$PATH"
fi
if [ -d "$scripts/engine" ]; then
    if [[ $mode == repair || ! -f $base/.ready ]]; then
        ask '请确认你有学生版使用资格，并已阅读和同意 PTV、Wibu 和 Microsoft 的适用条款。将下载 Wine、Python、7-Zip、PTV SP16 与微软组件，在应用专用目录静默安装 .NET 和 VC++。请预留 12 GiB。' '同意并安装'
        checkpoint
        mkdir -p "$cache"
        if [[ -n ${2:-} ]]; then
            echo 'PHASE:正在校验所选 SP16 安装包…'
            import_setup "$2"
        fi
        if [[ $mode == repair ]]; then
            trap 'rc=$?; trap - EXIT; rollback || exit 32; exit "$rc"' EXIT
            begin_repair
        fi
    elif ! check_install || [[ ! -d $tools ]]; then
        exit 23
    fi
    echo 'PHASE:正在检查专用运行工具…'
    portable_tools
    if [ ! -f "$base/.ready" ]; then
        checkpoint
        if [ ! -f "$cache/$setup" ] && [ -f "$HOME/Downloads/$setup" ]; then
            echo 'PHASE:正在检查「下载」中的 PTV 安装包…'
            if [ "$(shasum -a 256 < "$HOME/Downloads/$setup" | awk '{print $1}')" = "$expected" ]; then
                import_setup "$HOME/Downloads/$setup"
            fi
        fi
        echo 'PHASE:正在校验或下载 PTV 官方安装包（约 1.4 GB）…'
        # Run a snapshot: an in-place application update must not shift bash's file offset.
        fetch=$(mktemp "$base/fetch.XXXXXXXX")
        cp "$scripts/fetch16.sh" "$fetch"
        rc=0; /bin/bash "$fetch" "$cache" || rc=$?
        rm -f "$fetch"
        [[ $rc == 0 ]] || exit "$rc"
        checkpoint
        fx=dotNetFx40_Full_x86_x64.exe
        echo 'PHASE:正在下载并校验 Microsoft .NET 组件…'
        verified_download "$fx" 65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f "https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/$fx"
        if [ ! -f "$base/.runtime" ] || ! check_runtime; then
            echo 'PHASE:正在安装 .NET Framework 4.8…'
            /bin/bash "$scripts/dotnet48.sh" "$cache"
            checkpoint
            portable_vc
            touch "$base/.runtime"
        fi
        checkpoint
        echo 'PHASE:正在部署 Wine 兼容组件、中文资源和首页…'
        "$python" -I -B "$scripts/tools/prepare_lab.py"
        touch "$base/.ready"
        check_install || { rm -f "$base/.ready"; exit 23; }
        if [[ $mode == repair ]]; then
            checkpoint
            backup=$(mktemp -d "$base/修复前备份.XXXXXXXX")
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
    ask '此为实验性 OpenGL 安装。请确认你有学生版使用资格。将下载官方 SP16（约 1.4 GB）和 Microsoft 运行库。请预留 10 GB，按各厂商提示安装，选择学生版并使用默认目录。已有 EXE 可放在「下载」目录。' '继续'
    mkdir -p "$base/download"
    source_exe="$HOME/Downloads/$setup"
    if [ ! -f "$source_exe" ]; then
        /bin/bash "$scripts/fetch16.sh" "$base/download" || die 'PTV 下载失败。请重试或将官方 SP16 安装程序放入「下载」。'
        source_exe="$base/download/$setup"
    fi
    [ "$(shasum -a 256 < "$source_exe" | awk '{print $1}')" = "$expected" ] || die 'SP16 安装文件校验失败。'
    ask '将从 Microsoft 下载并静默安装 .NET Framework 4.8。请先阅读 https://www.microsoft.com/en-us/UseTerms ，仅在同意适用许可条款后继续。' '同意并安装'
    /bin/bash "$scripts/dotnet48.sh" "$base/download" || die '.NET 4.8 安装或验证失败。请检查安装目录的 prefix/drive_c/install48.log.html。'
    winetricks vcrun2010 vcrun2013 vcrun2022 win10 || die 'Microsoft VC++ 运行库安装未完成。请查看启动日志。'
    export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
    "$wine" "$source_exe" || die '官方安装程序未完成。'
    find_app
fi
fi
[ -n "$exe" ] && [ "$(shasum -a 256 < "$exe" | awk '{print $1}')" = "$exe_hash" ] || die '未找到对应的 SP16 主程序，请检查默认安装目录。'
[ -f "${exe%/*}/uniinstallation.bin" ] || die '请在官方安装器中确认学生版安装选项。'
if /bin/bash "$scripts/native.sh" "${exe%/*}" community-check; then :; else
    rc=$?
    [ "$rc" = 44 ] || die "学生许可检查失败（${rc}）。请核对本机 CodeMeter 服务。"
    ask '本机未列出 Vissim 学生许可。仅在已获授权时继续。将由 macOS CodeMeter 导入官方 SP16 随附的学生许可，许可可能绑定本机。' '确认导入'
    /bin/bash "$scripts/native.sh" "${exe%/*}" community-import || die '学生许可未能确认。请联系学校或 PTV，不要重置许可。'
fi
mkdir -p "$HOME/PTV Vissim 2025 作业"
drive="$WINEPREFIX/dosdevices/h:"
if [ ! -e "$drive" ] && [ ! -L "$drive" ]; then ln -s "$HOME/PTV Vissim 2025 作业" "$drive"; fi
if [ -d "$scripts/engine" ]; then
    echo 'PHASE:正在启动 PTV Vissim 学生版，请将作业保存至 H: …'
    "$python" -I -B "$scripts/tools/prepare_lab.py" --launch
    exit 0
fi
if [ ! -f "$base/.configured" ]; then
    key='HKCU\Software\PTV AG\VISION\VISSIM\250\Properties'
    "$wine" reg add "$key" /v GraphicDriverName /d 'OpenGL 3.0' /f
    "$wine" reg add "$key" /v Language1Code /d CHI /f
    "$wine" reg add 'HKCU\Software\Wine\AppDefaults\VISSIM250.exe\Mac Driver' /v LeftCommandIsCtrl /d y /f
    touch "$base/.configured"
fi
cd "${exe%/*}"
export WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b'
"$wine" "$exe"
