#!/usr/bin/env bash
# Installs hypr-zones for the current user. Does not modify your Hyprland config.
set -euo pipefail
cd "$(dirname "$0")"

missing=()
python3 - <<'PY' || missing+=("python-gobject gtk3 gtk-layer-shell python-cairo")
import gi, cairo
gi.require_version("Gtk", "3.0"); gi.require_version("GtkLayerShell", "0.1")
from gi.repository import Gtk, GtkLayerShell
PY
if ((${#missing[@]})); then
  echo "Missing Python/GTK dependencies. On Arch: sudo pacman -S ${missing[*]}" >&2
  exit 1
fi

install -Dm755 bin/hypr-zones "$HOME/.local/bin/hypr-zones"
hypr="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
if [[ -f "$hypr/zones.lua" ]] && ! cmp -s hypr/zones.lua "$hypr/zones.lua"; then
  cp "$hypr/zones.lua" "$hypr/zones.lua.bak-$(date +%Y%m%d-%H%M%S)"
  echo "Backed up your existing zones.lua"
fi
install -Dm644 hypr/zones.lua "$hypr/zones.lua"
"$HOME/.local/bin/hypr-zones" init

cat <<'MSG'
hypr-zones installed.

Two manual steps:
  1. add   require("zones")   to ~/.config/hypr/hyprland.lua
  2. remove your existing  hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), ...)
     (zones.lua registers it right after its own drag tracker)
Then: hyprctl reload   ·   Super+A opens the editor.
MSG
