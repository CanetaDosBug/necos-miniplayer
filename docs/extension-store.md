# Neco's Miniplayer browser extension

## English listing

**Neco's Miniplayer**

Control music tabs from Neco's Miniplayer. Like songs, shuffle and repeat on supported sites.

Requires the Neco's Miniplayer desktop app for Linux or Windows. Open Settings → Music →
Browser extension in the app and paste the code into the extension. Reload any music tabs
you had open before installation.

Each tab appears as a separate source. Choose a song in the popup to bring its tab forward,
even in another window. Playback controls depend on the site. Likes use the account already
signed in there. Spotify and YouTube Music can also use the player's colors and font.

Pairing shares music tab URLs, song details and playback state with the app on this computer.
The extension connects only to 127.0.0.1. See [Privacy](privacy.md).

## Português do Brasil

**Neco's Miniplayer**

Controle as abas de música pelo Neco's Miniplayer. Curta músicas, ative o aleatório e repita faixas nos sites compatíveis.

Você precisa do Neco's Miniplayer pra Linux ou Windows. No app, vá em Configurações →
Música → Extensão do navegador e cole o código na extensão. Recarregue as abas de música
que já estavam abertas antes da instalação.

Cada aba aparece como uma fonte de música. Clique numa música na extensão pra trazer a aba
pra frente, mesmo que ela esteja em outra janela. Os controles variam de um site pro outro.
As curtidas vão pra conta que você já usa no site. No Spotify e no YouTube Music também
dá pra usar as cores e a fonte do player.

Ao parear, você compartilha os links das abas de música, os dados das faixas e o estado da
reprodução com o app neste computador. A extensão só se conecta a 127.0.0.1.
Veja a [política de privacidade](privacy.md).

## Single purpose

Connect supported music tabs to the local desktop player so the user can see and control
each tab from that player. Site styling mirrors the selected player's appearance.

## Permissions

| Permission | English | Português do Brasil |
| --- | --- | --- |
| `storage` | Keep the pairing token and site color preference across restarts. | Guardar a chave do pareamento e a preferência de cores ao fechar o navegador. |
| `alarms` | Wake the background to reconnect when the app returns. | Tentar a conexão de novo em segundo plano quando o app voltar. |
| `activeTab` | On opening the popup, check whether the current music tab needs a reload. | Ao abrir a extensão, conferir se é preciso recarregar a aba de música atual. |

Content scripts run only on the seven HTTPS hosts below. Each reads the site's player
and uses its controls. All paths match because playback can continue across page changes.
The extension requests no general `tabs` permission or separate host permissions.

| Host | Player access |
| --- | --- |
| `open.spotify.com` | Read the now-playing bar, use playback controls and the Save in menu, apply optional styling. |
| `music.youtube.com` | Read and control the player bar, shuffle the queue and apply optional styling. |
| `www.youtube.com` | Read the video and playlist, use playback, like and playlist controls. |
| `soundcloud.com` | Read and control the playback bar, including likes, shuffle and repeat. |
| `www.deezer.com` | Read the player bar and use available playback and favorite buttons. |
| `music.apple.com` | Read the player bar and use transport, shuffle and repeat buttons. |
| `listen.tidal.com` | Read the footer player and use available playback and favorite buttons. |

## Building for review

Run `node --test tests/extension/` and `python3 tools/package_extension.py` from the project root.
The version comes from `extension/manifest.json`. Upload the matching archive from `dist/`.

- `necos-extension-chrome-<version>.zip` uses a service worker.
- `necos-extension-firefox-<version>.zip` uses background scripts and Firefox 140+ built-in
  consent. The declarations cover tab URLs (`browsingActivity`), metadata (`websiteContent`), and
  playback and like state (`websiteActivity`). The recipient is the desktop app on the same
  computer. The pairing code and key belong to the app, not to any account of the person.
- For local development, the unpacked directory retains both background entries and the
  Firefox 121 minimum. The pairing screen explains the transfer before a code is entered.

See [cross-browser backgrounds](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/manifest.json/background),
[Chrome tab permissions](https://developer.chrome.com/docs/extensions/reference/api/tabs),
[Mozilla's transmission policy](https://extensionworkshop.com/documentation/publish/add-on-policies/)
and [Firefox consent categories](https://extensionworkshop.com/documentation/develop/firefox-builtin-data-consent/).
