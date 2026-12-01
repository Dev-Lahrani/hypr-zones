# hypr-zones

Plasma-style custom tiling zones for [Hyprland](https://hypr.land). Draw your own layout
of zones, then drag a window and drop it on a zone to snap it to that exact size and place.
It works like KDE Plasma's Meta+T tile editor or Windows' FancyZones.

![Zone editor](docs/editor.jpg)

![Dragging a window with Shift held: the zone under the cursor lights up](docs/drag.jpg)

## Features

- **Zone editor** (`Super+A`): a full-screen overlay where you can
  - start from a preset: 2 columns, 3 columns, 2×2 grid, main + stack, wide centre
  - split any zone side by side (│) or top/bottom (─), or remove it (✕)
  - drag the handles between zones to resize them
  - change the gap with −/+
  - save with Enter or cancel with Esc
- **Drag to snap**: `Super+drag` a window as usual, then hold **Shift**. The zones appear and
  the one under the cursor lights up. Drop the window there and it snaps to that zone. Let go of
  Shift before dropping to cancel, the same as Plasma.
- **Keyboard snap**: `Super+Alt+1…9` sends the focused window to zone N.
- **Pixel-exact**: the overlay and the snap code use the same maths (the usable area minus your
  bar, with the same outer and inner gap), so the preview is exactly where the window lands.
- **Instant changes**: the layout is re-read on every snap, so saving in the editor takes
  effect without a Hyprland reload.
- **Themed**: the overlay takes its colours from `~/.config/kitty/themes/noctalia.conf` if you
  use [Noctalia](https://noctalia.dev) templates. Otherwise it uses a warm amber-on-black default.

## Requirements

- Hyprland **0.55 or newer** with the **Lua config** (`~/.config/hypr/hyprland.lua`). The
  module uses `hl.bind`, `hl.timer`, `hl.is_key_down` and the `hl.dsp.window.*` dispatchers.
- Python 3 with PyGObject, GTK 3, gtk-layer-shell and pycairo. On Arch:

  ```sh
  sudo pacman -S python-gobject gtk3 gtk-layer-shell python-cairo
  ```
- A Nerd Font is optional. The overlay asks for `JetBrainsMono Nerd Font` and falls back to the
  default font if it's missing.

## Install

```sh
git clone https://github.com/Dev-Lahrani/hypr-zones
cd hypr-zones
./install.sh
```

`install.sh` copies `hypr-zones` to `~/.local/bin` and `zones.lua` to `~/.config/hypr/`, and
creates a starting 2-column layout. It **doesn't edit your config**. You need to make two
changes yourself:

1. Add this to `hyprland.lua`:

   ```lua
   require("zones")
   ```

2. **Remove your existing `SUPER + mouse:272` drag bind.** `zones.lua` registers it for you,
   right after its own drag tracker. Hyprland handles binds on the same key in the order they
   were registered, so the tracker has to come first. If you leave your old bind in place, the
   Shift-snap won't trigger.

   ```lua
   -- delete or comment out:
   -- hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
   ```

Then run `hyprctl reload`. The overlay daemon starts automatically; there's only ever one.

## Usage

| Keys | Action |
|---|---|
| `Super+A` | Open the zone editor |
| `Super+drag`, then hold `Shift` | Show the zones; drop on one to snap |
| `Super+Alt+1…9` | Snap the focused window to zone N |
| `Super+Space` (your float toggle) | Put a snapped window back into tiling |

Snapped windows become **floating** at the zone's geometry, the same way Plasma's custom tiles
sit outside its auto-tiling. To change the keys, edit the bottom of `zones.lua`.

## How it works

```
hypr-zones edit ──saves──▶ ~/.config/hypr/zones/layout.json  (split tree, for the editor)
                          ~/.config/hypr/zones/zones.txt    (flat list: "gap N" / "zone x y w h")
                                        │
zones.lua (inside Hyprland) ──reads─────┘
   Super+LMB press  → remember the window, start a 25 ms Shift poll
   Shift held       → create $XDG_RUNTIME_DIR/hypr-zones.show
   LMB release      → if Shift is still held, find the zone under the cursor,
                      float the window and move/resize it there (minus the border width)

hypr-zones daemon  (GTK3 layer-shell overlay, click-through)
   shows the zones while hypr-zones.show exists and highlights the one under the cursor
   (read from Hyprland's socket, `cursorpos`)
```

Zone positions are stored as fractions of the usable area, so a layout survives resolution
and bar changes.

## Files

| Path | Purpose |
|---|---|
| `bin/hypr-zones` | Editor (`edit`), overlay daemon (`daemon`), `show`/`hide`/`init` helpers |
| `hypr/zones.lua` | Hyprland module: drag tracking, Shift detection, snapping, keybinds |
| `install.sh` | Copies the two files and creates a default layout |

## Notes and limitations

- Only one monitor has been tested. Zones apply to whichever monitor is under the cursor.
- The snap runs about 40 ms after release, so Hyprland finishes its own drop first.
- The overlay needs a compositor that supports layer-shell, which Hyprland does.

## Licence

MIT. See [LICENSE](LICENSE).
