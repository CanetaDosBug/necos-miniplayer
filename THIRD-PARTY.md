# Third-party components

| Component | License | Notes |
|---|---|---|
| [Qt 6](https://www.qt.io) | LGPLv3 | Linked dynamically. Qt WebEngine (optional, for the HTML/CSS element) is LGPLv3 too. |
| [LayerShellQt](https://invent.kde.org/plasma/layer-shell-qt), [KGlobalAccel](https://invent.kde.org/frameworks/kglobalaccel), [KWindowSystem](https://invent.kde.org/frameworks/kwindowsystem) | LGPL | Optional, Linux only. |
| [Adwaita Sans and Adwaita Mono](https://gitlab.gnome.org/GNOME/adwaita-fonts) | SIL OFL 1.1 | `fonts/`, subset to Latin, Greek, Cyrillic and symbols. License: `fonts/LICENSE-Adwaita.txt`. |
| [Fantasque Sans Mono](https://github.com/belluzj/fantasque-sans) | SIL OFL 1.1 | `fonts/`, subset; Nerd Font glyphs removed. License: `fonts/LICENSE-FantasqueSansMono.txt`. |
| [Noto Serif](https://notofonts.github.io) | Apache 2.0 | `fonts/`, subset. License: `fonts/LICENSE-Noto.txt`. |
| [Selawik](https://github.com/microsoft/Selawik) (Microsoft) | SIL OFL 1.1 | `fonts/`, unmodified (release 1.01). Reserved Font Name "Selawik". License: `fonts/LICENSE-Selawik.txt`. |
| [DSEG7 Classic](https://github.com/keshikan/DSEG) (keshikan) | SIL OFL 1.1 | `fonts/`, unmodified (0.46). Reserved Font Name "DSEG". License: `fonts/LICENSE-DSEG.txt`. |
| [VT323](https://fonts.google.com/specimen/VT323) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-VT323.txt`. |
| [Comic Neue](https://fonts.google.com/specimen/Comic+Neue) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-ComicNeue.txt`. |
| [Fredoka](https://fonts.google.com/specimen/Fredoka), [Pacifico](https://fonts.google.com/specimen/Pacifico), [Manrope](https://fonts.google.com/specimen/Manrope) | SIL OFL 1.1 | `fonts/`, unmodified. Licenses: `fonts/LICENSE-Fredoka.txt`, `fonts/LICENSE-Pacifico.txt`, `fonts/LICENSE-Manrope.txt`. |
| [Quicksand](https://fonts.google.com/specimen/Quicksand), [Orbitron](https://fonts.google.com/specimen/Orbitron), [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) | SIL OFL 1.1 | `fonts/`, unmodified. Reserved Font Names "Quicksand", "Orbitron" and "Press Start 2P". Licenses: `fonts/LICENSE-Quicksand.txt`, `fonts/LICENSE-Orbitron.txt`, `fonts/LICENSE-PressStart2P.txt`. |
| [Material Icons](https://fonts.google.com/icons) | Apache 2.0 | The media and interface icon paths in `qml/engine/Icon.qml` follow these designs. |
| Photos from [Wikimedia Commons](https://commons.wikimedia.org) | CC0 | Photo backgrounds of the built-in templates: sources and authors in `tools/template-assets/README.md`. |
| Pictures from the [Art Institute of Chicago](https://www.artic.edu), the [Cleveland Museum of Art](https://www.clevelandart.org) and [Wikimedia Commons](https://commons.wikimedia.org) | CC0 / public domain | Covers of the sample songs: titles and authors in `tools/template-assets/README.md`. |

Adwaita, Fantasque Sans Mono and Noto Serif were subset (characters outside Latin, Greek, Cyrillic
and common symbols removed) to keep the app small; song titles in other scripts fall back to your
system fonts. All the other fonts are shipped as released.
