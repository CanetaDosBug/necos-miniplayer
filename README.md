# Neco's Miniplayer

A small music player that floats over your desktop and looks however you like: a cassette, a
record in its sleeve, a flip clock, a newspaper's front page. For Linux and Windows. Free and open
source.

[Português (Brasil)](README.pt-BR.md)

![Six of the players, moving with the music](docs/demo.gif)

It doesn't play music itself. It shows and controls what is already playing: Spotify, YouTube Music,
SoundCloud, VLC and almost anything else with media controls. Videos are left out, so that a clip
never takes the place of your song, until you [say otherwise](docs/guide.md#music-sources).

## Get it

**Windows 10 and 11**: download the installer or the portable zip from
[Releases](https://github.com/CanetaDosBug/necos-miniplayer/releases).

**Linux** (x86-64): download the AppImage from the same page, make it executable and open it. On Arch,
CachyOS and other relatives there is a package:

```bash
git clone https://github.com/CanetaDosBug/necos-miniplayer.git
cd necos-miniplayer/packaging/arch
makepkg -si
```

The package has what the AppImage can't carry: the native overlay on Wayland (the AppImage goes
through XWayland) and, on KDE, the Ctrl+Alt+M shortcut and frosted glass. With `qt6-webengine`
installed it also draws the HTML and CSS element. For the AppImage, make a shortcut in your system's
settings that runs it with `--toggle`.

**Browser**: with the [extension](docs/guide.md#browser-extension), shuffle, repeat, like and
volume reach Spotify, YouTube and YouTube Music in the tab you choose. Spotify and YouTube Music
can also wear your player's colors.

## Pick a player

There are 25, and every one can be taken apart in the editor. The photographs, prints and pixel art
in them are free for anyone to use, and [THIRD-PARTY.md](THIRD-PARTY.md) says who made what.

![All 25 built-in players](docs/templates.jpg)

## Or make one

![The editor](docs/editor.png)

Players are made of layers: shapes, text, album art, buttons, synced lyrics, visualizers that
move with the sound, GIFs, HTML and CSS. A finished player is one `.neco` file you can send
to a friend.

## Good to know

- Drag it anywhere, to another monitor too. Double-click it for its window buttons, right-click
  for the menu, turn the wheel for the volume of the music app.
- It keeps out of the way of fullscreen games and videos, and goes away when there is no music to show.
- Hidden it? Click the tray icon or press Ctrl+Alt+M (Windows and KDE).
- It rests when the music is paused. There is a **Reduce motion** switch too.
- No account, no tracking. It goes online to get the album cover (when the music app only gives its
  web address), to look for a new version once a day (you can turn that off) and, only if you turn
  them on, for lyrics: the song's title, artist, album and length go to [LRCLIB](https://lrclib.net).

The [guide](docs/guide.md) covers everything else: music sources, lyrics, OBS, switching players
by app or time of day, sharing, command line.

## Build it

You need CMake 3.21, a C++17 compiler and Qt 6.8 or newer (Base, Declarative, SVG, Image Formats,
ShaderTools, Tools, WebSockets, Wayland).

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
ctest --test-dir build --output-on-failure
cmake --install build --prefix ~/.local
```

These are optional, and each adds one thing: `libpulse` (visuals that react to the sound),
`layer-shell-qt` (native overlay on Wayland), `kglobalaccel` (global shortcut on KDE),
`kwindowsystem` (frosted glass on KDE), `qt6-webengine` (the HTML and CSS element).

## Help out

Players, translations, bug reports and code are welcome. Start with
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Built with [Qt](https://www.qt.io) (LGPLv3). Fonts, photos and icons are listed in
[THIRD-PARTY.md](THIRD-PARTY.md). Not affiliated with Spotify, YouTube or any other service.
