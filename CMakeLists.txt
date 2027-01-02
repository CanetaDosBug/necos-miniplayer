cmake_minimum_required(VERSION 3.21)
project(necos-miniplayer VERSION 1.5.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release)
endif()

option(NECO_BUILD_TESTS "Build the automated tests" ON)
# Writes this folder's path into the program: for working on it, not for builds given to others.
option(NECO_SOURCE_PATHS "Running from the build folder, find the browser extension in the sources" OFF)

# Links the app was built with. Left empty, the matching buttons simply aren't there.
set(NECO_SUPPORT_URL "" CACHE STRING "Where the in-app \"Support Neco\" buttons lead (e.g. a Ko-fi or GitHub Sponsors page); empty = no support buttons")
set(NECO_WEBSITE_URL "https://github.com/CanetaDosBug/necos-miniplayer" CACHE STRING "The app's website or source code page (Settings → About); empty = no link")
set(NECO_ISSUES_URL "https://github.com/CanetaDosBug/necos-miniplayer/issues" CACHE STRING "Where people report problems (Settings → About); empty = no link")
# Update check: GitHub "owner/repo" whose latest release the app compares itself with, once a day.
set(NECO_UPDATE_REPO "" CACHE STRING "GitHub owner/repo for the update check; empty = no update check")
option(NECO_DISABLE_UPDATE_CHECK "Leave the update check out (store and Flatpak builds are updated by the store)" OFF)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Widgets Qml Quick QuickControls2 Svg Network ShaderTools LinguistTools)
qt_standard_project_setup(REQUIRES 6.8 I18N_SOURCE_LANGUAGE en I18N_TRANSLATED_LANGUAGES pt_BR)

# ------------------------------------------------------------------------------------------------
# Core (C++ + the "Necos" QML module): shared by the app and the tests
# ------------------------------------------------------------------------------------------------
qt_add_library(necos_core STATIC
    src/core/mediabackend.h
    src/core/mediacontroller.h src/core/mediacontroller.cpp
    src/core/systemvolume.h
    src/core/audiocapture.h
    src/core/audioanalyzer.h src/core/audioanalyzer.cpp
    src/core/visualizeritem.h src/core/visualizeritem.cpp
    src/core/skinmanager.h src/core/skinmanager.cpp
    src/core/overlaycontroller.h src/core/overlaycontroller.cpp
    src/core/dragghost.h src/core/dragghost.cpp
    src/core/menustyle.h src/core/menustyle.cpp
    src/core/globalshortcut.h src/core/globalshortcut.cpp
    src/core/localization.h src/core/localization.cpp
    src/core/sourcefilter.h src/core/sourcefilter.cpp
    src/core/likedsongs.h src/core/likedsongs.cpp
    src/core/appvolume.h
    src/core/appinfo.h src/core/appinfo.cpp
    src/core/windowwatch.h src/core/windowwatch.cpp
    src/core/screencolor.h src/core/screencolor.cpp
    src/core/lyrics.h src/core/lyrics.cpp
    src/core/streamshare.h src/core/streamshare.cpp
    src/core/autoswitch.h src/core/autoswitch.cpp
    src/core/updatechecker.h src/core/updatechecker.cpp
    src/core/necopack.h src/core/necopack.cpp
    src/core/wholefile.h src/core/wholefile.cpp
    src/core/singleinstance.h src/core/singleinstance.cpp
    src/core/browserbridge.h src/core/browserbridge.cpp
)
configure_file(src/core/buildconfig.h.in ${CMAKE_CURRENT_BINARY_DIR}/generated/buildconfig.h @ONLY)
target_include_directories(necos_core PUBLIC src/core ${CMAKE_CURRENT_BINARY_DIR}/generated)
target_compile_definitions(necos_core PUBLIC PROJECT_VERSION="${PROJECT_VERSION}")
target_link_libraries(necos_core PUBLIC
    Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Svg Qt6::Network)
# The browser extension talks to the app over a WebSocket on 127.0.0.1 (shuffle, repeat and the
# ♥ in music sites, and the sites painted like the player). Without Qt WebSockets it is left out.
find_package(Qt6 QUIET COMPONENTS WebSockets)
if(Qt6WebSockets_FOUND)
    target_link_libraries(necos_core PUBLIC Qt6::WebSockets)
    target_compile_definitions(necos_core PUBLIC HAVE_WEBSOCKETS)
else()
    message(WARNING "Qt WebSockets not found: the browser extension won't be able to connect")
endif()
# Running from the build folder, the app finds the extension's files in the sources.
if(NECO_SOURCE_PATHS OR CMAKE_BUILD_TYPE STREQUAL "Debug")
    target_compile_definitions(necos_core PRIVATE NECO_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}")
endif()

set(QML_SOURCES
    qml/Main.qml
    qml/RenderHost.qml
    qml/Bubble.qml
    qml/engine/Samples.js
    qml/engine/Schema.js
    qml/engine/Paths.js
    qml/engine/SvgPath.js
    qml/engine/HtmlEscape.js
    qml/engine/Layout.js
    qml/engine/SkinRenderer.qml
    qml/engine/ElementHost.qml
    qml/engine/NowPlaying.qml
    qml/engine/Icon.qml
    qml/engine/ImageFx.qml
    qml/engine/GlowFx.qml
    qml/engine/Motor.qml
    qml/engine/PrintFx.qml
    qml/engine/MaterialFx.qml
    qml/engine/BurstFx.qml
    qml/engine/elements/ElementBase.qml
    qml/engine/elements/FrameElement.qml
    qml/engine/elements/CoverElement.qml
    qml/engine/elements/TextElement.qml
    qml/engine/elements/ProgressElement.qml
    qml/engine/elements/ButtonElement.qml
    qml/engine/elements/VisualizerElement.qml
    qml/engine/elements/OrbElement.qml
    qml/engine/elements/StickerElement.qml
    qml/engine/elements/CatSticker.qml
    qml/engine/elements/ParticlesElement.qml
    qml/engine/elements/HtmlElement.qml
    qml/engine/elements/LiquidElement.qml
    qml/engine/elements/VolumeElement.qml
    qml/engine/elements/LyricsElement.qml
    qml/engine/elements/LyricLine.qml
    qml/engine/elements/LyricRows.js
    qml/ui/Theme.qml
    qml/ui/AppWindow.qml
    qml/ui/Gallery.qml
    qml/ui/SkinCard.qml
    qml/ui/StillMaker.qml
    qml/ui/Shelf.js
    qml/ui/EditorPage.qml
    qml/ui/LayerList.qml
    qml/ui/AddElementPopup.qml
    qml/ui/Inspector.qml
    qml/ui/InspectorSection.qml
    qml/ui/FieldRow.qml
    qml/ui/ColorField.qml
    qml/ui/ColorCode.qml
    qml/ui/ColorPicker.qml
    qml/ui/Checker.qml
    qml/ui/Swatch.qml
    qml/ui/ThemeButton.qml
    qml/ui/IconButton.qml
    qml/ui/SettingsDialog.qml
    qml/ui/ShortcutsDialog.qml
    qml/ui/KeyRecorder.qml
    qml/ui/ToggleSwitch.qml
    qml/ui/ThemeSlider.qml
    qml/ui/ThemeComboBox.qml
    qml/ui/ThemeSpinBox.qml
    qml/ui/ThemeTextField.qml
    qml/ui/LikedPage.qml
    qml/ui/ConfirmDialog.qml
    qml/ui/Toast.qml
    qml/ui/HelpTip.qml
    qml/ui/TextDialog.qml
    qml/ui/AutoSwitchEditor.qml
    qml/ui/Ease.qml
    qml/ui/EaseColor.qml
    qml/ui/Elevation.qml
    qml/ui/Surface.qml
    qml/ui/Chip.qml
    qml/ui/ThemeMenu.qml
    qml/ui/ThemeMenuItem.qml
    qml/ui/ThemeMenuSeparator.qml
    qml/ui/Mat.qml
    qml/ui/Ruler.qml
    qml/ui/ModalShade.qml
    qml/ui/DialogEnter.qml
    qml/ui/DialogExit.qml
    qml/ui/DialogTitle.qml
    qml/ui/Segmented.qml
)
# All QML/JS files live at the module root, so types see each other without relative imports.
foreach(_f IN LISTS QML_SOURCES)
    get_filename_component(_name ${_f} NAME)
    set_source_files_properties(${_f} PROPERTIES QT_RESOURCE_ALIAS ${_name})
endforeach()
set_source_files_properties(qml/ui/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(necos_core
    URI Necos
    VERSION 1.0
    OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/Necos
    QML_FILES ${QML_SOURCES}
)

qt_add_shaders(necos_core "necos_shaders"
    PREFIX /
    FILES shaders/imagefx.frag shaders/glow.frag shaders/gradient.frag
          shaders/roundmask.frag shaders/alphamask.frag shaders/liquid.frag shaders/ripple.frag
          shaders/material.frag shaders/playerfx.frag shaders/print.frag
)

file(GLOB BUILTIN_SKINS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} CONFIGURE_DEPENDS skins/*.neco)
qt_add_resources(necos_core "necos_assets"
    PREFIX /
    FILES ${BUILTIN_SKINS}
)
# The covers of the sample songs.
file(GLOB SAMPLE_COVERS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} CONFIGURE_DEPENDS qml/engine/samples/*.webp)
qt_add_resources(necos_core "necos_samples"
    PREFIX /samples
    BASE qml/engine/samples
    FILES ${SAMPLE_COVERS}
)
# The app icon, drawn at each size it is shown at (window, tray, gallery header, About).
set(NECO_ICON_SIZES 16 22 24 32 48 64 128 256 512)
set(NECO_ICON_FILES)
foreach(_s IN LISTS NECO_ICON_SIZES)
    list(APPEND NECO_ICON_FILES data/icons/necos-miniplayer-${_s}.png)
endforeach()
qt_add_resources(necos_core "necos_icons"
    PREFIX /icons
    BASE data/icons
    FILES ${NECO_ICON_FILES}
)
# The license texts, shown in Settings → About → Licenses.
qt_add_resources(necos_core "necos_docs"
    PREFIX /docs
    FILES LICENSE THIRD-PARTY.md
)
# Bundled OFL fonts, so every template looks the same on every computer. Not compressed: they are
# used right where they are in the program, instead of being unpacked into memory at every start.
file(GLOB BUNDLED_FONTS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} CONFIGURE_DEPENDS fonts/*.ttf fonts/*.otf)
qt_add_resources(necos_core "necos_fonts"
    PREFIX /
    FILES ${BUNDLED_FONTS}
    OPTIONS --no-compress
)

# ---- Platform integration ----
if(WIN32)
    # Windows: SMTC (what is playing, via C++/WinRT), WASAPI loopback (audio), endpoint volume,
    # RegisterHotKey (global shortcut). All of it ships with the Windows SDK.
    target_sources(necos_core PRIVATE
        src/core/platform/smtcbackend.cpp
        src/core/platform/systemvolume_win.cpp
        src/core/platform/appvolume_win.cpp
        src/core/platform/audiocapture_wasapi.cpp)
    target_link_libraries(necos_core PUBLIC windowsapp ole32 oleaut32 shell32 user32 uuid)
    target_compile_definitions(necos_core PUBLIC NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE)
    if(MSVC)
        target_compile_options(necos_core PRIVATE /EHsc /bigobj /utf-8 /permissive-)
    endif()
elseif(UNIX AND NOT APPLE)
    # Linux: MPRIS (D-Bus), PulseAudio/PipeWire monitor (audio), layer-shell (overlay),
    # KWin glass, KGlobalAccel (global shortcut on Plasma).
    find_package(Qt6 REQUIRED COMPONENTS DBus)
    target_link_libraries(necos_core PUBLIC Qt6::DBus)
    target_sources(necos_core PRIVATE
        src/core/platform/mprisbackend.cpp
        src/core/platform/systemvolume_linux.cpp
        src/core/platform/appvolume_linux.cpp)
    target_compile_definitions(necos_core PUBLIC HAVE_MPRIS HAVE_DBUS)

    find_package(PkgConfig REQUIRED)
    pkg_check_modules(PULSE IMPORTED_TARGET libpulse-simple)
    if(PULSE_FOUND)
        target_sources(necos_core PRIVATE src/core/platform/audiocapture_pulse.cpp)
        target_link_libraries(necos_core PUBLIC PkgConfig::PULSE)
        target_compile_definitions(necos_core PUBLIC HAVE_PULSE)
    else()
        target_sources(necos_core PRIVATE src/core/platform/nocapture.cpp)
        message(WARNING "libpulse-simple not found: visualizers will only react in simulated mode")
    endif()

    find_package(LayerShellQt QUIET)
    if(LayerShellQt_FOUND)
        target_link_libraries(necos_core PUBLIC LayerShellQt::Interface)
        target_compile_definitions(necos_core PUBLIC HAVE_LAYERSHELL)
    else()
        message(STATUS "LayerShellQt not found: on Wayland the player will be a normal window")
    endif()

    find_package(KF6WindowSystem QUIET)
    if(KF6WindowSystem_FOUND)
        target_link_libraries(necos_core PUBLIC KF6::WindowSystem)
        target_compile_definitions(necos_core PUBLIC HAVE_KWINDOWSYSTEM)
    else()
        message(STATUS "KF6WindowSystem not found: no glass effect (blur behind the player)")
    endif()

    find_package(KF6GlobalAccel QUIET)
    if(KF6GlobalAccel_FOUND)
        target_link_libraries(necos_core PUBLIC KF6::GlobalAccel)
        target_compile_definitions(necos_core PUBLIC HAVE_KGLOBALACCEL)
    else()
        message(STATUS "KF6GlobalAccel not found: no system-wide show/hide shortcut")
    endif()
else()
    target_sources(necos_core PRIVATE src/core/platform/nomedia.cpp src/core/platform/nocapture.cpp)
endif()

# ---- Translations (English is the source language) ----
qt_add_translations(TARGETS necos_core
    SOURCE_TARGETS necos_core
    SOURCES src/app/main.cpp
    TS_FILES i18n/necos_pt_BR.ts
    RESOURCE_PREFIX /i18n
    LUPDATE_OPTIONS -no-obsolete -locations none)

# ------------------------------------------------------------------------------------------------
# App
# ------------------------------------------------------------------------------------------------
qt_add_executable(necos-miniplayer src/app/main.cpp)
target_link_libraries(necos-miniplayer PRIVATE necos_core necos_coreplugin)
if(WIN32)
    configure_file(data/necos-miniplayer.rc.in ${CMAKE_CURRENT_BINARY_DIR}/necos-miniplayer.rc @ONLY)
    target_sources(necos-miniplayer PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/necos-miniplayer.rc)
    set_target_properties(necos-miniplayer PROPERTIES WIN32_EXECUTABLE TRUE)
endif()

include(GNUInstallDirs)
if(WIN32)
    install(TARGETS necos-miniplayer RUNTIME DESTINATION .)
    install(DIRECTORY extension/ DESTINATION extension)
    install(FILES LICENSE THIRD-PARTY.md DESTINATION .)
    set(NECO_LICENSES_DIR licenses)
else()
    install(TARGETS necos-miniplayer RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
    # The launcher names the installed program by its full path: written when installing, so a
    # different prefix then (`cmake --install build --prefix ~/.local`) is followed too.
    install(CODE "
        set(CMAKE_INSTALL_FULL_BINDIR \"\${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}\")
        configure_file(\"${CMAKE_CURRENT_SOURCE_DIR}/data/necos-miniplayer.desktop.in\"
                       \"${CMAKE_CURRENT_BINARY_DIR}/install/necos-miniplayer.desktop\" @ONLY)
    ")
    install(FILES ${CMAKE_CURRENT_BINARY_DIR}/install/necos-miniplayer.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
    foreach(_s IN LISTS NECO_ICON_SIZES)
        install(FILES data/icons/necos-miniplayer-${_s}.png DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${_s}x${_s}/apps
                RENAME necos-miniplayer.png)
    endforeach()
    install(DIRECTORY extension/ DESTINATION ${CMAKE_INSTALL_DATADIR}/necos-miniplayer/extension)
    install(FILES data/necos-miniplayer-mime.xml DESTINATION ${CMAKE_INSTALL_DATADIR}/mime/packages RENAME necos-miniplayer.xml)
    install(FILES data/necos-miniplayer.metainfo.xml DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo RENAME io.github.necos_miniplayer.metainfo.xml OPTIONAL)
    set(NECO_LICENSES_DIR ${CMAKE_INSTALL_DATADIR}/licenses/necos-miniplayer)
    install(FILES LICENSE THIRD-PARTY.md DESTINATION ${NECO_LICENSES_DIR})
endif()
# The fonts are inside the program, so their licenses go wherever it goes. Qt's and the icons' too.
install(DIRECTORY fonts/ packaging/licenses/ DESTINATION ${NECO_LICENSES_DIR} FILES_MATCHING PATTERN "LICENSE-*.txt")

# ------------------------------------------------------------------------------------------------
# Tests:  cmake --build build && ctest --test-dir build --output-on-failure
# ------------------------------------------------------------------------------------------------
if(NECO_BUILD_TESTS)
    enable_testing()
    find_package(Qt6 REQUIRED COMPONENTS Test QuickTest)

    find_program(DBUS_RUN_SESSION dbus-run-session)
    # Every test gets a private D-Bus when it can: the music playing on the machine (and its
    # album art) must never leak into a test, and the tests must never touch the real session.
    set(NECO_TEST_LAUNCHER)
    if(DBUS_RUN_SESSION)
        set(NECO_TEST_LAUNCHER ${DBUS_RUN_SESSION} --)
    endif()
    set(NECO_TESTS skins audio overlay liked features fuzz screencolor fonts)
    if(Qt6WebSockets_FOUND)
        list(APPEND NECO_TESTS bridge) # the browser extension's WebSocket
    endif()
    if(UNIX AND NOT APPLE)
        list(APPEND NECO_TESTS media) # fake MPRIS players on D-Bus
    endif()
    foreach(_t IN LISTS NECO_TESTS)
        qt_add_executable(tst_${_t} tests/tst_${_t}.cpp)
        target_link_libraries(tst_${_t} PRIVATE necos_core necos_coreplugin Qt6::Test)
        add_test(NAME ${_t} COMMAND ${NECO_TEST_LAUNCHER} $<TARGET_FILE:tst_${_t}>)
        set_tests_properties(${_t} PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_FORCE_STDERR_LOGGING=1;NECO_TEST_DATA=${CMAKE_CURRENT_SOURCE_DIR}/tests/data")
    endforeach()

    if(WIN32) # the letters as people see them: off screen, Qt draws them another way
        set_tests_properties(fonts PROPERTIES ENVIRONMENT "QT_FORCE_STDERR_LOGGING=1")
    endif()

    # The same overlay tests on a virtual two-monitor layout (dragging between monitors).
    if(NOT WIN32) # (the platform's options are split at ":", and so would "D:/" be)
        add_test(NAME overlay-two-monitors COMMAND ${NECO_TEST_LAUNCHER} $<TARGET_FILE:tst_overlay> dragAcrossMonitors movedByTheSystem)
        set_tests_properties(overlay-two-monitors PROPERTIES ENVIRONMENT
            "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_SOURCE_DIR}/tests/data/two-monitors.json;QT_FORCE_STDERR_LOGGING=1")
    endif()

    qt_add_executable(tst_qml tests/tst_qml.cpp)
    target_link_libraries(tst_qml PRIVATE necos_core necos_coreplugin Qt6::QuickTest)
    target_compile_definitions(tst_qml PRIVATE QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests/qml")
    add_test(NAME qml COMMAND ${NECO_TEST_LAUNCHER} $<TARGET_FILE:tst_qml>)
    if(WIN32)
        set_tests_properties(qml PROPERTIES ENVIRONMENT "QT_FORCE_STDERR_LOGGING=1;NECO_NO_WEB=1")
    else()
        # Real GPU rendering (Mesa works too), so the pixel checks see shaders, shapes and layers.
        # All windows render on the test's own thread, one after the other: with a render thread
        # per window, a window closed by one test file could leave the next file's window drawing
        # nothing (or garbage) for a while, and its animations stalling.
        # Letters as on a system that smooths them in RGB: the players' stay gray.
        set_tests_properties(qml PROPERTIES ENVIRONMENT
            "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QSG_RENDER_LOOP=basic;QT_FORCE_STDERR_LOGGING=1;NECO_NO_WEB=1;FONTCONFIG_FILE=${CMAKE_CURRENT_SOURCE_DIR}/tests/data/rgb-letters.conf")
    endif()

    # --render, the way the pictures of the docs are made: two players in one go, in a moment of our own.
    if(NOT WIN32)
        set(_out ${CMAKE_CURRENT_BINARY_DIR}/render-test)
        add_test(NAME render COMMAND ${NECO_TEST_LAUNCHER} $<TARGET_FILE:necos-miniplayer>
            --render ${CMAKE_CURRENT_SOURCE_DIR}/skins/sleeve.neco --render ${CMAKE_CURRENT_SOURCE_DIR}/skins/lyric-sheet.neco
            --out ${_out}/ --scale 1 --song "Title|Artist|Album" --no-art --paused --hover --at 0.5 --volume 0.3)
        set_tests_properties(render PROPERTIES PASS_REGULAR_EXPRESSION "Saved: .*sleeve.png.*Saved: .*lyric-sheet.png" ENVIRONMENT
            "QT_QPA_PLATFORM=offscreen;NECO_NO_WEB=1;XDG_CONFIG_HOME=${_out}/config;XDG_DATA_HOME=${_out}/data;XDG_CACHE_HOME=${_out}/cache")
        find_program(NECO_PYTHON python3)
        if(NECO_PYTHON) # what it refuses, and how large a picture may get
            add_test(NAME render-cli COMMAND ${NECO_PYTHON} ${CMAKE_CURRENT_SOURCE_DIR}/tests/test_render.py $<TARGET_FILE:necos-miniplayer>)
        endif()
    endif()

    # These write to (and empty) the same test data folder: one at a time.
    foreach(_t IN ITEMS skins liked features fuzz bridge media qml)
        if(TEST ${_t})
            set_tests_properties(${_t} PROPERTIES RESOURCE_LOCK test-data)
        endif()
    endforeach()
endif()
