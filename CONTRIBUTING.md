# Contributing to Neco's Miniplayer

Thanks for wanting to help! Players, translations, bug reports and code are all welcome.

## Reporting a bug

Please include:

- your OS and desktop (e.g. "CachyOS, KDE Plasma 6.5, Wayland" or "Windows 11 24H2");
- the output of `necos-miniplayer --diagnose`;
- what you did, what you expected, and what happened (a screenshot helps a lot).

## Sharing a player

Made one in the editor? Export it as `.neco` and send it to anyone, or open an issue with it.

The app itself comes with few players, on purpose, so a new one has to bring an idea that none of
them has. They are not exported from the editor: each is a short Python file in `tools/players/`
with its pictures in `tools/players/art/<name>/` (start from one that is there; `kit.py` has the
helpers). Add its name to `ORDER` in `tools/templates.py`, then:

```bash
python3 tools/templates.py        # writes skins/, the lists in the C++ code and the picture credits
python3 tools/lint_templates.py   # finds overlaps, cut text, small buttons and missing credits
```

What we look for:

- one idea, carried through, that still works with a long title, a Japanese title, no album art and
  a white or a black wallpaper behind it;
- 390 × 264 at most (264 × 360 upright, 96 × 360 for a strip), and as few KB as it can be;
- the bundled typefaces, buttons of 26 px or more, text of 11 px or more;
- no HTML/CSS element: it needs a whole browser engine in memory;
- pictures that anyone may use and sell (CC0, public domain, or your own), each with its source and
  licence in the `credits.json` next to it.

## Translating

The UI is written in English. Translations live in `i18n/necos_<language>.ts`:

```bash
cmake --build build --target update_translations   # refresh the .ts files from the sources
linguist i18n/necos_pt_BR.ts                        # translate (or edit the XML)
```

The names and layer names of the built-in players are translated too (contexts `Templates` and
`Layers`), so a player opened in the editor speaks the app's language.

To add a language, add its code to `I18N_TRANSLATED_LANGUAGES` and `TS_FILES` in
`CMakeLists.txt` and to `Localization::languages()` in `src/core/localization.cpp`.

## The browser extension

It lives in `extension/`, one short file per site in `extension/content/sites/`. Load the folder
unpacked and reload it after a change. Its tests need only Node:

```bash
node --test tests/extension/
```

Configure the app with `-DNECO_SOURCE_PATHS=ON` to have its **Extension folder** button find the
sources when you run it from the build folder.

## Code

- C++17 and Qt 6.8+. The core lives in `src/core` (one class per concern), the platform
  integrations in `src/core/platform`, the QML engine that draws players in `qml/engine`, and the
  app UI in `qml/ui`.
- Match the surrounding style; comments explain *why*, not *what*.
- Every user-visible string goes through `qsTr()` / `tr()` (or `QT_TR_NOOP` in `Schema.js`).
- Run the tests before sending a pull request:

```bash
cmake -S . -B build && cmake --build build -j && ctest --test-dir build --output-on-failure
```
