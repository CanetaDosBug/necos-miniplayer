# Earning something from Neco's Miniplayer

A realistic plan for the owner: the app stays free and open source (MIT), and people who enjoy it
get easy, honest ways to give back or to buy extras. Nothing here needs accounts inside the app,
payment code, DRM or tracking. What the app already has is listed next to each idea, with what
you still have to do.

## Decided (December 2026)

Open source on GitHub, **pay what you want on itch.io** (free minimum, a small suggested price). The
page's texts, cover and list of files are in [`packaging/itch/`](../packaging/itch/page.md). Template
packs can follow on the same page once people are using the app. The rest below is kept as options.

## The short version

| Channel | Who pays | Already in the app | What you do |
|---|---|---|---|
| Donations (GitHub Sponsors, Ko-fi) | fans, anytime | "Support Neco ♥" button, menu item, About button, one gentle note after the 3rd own player | Open the accounts, set `NECO_SUPPORT_URL`, fill in `.github/FUNDING.yml` |
| Paid convenience listings (Microsoft Store, itch.io pay-what-you-want) | people who like one-click installs | Windows installer and portable zip from CI; `NECO_DISABLE_UPDATE_CHECK` for store builds | Store accounts, listing pages, upload the builds |
| Flathub | Linux users, via its donation link | AppStream metainfo with screenshots, releases, OARS, `<url>`s | Write the Flatpak manifest, add `<url type="donation">` |
| Template packs (`.necopack`) | people who want more looks | Import from the gallery, drag & drop, double click, command line; strict checks | Make packs, sell them DRM-free on Ko-fi / itch.io |
| Streamer kit | streamers | Now-playing files for OBS, Lyrics element, album tint | A pack of stream-friendly players + a short guide |
| Creator catalog (later) | template makers and buyers | `.necopack` format, `.neco` validation | A web page listing packs; maybe a revenue share |

## 1. Donations

- **GitHub Sponsors** (no fees for personal accounts) and **Ko-fi** (one-off tips, memberships,
  and a shop for packs). Pick one main link for the app; the other can live in `FUNDING.yml`.
- **In the app** (all hidden until a link is set at build time):
  - a heart button in the gallery's top bar, "Support Neco ♥" in the tray/player menu and a
    button in Settings → About;
  - **one** gentle note after someone saves their third own player, with "Not now". It never
    shows again, whatever they click.
- **What you do**
  1. Create the account(s).
  2. Build releases with `-DNECO_SUPPORT_URL=https://ko-fi.com/<you>` (or your Sponsors page).
     The About page's website and issue links default to this repository (`NECO_WEBSITE_URL`,
     `NECO_ISSUES_URL`); the CI also passes the repository's own update-check setting.
  3. Uncomment and fill in `.github/FUNDING.yml` (it only has commented examples).
  4. Add `<url type="donation">` to `data/necos-miniplayer.metainfo.xml` (there is a TODO).

## 2. Paid convenience listings

The app stays free on GitHub; a store listing sells **convenience** (one-click install, automatic
updates, supporting the author). That is common and fair for MIT software.

- **Microsoft Store**: an MSIX of the same build. Build it with `-DNECO_DISABLE_UPDATE_CHECK=ON`
  (the store updates it). A one-time developer account is needed.
- **itch.io**: upload the Windows installer/zip and a Linux AppImage or tarball as
  **pay-what-you-want** with a $0 minimum, or a small suggested price. itch.io lets you set its
  revenue share (it can be 0%).
- Say clearly on the page that the app is free and open source, and link the repository.

## 3. Flathub

- Flathub doesn't sell apps, but shows a **donate** button from the metainfo's donation URL.
- Already done: `data/necos-miniplayer.metainfo.xml` validates with
  `appstreamcli validate --no-net` and has releases, screenshots (pointing at `docs/` on GitHub —
  pin them to a tag when releasing, see the TODO), `<developer>`, `<supports>` and OARS.
- To do: a Flatpak manifest (KDE runtime has Qt 6), build with `-DNECO_DISABLE_UPDATE_CHECK=ON`,
  and submit. The app ID in the metainfo (`io.github.necos_miniplayer`) has to match what you
  can verify on Flathub (a GitHub-based ID needs the GitHub account/organization).

## 4. Template packs (`.necopack`)

The best fit for this app: people already love trying looks.

- **Format**: a plain ZIP renamed `.necopack` with `.neco` players and, optionally, `LICENSE` and
  `README`. The app imports every player in it (file dialog, drag & drop on the gallery, double
  click, command line), checks each one like any `.neco` (numbers clamped, unknown things
  dropped), and refuses the whole pack if a name points outside it, a player is broken, or it is
  too big (100 players, 160 MB unpacked).
- **Sell DRM-free** on Ko-fi Shop or itch.io: a buyer downloads the file and keeps it. Some
  sharing will happen; that is fine — packs are cheap, and buyers pay for new looks and to support
  you. Don't add license checks to the app (it is MIT: anyone could remove them anyway).
- **Ideas**: seasonal packs (spooky, winter), aesthetics (Y2K, cottagecore, vaporwave), a
  "streamer" pack, an "aero classics" pack, packs made with guest artists.
- Make them with the editor and `zip -r my-pack.necopack *.neco LICENSE README.md`; check them
  with `python3 tools/lint_templates.py my-pack/*.neco` while designing.

## 5. Streamer kit

- In the app: **Share what's playing with streaming apps** (`now-playing.txt` / `.json` for OBS
  Text sources and widgets), the **Lyrics** element, **Tint with album colors**, and free-resizing
  players that work as overlays.
- To sell: a pack of stream-sized players (lower-thirds, lyric bars, a "now playing" card) plus a
  one-page OBS setup guide with screenshots. Pay-what-you-want on itch.io works well here.

## 6. Later: a creator catalog

When there are enough packs: a simple website (static pages are enough) listing packs from you
and from other creators, each sold wherever its creator likes. A revenue share needs a contract
and a payment platform that does payouts (itch.io bundles, Gumroad, Lemon Squeezy…); keep it out
of the app itself, which can just link to the catalog.

## Licensing notes (read before selling anything)

- **The app is MIT.** Anyone may redistribute or even sell builds. What you sell is convenience,
  support and content made by you. Keep the copyright notice in builds you ship.
- **Premium packs are not part of the repository** and get their own license, written by you
  (e.g. "personal use; don't redistribute"). Put it in the pack's `LICENSE`. Don't commit paid
  packs to this repository: everything in it is MIT.
- **Bundled fonts (SIL Open Font License)** may be embedded in players you sell (a `.neco` embeds
  fonts as files) as long as the font's OFL license text goes along with the pack, but a font may
  never be **sold on its own**. (Noto Serif is Apache 2.0: include its license too.)
- **Reserved Font Names**: several bundled fonts reserve their names — **Selawik, DSEG, Quicksand,
  Orbitron, Press Start 2P** (check `THIRD-PARTY.md` for the rest). Never ship a *modified* version
  of those fonts under those names (subsetting or editing counts as modifying). Embed them
  unchanged, or rename modified ones.
- **Photos**: the templates' photos are CC0 / public domain, so they are fine in paid packs. For
  any other photo, check its license allows commercial use.
- **Icons**: media and interface icons follow the Material Icons designs (Apache 2.0): keep the
  Apache NOTICE/attribution (`THIRD-PARTY.md`) with builds.
- **Qt** is used under the **LGPLv3** and must stay **dynamically linked** (as the builds do now),
  with Qt's license notices shipped and a way to swap the Qt libraries — true for the Windows
  zip/installer and for Linux packages. Static linking would need a commercial Qt license or
  shipping object files.
- **Trademarks**: consider registering "Neco's Miniplayer" (and the cat logo) in the places you
  sell. In listings and screenshots, **don't use third-party trademarks** — no Spotify or YouTube
  logos, no Windows/Apple logos or OS names in product names or icons. Saying "works with Spotify"
  in plain text is fine; making it look endorsed is not.
- **Taxes and payments**: the platforms above handle payments and VAT for digital goods in most
  countries (check each one); you still declare the income where you live.
