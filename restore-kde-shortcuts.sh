#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
launcher=net.local.busctl.desktop
config_dir=${XDG_CONFIG_HOME:-$HOME/.config}
apps_dir=${XDG_DATA_HOME:-$HOME/.local/share}/applications
shortcuts="$config_dir/kglobalshortcutsrc"
desktop="$apps_dir/$launcher"

for source in "$repo/kglobalshortcutsrc" "$repo/.local/share/applications/$launcher"; do
  [[ -f "$source" && -r "$source" ]] || { echo "Missing backup: $source" >&2; exit 1; }
done
for target in "$shortcuts" "$desktop"; do
  if [[ -L "$target" || ( -e "$target" && ! -f "$target" ) ]]; then
    echo "Refusing to overwrite a symlink or non-regular file: $target" >&2
    exit 1
  fi
done

for target in "$shortcuts" "$desktop"; do
  if [[ -f "$target" ]]; then
    backup=$(mktemp -- "${target}.bak.XXXXXXXX")
    cp -- "$target" "$backup"
    printf 'Backed up: %s\n' "$backup"
  fi
done

install -D -m 644 -- "$repo/.local/share/applications/$launcher" "$desktop"
install -D -m 600 -- "$repo/kglobalshortcutsrc" "$shortcuts"
printf 'Restored: %s\nRestored: %s\n' "$shortcuts" "$desktop"
