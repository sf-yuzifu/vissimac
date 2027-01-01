#!/bin/bash
# Only the official macOS system service may satisfy this launcher's preflight.
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
resources=$(cd "$(dirname "$0")" && pwd)
cd "$1"
root=$PWD
mode=${2:-start}
cmu=/usr/local/bin/cmu
service=/Applications/CodeMeter.app/Contents/MacOS/CodeMeterMacX
signed() { codesign --verify --strict '-R=anchor apple generic and certificate leaf[subject.OU] = "2SE7W37452"' "$1"; }
loopback() { /usr/bin/nc -z -G 2 127.0.0.1 "$1" >/dev/null 2>&1; }
runtime_matches() {
    # In a Finder-launched app macOS may withhold the system TCP table.
    # Compare the live service build (not the installed-file entry) with Wibu's local tool.
    local versions binding
    versions=$("$cmu" --version) || return 1
    awk '/RunTime version information:/ {live=1;next} /Installed file version information:/ {live=0}
        live && $1=="cmu:" {client=$2}
        live && $1=="CodeMeter-Service:" {server=$2}
        END {exit !(client ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && server==client)}' <<<"$versions" || return 1
    binding=$("$cmu" --list-server) || return 1
    grep -Eq '^CodeMeter is bound to the following IP addresses: (127\.0\.0\.1, ::1|::1, 127\.0\.0\.1|127\.0\.0\.1)[[:space:]]*$' <<<"$binding" && loopback 22350
}
preflight() {
    local ports job pid
    ports=$(netstat -anv -p tcp) || return 43
    # New macOS versions print process:pid, older versions separate pid and epid.
    ports=$(awk '$6=="LISTEN" && $4 ~ /\.2235[012]$/ { print $4, $11 }' <<<"$ports")
    if [ ! -x "$cmu" ] || [ ! -x "$service" ]; then
        if [ -n "$ports" ] || loopback 22350 || loopback 22351 || loopback 22352; then return 41; fi
        return 40
    fi
    signed "$service" && signed "$cmu" || return 42
    job=$(launchctl print system/com.wibu.CodeMeter.Server) || { echo 'launchctl query failed'; return 43; }
    pid=$(awk '$1=="pid" && $2=="=" {print $3;exit}' <<<"$job")
    [[ $pid =~ ^[1-9][0-9]*$ ]] || { echo 'No service PID'; return 43; }
    local actual
    actual=$(ps -ww -p "$pid" -o comm=) || { echo 'service PID unavailable'; return 43; }
    [ "$actual" = "$service" ] || return 43
    if [ -z "$ports" ]; then
        runtime_matches || { echo 'Cannot verify local Wibu runtime and loopback address.'; return 43; }
        echo 'Native CodeMeter: signed system daemon, live build and localhost binding verified.'
        return 0
    fi
    awk -v pid="$pid" '$1 ~ /\.22350$/ { sub(/^.*:/,"",$2); if ($2!=pid) conflict=1; else found=1 }
        END { if(conflict)exit 41; if(!found)exit 43 }' <<<"$ports" || return $?
    echo 'Native CodeMeter: verified Wibu service owns TCP 22350.'
}
display_pid=''
if [ "$mode" = start ] && [ -f .sp16-ready ] && [ -x wine-install/bin/wine ]; then
    WINEPREFIX="$root/prefix" WINEDEBUG=-all WINEDLLOVERRIDES='winemenubuilder.exe=d' /bin/bash "$resources/run-wine.sh" "$root" display &
    display_pid=$!
    trap 'wait "$display_pid" || true' EXIT
fi
preflight
echo "Service verified: $(date +%s)"
if [ "$mode" = check ]; then exit 0; fi
case "$mode" in
    community-check|community-import) directory=$root ;;
    *)
        [ -f .sp16-ready ] && [ -x wine-install/bin/wine ] && [ -s app/Vissim2025/Exe/VISSIM250.exe ] || exit 22
        directory=$root/app/Vissim2025/Exe ;;
esac
student() { grep -Fq 'PTV Vissim (Student)' <<<"$1"; }
listing=$("$cmu" --list-content 2>&1) || exit 43
if ! student "$listing"; then
    [ "$mode" = import ] || [ "$mode" = community-import ] || exit 44
    file=("$directory"/VissimStudent.*)
    [ "${#file[@]}" = 1 ] && [ -f "${file[0]}" ] && [ ! -L "${file[0]}" ] || exit 45
    [ "$(shasum -a 256 < "${file[0]}" | awk '{print $1}')" = 99d7025ba0eb3ea511d44ac1cf8fcdd8d90bd07a69c01419b69c824a9a0a3075 ] || exit 45
    preflight
    # Do not log license contents, serial numbers or device identifiers.
    "$cmu" --import --file "${file[0]}" >/dev/null 2>&1 || exit 46
    listing=$("$cmu" --list-content 2>&1) || exit 43
    student "$listing" || exit 46
fi
echo 'Student product listed by macOS. Final validity is determined by PTV.'
case "$mode" in community-check|community-import) exit 0 ;; esac
export WINEPREFIX="$root/prefix" WINEDEBUG=-all WINEDLLOVERRIDES='winemenubuilder.exe=d' MVK_CONFIG_LOG_LEVEL=0
preflight
echo "Launching Wine: $(date +%s)"
if [ -n "$display_pid" ]; then
    trap - EXIT
    wait "$display_pid" || exit 47
    exec /bin/bash "$resources/run-wine.sh" "$root" ready
fi
exec /bin/bash "$resources/run-wine.sh" "$root"
