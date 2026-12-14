import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Settings: language, the floating player, hiding/showing it, music source, visualizer, system.
Dialog {
    id: dlg
    property var host // the app root (Main.qml)
    modal: true
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: 560
    height: Math.min(parent ? parent.height - 60 : 760, 780)
    padding: 0
    header: null
    background: Rectangle { radius: Theme.radius + 4; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }

    // Scrolls to a section (the docs pictures use it to show the music sources).
    function showSection(name) {
        if (name === "sources")
            sectionScroll.restart();
    }
    Timer {
        id: sectionScroll
        interval: 350 // after the dialog has opened and laid out its content
        onTriggered: scroller.contentItem.contentY = Math.max(0, Math.min(sourcesHeading.y - 8, scroller.contentItem.contentHeight - scroller.height))
    }

    component Heading: Label {
        color: Theme.accent
        font.pixelSize: 12
        font.weight: Font.Bold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 1
        Layout.topMargin: 14
    }
    component Hint: Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.faint
        font.pixelSize: 12
    }
    component Toggle: ToggleSwitch {
        Layout.fillWidth: true
    }

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 18
            Icon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; name: "settings"; color: Theme.accent }
            Label { text: qsTr("Settings"); color: Theme.text; font.pixelSize: 18; font.weight: Font.Bold; Layout.fillWidth: true; Layout.leftMargin: 6 }
            IconButton { iconName: "close"; tip: qsTr("Close (Esc)"); onClicked: dlg.close() }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }

        ScrollView {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            ColumnLayout {
                width: dlg.width - 44
                x: 22
                spacing: 8

                // ---------------------------------------------------------------- language
                Heading { text: qsTr("Language") }
                RowLayout {
                    Layout.fillWidth: true
                    Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; name: "language"; color: Theme.dim }
                    ThemeComboBox {
                        Layout.fillWidth: true
                        model: Lang.languages
                        textRole: "name"
                        valueRole: "code"
                        currentIndex: Math.max(0, Lang.languages.findIndex(l => l.code === Lang.language))
                        onActivated: Lang.language = currentValue
                    }
                }

                // ---------------------------------------------------------------- player
                Heading { text: qsTr("Floating player") }
                Label { text: qsTr("Size: %1%").arg(Math.round(Floating.scale * 100)); color: Theme.text }
                ThemeSlider {
                    Layout.fillWidth: true
                    from: 0.5; to: 2.5; stepSize: 0.05
                    value: Floating.scale
                    onMoved: Floating.scale = value
                }
                Label { text: qsTr("Opacity: %1%").arg(Math.round(Floating.playerOpacity * 100)); color: Theme.text }
                ThemeSlider {
                    Layout.fillWidth: true
                    from: 0.2; to: 1; stepSize: 0.05
                    value: Floating.playerOpacity
                    onMoved: Floating.playerOpacity = value
                }
                Label { text: qsTr("Monitor"); color: Theme.text }
                ThemeComboBox {
                    Layout.fillWidth: true
                    model: Floating.screens
                    currentIndex: Math.max(0, Floating.screens.indexOf(Floating.screenName))
                    onActivated: (i) => Floating.screenName = Floating.screens[i]
                }
                Hint { text: qsTr("Tip: you can also just drag the player to another monitor.") }
                Label { text: qsTr("Window buttons (shrink, hide, menu, resize)"); color: Theme.text }
                ThemeComboBox {
                    Layout.fillWidth: true
                    readonly property var modes: ["auto", "doubleclick", "hover", "never"]
                    model: [qsTr("Up to the player (double click by default)"), qsTr("Double click the player"),
                            qsTr("When the mouse is over it"), qsTr("Never (use the menu and the tray)")]
                    currentIndex: Math.max(0, modes.indexOf(Floating.chromeMode))
                    onActivated: (i) => Floating.chromeMode = modes[i]
                }
                Hint { text: qsTr("Right click always opens the menu. Ctrl + mouse wheel resizes the player.") }
                Toggle { text: qsTr("Lock position"); checked: Floating.locked; onToggled: Floating.locked = checked }
                Toggle { text: qsTr("Pause animations while the music is paused (saves CPU)"); checked: Floating.freezeWhenPaused; onToggled: Floating.freezeWhenPaused = checked }
                Toggle { text: qsTr("Ignore the mouse (clicks go through the player)"); checked: Floating.clickThrough; onToggled: Floating.clickThrough = checked }
                Hint { visible: Floating.clickThrough; text: qsTr("While clicks go through, turn this off from the tray icon menu.") }
                Toggle { text: qsTr("Stay above fullscreen apps (games, videos)"); checked: Floating.aboveFullscreen; onToggled: Floating.aboveFullscreen = checked }
                Hint { text: qsTr("Off: fullscreen games and videos cover the player, so it never gets in the way.") }
                PillButton { text: qsTr("Move the player back to the corner"); compact: true; onClicked: Floating.resetPosition() }

                // ---------------------------------------------------------------- hide & show
                Heading { text: qsTr("Hide and bring back") }
                Toggle { text: qsTr("Show the player"); checked: Floating.shown; onToggled: Floating.shown = checked }
                Toggle {
                    text: qsTr("Shrink to a bubble")
                    checked: Floating.collapsed
                    onToggled: if (dlg.host) dlg.host.setCollapsed(checked)
                }
                Toggle { text: qsTr("Show it only while music is playing or paused"); checked: Floating.onlyWithMusic; onToggled: Floating.onlyWithMusic = checked }
                Toggle { text: qsTr("Also hide it a few seconds after the music pauses"); checked: Floating.hideWhenIdle; onToggled: Floating.hideWhenIdle = checked }
                RowLayout {
                    Layout.fillWidth: true
                    visible: Floating.shortcutSupported
                    spacing: 10
                    Label { text: qsTr("Show/hide from anywhere"); color: Theme.text; Layout.fillWidth: true }
                    KeyRecorder {
                        sequence: Floating.toggleShortcut
                        onRecorded: (seq) => Floating.toggleShortcut = seq
                    }
                }
                Hint {
                    text: Floating.shortcutSupported
                        ? qsTr("Click the box and press a new combination. Esc cancels, Backspace removes it.")
                        : qsTr("This desktop has no system-wide shortcuts for apps. Use the tray icon: a click shows or hides the player.")
                }
                Hint { text: qsTr("The tray icon also hides and shows it: left click toggles, middle click plays/pauses.") }

                // ---------------------------------------------------------------- sources
                Heading { id: sourcesHeading; text: qsTr("Music sources") }
                Toggle {
                    text: qsTr("Filter what shows up on the player")
                    checked: Media.filterSources
                    onToggled: Media.filterSources = checked
                }
                Hint {
                    text: qsTr("Only music: shows songs that come with album info (YouTube Music, Spotify Web…) and skips videos (YouTube, TikTok…), so a random video never replaces your paused song.")
                }
                Hint {
                    text: qsTr("When a video plays in the same browser as your song, the player keeps showing the song. Browsers let only one tab be controlled at a time: to resume the song from the player, pause or close the video first.")
                }
                Repeater {
                    model: Media.filterSources ? Media.sources : []
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 8
                            Layout.preferredHeight: 8
                            radius: 4
                            color: modelData.showing ? Theme.ok : modelData.present ? "#f2c66d" : Theme.faint
                            ToolTip.visible: dotHover.hovered
                            ToolTip.text: modelData.showing ? qsTr("Open, and allowed right now")
                                        : modelData.present ? qsTr("Open, but filtered out right now") : qsTr("Not open")
                            HoverHandler { id: dotHover }
                        }
                        Label {
                            text: modelData.name
                            color: Theme.text
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        ThemeComboBox {
                            Layout.preferredWidth: 170
                            readonly property var rules: ["always", "music", "never"]
                            model: [qsTr("Always"), qsTr("Only music"), qsTr("Never")]
                            currentIndex: Math.max(0, rules.indexOf(modelData.rule))
                            onActivated: (i) => Media.setSourceRule(modelData.key, rules[i])
                        }
                    }
                }
                Hint {
                    visible: Media.filterSources && Media.sources.length === 0
                    text: qsTr("Apps show up here as soon as they play something.")
                }

                // ---------------------------------------------------------------- music
                Heading { text: qsTr("Music") }
                Label { text: qsTr("Where the music comes from"); color: Theme.text }
                ThemeComboBox {
                    Layout.fillWidth: true
                    readonly property var ids: [""].concat(Media.players)
                    model: [qsTr("Automatic (whatever is playing)")].concat(Media.playerNames)
                    currentIndex: Math.max(0, ids.indexOf(Media.preferredPlayer))
                    onActivated: (i) => Media.preferredPlayer = ids[i]
                }
                Hint {
                    text: Media.available
                        ? qsTr("Found: %1. Playing now in: %2").arg(Media.playerNames.join(", ")).arg(Media.playerName || "—")
                        : qsTr("No music app found. Open Spotify, YouTube, YouTube Music, SoundCloud, VLC… (browsers count too).")
                }

                // ---------------------------------------------------------------- visualizer
                Heading { text: qsTr("Visualizer") }
                RowLayout {
                    Label { text: qsTr("Frames per second"); color: Theme.text }
                    Item { Layout.fillWidth: true }
                    ThemeComboBox {
                        model: [30, 60]
                        currentIndex: Audio.fps >= 60 ? 1 : 0
                        onActivated: Audio.fps = currentValue
                    }
                }
                Hint { text: qsTr("30 frames per second uses less CPU; 60 is smoother.") }
                Label { text: qsTr("Sound sensitivity: %1×").arg(Audio.sensitivity.toFixed(1)); color: Theme.text }
                ThemeSlider {
                    Layout.fillWidth: true
                    from: 0.3; to: 3; stepSize: 0.1
                    value: Audio.sensitivity
                    onMoved: Audio.sensitivity = value
                }
                Label {
                    visible: !Audio.captureAvailable
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Theme.danger
                    text: qsTr("Could not capture the system audio: visualizers are in demo mode.")
                }

                // ---------------------------------------------------------------- system
                Heading { text: qsTr("System") }
                Toggle { text: qsTr("Start with the computer"); checked: Floating.autostart; onToggled: Floating.autostart = checked }
                Hint {
                    visible: !(dlg.host && dlg.host.snapshotMode) // the docs pictures are taken offscreen
                    text: qsTr("Version %1 · platform: %2").arg(Qt.application.version).arg(Floating.platform)
                        + (Floating.layerShell ? " · " + qsTr("always-on-top overlay (layer-shell)") : "")
                        + (Floating.blurSupported ? " · " + qsTr("KDE glass available") : "")
                }
                Item { Layout.preferredHeight: 16 }
            }
        }
    }
}
