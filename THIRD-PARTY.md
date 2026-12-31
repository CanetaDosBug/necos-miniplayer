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
| Picture | Author | Licence | Where |
|---|---|---|---|
| [Mountain at dusk](https://opengameart.org/content/mountain-at-dusk-background) | Luis Zuno (ansimuz), 2015 | CC0-1.0 | Dusk |
| [Warped ocean view](https://opengameart.org/content/warped-ocean-view) | Luis Zuno (ansimuz), 2021 | CC0-1.0 | Ocean |
| [Scolopendrium Vulgare (cyanotype)](https://clevelandart.org/art/1995.26) | Anna Atkins, 1852-54 | CC0 1.0 | cover of the sample song The Blue Danube |
| [Courier Prime](https://github.com/quoteunquoteapps/CourierPrime) | The Courier Prime Project Authors, 2015 | OFL 1.1 | Lyric sheet |
| [Palais de Glace](https://www.artic.edu/artworks/218856) | Jules Chéret, 1891 | CC0 1.0 | cover of the sample song The Entertainer |
| [A&M Records 12" LP (Side 1)](https://commons.wikimedia.org/wiki/File:A%26M_Records_12%22_LP_(Side_1).jpg) | DiscoA340, 2023 | CC0 1.0 | Turntable; Record sleeve |
| [walnut_veneer](https://polyhaven.com/a/walnut_veneer) | Jenelle van Heerden / Poly Haven, 2026 | CC0 1.0 | Record sleeve |
| [Pilgrimage to the Torinomachi Festival across the Ricefields of Asakusa (Asakusa tanbo Torinomachi mōde), from the series One Hundred Famous Views of Edo (Meisho Edo hyakkei)](https://www.metmuseum.org/art/collection/search/36539) | Utagawa Hiroshige, 1857 | CC0 | Cat at the window |
| [Mitsukuni Defying the Skeleton Spectre Invoked by Princess Takiyasha](https://commons.wikimedia.org/wiki/File:Mitsukuni_defying_the_skeleton_spectre_invoked_by_princess_Takiyasha.jpg) | Utagawa Kuniyoshi, c. 1844 | Public domain | cover of the sample song Danse macabre |
| [Flower Clouds](https://www.artic.edu/artworks/76395) | Odilon Redon, c. 1903 | CC0 1.0 | cover of the sample song Gymnopédie No. 1 |
| [Still Life with Flowers](https://www.artic.edu/artworks/110982) | Odilon Redon, 1905 | CC0 1.0 | cover of the sample song Maple Leaf Rag |
| [Flowers of a Hundred Worlds (Momoyogusa): Dancing (Odori)](https://clevelandart.org/art/1989.85.4) | Kamisaka Sekka, 1909 | CC0 1.0 | cover of the sample song Odeon |
| [Flowers of a Hundred Worlds (Momoyogusa): Flower-draped Carts](https://clevelandart.org/art/1989.85.2) | Kamisaka Sekka, 1909 | CC0 1.0 | cover of the sample song Corta-Jaca |
| [Grand Piano](https://www.metmuseum.org/art/collection/search/503056) | John Broadwood & Sons, 1827 | CC0 | The Review |
| [Tournée du Chat noir avec Rodolphe Salis](https://commons.wikimedia.org/wiki/File:Tourn%C3%A9e_du_Chat_noir_avec_Rodolphe_Salis,_RP-P-1969-78.jpg) | Théophile-Alexandre Steinlen, 1896 | CC0 | Chat Noir |
| [Fujiwara no Yasumasa Playing His Flute in the Moonlight](https://www.artic.edu/artworks/102619) | Tsukioka Yoshitoshi, about 1883 | CC0 1.0 | cover of the sample song Clair de lune |
| [Paper002](https://ambientcg.com/view?id=Paper002) | ambientCG | CC0 | Cat at the window; Museum; The Review; Lyric sheet |
| [Paper002 (grey board)](https://ambientcg.com/view?id=Paper002) | ambientCG, 2018 | CC0 1.0 | Spine; Record sleeve |
| [Paper005](https://ambientcg.com/view?id=Paper005) | ambientCG | CC0 | Lyric sheet |
| [Paper006 (brown kraft)](https://ambientcg.com/view?id=Paper006) | ambientCG, 2023 | CC0 1.0 | Spine; Record sleeve |
| [AGFA HR-S-90 Compact Cassette (1989)](https://commons.wikimedia.org/wiki/File:AGFA_HR-S-90_Compact_Cassette_(1989).svg) | Retired electrician, 2023 | CC0 1.0 | Cassette |
| [Epos 001 drawing](https://commons.wikimedia.org/wiki/File:Epos_001_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | Turntable |
| [Nakamichi 630 (matte black) drawing](https://commons.wikimedia.org/wiki/File:Nakamichi_630_(matte_black)_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | FM tuner; VU meters |
| [Nakamichi 700 (1973-1977, alt-1) drawing](https://commons.wikimedia.org/wiki/File:Nakamichi_700_(1973-1977,_alt-1)_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | Cassette deck |
| [Noname compact cassette, black shell](https://commons.wikimedia.org/wiki/File:Noname_compact_cassette,_black_shell.svg) | Retired electrician, 2023 | CC0 1.0 | Cassette deck |
| [Uher CG330 VU meter dial (warm)](https://commons.wikimedia.org/wiki/File:Uher_CG330_VU_meter_dial_(warm).svg) | Retired electrician, 2023 | CC0 1.0 | VU meters |
| [Ogee frame](https://www.metmuseum.org/art/collection/search/461660) | Unknown maker, late 19th or early 20th century | CC0 | Museum |
<!-- /pictures -->
