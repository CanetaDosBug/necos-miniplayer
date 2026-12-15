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
- **Out of the way until you want it.** Its window buttons (shrink to a **bubble**, hide, menu,
  resize) stay hidden so the player looks clean: **double-click** it to show them. Or hide it
  with a click on the tray icon or the global shortcut **Ctrl+Alt+M**. By default it only shows
  up while music is playing or paused.
- **No more videos taking over.** A muted TikTok or a YouTube video in another tab won't replace
  the song you paused: per app, choose **always**, **only music** or **never** (see
  [Music sources](#music-sources)).
- **Volume of the music app only.** The mouse wheel on the player, and the volume buttons and
  sliders, change Spotify's (or the browser's) volume, not your whole system's.
- **Likes from any app.** A ♥ button saves the song to your **Liked songs**, wherever it plays;
  open it later on Spotify, YouTube Music or YouTube, or export a `.csv`.
- **Reacts to real sound.** It listens to what comes out of your speakers (PipeWire/PulseAudio,
  WASAPI loopback) and splits it into bass, mids, treble and beats. Spectrum visualizers, a
  bass orb that throws waves on every beat, shapes that **change form on the beat**, lava that
  melts with the music, and *any* element can dance.
- **Every change is a little show.** A new song can greet you with 20 effects (a glassy shine, a
  glitch, a burst of sparkles, a jelly wobble, big pixels…), titles change with 14 transitions
  (typewriter, decode, letters waving in, flip, blur…), covers with 9, and buttons have their own
  click effects and press animations. Strength, length and color are yours to pick, and
  **Try a song change** in the editor shows them while you design.
- **53 polished templates**, landscape, **square and portrait**: cute, futuristic, minimal, and
  a set straight out of the 2000s: **Frutiger Aero** glass and gloss, a late-90s window, an
  early-2000s blue title bar, a hi-fi LCD, a pocket **MP3 player** with a click pad, a portable
  **CD player**, a maximalist **Y2K chrome** player, the song on a glittery profile page and a
  **webcore** homepage with a hit counter. The photo templates use real public-domain photos
  (cherry blossoms, a starry lake, a neon street, a city at night…), and 14 fonts are bundled.
- **A real visual editor** to make your own: layers, snapping, undo/redo, copy/paste, live
  preview on screen, drag & drop of images, GIFs, SVGs and fonts, per-corner rounding, and
  **glass and depth for any shape** (a glossy sheen, soft or classic 3D edges, raised or sunken,
  inner glow), with shadows you can soften and move anywhere. Ctrl + wheel zooms where the mouse
  is, the middle button (or Space + drag) moves the canvas, and its edges drag to resize it.
  Keyboard shortcuts for everything (press **F1**). Star your favorites to keep them one click
  away in the player's menu.
- **Any size you like.** Players can be fixed, zoom as a whole, or resize freely with a layout
  that adapts (like constraints in Figma). Drag the corner grip or use Ctrl + mouse wheel. Like a
  real window, frames and title bars keep their corners and their buttons keep their size: only
  what is inside adapts.
- **Light.** Animations pause while the music is paused, audio is only captured when a player
  needs it, and the HTML engine only loads if a player uses it.
- **Sharp everywhere.** Text and shapes stay crisp at any size, zoom and screen scaling
  (including fractional scaling like 110%).
- English and Brazilian Portuguese.

## Built-in players

![All 53 built-in templates](docs/templates.png)

| My players | Editor |
|---|---|
| ![Gallery](docs/gallery.png) | ![Editor](docs/editor.png) |

| Add elements | Keyboard shortcuts (F1) |
|---|---|
| ![Add element](docs/add-element.png) | ![Shortcuts](docs/shortcuts.png) |

| Music sources | Liked songs |
|---|---|
| ![Music sources](docs/sources.png) | ![Liked songs](docs/liked.png) |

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
| Double click | Show the window buttons: **shrink to a bubble**, **hide**, **menu** and a resize grip |
| Right click | Menu: favorite players, monitor, music source, liked songs, lock, click-through… |
| Middle click | Play / pause |
| Mouse wheel | Volume of the music app (the system volume if the app can't be found) |
| Ctrl + mouse wheel | Make the player bigger or smaller |
| Mouse wheel on a progress bar | Skip 5 seconds forward or back |

The menu also has **This song** (copy its name, or find it on Spotify, YouTube Music or YouTube)
and a **sleep timer** that pauses the music in 15, 30, 60 or 90 minutes (a player can have a
moon button for it too).

The window buttons can also show up on hover, never, or be left to each player (some have their
own, like the Terminal's traffic lights): Settings → Floating player.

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

## Music sources

Browsers play a lot more than music. Settings → **Music sources** lists every app that has played
something, with a rule for each:

- **Always**: music apps (Spotify, VLC, Rhythmbox, Elisa…) start here.
- **Only music**: browsers start here. Songs that come with album info (YouTube Music, Spotify
  Web, SoundCloud…) show up; videos (YouTube, TikTok, Instagram…) don't, so they never replace
  the song you paused.
- **Never**: the app is ignored.

A browser has one set of media controls for all its tabs: if a video starts in the same browser
as your paused song, the player keeps showing the song instead of vanishing.

## Liked songs

Music apps don't let other programs like songs in your account, so Neco's Miniplayer keeps its
own list, from every app together: add a **♥ button** to your player (several templates have
one), and find your likes in **Liked songs** (Ctrl+3), with links to look each one up on
Spotify, YouTube Music or YouTube, and a `.csv` export.

## Make your own player

Open **My players**, pick a template and hit **Customize**, or **Create from scratch**. Every
player is made of layers, and there are 12 kinds of element:

| Element | What it does |
|---|---|
| **Shape / frame** | 17 ready-made shapes (rectangle with **each corner rounded on its own**, squircle, cloud, scallop, sci-fi HUD, pixel art, ticket, speech bubble, heart, star…), a **shape that morphs on the beat** (floral, geometric, bubbly…), a blob that **dances with the music**, **any SVG path**, or a shape cut out by an image. Solid, linear, radial or **spinning conic** fills, images, the **blurred album art**. Solid, gradient or **spinning neon** borders, dashed, dotted or marching, with adjustable dash lengths. **Glass and depth**: a glossy sheen, 3D edges (soft or classic, raised or sunken), inner glow. **Frosted glass** on KDE. |
| **Album art** | Rectangle (any corner rounding) or circle, with a glassy sheen if you like; spins like vinyl, with a hole of any size and color; 9 transitions to the next cover (crossfade, slide, push, flip, spin, blur…); your own image when there is no art |
| **Text** | `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}` `{status}` `{time}` `{date}` `{volume}`, any font (14 are bundled, and you can embed your own), marquee, wrap, line height, outline; fades, slides or zooms to the next song |
| **Progress bar** | Bar, line, neon, **animated wave**, **ring**, dots, pixel blocks; song time, **the music app's volume** or the system volume; knob of any size |
| **Button** | Play/pause, previous/next, ±10 s, shuffle, repeat, volume, mute, **like**, **sleep timer**, open the music app, shrink to bubble, hide, open the menu… with a built-in icon **or your own image/GIF**; plain, circle, rounded, outline or a **glossy glass orb**; squish, bounce, pop, spin or jelly when pressed |
| **Volume control** | A button that grows into a slider, a button with a pop-up slider card, a slider that is always there, a **rotary knob** or a row of **rising bars**; controls only the music app (or the whole system) |
| **Sound visualizer** | Bars, mirrored, wave, rays, pulsing ring, LEDs, oscilloscope, rainbow |
| **Bass orb** | The ball that pulses with the bass and **sends out a wave on every beat** |
| **Image / GIF / sticker** | PNG, **animated GIF**, WebP, SVG; crisp pixel art; 9-slice frames; tiles; **remove a background color**; hue shifts on the beat; GIFs that only move while music plays or **speed up with the sound**; built-in stickers like the **kitty that wags its tail** |
| **Particles** | Sparkles, snow, bubbles, hearts, notes, stars, paws or **your own image**, bursting on the beats |
| **Liquid / lava** | Soft blobs that drift, swell with the music and melt into each other, like a lava lamp |
| **HTML/CSS** | **Paste HTML + CSS from sites like uiverse.io**: conic gradients, keyframes, filters, pseudo-elements… |

And on **any** element: animations (float, bounce, sway, swing, wiggle, shake, spin, pulse,
heartbeat, breathe, blink), **reactions to the sound** (grow, jump, turn, flash or glow with the
bass, mids, treble, volume or beats), when it shows up (always, only while playing, only while
paused, **only on hover**), what a click does, glow/shadow, and how it follows the player when
it is resized (stay left/right/centered, stretch or scale, hide when too small).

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
detection), media control against fake MPRIS players on a private D-Bus (including the source
filter and likes), dragging between monitors on a virtual two-monitor layout, every built-in
template rendering, album art fitting its frame at any zoom, morphing shapes staying in their
box, resize constraints, the editor (undo/redo, layers, copy/paste) and real key presses in the
editor window.

The built-in templates are generated by `tools/templates.py` and checked by
`tools/lint_templates.py`, which measures every element against the real outline of its panel
(cloud valleys, ticket notches, rounded and cut corners) and flags tight spacing, off-center
content, overlapping controls and text boxes too short for their font.

## Contributing

Templates, translations, bug reports and code are all welcome: see
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Built with [Qt](https://www.qt.io) (LGPLv3). Bundled fonts: Adwaita Sans and
Adwaita Mono (SIL OFL 1.1), Fantasque Sans Mono (SIL OFL 1.1), Noto Serif (Apache 2.0); media and
interface icons follow the Material Icons designs (Apache 2.0). See
[THIRD-PARTY.md](THIRD-PARTY.md).
