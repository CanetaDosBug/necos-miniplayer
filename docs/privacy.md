# Browser extension privacy

Neco's Miniplayer reads the player on Spotify Web, YouTube Music, YouTube, SoundCloud,
Deezer, Apple Music and Tidal. Opening the popup also checks the active tab's URL locally
to tell you if a music tab needs reloading.

The extension connects only to `ws://127.0.0.1:47811` on this computer. It sends the browser
name and extension version when connecting, and the code you enter when pairing. When it connects
again, it and the app each prove they hold the pairing key without sending it, so another program
using that port gets nothing about your music. After pairing, it sends the app each music tab's ID, site, full page URL
(including any query string), title, artist, album, artwork URL, playback position, duration,
volume, mute, play, like, shuffle, repeat and seek availability as reported by the page.

The app can operate the site's own controls using your existing session. Likes change your
account on that site. The extension doesn't read passwords or cookies, record audio, or send
analytics. Spotify and YouTube Music can use the player's colors and font. Spotify can
also use its corner radius.

The extension stores the pairing token and color preference locally in the browser. It keeps
current tab details in memory. The app saves a fingerprint of the token and the browser name.
Use **Forget browsers** in the app to revoke pairing. Removing the extension clears its local
storage. The desktop app handles artwork, liked songs and optional features such as
[online lyrics](guide.md#lyrics) separately.
