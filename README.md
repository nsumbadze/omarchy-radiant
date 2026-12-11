# Radiant

Window overview for the Omarchy shell. One key shows every window on the monitor
with live previews, and the workspaces in a shelf along the top. Pick a window to
go to it, type to search, or drag a window onto another workspace.

<p align="center"><img src="docs/overview.png" alt="Radiant overview"></p>

## Install

```sh
omarchy plugin add https://github.com/nsumbadze/omarchy-radiant.git --enable
```

Bind a key in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + A", "Radiant", { panel = "io.github.nsumbadze.radiant" })
```

Remove:

```sh
omarchy plugin remove io.github.nsumbadze.radiant
```

Needs Omarchy 4 (Quattro). Nothing to build: unlike the original hypr-radiant
Hyprland plugin, this doesn't break when Hyprland updates.

## Use

| | |
| --- | --- |
| Click, Enter | go to the window |
| Arrows, Tab | move between windows |
| Type | search windows on every workspace by title or app |
| 1–9 | show that workspace on the stage; press again to go there |
| Ctrl+1–9, or drag onto the shelf | send the window to that workspace |
| Middle click, Del, Ctrl+W | close the window |
| Esc | clear the search, then close |

Windows fly from where they are to their place in the grid. The shelf ends with
an empty workspace to drop windows on.

Open it on a given workspace:

```sh
omarchy-shell shell summon io.github.nsumbadze.radiant '{"workspace": 3}'
```

## How it works

The overlay reads `hyprctl clients -j` and `hyprctl monitors -j` when it opens.
Previews are Quickshell `ScreencopyView`s of each window's toplevel, live on the
stage and a single frame in the shelf. Focus, move and close are Hyprland Lua
dispatches with the window address checked first.

## Development

```sh
node --test test/     # grid layout, arrow navigation, search, dispatch strings
omarchy plugin validate .
```

## History

This is a port of [hypr-radiant](https://github.com/nsumbadze/hypr-radiant), my
C++ Hyprland plugin, to an Omarchy shell plugin. The Stage view, workspace shelf
and keyboard model come from it.

| | Date |
| --- | --- |
| hypr-radiant first commit ([`102e95a`](https://github.com/nsumbadze/hypr-radiant/commit/102e95a)) | 2026-05-26 |
| hypr-radiant repository created | 2026-07-24 |
| This plugin | 2026-12-11 |

## License

[MIT](LICENSE)
