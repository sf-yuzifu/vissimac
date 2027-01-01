#!/bin/bash
set -eu
ROOT=$1
cd "$ROOT"
WINE="$ROOT/wine-install/bin/wine"
PREFIX="$ROOT/prefix"
HELPER="$ROOT/shims/vissim_helper.exe"
LOG_DIR="$ROOT/logs"
AUTOFIX=1
export VISSIM_HAN_FONT='PingFang SC'
say() { echo "$*"; }
warn() { echo "$*" >&2; }
configure_display() {
    local scale retina=n dpi=120
    scale=${VISSIM_SCREEN_SCALE:-}
    [[ "$scale" =~ ^[12]$ ]] || scale=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSScreen.screens.objectAtIndex(0).backingScaleFactor' 2>/dev/null || echo 1)
    case "${VISSIM_DISPLAY:-auto}" in
        auto) if [ "$scale" = 2 ]; then retina=y; dpi=192; fi ;;
        retina) retina=y; dpi=192 ;;
        desktop) ;;
        classic) dpi=96 ;;
        *) warn 'VISSIM_DISPLAY must be auto, desktop, retina or classic'; return 1 ;;
    esac
    say "Wine display: RetinaMode=$retina, $dpi DPI"
    # Avoid booting a second set of Wine processes when the stored values already match.
    if awk -v retina="$retina" -v dpi="$(printf '%08x' "$dpi")" '
        /^\[/ { desktop = index($0,"[Control Panel\\\\Desktop]")==1 }
        desktop && $0 == "\"LogPixels\"=dword:" dpi { d=1 }
        $0 == "\"RetinaMode\"=\"" retina "\"" { r=1 }
        END { exit !(d && r) }
    ' "$PREFIX/user.reg"; then
        say 'Stored display settings match.'
        return 0
    fi
    if pgrep -x VISSIM250.exe >/dev/null 2>&1; then
        warn 'Display change deferred until all Vissim windows are closed.'
        return 0
    fi
    export WINEPREFIX="$PREFIX" WINEDEBUG=-all
    {
        "$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /d "$retina" /f &&
        "$WINE" reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d "$dpi" /f
    } >> "$LOG_DIR/setup_registry.log" 2>&1
}

if [ "${2:-}" = ready ]; then
    case "${VISSIM_DISPLAY:-auto}:${VISSIM_SCREEN_SCALE:-}" in
        retina:*|auto:2) DISPLAY_RESULT='RetinaMode=y,' ;;
        auto:) DISPLAY_RESULT=$(configure_display) || exit 47 ;;
        *) DISPLAY_RESULT='RetinaMode=n,' ;;
    esac
else
DISPLAY_RESULT=$(configure_display) || exit 47
echo "$DISPLAY_RESULT" >> "$LOG_DIR/display.log"
fi
# Wine can defer writing user.reg. Use this launch's display decision directly.
if [ -z "${VISSIM_CJK_WEIGHT+x}" ]; then
    if [[ "${DISPLAY_RESULT:-}" == *'RetinaMode=y,'* ]]; then
        export VISSIM_CJK_WEIGHT=regular
    else
        export VISSIM_CJK_WEIGHT=medium
    fi
fi
export VISSIM_HIDE_MNEMONICS="${VISSIM_HIDE_MNEMONICS-1}"

# A stale external-monitor link can leave Wine with a 1024x768 fallback.
# Refresh Wine's cache only when its primary dimensions disagree with AppKit.
if [ "${2:-}" != ready ] && [ -f "$HELPER" ] && ! pgrep -x VISSIM250.exe >/dev/null 2>&1; then
    SCREEN_POINTS=${VISSIM_SCREEN_POINTS:-}
    [[ "$SCREEN_POINTS" =~ ^[0-9]+\ [0-9]+$ ]] || SCREEN_POINTS=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); var s=$.NSScreen.screens.objectAtIndex(0); [s.frame.size.width,s.frame.size.height].join(" ")' 2>/dev/null || true)
    if [[ "$SCREEN_POINTS" =~ ^([0-9]+)\ ([0-9]+)$ ]]; then
        WIDTH=${BASH_REMATCH[1]}; HEIGHT=${BASH_REMATCH[2]}
        SCALE=1
        if [[ "${DISPLAY_RESULT:-}" == *'RetinaMode=y,'* ]]; then SCALE=2; fi
        "$WINE" "$HELPER" refresh-display "$((WIDTH*SCALE))" "$((HEIGHT*SCALE))" >> "$LOG_DIR/display.log" 2>&1 || echo 'Warning: could not refresh Wine monitor cache.' >&2
    fi
fi

if [ "${2:-}" = display ]; then exit 0; fi
DOCK_ICON="$ROOT/Vissim 2025.app/Contents/Resources/Vissim.icns"
CLIP=1
HELPER_PID=""
test "$(shasum -a 256 < "$ROOT/wine-install/lib/wine/x86_64-unix/winemac.so" | awk '{print $1}')" = "292edce8fe7f9fe8aba450bb2a616c22f9144f29ad87b3cddf8bd8713d943bf4" || exit 22
test -s "$ROOT/app/Vissim2025/Exe/d3d11.dll" || exit 22
test -s "$ROOT/wine-install/lib/wine/x86_64-windows/dxmt11.dll" || exit 22
export WINEDLLOVERRIDES='winemenubuilder.exe=d;d3d11=n;dxmt11,dxgi,winemetal=b'
cd "$ROOT/app/Vissim2025/Exe"
test -f uniinstallation.bin || exit 22
export VISSIM_CLIP_SURFACES="$CLIP" VISSIM_DOCK_ICON="$DOCK_ICON" VISSIM_APP_NAME='PTV Vissim 2025'
for log in "$LOG_DIR/launch.log" "$LOG_DIR/display.log"; do
    if [ -f "$log" ] && [ ! -L "$log" ] && [ "$(stat -f %z "$log")" -gt 4194304 ]; then
        mv -f "$log" "$log.previous"
    fi
done
echo "Starting Vissim: $(date +%s)"
rc=0
export VISSIM_LOCAL_ROOT="$ROOT"
export VISSIM_WORK_DIR="$HOME/PTV Vissim 2025 作业"
unset VISSIM_MENU_ZH
if ! grep -q '^"Language1Code"="ENG"' "$PREFIX/user.reg"; then export VISSIM_MENU_ZH=1; fi
WINELOADERNOEXEC=1 "$ROOT/wine-install/lib/wine/x86_64-unix/PTV Vissim 2025" VISSIM250.exe >> "$LOG_DIR/launch.log" 2>&1 || rc=$?
if [ -n "$HELPER_PID" ]; then kill "$HELPER_PID" 2>/dev/null || true; fi
echo "Student launch exited: $rc"
exit "$rc"
