# Neco's Miniplayer: the guide

Everything the app does, one topic at a time. [Back to the front page](../README.md)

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
| `--render file.neco --out file.png` | Render a player to an image (thumbnails, docs). Repeat `--render` and give a folder to `--out` for one image each |
| `--render` with `--song "Title\|Artist\|Album"`, `--art file`, `--no-art`, `--paused`, `--hover`, `--at 0.5`, `--volume 0.3` | The same player with another song, in another moment (`--at`: how far along the song is, from 0 to 1) |
| `file.neco`, `pack.necopack` | Import a player, or every player in a template pack |

## Music sources

Browsers play a lot more than music. Settings → **Music** lists every app that has played
something, with a rule for each:

- **Always**: music apps (Spotify, VLC, Rhythmbox, Elisa…) start here.
- **Only music**: browsers start here. Songs that come with album info (YouTube Music, Spotify
  Web, SoundCloud…) show up; videos (YouTube, TikTok, Instagram…) don't, so they never replace
  the song you paused.
- **Never**: the app is ignored.

To control a YouTube video anyway, install the [extension](#browser-extension) and pick its tab
under **Music source**, or set the browser to **Always**.

A browser has one set of media controls for all its tabs: if a video starts in the same browser
as your paused song, the player keeps showing the song instead of vanishing.

![Music settings](sources.png)

## Browser extension

Browsers tell the system what plays, but keep shuffle, repeat and the like button to themselves,
and show only one tab however many are playing. The extension runs in the music site's tab and
presses the site's own buttons when you press the player's, with the account you are already
signed in to there. Each tab becomes a source of its own: "Spotify (Brave)", "YouTube Music
(Brave)". Pick one in the player's menu (right click, **Music source**), or leave it on Automatic.
It can also dress Spotify and YouTube Music in the colors, corners and font of your player.

Without it, music from a browser still shows up, with play, pause and skip. Shuffle and repeat
are faded, and the heart saves the song in the app's own list.

### Install

- **Chrome, Brave, Edge, Opera, Vivaldi**: open `chrome://extensions`, turn on **Developer
  mode**, click **Load unpacked** and pick the extension's folder.
- **Firefox** (121 or newer): open `about:debugging#/runtime/this-firefox`, click **Load Temporary
  Add-on** and pick `manifest.json` in that folder. Firefox forgets it when it closes.

Settings → Music → **Extension folder** opens the folder. A browser installed as a Flatpak may
not see it: copy the folder to your Desktop or Downloads and load it from there.

### Pair

Click the extension's icon. In the app, Settings → Music → **Browser extension** shows a code:
press **Copy** and paste it. This is done once per browser and survives restarts. **Forget
browsers** undoes it.

### What works where

| | Shuffle | Repeat | Like | Volume | Colors |
|---|---|---|---|---|---|
| Spotify | yes | yes | yes | yes | yes |
| YouTube Music | shuffles the queue once | yes | yes | yes | yes |
| YouTube | in playlists | yes | yes | yes | |
| SoundCloud | yes | yes | not confirmed | | |
| Deezer, Tidal | not confirmed | not confirmed | not confirmed | | |
| Apple Music | not confirmed | not confirmed | no | | |

"Not confirmed" means the code is there, but nobody has told us it works with a signed-in
account. If you use one of those, [tell us](https://github.com/CanetaDosBug/necos-miniplayer/issues).
Sites change their pages: when a button stops answering, say which site and which button. Each
site is a short file in `extension/content/sites/`.

The desktop apps don't need the extension. Spotify for Linux takes shuffle and repeat directly.
No desktop app lets others like a song, so there the heart saves to the app's own list.

### Privacy

The extension talks to the app on your computer (`127.0.0.1`) and to nothing else. Web pages
can't connect to the app, only extensions can, and only after pairing.
[Details](privacy.md).

## Lyrics

Add a **Lyrics** element to a player (or pick one of the templates in the gallery's **Lyrics**
filter) and turn on
Settings → Music → **Fetch lyrics online (lrclib.net)**. It is **off by default**: only while it
is on, and only while a player with lyrics is on screen (or on the editor's stage), the song's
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
22:00 to 07:00 → Night Building). The rules act when another app starts playing or the night begins
or ends; a player you pick by hand stays until then, and when no rule applies any more your own
pick comes back.

## Liked songs

Add a **heart button** to your player (several templates have one), and find your likes in **Liked
songs** (Ctrl+3), from every app together, with links to look each one up on Spotify, YouTube
Music or YouTube, and a `.csv` export. Music apps don't let other programs like songs in your
account, so the list lives here; with the [browser extension](#browser-extension), the heart also
likes the song on the site playing it (Spotify Web, YouTube Music, YouTube, SoundCloud…) and
shows whether it already is.

![Liked songs](liked.png)

## Make your own player

Open **Players**, pick a template and hit **Customize**, or **New player**. Every
player is made of layers, and there are 13 kinds of element:

![Adding an element](add-element.png)

| Element | What it does |
|---|---|
| **Shape** | 17 ready-made shapes (rectangle with **each corner rounded on its own**, squircle, cloud, scallop, sci-fi HUD, pixel art, ticket, speech bubble, heart, star…), a **shape that morphs on the beat** (floral, geometric, bubbly…), a blob that **dances with the music**, **any SVG path**, or a shape cut out by an image. Solid, linear, radial or **spinning conic** fills, images, the **blurred album art**. Solid, gradient or **spinning neon** borders, dashed, dotted or marching, with adjustable dash lengths. **Glass and depth**: a glossy sheen, 3D edges (soft or classic, raised or sunken), inner glow. **Frosted glass** on KDE. |
| **Album art** | Rectangle (any corner rounding) or circle, with a glassy sheen if you like; spins like vinyl, with a hole of any size and color; 9 transitions to the next cover (crossfade, slide, push, flip, spin, blur…); your own image when there is no art |
| **Text** | `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}` `{status}` `{time}` `{date}` `{volume}`, the clock in pieces (`{hour}` `{minute}` `{weekday}` and `{ampm}`, the local AM or PM on a 12-hour clock and empty on a 24-hour clock), any font (14 are bundled, and you can embed your own), line height, outline; a long title scrolls, ends in “…”, wraps, shrinks, or **wraps and shrinks until it fits its box** (as big as you say for a short one, never smaller than you say). If **Wrap and shrink to fit** still ends in “…”, hover over the player to read the whole text on one scrolling line. It goes back when you leave. This stays still with **Reduce motion** or in a resting gallery card. Text can sit at the top, middle or bottom of the box; fades, slides or zooms to the next song |
| **Lyrics** | The song's synced lyrics, **scrolling** with as many lines before and after the one being sung as you like (or just that line, with the text transitions); words that **light up as they are sung**, letter by letter, in a color of their own or with a **highlighter mark**; dots during long breaks; any font |
| **Progress bar** | Bar, line, neon, **animated wave**, **ring**, dots, pixel blocks; round or straight ends; in the middle of its box or along its top or bottom edge (a thin line flush with the side of the player that is still easy to click: the whole box is); song time, **the music app's volume** or the system volume; knob of any size |
| **Button** | Play/pause, previous/next, ±10 s, shuffle, repeat, volume, mute, **like**, **sleep timer**, open the music app, shrink to bubble, hide, open the menu… with a built-in icon **or your own images** (one more while it is on, another while it is pressed); plain, circle, rounded, outline or a **glossy glass orb**; squish, bounce, pop, spin or jelly when pressed |
| **Volume control** | A button that grows into a slider, a button with a pop-up slider card, a slider that is always there, a **rotary knob** (drawn, or a picture of one that turns) or a row of **rising bars**; controls only the music app (or the whole system) |
| **Sound visualizer** | Bars, mirrored, wave, rays, pulsing ring, LEDs, oscilloscope, rainbow |
| **Bass orb** | The ball that pulses with the bass and **sends out a wave on every beat** |
| **Image or GIF** | PNG, **animated GIF**, WebP, SVG; crisp pixel art; 9-slice frames; tiles, which can **slide along** like clouds or a road; **remove a background color**; hue shifts on the beat; GIFs that only move while music plays or **speed up with the sound**; built-in stickers like the **kitty that wags its tail** |
| **Particles** | Sparkles, snow, bubbles, hearts, notes, stars, paws or **your own image**, bursting on the beats |
| **Lava** | Soft blobs that drift, swell with the music and melt into each other, like a lava lamp |
| **HTML and CSS** | **Paste HTML + CSS from sites like uiverse.io**: conic gradients, keyframes, filters, pseudo-elements… |

And on **any** element: animations (float, bounce, sway, swing, wiggle, shake, spin, pulse,
heartbeat, breathe, blink), **reactions to the sound** (grow, jump, turn, flash or glow with the
bass, mids, treble, volume or beats), when it shows up (always, only while playing, only while
paused, **only on hover**, only when the song has lyrics or only when it has none), what a click does, glow/shadow, an outline as thick as you like (letters that read over any wallpaper), and how it follows the player when
it is resized (stay left/right/centered, stretch or scale, hide when too small).

**Follows the song** makes an element move, turn, grow or fade little by little instead of dancing.
Put it where it starts, say how far it goes, and it gets there when the song ends (or when the
volume is all the way up). That is how a cassette winds its tape, how a needle crosses the dial of a
tuner and how a knob made of a picture turns. *From* and *until* keep it to a part of the song, like a
sunset in the last third. Choose **Playing or paused** (`follow.source` set to `playing`) to slide a
record out of its sleeve when music starts and back in when it pauses or stops. It starts in place
and takes 700 ms to ease between 0 (paused or stopped) and 1 (playing). It can also be the needle of a **VU meter**, for both sides or one of them:
0 VU is at 0.7 of the way, and it moves as lazily as a real one. An animation that only moves while
music plays stops where it is; a spin slows down and picks up speed like a record.

**Printed as** turns the album art or an image into newspaper dots, an engraving, two inks, a 1-bit
screen, big pixels or teletext, in the ink and on the paper you pick (see-through paper shows what is
behind it).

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
(in folders or not) and, if you like, a `LICENSE` and a `README`. Import them with **Import**, a
double-click or by dropping them on the gallery (the players folder only takes single `.neco` files).
Every player in a pack is checked like a single `.neco`, and the whole pack is refused if any
file name points outside it, if a player is broken, or if it has more than 100 players or would
unpack to more than 160 MB. To make one: `zip -r my-pack.necopack *.neco LICENSE README.md`.

## Desktop support

| | Always on top | Move between monitors | Global shortcut | Tray | Frosted glass |
|---|---|---|---|---|---|
| **KDE Plasma** (Wayland/X11) | ✅ layer-shell | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ |
| **Hyprland, Sway** (wlroots) | ✅ layer-shell | ✅ | bind `necos-miniplayer --toggle` | ✅ (with a tray bar) | — |
| **GNOME** | ✅ (runs through XWayland) | ✅ | add a custom shortcut running `necos-miniplayer --toggle` | needs the AppIndicator extension | — |
| **Windows 10/11** | ✅ (hides over fullscreen games/videos) | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

That is the installed app. The AppImage goes through XWayland on every Linux desktop, without
Ctrl+Alt+M or frosted glass: bind a shortcut to the AppImage with `--toggle`.
