#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
    printf '%s\n' \
        'Usage:' \
        '  bash app-rollback.sh status' \
        '  bash app-rollback.sh upgrade <package.name> <base.apk> [split.apk ...]' \
        '  bash app-rollback.sh rollback <package.name>' \
        'Connect one HyOS r8s by USB. The Android rollback policy applies.'
}

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

case ${1:-} in
    -h|--help) usage; exit 0 ;;
    status) [[ $# == 1 ]] || fail 'Status takes no arguments.' ;;
    rollback) [[ $# == 2 ]] || fail 'Provide one package name.' ;;
    upgrade) [[ $# -ge 3 ]] || fail 'Provide the installed package and its update APKs.' ;;
    *) usage >&2; exit 2 ;;
esac

action=$1
package=${2:-}
if [[ "$action" != status && ! "$package" =~ ^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$ ]]; then
    fail 'Invalid Android package name.'
fi
serial="$(adb -d get-serialno)"
device=(adb -s "$serial")
[[ "$("${device[@]}" shell getprop ro.hyos.device)" == r8s ]] ||
    fail 'Connect a running HyOS r8s.'

case "$action" in
    status)
        "${device[@]}" shell dumpsys rollback
        ;;
    rollback)
        "${device[@]}" shell pm rollback-app "$package"
        ;;
    upgrade)
        shift 2
        installed="$("${device[@]}" shell pm path --user 0 "$package")"
        [[ "$installed" == package:* ]] || fail 'The package must already be installed.'
        apks=()
        for apk in "$@"; do
            apk="$(realpath -e -- "$apk")"
            [[ -f "$apk" && "$apk" == *.apk ]] || fail "Not an APK: $apk"
            badging="$(aapt2 dump badging "$apk")"
            [[ "$badging" == "package: name='$package' "* ]] || fail "APK package does not match: $apk"
            apksigner verify "$apk"
            apks+=("$apk")
        done
        install=install-multiple
        if (( ${#apks[@]} == 1 )); then
            install=install
        fi
        "${device[@]}" "$install" -r --enable-rollback "${apks[@]}"
        ;;
esac
