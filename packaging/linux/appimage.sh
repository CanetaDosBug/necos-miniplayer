#!/bin/sh
# Builds dist/NecosMiniplayer-<version>-x86_64.AppImage: one file that runs on most Linux systems.
#
#     packaging/linux/appimage.sh <install tree made with: cmake --install build --prefix AppDir/usr>
#
# Needs qmake6 (or $QMAKE) of the Qt the app was built with. The tools are pinned by version and
# checksum: they end up inside what people download.
set -eu

appdir=${1:?usage: appimage.sh <AppDir>}
root=$(cd "$(dirname "$0")/../.." && pwd)
version=$(sed -n 's/^project(necos-miniplayer VERSION \([0-9.]*\).*/\1/p' "$root/CMakeLists.txt")
tools=$(mktemp -d)
trap 'rm -rf "$tools"' EXIT

get() { # <url> <sha256> <file>
    curl -fsSL --retry 3 -o "$tools/$3" "$1"
    echo "$2  $tools/$3" | sha256sum -c - >/dev/null
    chmod +x "$tools/$3"
}
get https://github.com/linuxdeploy/linuxdeploy/releases/download/1-alpha-20251107-1/linuxdeploy-x86_64.AppImage \
    c20cd71e3a4e3b80c3483cef793cda3f4e990aca14014d23c544ca3ce1270b4d linuxdeploy-x86_64.AppImage
get https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/1-alpha-20250213-1/linuxdeploy-plugin-qt-x86_64.AppImage \
    15106be885c1c48a021198e7e1e9a48ce9d02a86dd0a1848f00bdbf3c1c92724 linuxdeploy-plugin-qt-x86_64.AppImage
get https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 \
    2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d runtime-x86_64

mkdir -p "$root/dist" "$appdir/usr/share/doc/necos-miniplayer"
cp "$root/LICENSE" "$root/THIRD-PARTY.md" "$appdir/usr/share/doc/necos-miniplayer/"

# Inside the AppImage the program is found by its name, not at the path it was installed to.
sed -i 's#^Exec=.*/necos-miniplayer#Exec=necos-miniplayer#' "$appdir/usr/share/applications/necos-miniplayer.desktop"

export APPIMAGE_EXTRACT_AND_RUN=1 # no FUSE on build machines
export LDAI_RUNTIME_FILE="$tools/runtime-x86_64"
export LDAI_OUTPUT="$root/dist/NecosMiniplayer-$version-x86_64.AppImage"
export QMAKE=${QMAKE:-$(command -v qmake6 || command -v qmake)}
export QML_SOURCES_PATHS="$root/qml"
# XWayland is the default without layer-shell; Wayland for those who ask, offscreen for --render.
# (the Wayland plugins' names depend on the Qt version)
export EXTRA_PLATFORM_PLUGINS=libqoffscreen.so
for plugin in "$("$QMAKE" -query QT_INSTALL_PLUGINS)"/platforms/libqwayland*.so; do
    [ -e "$plugin" ] && EXTRA_PLATFORM_PLUGINS="$EXTRA_PLATFORM_PLUGINS;$(basename "$plugin")"
done
export EXTRA_QT_MODULES="waylandclient;svg"
"$tools/linuxdeploy-x86_64.AppImage" --appdir "$appdir" --plugin qt --output appimage \
    --desktop-file "$appdir/usr/share/applications/necos-miniplayer.desktop" \
    --icon-file "$root/data/icons/necos-miniplayer-256.png" --icon-filename necos-miniplayer
ls -la "$LDAI_OUTPUT"
