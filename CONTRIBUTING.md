# Contributing to Neco's Miniplayer

Thanks for wanting to help! Templates, translations, bug reports and code are all welcome.

## Reporting a bug

Please include:

- your OS and desktop (e.g. "CachyOS, KDE Plasma 6.5, Wayland" or "Windows 11 24H2");
- the output of `necos-miniplayer --diagnose`;
- what you did, what you expected, and what happened (a screenshot helps a lot).

## Sharing a template

Make it in the editor, export it as `.neco`, and open a pull request adding it to `skins/` (plus
its id to `kBuiltinOrder` and its name/description to `kTemplateStrings` in
`src/core/skinmanager.cpp`). Built-in templates should:

- fit a 390 × 198 canvas, so they preview at 1:1 in the gallery;
- use only the bundled fonts (Adwaita Sans, Adwaita Mono, Fantasque Sans Mono, Noto Serif) or no
  font at all;
- look good with and without album art, and with long titles (they scroll);
- not use the HTML/CSS element (it needs Chromium; keep the gallery light);
- contain only art you made yourself or that is under a license allowing redistribution.

## Translating

The UI is written in English. Translations live in `i18n/necos_<language>.ts`:

```bash
cmake --build build --target update_translations   # refresh the .ts files from the sources
linguist i18n/necos_pt_BR.ts                        # translate (or edit the XML)
```

To add a language, add its code to `I18N_TRANSLATED_LANGUAGES` and `TS_FILES` in
`CMakeLists.txt` and to `Localization::languages()` in `src/core/localization.cpp`.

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
