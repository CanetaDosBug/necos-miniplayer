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
  open it later on Spotify, YouTube Music or YouTube, or export a `.csv`. With the
  [browser extension](#browser-extension), the ♥, shuffle and repeat also work on **Spotify Web,
  YouTube Music, YouTube and SoundCloud**, liking the song in the account you're signed in to
  there, and those sites take your player's colors.
- **Sing along.** A **Lyrics** element scrolls through the song's synced lyrics, lighting up
  the words as they are sung (from the free [LRCLIB](https://lrclib.net) library; off until you
  turn it on, see [Lyrics](#lyrics)).
- **Colors that follow the album.** Turn on **Tint with album colors** in a player and every
  color in it turns toward the album art's, song after song. Players can also **switch by
  themselves**: one for Spotify, another for the browser, a calm one at night.
- **For streamers.** Optional `now-playing.txt` / `now-playing.json` files for an
  [OBS text source](#streaming-obs).
- **Reacts to real sound.** It listens to what comes out of your speakers (PipeWire/PulseAudio,
  WASAPI loopback) and splits it into bass, mids, treble and beats. Spectrum visualizers, a
  bass orb that throws waves on every beat, shapes that **change form on the beat**, lava that
  melts with the music, and *any* element can dance.
- **Every change is a little show.** A new song can greet you with 20 effects (a glassy shine, a
  glitch, a burst of sparkles, a jelly wobble, big pixels…), titles change with 14 transitions
  (typewriter, decode, letters waving in, flip, blur…), covers with 9, and buttons have their own
  click effects and press animations. Strength, length and color are yours to pick, and
  **Try a song change** in the editor shows them while you design. Prefer things still?
  **Reduce motion** (Settings → General, on by itself if your desktop turns animations off)
  skips them and keeps the decorations still.
- **61 polished templates**, landscape, **square and portrait**: cute, futuristic, minimal,
  **seven to sing along to** (a **Lyrics Card**, a **karaoke TV** with the lyrics in white and
  blue filling in yellow, **film subtitles** for the bottom of the screen, a **notebook** with
  the lyrics on ruled lines and a pink highlighter, **Neco singing** in a comic speech bubble, a
  **bus destination sign** and a **ticker tape** for the edge of the screen), and
  a set straight out of the 2000s: **Frutiger Aero** glass and gloss, a late-90s window, a
  glossy early-2000s window, a see-through school binder, a hi-fi LCD, a pocket **MP3 player**
  with a cross-shaped pad, a portable **CD player**, a maximalist **Y2K chrome** player, the song on a
  glittery profile page and a **webcore** homepage with a hit counter. The photo templates use
  real public-domain photos (cherry blossoms, the sea through a porthole, a neon street, a lake
  at dusk…), and 14 fonts are bundled.
- **A real visual editor** to make your own, with the player at its real size on a cutting mat
  with pixel rulers: layers, snapping, undo/redo, copy/paste, live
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

![All 61 built-in templates](docs/templates.png)

| Players | Editor |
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
`kwindowsystem` (frosted glass on KDE), `qt6-websockets` (the [browser
extension](#browser-extension)) and `qt6-webengine` (the HTML/CSS element).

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
own, like the Terminal's [_] [≡] [x]): Settings → Floating player.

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
| `file.neco`, `pack.necopack` | Import a player, or every player in a template pack |

## Music sources

Browsers play a lot more than music. Settings → **Music** lists every app that has played
something, with a rule for each:

- **Always**: music apps (Spotify, VLC, Rhythmbox, Elisa…) start here.
- **Only music**: browsers start here. Songs that come with album info (YouTube Music, Spotify
  Web, SoundCloud…) show up; videos (YouTube, TikTok, Instagram…) don't, so they never replace
  the song you paused.
- **Never**: the app is ignored.

A browser has one set of media controls for all its tabs: if a video starts in the same browser
as your paused song, the player keeps showing the song instead of vanishing.

## Browser extension

Browsers tell the system what plays, but keep **shuffle, repeat and the like button** to
themselves: from outside, nobody can press them. The extension (in [`extension/`](extension))
runs inside the music site's tab and presses the site's own buttons when you press the player's,
with the account you're already signed in to there. No login, no token, nothing to authorize:
you press ♥ on the player and the song is liked on Spotify. It also paints Spotify and YouTube
Music with the colors, corners and font of the player you use (following the album colors when
the player does); the extension's window turns that off.

**Each tab is a source of its own**: with Spotify and YouTube Music open in the same browser,
the player's menu (right click → Music source) and Settings → Music list “Spotify (Brave)” and
“YouTube Music (Brave)”, so you pick the one you want; left on Automatic, the one playing wins.
Play, pause, skip, seek and the volume (the site's own volume slider, which moves along) go
straight to that tab too.

Without the extension, everything else works as before; with music from a browser, the
player's shuffle and repeat buttons are faded and a click says why, and the ♥ keeps the song in
Liked songs only.

**Install** (once):

- **Chrome, Brave, Edge, Opera, Vivaldi**: open `chrome://extensions` (or `brave://extensions`…),
  turn on **Developer mode**, click **Load unpacked** and pick the extension's folder.
- **Firefox** (121 or newer): open `about:debugging#/runtime/this-firefox`, click **Load
  Temporary Add-on…** and pick `manifest.json` in the extension's folder. Firefox only keeps
  unsigned extensions until it closes, so this has to be repeated after a restart (Firefox
  Developer Edition and Nightly can keep it with `xpinstall.signatures.required` set to `false`).

The folder: Settings → Music → **Extension folder** opens it. It is
`/usr/share/necos-miniplayer/extension` (or `~/.local/share/…` if you installed there) on Linux,
and the `extension` folder next to the app on Windows. Browsers installed as Flatpaks work too.

**Pair** (once per browser): click the extension's icon in the toolbar and type the code from
Settings → Music → **Browser extension** (or press **Copy** there and paste it: it pairs as soon as
it is pasted). A code pairs one browser and changes every 10 minutes; once paired, the browser
stays paired, through restarts of the app and the browser.

**Privacy**: the extension only talks to the app on your computer (`127.0.0.1`, port 47811),
never to a server. Only browser extensions can connect (a web page can't: its origin is
checked), and only after pairing; the app keeps just a fingerprint of each browser's key.
**Forget browsers** in Settings unpairs them all.

What works where (✅ tried on the real site · ⚠️ written but not tried, or partly · ❌ the site
has no such thing). Play, pause and skipping work on every site below; this is what the
extension adds on top:

| Where | Shuffle | Repeat | ♥ in your account | Site colors |
|---|---|---|---|---|
| **Spotify Web** | ⚠️ found by its test id; not tried signed in | ⚠️ read on the page signed out; pressing it not tried signed in | ⚠️ not tried signed in (unliking goes through Spotify's “Save in” menu) | ✅ |
| **YouTube Music** | ⚠️ shuffles the queue once: YouTube Music has no shuffle *mode* | ✅ off, all, one | ⚠️ read on the page; pressing needs an account, not tried | ✅ |
| **YouTube** | ✅ in playlists (there is none outside them) | ✅ playlist: off, all, one; single video: loop | ⚠️ read on the page; pressing needs an account, not tried | — |
| **SoundCloud** | ✅ | ✅ off, one, all | ⚠️ SoundCloud asks to sign in to play: not tried | — |
| **Deezer** | ⚠️ not tried (needs an account) | ⚠️ not tried | ⚠️ not tried | — |
| **Apple Music** (web) | ⚠️ not tried (needs an account) | ⚠️ not tried | ❌ (favorites live in a menu) | — |
| **Tidal** (web) | ⚠️ not tried (needs an account) | ⚠️ not tried | ⚠️ not tried | — |

The apps themselves don't need the extension:

| App | Shuffle | Repeat | ♥ |
|---|---|---|---|
| **Spotify** (desktop, Linux) | ✅ MPRIS | ✅ MPRIS | in Liked songs here only: Spotify doesn't let other programs like |
| **VLC, Rhythmbox, Strawberry, Elisa…** | when the player offers it over MPRIS (the button fades when it doesn't); not tried here | same | in Liked songs here |
| **Windows** apps | when the app offers it to Windows' media controls | same | in Liked songs here |

Sites change their pages from time to time: if a button stops responding after a site update,
please [open an issue](https://github.com/CanetaDosBug/necos-miniplayer/issues) saying which
site and which button. The adapters are short files in `extension/content/sites/`.

## Lyrics

Add a **Lyrics** element to a player (or pick one of the templates in the gallery's **Lyrics**
filter) and turn on
Settings → Music → **Fetch lyrics online (lrclib.net)**. It is **off by default**: only while it
is on, and only while lyrics are on screen (in the player or on the editor's stage), the song's
title, artist, album and length are sent to [LRCLIB](https://lrclib.net), a free and open lyrics
library. Lyrics that are found are kept on your computer (`~/.cache/necos-miniplayer/lyrics/` on
Linux), so a song is only looked up once.

The lyrics scroll like a list: each line glides up when the next one starts, grows while it is
sung and shrinks back after, and the sung part **lights up letter by letter** with a soft edge,
reaching the end of the line right when the singing does (word by word when the lyrics have word
timing; otherwise an estimate, so a line followed by a guitar solo doesn't light up over the whole
solo). Long breaks show three dots filling up; lyrics without timing scroll slowly with the song.
In the editor you choose how many lines show before and after the one being sung (0 and 0 = only
that line, changing with the text transitions and going on over more rows when it is long), how
the words light up (as sung, a smooth sweep, word by word, the whole line, or not at all) and
whether they change color or get a **highlighter mark** behind them, the colors of the lines to come and the ones
already sung, the scroll length and motion, line spacing, where the line being sung sits, faded
edges, fading or blurring the lines further away, glow, all caps and letter spacing. Sample lines
show how it looks.

Lyrics running ahead of the singing (or behind)? Settings → Music → **Lyrics timing** moves them
for every song, and the player menu → **This song → Lyrics** moves them 0.25 s at a time for that
song only (remembered), or **searches for them again**.

## Streaming (OBS)

Settings → Music → **Share what's playing with streaming apps** keeps two files up to date in a
folder (by default `~/.local/share/necos-miniplayer/now-playing/` on Linux,
`%LOCALAPPDATA%\necos-miniplayer\now-playing\` on Windows; **Open folder** shows it):

- `now-playing.txt`: `Artist — Title`, on one line (empty when nothing plays);
- `now-playing.json`: `title`, `artist`, `album`, `artUrl`, `player`, `position` and `length`
  (seconds), `playing`, and `updated` (when `position` was true).

In OBS: **Sources → + → Text (GDI+)** on Windows or **Text (FreeType 2)** on Linux, tick **Read
from file** and pick `now-playing.txt`. Both files are written all at once, so OBS never reads
half a title.

## Switch players automatically

Settings → Floating player → **Switch player automatically**: pick a player for each music app
("when the music comes from Spotify → Neon HUD") and, if you like, one for the night (from
22:00 to 07:00 → Midnight). The rules act when another app starts playing or the night begins
or ends; a player you pick by hand stays until then, and when no rule applies any more your own
pick comes back.

## Liked songs

Add a **♥ button** to your player (several templates have one), and find your likes in **Liked
songs** (Ctrl+3), from every app together, with links to look each one up on Spotify, YouTube
Music or YouTube, and a `.csv` export. Music apps don't let other programs like songs in your
account, so the list lives here; with the [browser extension](#browser-extension), the ♥ also
likes the song on the site playing it (Spotify Web, YouTube Music, YouTube, SoundCloud…) and
shows whether it already is.

## Make your own player

Open **Players**, pick a template and hit **Customize**, or **New player**. Every
player is made of layers, and there are 13 kinds of element:

| Element | What it does |
|---|---|
| **Shape** | 17 ready-made shapes (rectangle with **each corner rounded on its own**, squircle, cloud, scallop, sci-fi HUD, pixel art, ticket, speech bubble, heart, star…), a **shape that morphs on the beat** (floral, geometric, bubbly…), a blob that **dances with the music**, **any SVG path**, or a shape cut out by an image. Solid, linear, radial or **spinning conic** fills, images, the **blurred album art**. Solid, gradient or **spinning neon** borders, dashed, dotted or marching, with adjustable dash lengths. **Glass and depth**: a glossy sheen, 3D edges (soft or classic, raised or sunken), inner glow. **Frosted glass** on KDE. |
| **Album art** | Rectangle (any corner rounding) or circle, with a glassy sheen if you like; spins like vinyl, with a hole of any size and color; 9 transitions to the next cover (crossfade, slide, push, flip, spin, blur…); your own image when there is no art |
| **Text** | `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}` `{status}` `{time}` `{date}` `{volume}`, any font (14 are bundled, and you can embed your own), marquee, wrap, line height, outline; fades, slides or zooms to the next song |
| **Lyrics** | The song's synced lyrics, **scrolling** with as many lines before and after the one being sung as you like (or just that line, with the text transitions); words that **light up as they are sung**, letter by letter, in a color of their own or with a **highlighter mark**; dots during long breaks; any font |
| **Progress bar** | Bar, line, neon, **animated wave**, **ring**, dots, pixel blocks; song time, **the music app's volume** or the system volume; knob of any size |
| **Button** | Play/pause, previous/next, ±10 s, shuffle, repeat, volume, mute, **like**, **sleep timer**, open the music app, shrink to bubble, hide, open the menu… with a built-in icon **or your own image/GIF**; plain, circle, rounded, outline or a **glossy glass orb**; squish, bounce, pop, spin or jelly when pressed |
| **Volume control** | A button that grows into a slider, a button with a pop-up slider card, a slider that is always there, a **rotary knob** or a row of **rising bars**; controls only the music app (or the whole system) |
| **Sound visualizer** | Bars, mirrored, wave, rays, pulsing ring, LEDs, oscilloscope, rainbow |
| **Bass orb** | The ball that pulses with the bass and **sends out a wave on every beat** |
| **Image or GIF** | PNG, **animated GIF**, WebP, SVG; crisp pixel art; 9-slice frames; tiles; **remove a background color**; hue shifts on the beat; GIFs that only move while music plays or **speed up with the sound**; built-in stickers like the **kitty that wags its tail** |
| **Particles** | Sparkles, snow, bubbles, hearts, notes, stars, paws or **your own image**, bursting on the beats |
| **Lava** | Soft blobs that drift, swell with the music and melt into each other, like a lava lamp |
| **HTML and CSS** | **Paste HTML + CSS from sites like uiverse.io**: conic gradients, keyframes, filters, pseudo-elements… |

And on **any** element: animations (float, bounce, sway, swing, wiggle, shake, spin, pulse,
heartbeat, breathe, blink), **reactions to the sound** (grow, jump, turn, flash or glow with the
bass, mids, treble, volume or beats), when it shows up (always, only while playing, only while
paused, **only on hover**), what a click does, glow/shadow, and how it follows the player when
it is resized (stay left/right/centered, stretch or scale, hide when too small).

Colors can follow the song: `auto:main`, `auto:second`, `auto:dark`, `auto:light` and
`auto:text` are picked from the album art, with smooth transitions. Or keep your colors and turn
on **Tint with album colors** (click an empty spot of the stage → On screen): the whole palette
turns toward the album's color, keeping its light and dark tones, and grays stay gray.

### Sharing players

A player is a single `.neco` file (JSON, with its images, GIFs and fonts inside). Export it from
the gallery or the editor and send it to anyone; they import it with **Import**, by
double-clicking it, by dropping it on the gallery, or by dropping it into the players folder:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins\`

For safety, the HTML/CSS element runs **without JavaScript** and without network or file access.

**Template packs** (`.necopack`) carry several players at once: a plain ZIP with `.neco` files
(in folders or not) and, if you like, a `LICENSE` and a `README`. They import the same ways.
Every player in a pack is checked like a single `.neco`, and the whole pack is refused if any
file name points outside it, if a player is broken, or if it has more than 100 players or would
unpack to more than 160 MB. To make one: `zip -r my-pack.necopack *.neco LICENSE README.md`.

## Support and updates

The app can show a **Support Neco** button (window header, menu, Settings → About), check once a day
for a **new version** on GitHub, and link to the website and the issue tracker. The website and
issue links point to this repository unless set otherwise (empty = no link); the support button
and the update check are only in builds that set them:

```bash
cmake -S . -B build -DNECO_SUPPORT_URL=https://ko-fi.com/… \
      -DNECO_UPDATE_REPO=CanetaDosBug/necos-miniplayer \
      -DNECO_WEBSITE_URL=https://example.com -DNECO_ISSUES_URL=https://example.com/issues  # optional
```

`-DNECO_DISABLE_UPDATE_CHECK=ON` leaves the update check out (store and Flatpak builds are updated
by the store). People can turn the check off in Settings → General; it never downloads or
installs anything. See [docs/MONETIZATION.md](docs/MONETIZATION.md) for the plan behind it.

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
editor window, LRC lyrics parsing and line timing, the streaming files, the auto-switch rules,
version comparison for the update check, template packs (including hostile ones), and the
browser extension's bridge (who may connect, pairing, shuffle / repeat / ♥ reaching the tab, the
sites' colors).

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
