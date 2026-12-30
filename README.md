# Radiant

![Radiant demo showing Quick Look, workspace switching and layout changes](docs/overview.gif)

[hypr-radiant](https://github.com/nsumbadze/hypr-radiant), the Hyprland
overview plugin, as an Omarchy shell plugin. Same layouts, same keys, same look,
drawn from the same numbers as the compositor plugin's renderer. Nothing to
build, and Hyprland updates don't break it.

![Stage](docs/stage.gif)

- **Stage**: the workspace's windows spread out over a blurred desktop (the
  selected or hovered one updates live, the rest show a still, unless
  **Live previews** is set to All),
  with the workspace bar sliding down from the top edge. Tab switches the
  arrangement: Spatial, Grouped (by app) and Deck (one big, the rest beside it).
- **Wall**, **Carousel** and **Ribbon**: other ways to lay out workspaces.
- **App Exposé**: every window of one app, across workspaces.
- **All workspaces** (\`): every window on the monitor, grouped by workspace.
- **Quick Look** (Space): the selected window, enlarged and live.
- **Jump labels** (;): a letter on every window; type it to go there.
- **Find**: apps, windows and workspaces as you type.
- **Preferences** (Ctrl+,): layout, arrangement, windows shown, workspace bar, arrow keys,
  motion (Default, Snap, Glitch, Light, Silk, Reduced, Off), font size, appearance,
  live previews, hot corner and theme. Saved as you change them.

![Radiant](preview.png)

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

Tap **left Super** to toggle Radiant. It triggers on release so you can
still use Super with other keys. If left Super is already bound on its own,
Radiant tries **Super + R**. If both are taken, it leaves them alone.
The shortcut is registered when the plugin is enabled and after Hyprland
reloads. It doesn't edit your bindings file.

For a custom shortcut, set `shortcut_enabled = 0` in
`~/.config/hypr-radiant/shell.conf` and bind a free key in
`~/.config/hypr/bindings.lua`. For example:

```lua
o.bind("SUPER + ALT + A", "Radiant", { panel = "io.github.nsumbadze.radiant" })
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

**Hot corner**: off by default. Pick a corner under **Hot corner** in
preferences (Ctrl+,), and resting the pointer there for 150 ms opens Radiant.
It doesn't fire while a fullscreen window has focus. Each monitor gets a 2 px
transparent window in that corner, which steps aside as soon as the pointer
enters, so clicks still reach the bar or window underneath. It comes back once
the pointer has moved away.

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
| Space | Quick Look: enlarge the selected window in place; click it to go there, Space or Esc puts it back |
| 1–9 | go to that workspace of the focused monitor (as Super + 1–9) |
| ; | jump labels: a letter on every window card, on every monitor; type it to go to that window. Esc or ; again hides them. With `vim_keys`, labels skip h j k l. `label_key` changes the key |
| Tab | next arrangement (Spatial, Grouped, Deck); with `tab_cycles_windows`, next window, and Ctrl+Tab changes arrangement |
| \` | Stage: every window on the monitor, grouped by workspace, or back to this workspace. Tab also goes back |
| / or start typing | find (with `vim_keys`, only /: h, j, k, l move) |
| Ctrl+, | preferences |
| Esc | leave find or preferences, then close |

Mouse: hover selects, the top edge shows the workspace bar, the bottom edge the
key hints, scroll up/down shows/hides the bar, Ctrl+wheel changes workspace.
Drag a window onto a workspace (or "+ New") to move it there. The ✕ on a window
closes it.

While Radiant has keyboard focus, it asks Hyprland to pause desktop
shortcuts and touchpad gestures. This keeps three-finger swipes from
switching workspaces or opening the console or menu behind the overview.
Super + R closes the overview, and Esc still backs out of search and
preferences. Custom bindings that bypass inhibition remain active.

## Commands

```sh
omarchy-shell shell toggle io.github.nsumbadze.radiant
omarchy-shell shell summon io.github.nsumbadze.radiant '{"workspace": 3}'      # 1-10: of the focused monitor
omarchy-shell shell summon io.github.nsumbadze.radiant '{"app": true}'          # App Exposé
omarchy-shell shell summon io.github.nsumbadze.radiant '{"preferences": true}'
omarchy-shell shell summon io.github.nsumbadze.radiant '{"find": true}'         # or '{"find": "text"}'
omarchy-shell shell summon io.github.nsumbadze.radiant '{"shelf": "toggle"}'    # show, hide, toggle
omarchy-shell shell summon io.github.nsumbadze.radiant '{"scope": "all"}'       # all workspaces; "workspace" for this one
```

## Settings

The preferences panel saves to `~/.config/hypr-radiant/preferences.conf`, the
same file the compositor plugin uses, so your choices carry over. Only the
changed line is rewritten; other lines and comments stay. The folder is made
the first time you change something.

Choose **Font size** in preferences (Ctrl+,) to resize overview text from
75% to 200% in 25% steps. The selection is shared with hypr-radiant as
`font_percent`. Choose **Config** (saved as `0`) for a custom size, such as
`font_scale = 1.15` in `shell.conf` for 115%.

Its keys, all optional:

| Key | Default | |
| --- | --- | --- |
| `workspace_view` | `config` | `stage`, `workspace_wall`, `carousel`, `ribbon`; `config` uses `layout` |
| `window_view` | `spatial` | Stage arrangement: `spatial`, `grouped`, `deck` |
| `window_scope` | `workspace` | Stage on open: `workspace` (the current one) or `all` (every window on the monitor, grouped by workspace) |
| `shelf` | `config` | `auto`, `always`, `hidden` |
| `window_navigation` | `config` | `list`, `spatial` |
| `motion` | `config` | `snap`, `glitch`, `lightcycle`, `silk`, `reduced`, `off` |
| `font_percent` | `0` | `75` to `200` in steps of 25; `0` uses `font_scale` |
| `chrome` | `config` | `radiant`, `native`, `flat` |
| `live_previews` | `selected` | `selected`: only the selected or hovered window streams live; `all`: every window card does, which costs more |
| `hot_corner` | `off` | `top_left`, `top_right`, `bottom_left`, `bottom_right` |
| `native_theme` | `auto` | an Omarchy theme's name |

Workspaces follow Omarchy's per-monitor blocks: each monitor shows its own ten,
numbered 1–10 as on the bar.

For the blurred backdrop, Radiant adds a Hyprland layer rule for its own
overlay (`omarchy-radiant`) when it first opens, and again after a config
reload. It is set at runtime only; nothing is written to your Hyprland config.
While closed, Radiant runs nothing in the background, except the hot corner
when it is on: its corner windows, and a check of the pointer after it enters
one.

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
| `effects` | `auto` | shadows, glows and the backdrop blur: `auto`, `on`, `off` |
| `spacing` | `1.0` | 0.5–2 for Wall, Carousel, Ribbon |
| `shelf` | `auto` | workspace bar: `auto`, `always`, `hidden` |
| `window_navigation` | `list` | arrows: `list` or `spatial` |
| `shelf_navigation` | `occupied` | `all` includes empty workspaces and "+ New" |
| `shortcut_enabled` | `1` | automatic left Super tap or Super + R shortcut, 0 disables it |
| `vim_keys` | `0` | h j k l |
| `tab_cycles_windows` | `0` | Tab moves between windows, Ctrl+Tab changes arrangement |
| `label_key` | `;` | jump labels key: one of `; ' , . [ ] \ - =` |
| `font_scale` | `1.0` | text multiplier from 0.75 to 2.0 when Font size is Config |
| `font_family` | `JetBrainsMono Nerd Font` | |

Colours come from the Omarchy theme (background, foreground, accent), or the
theme picked in preferences. With animations off in Hyprland
(`omarchy toggle animations`), Radiant doesn't animate either.

## Development

```sh
node --test test/     # layouts, shelf slots, navigation, panels, colours, prefs, dispatch, jump labels, hot corner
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
