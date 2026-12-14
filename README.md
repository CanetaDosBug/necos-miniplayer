# Neco's Miniplayer 🐱🎵

**A floating music mini player you can make look like anything** — cute, futuristic, minimal,
pixel art, with your own GIFs, with CSS from [uiverse.io](https://uiverse.io)… — and share with
anyone as a single `.neco` file.

[![CI](https://github.com/CanetaDosBug/necos-miniplayer/actions/workflows/ci.yml/badge.svg)](https://github.com/CanetaDosBug/necos-miniplayer/actions/workflows/ci.yml)
![Linux](https://img.shields.io/badge/Linux-KDE%20·%20GNOME%20·%20Hyprland%20·%20Sway-ff8fc7)
![Windows](https://img.shields.io/badge/Windows-10%20·%2011-b07cff)
![License: MIT](https://img.shields.io/badge/license-MIT-7ee0a8)

[Português (Brasil)](README.pt-BR.md)

![Four of the built-in players, moving to the music](docs/demo.gif)

## Highlights

- **Works with what you already listen to.** Spotify, YouTube, YouTube Music, Spotify Web and
  SoundCloud in your browser, VLC, Rhythmbox, Elisa, Windows Media Player… On Linux it speaks
  MPRIS; on Windows it reads the same media controls as the volume flyout. It finds what is
  playing by itself.
- **Really floating, and out of your way.** It stays above your windows, but fullscreen games
  and videos cover it. Drag it anywhere, **even to another monitor**; it snaps to screen edges.
  Click-through, lock, size and opacity are a click away.
- **Gone in a second, back in a second.** Shrink it to a little **bubble**, hide it with the
  button that shows up on hover, a click on the tray icon, or the global shortcut
  **Ctrl+Alt+M**. It can also hide itself when nothing is playing.
- **Reacts to real sound.** It listens to what comes out of your speakers (PipeWire/PulseAudio,
  WASAPI loopback) and splits it into bass, mids, treble and beats. Spectrum visualizers, a
  bass orb that throws waves on every beat, and *any* element can dance.
- **27 polished templates**, and a full **visual editor** to make your own: layers, snapping,
  undo/redo, copy/paste, live preview on screen, drag & drop of images, GIFs, SVGs and fonts,
  and keyboard shortcuts for everything (press **F1**).
- **Light.** Animations pause while the music is paused, audio is only captured when a player
  needs it, and the HTML engine only loads if a player uses it.
- **Sharp everywhere.** Text and shapes stay crisp at any size, zoom and screen scaling
  (including fractional scaling like 110%).
- English and Brazilian Portuguese.

## Built-in players

![All 27 built-in templates](docs/templates.png)

| My players | Editor |
|---|---|
| ![Gallery](docs/gallery.png) | ![Editor](docs/editor.png) |

| Add elements | Keyboard shortcuts (F1) |
|---|---|
| ![Add element](docs/add-element.png) | ![Shortcuts](docs/shortcuts.png) |

## Install

### Windows 10 / 11

Download **`NecosMiniplayer-<version>-Setup.exe`** from the
[Releases](https://github.com/CanetaDosBug/necos-miniplayer/releases) page and run it (no admin
rights needed). There is also a portable `.zip`.

### Arch Linux, CachyOS, Manjaro, EndeavourOS

```bash
git clone https://github.com/CanetaDosBug/necos-miniplayer.git
cd necos-miniplayer/packaging/arch
makepkg -si
```

### Any Linux, from source

You need CMake ≥ 3.21, a C++17 compiler and Qt ≥ 6.8 (Base, Declarative, SVG, ShaderTools,
Tools, Wayland). Optional but recommended: `libpulse` (sound-reactive visuals),
`layer-shell-qt` (always on top on Wayland), `kglobalaccel` (global shortcut on KDE),
`kwindowsystem` (frosted glass on KDE) and `qt6-webengine` (the HTML/CSS element).

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
sudo cmake --install build
```

## Using it

| On the floating player | |
|---|---|
| Drag | Move it (to any monitor). It snaps to the screen edges. |
| Hover | Buttons to **shrink it to a bubble**, **hide it** and open the **menu** |
| Right click | Menu: switch player, monitor, music source, lock, click-through… |
| Middle click | Play / pause |
| Mouse wheel | System volume |
| Double click | Open the music app |

**Bringing it back** after hiding it: click the tray icon, press **Ctrl+Alt+M** (change it in
Settings), or run `necos-miniplayer --toggle`. A click on the bubble expands it again.

| Command line | |
|---|---|
| `necos-miniplayer` | Start (or open the gallery if it is already running) |
| `--toggle` | Show or hide the player |
| `--use neon-hud` | Switch player (by id or name) |
| `--screen DP-1` | Move the player to a monitor |
| `--editor`, `--gallery` | Open the editor or the gallery |
| `--diagnose` | Print what the app sees: monitors, music apps, audio capture |
| `--render file.neco --out file.png` | Render a player to an image (thumbnails, docs) |
| `file.neco` | Import a player |

## Make your own player

Open **My players**, pick a template and hit **Customize**, or **Create from scratch**. Every
player is made of layers, and there are 10 kinds of element:

| Element | What it does |
|---|---|
| **Shape / frame** | 17 ready-made shapes (cloud, scallop, sci-fi HUD, pixel art, ticket, speech bubble, heart, star…), **any SVG path**, or a shape cut out by an image. Solid, linear, radial or **spinning conic** fills, images, the **blurred album art**. Solid, gradient or **spinning neon** borders, dashed, dotted or marching. **Frosted glass** on KDE. |
| **Album art** | Rounded, circle or square; spins like vinyl; your own image when there is no art |
| **Text** | `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}` `{status}` `{time}` `{date}` `{volume}`, any font (four are bundled, and you can embed your own), marquee, wrap, outline |
| **Progress bar** | Bar, line, neon, **animated wave**, **ring**, dots, pixel blocks; song time **or system volume** |
| **Button** | Play/pause, previous/next, ±10 s, shuffle, repeat, volume, mute, open the music app, shrink to bubble… with a built-in icon **or your own image/GIF** |
| **Sound visualizer** | Bars, mirrored, wave, rays, pulsing ring, LEDs, oscilloscope, rainbow |
| **Bass orb** | The ball that pulses with the bass and **sends out a wave on every beat** |
| **Image / GIF / sticker** | PNG, **animated GIF**, WebP, SVG; crisp pixel art; 9-slice frames; tiles; **remove a background color**; hue shifts on the beat; GIFs that only move while music plays or **speed up with the sound**; built-in stickers like the **kitty that wags its tail** |
| **Particles** | Sparkles, snow, bubbles, hearts, notes, stars, paws or **your own image**, bursting on the beats |
| **HTML/CSS** | **Paste HTML + CSS from sites like uiverse.io**: conic gradients, keyframes, filters, pseudo-elements… |

And on **any** element: animations (float, bounce, sway, swing, wiggle, shake, spin, pulse,
heartbeat, breathe, blink), **reactions to the sound** (grow, jump, turn, flash or glow with the
bass, mids, treble, volume or beats), when it shows up (always, only while playing, only while
paused, **only on hover**), what a click does, and glow/shadow.

Colors can follow the song: `auto:main`, `auto:second`, `auto:dark`, `auto:light` and
`auto:text` are picked from the album art, with smooth transitions.

### Sharing players

A player is a single `.neco` file (JSON, with its images, GIFs and fonts inside). Export it from
the gallery or the editor and send it to anyone; they import it with **Import .neco**, by
double-clicking it, or by dropping it into the players folder:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins\`

For safety, the HTML/CSS element runs **without JavaScript** and without network or file access.

## Desktop support

| | Always on top | Move between monitors | Global shortcut | Tray | Frosted glass |
|---|---|---|---|---|---|
| **KDE Plasma** (Wayland/X11) | ✅ layer-shell | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ |
| **Hyprland, Sway** (wlroots) | ✅ layer-shell | ✅ | bind `necos-miniplayer --toggle` | ✅ (with a tray bar) | — |
| **GNOME** | ✅ (runs through XWayland) | ✅ | add a custom shortcut running `necos-miniplayer --toggle` | needs the AppIndicator extension | — |
| **Windows 10/11** | ✅ (hides over fullscreen games/videos) | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

## Building and testing

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
ctest --test-dir build --output-on-failure
```

The tests cover the player format and its validation, the audio analyzer (FFT bands, beat
detection), media control against fake MPRIS players on a private D-Bus, dragging between
monitors on a virtual two-monitor layout, every built-in template rendering, the editor
(undo/redo, layers, copy/paste) and real key presses in the editor window.

## Contributing

Templates, translations, bug reports and code are all welcome: see
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Built with [Qt](https://www.qt.io) (LGPLv3). Bundled fonts: Adwaita Sans and
Adwaita Mono (SIL OFL 1.1), Fantasque Sans Mono (SIL OFL 1.1), Noto Serif (Apache 2.0); media and
interface icons follow the Material Icons designs (Apache 2.0). See
[THIRD-PARTY.md](THIRD-PARTY.md).
