#!/usr/bin/env bash
set -Eeuo pipefail

apex_dir="$HYOS_PARTITION_DIR/system/apex"
shopt -s nullglob
archives=("$apex_dir"/*.capex)
(( ${#archives[@]} )) || exit 0

# Stage the signed originals before replacing any compressed containers.
staging=$(mktemp -d "$HYOS_BUILD_DIR/apex.XXXXXXXX")
trap 'rm -rf -- "$staging"' EXIT
for archive in "${archives[@]}"; do
    name=${archive##*/}
    name=${name%.capex}.apex
    test ! -e "$apex_dir/$name"
    unzip -p "$archive" original_apex > "$staging/$name"
    unzip -tq "$staging/$name"
    unzip -p "$archive" apex_pubkey > "$staging/container.key"
    unzip -p "$staging/$name" apex_pubkey > "$staging/original.key"
    test -s "$staging/original.key"
    cmp -- "$staging/container.key" "$staging/original.key"
    chmod --reference="$archive" "$staging/$name"
    touch --reference="$archive" "$staging/$name"
done

for archive in "${archives[@]}"; do
    name=${archive##*/}
    name=${name%.capex}.apex
    mv -- "$staging/$name" "$apex_dir/$name"
    rm -- "$archive"
done
printf 'Installed %s signed original APEXes in %s\n' "${#archives[@]}" "$apex_dir"
