# Neco's Miniplayer: the guide

[Back to the front page](../README.md)

## Using it

| On the floating player | |
|---|---|
| Drag the background | Move it to any monitor. It snaps to the screen edges. |
| Double-click the background | By default, show or hide **Shrink to a bubble**, **Hide the player**, **Menu** and, on resizable players, a resize grip |
| Right-click | **Switch player**, **Monitor**, **Music source**, **Liked songs…**, **Lock position**, **Click-through (ignore the mouse)**… |
| Middle click | Play / pause |
| Mouse wheel | Change the music app's volume by 5%, or the system volume if the app's stream can't be found |
| Ctrl + mouse wheel on the background | Resize the player (change the overall zoom for fixed sizes) |
| Mouse wheel on an interactive progress bar | Skip 5 seconds forward or back on a seekable track, or change the volume by 5% on a volume bar |

The menu also has **This song** (copy its name, or find it on Spotify, YouTube Music or YouTube)
and a **Sleep timer** that pauses the music in 15, 30, 60 or 90 minutes (a player can have a
moon button for it too).

In **Settings → Floating player → Window buttons**, the default is **As the player says**.
You can choose double-click, hover or never. The Window player also has its own bubble and hide buttons.
By default the player stays visible on pause. You can set it to hide after four seconds.

To bring it back after hiding it, click the tray icon or run `necos-miniplayer --toggle`.
On Windows and KDE with KGlobalAccel, **Ctrl+Alt+M** does the same. Change it in
**Settings → Floating player → Show or hide from anywhere**. Click the bubble to expand it.

Run `necos-miniplayer` followed by the options or files below. Use the app’s full path if needed.

| Command line | |
|---|---|
| `necos-miniplayer` | Start and open the gallery (if it is already running, only open the gallery) |
| `--tray` | Start without opening a window, the way it starts with the computer |
| `--toggle` | Show or hide the player |
| `--use turntable` or `--use "Record sleeve"` | Switch by ID or name and show the player |
| `--screen DP-1` | Move it to a monitor. Use a name from `--diagnose` |
| `--editor`, `--gallery` | Open the editor or the gallery |
| `--diagnose` | Print monitors, music apps and audio capture details, then exit |
| `--render skins/sleeve.neco --out player.png` | Save a PNG from the project folder. Repeat `--render` and give `--out` a folder for one PNG per player |
| With `--render` | Try `--art qml/engine/samples/odeon.webp` or `--no-art`, `--paused`, `--hover`, `--at 0.5` (halfway) or `--volume 0.3` (30%). Position and volume run from 0 to 1 |
| `--help` | All options, including render size, scale and animation frames |
| `file.neco`, `pack.necopack` | Import a player, or every player in a template pack |

To change the sample song details, run this from the project folder.

```bash
necos-miniplayer --render skins/sleeve.neco --out player.png --song "Title|Artist|Album"
```

## Music sources

**Settings → Music → Filter by app** is on by default. It remembers the apps it detects.
Tabs from the extension use their browser's rule.

- **Always** is the default for known music apps like Spotify, VLC, Rhythmbox and Elisa.
- **Only music** is the default for browsers and unknown apps. The player checks the site first.
  It accepts YouTube Music, Spotify Web and SoundCloud and skips sites like YouTube and TikTok.
  If it can't identify the site, it looks for an album or an artist ending in ` - Topic`.
- **Never**: the app is ignored.

To control a YouTube video, set the browser to **Always**, or install the
[extension](#browser-extension) and pick its tab under **Music source**. **Never** blocks even
a tab you pick yourself.

If the browser reports a video in place of a song and the filter skips it, the player keeps
the song on screen as paused. You may need to pause or close the video to resume the song.

![Music settings](sources.png)

## Browser extension

A browser usually gives the system one set of media controls for all its tabs. The extension
uses the site's own buttons and the account you're signed in to. Each supported tab with a
track becomes a source, like “Spotify (Brave)” or “YouTube Music (Brave)”. Right-click the
player and pick one under **Music source**, or leave **Automatic (whatever is playing)** on.
Spotify and YouTube Music can use the player's colors and, when available, its font. Spotify
also picks up the corner radius. Fonts you embed yourself stay in the player.

Without the extension, the browser's usual controls still work. Unavailable shuffle and repeat
buttons look faded, and the heart saves songs locally.

### Install

- **Chrome, Brave, Edge, Opera, Vivaldi**: open `chrome://extensions`, turn on **Developer
  mode**, click **Load unpacked** and pick the extension's folder.
- **Firefox** (121 or newer): open `about:debugging#/runtime/this-firefox`, click **Load Temporary
  Add-on** and pick `manifest.json` in that folder. Firefox forgets it when it closes.

In the installed app or AppImage, **Settings → Music → Extension folder** opens the folder. A browser installed as a Flatpak may
not see it: copy the folder to your Desktop or Downloads and load it from there.

### Pair

Under **Settings → Music → Browser extension**, leave **Connect to the browser extension**
on and click **Copy**. Open the extension
and paste the six-digit code. Each code works once and changes every ten minutes. Reload
any music tabs you already had open. Pairing survives restarts until you use **Forget browsers**
or remove the extension. A temporary Firefox install may need pairing again.

### Controls by site

| | Shuffle | Repeat | Like | Volume | Colors |
|---|---|---|---|---|---|
| Spotify | yes | yes | yes | yes | yes |
| YouTube Music | shuffles the queue once | yes | yes | yes | yes |
| YouTube | in playlists | loop video or repeat playlist | yes | yes | no |
| SoundCloud | yes | yes | unconfirmed | if available | no |
| Deezer, Tidal | unconfirmed | unconfirmed | unconfirmed | if available | no |
| Apple Music | unconfirmed | unconfirmed | no | if available | no |

“If available” means the extension tries the page's audio or video element. “Unconfirmed”
means there's code for the button but we haven't verified it while signed in.
If you use one of those sites, [tell us](https://github.com/CanetaDosBug/necos-miniplayer/issues).
Sites change their pages: when a button stops answering, say which site and which button. Each
site is a short file in `extension/content/sites/`.

Desktop apps don't need the extension. Shuffle and repeat work when the app offers them
through the system's media controls. The heart saves desktop songs in Neco's own list.

### Privacy

The extension connects to the app on this computer (`127.0.0.1`). After pairing, it shares
the full URL and playback details of supported music tabs. Likes can change your account on the site.
[Details](privacy.md).

## Lyrics

Add a **Lyrics** element to a player (or pick a player from the gallery's **Lyrics**
shelf) and turn on
Settings → Music → **Fetch lyrics online (lrclib.net)**. It's **off by default**.
With it on, the player or editor can request lyrics for a Lyrics layer or a layer that appears
depending on whether lyrics are available. [LRCLIB](https://lrclib.net) gets the title and
artist, plus the album and duration when the duration is known. On Linux, the cache is usually
in `~/.cache/necos-miniplayer/lyrics/`. The app clears entries unused for 180 days at startup.
It remembers a “not found” result for seven days.

By default, each line grows as you reach it, then shrinks and scrolls up. The words light up
as they're sung. The player uses word timing when it has it and estimates the pace otherwise.
Three dots fill up during long breaks. Lyrics without timing scroll slowly with the song.

In the editor, show up to four lines before the current line and six after it (one each by
default). Set both to zero to show just that line with a text transition. Long lines can wrap,
shrink or end in “…”. Try the sample song to see how it looks.

Choose how the words light up, from a smooth sweep to one word or a whole line at a time.
You can turn highlighting off, change the text color or put a **highlighter mark** behind it.
You can also adjust the colors of past and upcoming lines, scrolling speed and motion, spacing,
the current line's position, edge fades, blur, glow and capitalization.

**Settings → Music → Lyrics timing** shifts all songs by up to two seconds either way.
Right-click the player and open **This song → Lyrics** to adjust just this song in 0.25 s
steps (up to ten seconds either way). The app remembers the change. **Search for them again**
clears this song's cached result and asks LRCLIB again.

## Streaming (OBS)

Turn on **Settings → Music → Share what's playing with streaming apps**. Click **Open folder**
to see the files. The default is `~/.local/share/necos-miniplayer/now-playing/` on Linux or
`%LOCALAPPDATA%\necos-miniplayer\now-playing` on Windows.

- `now-playing.txt` holds `Artist — Title` on one UTF-8 line, or just the title if the artist
  is missing. It stays on pause and clears when there's no title.
- `now-playing.json` contains `title`, `artist`, `album`, `artUrl`, `player`, `text`, `playing`,
  `position` and `length` in seconds, and `updated` (UTC, ISO 8601). The position is a snapshot
  at that time. The file updates on track, source or playback status changes.

In OBS, under **Sources → +**, add **Text (GDI+)** on Windows or **Text (FreeType 2)** on Linux.
Tick **Read from file** and pick `now-playing.txt`. The app replaces each file in one step.

## Switch players automatically

Settings → Floating player → **Switch player automatically**: pick a player for each music app
("when the music comes from Spotify → Record sleeve") and, if you like, one for the night (from
22:00 to 07:00 → Dusk). An app rule takes priority over the night rule. If you pick a player
by hand, it stays until the source app changes or the night begins or ends. When no rule
applies, your own pick comes back. Stopping the music leaves the player as it is.

## Liked songs

Card, Controls, Teletext and FM tuner already have a heart. To add one, choose **Button** and set
**Action** to **Like (save to your liked songs)**. Open **Liked songs** (Ctrl+3 in the app)
to find songs from all your apps, look them up on Spotify, YouTube Music or YouTube, or
export a `.csv`. With the [extension](#browser-extension), the heart shows and changes the
like on supported sites. Removing a song from the list only removes the local copy.

![Liked songs](liked.png)

## Make your own player

Open **Players**, pick a template and hit **Customize**, or **New player**.
**Save** (Ctrl+S) makes a copy of a built-in player. After that it updates your copy.
**Preview on screen** (Ctrl+P) shows edits on the floating player. **Use this player**
(Ctrl+Enter) saves and switches to it. Press A to add a layer. There are 13 kinds.

**Try a song change** previews a transition without skipping your song. **Mouse over it**
lets you test layers that appear or disappear on hover. On freely resizable players, drag
**Try sizes** to test the layout without changing the design. Double-click it to go back.

![Adding an element](add-element.png)

| Element | What it does |
|---|---|
| **Shape** | 17 presets including a rectangle with separate corners, a squircle, a cloud, a ticket, a shape that changes on the beat and a blob that can dance to the music. You can also use an SVG path or an image mask. Fill with a color, gradient (including spinning conic), picture or blurred album cover. Borders can glow, spin or have moving dashes. **Glass & depth** adds shine, raised or sunken edges and inner glow. KDE can blur the window behind it. |
| **Album art** | Rounded rectangle or circle, optional shine, vinyl spin and a hole with adjustable color and size (4–60% of the shorter side). Switch covers instantly or choose one of eight transitions. Pick a fallback picture for missing covers. |
| **Text** | Use a system font, one of 15 bundled families or your own TTF or OTF. Adjust alignment, line height, outline and transitions. Long text can scroll, end in “…”, wrap, shrink or do both. See below for song and clock fields. |
| **Lyrics** | Synced lines, highlighting and breaks. See [Lyrics](#lyrics) for the limits and timing controls. |
| **Progress bar** | Song time, app or system volume as a bar, line, neon strip, wave, ring, dots or pixel blocks. Choose round or straight ends and top, middle or bottom placement on linear bars. Adjust the knob size (0.4–3) except on dots and blocks. |
| **Button** | Play/pause, skip, ±10 s, shuffle, repeat, system volume and mute, like, sleep timer, open the music app, shrink to a bubble, hide or open a menu. Use an icon or your own pictures for the normal, on and pressed states. Try a circle, rounded square, outline or glass orb and choose a press animation. |
| **Volume control** | An expanding slider, a pop-up, a fixed slider, a rotary knob (drawn or your own picture) or rising bars. Choose system or app volume. If the app's stream can't be found, the control falls back to system volume. |
| **Sound visualizer** | Bars, mirrored bars, waves, rays, pulsing rings, LED dots or an oscilloscope, with an optional rainbow effect. |
| **Bass orb** | A ball that pulses with the bass and can send out waves on the beat. |
| **Image or GIF** | PNG, animated GIF, WebP, SVG, crisp pixel art, 9-slice frames and tiles that slide like clouds or a road. Remove a background color, shift hues on the beat or make a GIF play only with music or speed up with the sound. It can also be a simple shape, like a heart or a star. |
| **Particles** | Sparkles, snow, bubbles, hearts, notes, stars, paws or **your own image**, bursting on the beats |
| **Lava** | Soft blobs that drift, swell with the music and melt into each other, like a lava lamp |
| **HTML and CSS** | Paste HTML and CSS, including gradients, keyframes, filters and pseudo-elements. Requires Qt WebEngine. |

**Text** accepts `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}`
`{status}` `{volume}` (system) and `{sleep}` (minutes left, blank when off). For the clock use
`{time}` `{date}` `{hour}` `{minute}` `{weekday}` `{day}` (the weekday, short) and `{ampm}` (blank
on a 24-hour clock). Words that belong to one of them go like this: `{artist?by }{artist}` leaves out
“by” when the song has no artist.

**Wrap and shrink to fit** stops at **Smallest size**. If the text still ends in “…”, hover over
the player to read it on one scrolling line. It goes back when you leave. Scrolling needs
animations running. This stays still with **Reduce motion** or in a resting gallery card.

Any layer can float, bounce, spin or pulse. It can grow, jump, turn, flash or glow with the
bass, mids, treble, overall volume, beats or a VU meter. You can add a glow, shadow or outline
(up to 8 px), set a click action and choose when it appears. Try showing a title for six seconds
at each song change and again on hover. Other options include playing, paused, mouse over or
away, with or without lyrics, and with or without a cover. For freely resizable players, choose
how a layer moves, stretches, scales or hides when space runs out.

**Follows the song** moves, turns, scales or fades a layer as the song plays or the app volume
changes. In FM tuner, the dial turns under a fixed needle. **From this point on (0 to 1)** and
**Until this point (0 to 1)** limit the movement to part of the range. With **Playing or paused**,
the record slides out of its sleeve on play and back in on pause. A VU needle can follow either
channel or both. Zero VU is about 71% of the way across. An animation set to move only while
music plays stops where it is. A spin slows down and picks up speed like a record.

**Printed as** gives covers and pictures a choice of black and white, big pixels, teletext
blocks, newspaper dots, engraving lines, two inks or a 1-bit screen. The last four let you
pick the ink and paper colors. Transparent paper shows what's behind the picture.

Click a color's square to choose another one: the player shows it as you do, next to the
colors it already has, and the eyedropper takes one from anywhere on the screen. Colors can
also follow the song: `auto:main`, `auto:second`, `auto:dark`, `auto:light` and `auto:text`
are picked from the album art, with smooth transitions. Or keep your colors and turn on
**Tint with album colors** (press Esc to deselect the layer, then open **On screen**). This
shifts the hues of your chosen colors while keeping lightness and grays.

### Sharing players

A `.neco` is a JSON file with the images, GIFs and imported fonts the layers use.
The limits are 40 MiB per player, 300 layers and 12 MiB per image or font you add.
Export it from the gallery or the editor (Ctrl+E in the editor). Import it with **Import**,
by double-clicking an associated file, by dropping it on the gallery, or by dropping it into the players folder:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins`

For safety, the HTML/CSS element runs **without JavaScript** and without network or file access.

**Template packs** (`.necopack`) are unencrypted ZIPs with `.neco` files in the root or in
folders. Use Store or Deflate. Import them with **Import**, a double-click if associated,
or by dropping them on the gallery (the players folder only takes single `.neco` files).
An unsafe path or a player that fails validation stops the whole import. Allow up to
100 players, 200 entries including folders, 120 MiB for the ZIP, 40 MiB per unpacked file
and 160 MiB unpacked in total.

From the folder with your players, run `python3 -m zipfile -c my-pack.necopack *.neco LICENSE README.md`
in a Linux shell. Leave out `LICENSE` or `README.md` if you don't have them.

## Desktop support

| | Always on top | Move between monitors | Global shortcut | Tray | Frosted glass |
|---|---|---|---|---|---|
| **KDE Plasma** | ✅ layer-shell on Wayland, window flag on X11 | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ with KWin blur |
| **Hyprland, Sway** | ✅ layer-shell | ✅ | bind `necos-miniplayer --toggle` | ✅ (with a tray bar) | — |
| **GNOME** | ✅ XWayland in a Wayland session | ✅ | add a custom shortcut running `necos-miniplayer --toggle` | needs tray support such as AppIndicator | — |
| **Windows 10/11** | ✅ hides by default when Windows reports a fullscreen app | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

The Linux rows assume a build with the optional desktop libraries. On Wayland, GNOME and
the AppImage normally use XWayland. On X11 and XWayland the window manager decides what
stays above fullscreen apps. The AppImage lacks the built-in shortcut, KDE blur and Qt
WebEngine. Bind a shortcut to the AppImage with `--toggle`.
