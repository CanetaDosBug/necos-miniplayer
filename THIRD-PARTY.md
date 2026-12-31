# Third-party components

| Component | License | Notes |
|---|---|---|
| [Qt 6](https://www.qt.io) | LGPLv3 | Linked dynamically. Qt WebEngine (optional, for the HTML/CSS element) is LGPLv3 too. |
| [LayerShellQt](https://invent.kde.org/plasma/layer-shell-qt), [KGlobalAccel](https://invent.kde.org/frameworks/kglobalaccel), [KWindowSystem](https://invent.kde.org/frameworks/kwindowsystem) | LGPL | Optional, Linux only. |
| [Adwaita Sans and Adwaita Mono](https://gitlab.gnome.org/GNOME/adwaita-fonts) | SIL OFL 1.1 | `fonts/`, subset to Latin, Greek, Cyrillic and symbols. License: `fonts/LICENSE-Adwaita.txt`. |
| [Libre Franklin](https://github.com/googlefonts/Libre-Franklin) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-LibreFranklin.txt`. |
| [League Gothic](https://github.com/theleagueof/league-gothic) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-LeagueGothic.txt`. |
| [Libre Caslon Text](https://github.com/thundernixon/Libre-Caslon) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-LibreCaslonText.txt`. |
| [Noto Serif Display](https://notofonts.github.io) | SIL OFL 1.1 | `fonts/`, only the condensed bold of the variable font. License: `fonts/LICENSE-NotoSerifDisplay.txt`. |
| [Chomsky](https://github.com/ctrlcctrlv/chomsky) (Fredrick Brennan) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-Chomsky.txt`. |
| [Courier Prime](https://github.com/quoteunquoteapps/CourierPrime) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-CourierPrime.txt`. |
| [Departure Mono](https://github.com/rektdeckard/departure-mono) (Helena Zhang) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-DepartureMono.txt`. |
| [Bedstead](https://bjh21.me.uk/bedstead/) (Ben Harris) | CC0 | `fonts/`, unmodified. License: `fonts/LICENSE-Bedstead.txt`. |
| [Selawik](https://github.com/microsoft/Selawik) (Microsoft) | SIL OFL 1.1 | `fonts/`, unmodified (release 1.01). Reserved Font Name "Selawik". License: `fonts/LICENSE-Selawik.txt`. |
| [DSEG7 Classic](https://github.com/keshikan/DSEG) (keshikan) | SIL OFL 1.1 | `fonts/`, unmodified (0.46). Reserved Font Name "DSEG". License: `fonts/LICENSE-DSEG.txt`. |
| [VT323](https://fonts.google.com/specimen/VT323) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-VT323.txt`. |
| [Comic Neue](https://fonts.google.com/specimen/Comic+Neue) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-ComicNeue.txt`. |
| [Manrope](https://fonts.google.com/specimen/Manrope) | SIL OFL 1.1 | `fonts/`, unmodified. License: `fonts/LICENSE-Manrope.txt`. |
| [Material Icons](https://fonts.google.com/icons) | Apache 2.0 | The media and interface icon paths in `qml/engine/Icon.qml` follow these designs. |

The Adwaita fonts were subset (characters outside Latin, Greek, Cyrillic and common symbols removed)
to keep the app small; song titles in other scripts fall back to your system fonts. The others are
shipped as released.

## Pictures

The built-in players and the sample songs use these drawings, photos and prints. All of them are
CC0 or in the public domain; they were cropped, recoloured or taken apart for the players (the
`credits.json` next to each picture says what changed).

<!-- pictures: written by tools/templates.py -->
<!-- /pictures -->
