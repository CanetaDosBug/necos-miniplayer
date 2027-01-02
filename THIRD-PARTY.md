# Third-party components

| Component | License | Notes |
|---|---|---|
| [Qt 6](https://www.qt.io) (The Qt Company and Qt contributors) | LGPLv3 | Linked dynamically and unmodified. The Windows and AppImage downloads carry its libraries; their source code is at [download.qt.io](https://download.qt.io/official_releases/qt/). Qt WebEngine (optional, for the HTML/CSS element) is LGPLv3 too. |
| [LayerShellQt](https://invent.kde.org/plasma/layer-shell-qt), [KGlobalAccel](https://invent.kde.org/frameworks/kglobalaccel), [KWindowSystem](https://invent.kde.org/frameworks/kwindowsystem) (KDE contributors) | LGPL | Optional, Linux only. |
| PulseAudio client libraries (PulseAudio contributors) | LGPL | Optional Linux audio capture via `libpulse-simple`. |
| Visual C++ runtime and Direct3D shader compiler (Microsoft) | Microsoft's terms for redistributable files | Only in the Windows downloads, unmodified. |
| [Adwaita Sans and Adwaita Mono](https://gitlab.gnome.org/GNOME/adwaita-fonts) (Inter Project Authors, Rasmus Andersson, Renzhi Li, Jamie Gravendeel and Florian Müllner) | SIL OFL 1.1 | `fonts/`, subset to Latin, Greek, Cyrillic and symbols, and without the axis for very large sizes. License: `fonts/LICENSE-Adwaita.txt`. |
| [Libre Franklin](https://github.com/googlefonts/Libre-Franklin) (Libre Franklin Project Authors, including Pablo Impallari, Rodrigo Fuenzalida and Nhung Nguyen) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-LibreFranklin.txt`. |
| [League Gothic](https://github.com/theleagueof/league-gothic) (League Gothic Project Authors, The League of Moveable Type) | SIL OFL 1.1 | `fonts/`, only the full width of the variable font, and marked as the bold it is. License: `fonts/LICENSE-LeagueGothic.txt`. |
| [Libre Caslon Text](https://github.com/thundernixon/Libre-Caslon) (Libre Caslon Text Project Authors, including Pablo Impallari, Rodrigo Fuenzalida and Katja Schimmel) | SIL OFL 1.1 | `fonts/`, with the italic's tied "st" and "sp" left off. License: `fonts/LICENSE-LibreCaslonText.txt`. |
| [Noto Serif Display](https://notofonts.github.io) (Google, Monotype Design Team) | SIL OFL 1.1 | `fonts/`, only the condensed bold of the variable font. License: `fonts/LICENSE-NotoSerifDisplay.txt`. |
| [Chomsky](https://github.com/ctrlcctrlv/chomsky) (Fredrick R. Brennan and contributors) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-Chomsky.txt`. |
| [Courier Prime](https://github.com/quoteunquoteapps/CourierPrime) (Courier Prime Project Authors, Alan Dague-Greene and Quote-Unquote Apps) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-CourierPrime.txt`. |
| [Departure Mono](https://github.com/rektdeckard/departure-mono) (Helena Zhang) | SIL OFL 1.1 | `fonts/`, its dots measured anew by `tools/dot_font.py` (they are sharp at every size that is a multiple of 11). License: `fonts/LICENSE-DepartureMono.txt`. |
| [Bedstead](https://bjh21.me.uk/bedstead/) (Ben Harris) | CC0 | `fonts/`, its dots measured anew by `tools/dot_font.py`. License: `fonts/LICENSE-Bedstead.txt`. |
| [Fusion Pixel](https://github.com/TakWolf/fusion-pixel-font) (TakWolf, from Ark Pixel, Cubic 11, the M+ bitmap fonts, JF Dot and Galmuri by Lee Minseo) | SIL OFL 1.1 | `fonts/NecoPixel.ttf`: its usual Japanese, Korean and Chinese letters with larger dots, made by `tools/cjk_font.py`. License: `fonts/LICENSE-NecoPixel.txt`. |
| [Reenie Beanie](https://fonts.google.com/specimen/Reenie+Beanie) (James Grieshaber, Typeco), with the Cyrillic of [Caveat](https://github.com/googlefonts/caveat) (Caveat Project Authors, Pablo Impallari) | SIL OFL 1.1 | `fonts/NecoHand.ttf`: larger letters, a thicker line and the accents it lacked, made by `tools/hand_font.py`. Reserved Font Name "Reenie Beanie". License: `fonts/LICENSE-NecoHand.txt`. |
| [Selawik](https://github.com/microsoft/Selawik) (Microsoft, Aaron Bell) | SIL OFL 1.1 | `fonts/`, release 1.01. Reserved Font Name "Selawik". License: `fonts/LICENSE-Selawik.txt`. |
| [DSEG7 Classic](https://github.com/keshikan/DSEG) (keshikan) | SIL OFL 1.1 | `fonts/`, version 0.46. Reserved Font Name "DSEG". License: `fonts/LICENSE-DSEG.txt`. |
| [VT323](https://fonts.google.com/specimen/VT323) (VT323 Project Authors, Peter Hull) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-VT323.txt`. |
| [Comic Neue](https://fonts.google.com/specimen/Comic+Neue) (Comic Neue Project Authors, Craig Rozynski) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-ComicNeue.txt`. |
| [Manrope](https://fonts.google.com/specimen/Manrope) (Manrope Project Authors, Mikhail Sharanda) | SIL OFL 1.1 | `fonts/`. License: `fonts/LICENSE-Manrope.txt`. |
| [Material Icons](https://fonts.google.com/icons) (Google) | Apache 2.0 | The media and interface icon paths in `qml/engine/Icon.qml` follow these designs. |

The full license texts come with the app: in the `licenses` folder next to it on Windows, in
`share/licenses/necos-miniplayer` on Linux.

Adwaita was cut down to keep the app small; song titles in other scripts fall back to your
system's fonts (Japanese, Korean and Chinese ones on a pixel display to Neco Pixel). The Chat Noir player brings two fonts of its own, Chat Noir Initials and Chat Noir
Letters. They are Steinlen's lettering, traced from the poster listed below, with the missing
letters drawn to match, and they are CC0 like the poster.

## Other artwork and text

- The app's icon and the drawn cat that some players made with older versions use
  (`qml/engine/elements/CatSticker.qml`) were made for this project and are under its MIT license.
- Made for this project too, and CC0 1.0: the case and hinges of the Flip clock, the LCD player, its
  keys and its cassette, the color bars of Lower third, the canvas in Museum, the record and the seek
  strip of Teletext, and the controls and disc of Window.
- The sample lyrics in `qml/engine/Samples.js` are from Paul Verlaine's “Clair de lune”
  (1869, public domain). The sample songs are only names and times: there is no recording in the app.
- The AppStream metadata in `data/necos-miniplayer.metainfo.xml` is by CanetaDosBug, CC0 1.0.

## Pictures

These drawings, photos and prints appear in the players and on the sample covers.
The `credits.json` files in `tools/players/art/` and `qml/engine/samples/` describe the edits.
The Metropolitan Museum of Art supplied the photos of the Ogee frame, the violin and the
Hiroshige print. The Chat Noir scan is from the Rijksmuseum.

<!-- pictures: written by tools/templates.py -->
| Picture | Author | Licence | Where |
|---|---|---|---|
| [Mountain at dusk](https://opengameart.org/content/mountain-at-dusk-background) | Luis Zuno (ansimuz), 2015 | CC0-1.0 | Dusk |
| [Warped ocean view](https://opengameart.org/content/warped-ocean-view) | Luis Zuno (ansimuz), 2021 | CC0-1.0 | Ocean |
| [Violin](https://www.metmuseum.org/art/collection/search/503057) | Nicolò Amati, 1669 | CC0 | The Review |
| [Scolopendrium Vulgare (cyanotype)](https://clevelandart.org/art/1995.26) | Anna Atkins, 1852-54 | CC0 1.0 | cover of the sample song The Blue Danube |
| [Palais de Glace](https://www.artic.edu/artworks/218856) | Jules Chéret, 1891 | CC0 1.0 | cover of the sample song The Entertainer |
| [A&M Records 12" LP (Side 1)](https://commons.wikimedia.org/wiki/File:A%26M_Records_12%22_LP_(Side_1).jpg) | DiscoA340, 2023 | CC0 1.0 | Card; Bar; Cover; Controls; Turntable; Record sleeve |
| [walnut_veneer](https://polyhaven.com/a/walnut_veneer) | Jenelle van Heerden / Poly Haven, 2026 | CC0 1.0 | Record sleeve |
| [Pilgrimage to the Torinomachi Festival across the Ricefields of Asakusa (Asakusa tanbo Torinomachi mōde), from the series One Hundred Famous Views of Edo (Meisho Edo hyakkei)](https://www.metmuseum.org/art/collection/search/36539) | Utagawa Hiroshige, 1857 | CC0 | Cat at the window |
| [Mitsukuni Defying the Skeleton Spectre Invoked by Princess Takiyasha](https://commons.wikimedia.org/wiki/File:Mitsukuni_defying_the_skeleton_spectre_invoked_by_princess_Takiyasha.jpg) | Utagawa Kuniyoshi, c. 1844 | Public domain | cover of the sample song Danse macabre |
| [Flower Clouds](https://www.artic.edu/artworks/76395) | Odilon Redon, c. 1903 | CC0 1.0 | cover of the sample song Gymnopédie No. 1 |
| [Still Life with Flowers](https://www.artic.edu/artworks/110982) | Odilon Redon, 1905 | CC0 1.0 | cover of the sample song Maple Leaf Rag |
| [Flowers of a Hundred Worlds (Momoyogusa): Dancing (Odori)](https://clevelandart.org/art/1989.85.4) | Kamisaka Sekka, 1909 | CC0 1.0 | cover of the sample song Odeon |
| [Flowers of a Hundred Worlds (Momoyogusa): Flower-draped Carts](https://clevelandart.org/art/1989.85.2) | Kamisaka Sekka, 1909 | CC0 1.0 | cover of the sample song Corta-Jaca |
| [Tournée du Chat noir avec Rodolphe Salis](https://commons.wikimedia.org/wiki/File:Tourn%C3%A9e_du_Chat_noir_avec_Rodolphe_Salis,_RP-P-1969-78.jpg) | Théophile-Alexandre Steinlen, 1896 | CC0 | Chat Noir (poster and lettering for Chat Noir Initials and Chat Noir Letters) |
| [Fujiwara no Yasumasa Playing His Flute in the Moonlight](https://www.artic.edu/artworks/102619) | Tsukioka Yoshitoshi, about 1883 | CC0 1.0 | cover of the sample song Clair de lune |
| [Paper002](https://ambientcg.com/view?id=Paper002) | ambientCG, 2018 | CC0 1.0 | Spine; Cassette; Record sleeve; Cat at the window; Museum; The Review; Lyric sheet |
| [Paper005](https://ambientcg.com/view?id=Paper005) | ambientCG | CC0 | Lyric sheet |
| [Paper006 (brown kraft)](https://ambientcg.com/view?id=Paper006) | ambientCG, 2023 | CC0 1.0 | Spine; Record sleeve |
| [AGFA HR-S-90 Compact Cassette (1989)](https://commons.wikimedia.org/wiki/File:AGFA_HR-S-90_Compact_Cassette_(1989).svg) | Retired electrician, 2023 | CC0 1.0 | Cassette |
| [Epos 001 drawing](https://commons.wikimedia.org/wiki/File:Epos_001_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | Turntable |
| [Nakamichi 630 (matte black) drawing](https://commons.wikimedia.org/wiki/File:Nakamichi_630_(matte_black)_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | FM tuner; VU meters |
| [Nakamichi 700 (1973-1977, alt-1) drawing](https://commons.wikimedia.org/wiki/File:Nakamichi_700_(1973-1977,_alt-1)_drawing.svg) | Retired electrician, 2023 | CC0 1.0 | FM tuner; Cassette deck |
| [Noname compact cassette, black shell](https://commons.wikimedia.org/wiki/File:Noname_compact_cassette,_black_shell.svg) | Retired electrician, 2023 | CC0 1.0 | Cassette deck |
| [Uher CG330 VU meter dial (warm)](https://commons.wikimedia.org/wiki/File:Uher_CG330_VU_meter_dial_(warm).svg) | Retired electrician, 2023 | CC0 1.0 | VU meters |
| [Ogee frame](https://www.metmuseum.org/art/collection/search/461660) | Unknown maker, late 19th or early 20th century | CC0 | Museum |
<!-- /pictures -->
