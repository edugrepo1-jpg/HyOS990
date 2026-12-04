#!/system/bin/sh

set_default() {
    key=$1
    value=$2
    current=$(settings --user 0 get system "$key") || return 1
    if [ "$current" = null ]; then
        settings --user 0 put system "$key" "$value"
    fi
}

set_default kashi_dock_padding 54 || exit 1
set_default kashi_dock_height -16 || exit 1
set_default kashi_dock_enable 1
