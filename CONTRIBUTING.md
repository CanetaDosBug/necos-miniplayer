# Contributing to Neco's Miniplayer

Thanks for wanting to help! Templates, translations, bug reports and code are all welcome.

## Reporting a bug

Please include:

- your OS and desktop (e.g. "CachyOS, KDE Plasma 6.5, Wayland" or "Windows 11 24H2");
- the output of `necos-miniplayer --diagnose`;
- what you did, what you expected, and what happened (a screenshot helps a lot).

## Sharing a template

Make it in the editor, export it as `.neco`, and open a pull request adding it to `skins/`. Then
run the two template tools:

```bash
python3 tools/templates.py        # regenerates the built-in templates and syncs the C++ lists
python3 tools/lint_templates.py   # checks spacing and layout of every template
```

The first one also adds your template to the gallery order and marks its name, description and
layer names for translation in `src/core/skinmanager.cpp` (add it to `ORDER` in
`tools/templates.py` to choose where it shows up). The linter measures each element against the
real outline of its panel (cloud valleys, ticket notches, rounded and cut corners) and flags tight
spacing, off-center content, overlapping controls and text boxes too short for their font.

Built-in templates should:

- pass the linter;
- fit a 390 × 264 canvas (a slim bar for the edge of the screen, up to 96 wide, may be 360 tall),
  so they preview at 1:1 in the gallery;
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

The names and layer names of the built-in templates are translated too (contexts `Templates` and
`Layers`), so a template opened in the editor speaks the app's language.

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
