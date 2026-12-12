# Radiant

![Radiant](preview.png)

[hypr-radiant](https://github.com/nsumbadze/hypr-radiant), the Hyprland
overview plugin, as an Omarchy shell plugin. Same layouts, same keys, same look,
drawn from the same numbers as the compositor plugin's renderer. Nothing to
build, and Hyprland updates don't break it.

![Stage](docs/stage.gif)

- **Stage**: the workspace's windows spread out live over a blurred desktop,
  with the workspace bar sliding down from the top edge. Tab switches the
  arrangement: Spatial, Grouped (by app) and Deck (one big, the rest beside it).
- **Wall**, **Carousel** and **Ribbon**: other ways to lay out workspaces.
- **App Exposé**: every window of one app, across workspaces.
- **Find**: apps, windows and workspaces as you type.
- **Preferences** (Ctrl+,): layout, arrangement, workspace bar, arrow keys,
  motion (Default, Snap, Glitch, Light, Silk, Reduced, Off), appearance and
  theme. Saved as you change them.

## Layouts

**Wall**: every workspace as a card.

![Wall](docs/workspace-wall.gif)

**Carousel**: the current workspace large, the others stacked beside it.

![Carousel](docs/carousel.gif)

**Ribbon**: the current workspace large, its neighbours in a row.

![Ribbon](docs/ribbon.gif)

**App Exposé**: every window of one app.

![App Exposé](docs/app-expose.gif)

**Workspace bar**: every workspace along the top edge of Stage.

![Workspace bar](docs/shelf.gif)

**Find**: type to filter apps, windows and workspaces.

![Find](docs/find.gif)

**Preferences**

![Preferences](docs/preferences.gif)

## Install

```sh
omarchy plugin add https://github.com/nsumbadze/omarchy-radiant.git --enable
```

Bind it in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + A", "Radiant", { panel = "io.github.nsumbadze.radiant" })
```

Three-finger swipe up, in `~/.config/hypr/hyprland.lua` (Omarchy uses that
swipe for the console, so unset it first):

```lua
hl.gesture({ fingers = 3, direction = "up", action = "unset" })
hl.gesture({ fingers = 3, direction = "up", action = function()
  hl.exec_cmd("omarchy-shell shell toggle io.github.nsumbadze.radiant")
end })
```

The swipe opens it; unlike the compositor plugin, the overview doesn't follow
your fingers.

Remove:

```sh
omarchy plugin remove io.github.nsumbadze.radiant
```

Needs Omarchy 4 (Quattro).

## Keys

| | |
| --- | --- |
| ← → | previous / next workspace |
| ↑ ↓ | previous / next window; up from the first goes to the workspace |
| Enter, click | go to the window or workspace |
| 1–9 | go to that workspace |
| Tab | next arrangement (Spatial, Grouped, Deck) |
| / or start typing | find |
| Ctrl+, | preferences |
| Esc | leave find or preferences, then close |

Mouse: hover selects, the top edge shows the workspace bar, the bottom edge the
key hints, scroll up/down shows/hides the bar, Ctrl+wheel changes workspace.
Drag a window onto a workspace (or "+ New") to move it there. The ✕ on a window
closes it.

## Commands

```sh
omarchy-shell shell toggle io.github.nsumbadze.radiant
omarchy-shell shell summon io.github.nsumbadze.radiant '{"workspace": 3}'
omarchy-shell shell summon io.github.nsumbadze.radiant '{"app": true}'          # App Exposé
omarchy-shell shell summon io.github.nsumbadze.radiant '{"preferences": true}'
omarchy-shell shell summon io.github.nsumbadze.radiant '{"find": true}'         # or '{"find": "text"}'
omarchy-shell shell summon io.github.nsumbadze.radiant '{"shelf": "toggle"}'    # show, hide, toggle
```

## Settings

The preferences panel saves to `~/.config/hypr-radiant/preferences.conf`, the
same file the compositor plugin uses, so your choices carry over.

What the compositor plugin read from `plugin:radiant:*` goes in
`~/.config/hypr-radiant/shell.conf` (`key = value`, all optional):

| Key | Default | |
| --- | --- | --- |
| `layout` | `stage` | `stage`, `workspace_wall`, `carousel`, `ribbon` |
| `opacity` | `0.94` | backdrop |
| `animation_duration` | `180` | ms, 0 turns motion off |
| `chrome` | `radiant` | `radiant`, `native` (your Hyprland rounding and borders), `flat` |
| `rounding` | `-1` | 0–40 overrides the chrome |
| `border_size` | `-1` | 0–12 overrides the chrome |
| `border_color` | `auto` | selected border, `#rrggbb` |
| `effects` | `auto` | shadows and glows: `auto`, `on`, `off` |
| `spacing` | `1.0` | 0.5–2 for Wall, Carousel, Ribbon |
| `shelf` | `auto` | workspace bar: `auto`, `always`, `hidden` |
| `window_navigation` | `list` | arrows: `list` or `spatial` |
| `shelf_navigation` | `occupied` | `all` includes empty workspaces and "+ New" |
| `vim_keys` | `0` | h j k l |
| `tab_cycles_windows` | `0` | Tab moves between windows, Ctrl+Tab changes arrangement |
| `font_family` | `JetBrainsMono Nerd Font` | |

Colours come from the Omarchy theme (background, foreground, accent), or the
theme picked in preferences.

## Development

```sh
node --test test/     # layouts, shelf slots, navigation, panels, colours, prefs, dispatch
omarchy plugin validate .
```

`lib/Geometry.js` is the layout math from hypr-radiant's
`WorkspaceWallLayout.cpp` and `OverlayGeometry.cpp`; `lib/Theme.js` the colours
and motion curves from its renderer.

## History

A port of [hypr-radiant](https://github.com/nsumbadze/hypr-radiant), my C++
Hyprland plugin.

| | Date |
| --- | --- |
| hypr-radiant first commit ([`102e95a`](https://github.com/nsumbadze/hypr-radiant/commit/102e95a)) | 2026-05-26 |
| hypr-radiant repository created | 2026-07-24 |
| This plugin | 2026-12-11 |

## License

[MIT](LICENSE)
