# Third-party components

| Component | License | Notes |
|---|---|---|
| [Qt 6](https://www.qt.io) | LGPLv3 | Linked dynamically. Qt WebEngine (optional, for the HTML/CSS element) is LGPLv3 too. |
| [LayerShellQt](https://invent.kde.org/plasma/layer-shell-qt), [KGlobalAccel](https://invent.kde.org/frameworks/kglobalaccel), [KWindowSystem](https://invent.kde.org/frameworks/kwindowsystem) | LGPL | Optional, Linux only. |
| [Adwaita Sans and Adwaita Mono](https://gitlab.gnome.org/GNOME/adwaita-fonts) | SIL OFL 1.1 | `fonts/`, subset to Latin, Greek, Cyrillic and symbols. License: `fonts/LICENSE-Adwaita.txt`. |
| [Fantasque Sans Mono](https://github.com/belluzj/fantasque-sans) | SIL OFL 1.1 | `fonts/`, subset; Nerd Font glyphs removed. License: `fonts/LICENSE-FantasqueSansMono.txt`. |
| [Noto Serif](https://notofonts.github.io) | Apache 2.0 | `fonts/`, subset. License: `fonts/LICENSE-Noto.txt`. |
| [Material Icons](https://fonts.google.com/icons) | Apache 2.0 | The media and interface icon paths in `qml/engine/Icon.qml` follow these designs. |

The fonts were subset (characters outside Latin, Greek, Cyrillic and common symbols removed) to
keep the app small; song titles in other scripts fall back to your system fonts.
