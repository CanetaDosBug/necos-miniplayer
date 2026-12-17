import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// Settings, in sections: General, Floating player, Music, Visualizer, About. Long explanations
// wait behind the "?" next to their setting.
Dialog {
    id: dlg
    property var host // the app root (Main.qml)
    property string section: "general"
    modal: true
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: Math.min(parent ? parent.width - 60 : 800, 800)
    height: Math.min(parent ? parent.height - 60 : 660, 660)
    padding: 0
    header: null
    background: Rectangle { radius: Theme.radius + 4; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }

    readonly property var sections: [
        { id: "general", label: qsTr("General"), icon: "settings" },
        { id: "player", label: qsTr("Floating player"), icon: "monitor" },
        { id: "music", label: qsTr("Music"), icon: "notes" },
        { id: "visualizer", label: qsTr("Visualizer"), icon: "bars" },
        { id: "about", label: qsTr("About"), icon: "info" }
    ]
    // Opens a section ("sources" = the music sources, "autoswitch" = the automatic switching at
    // the end of the floating player's, for the docs pictures).
    function showSection(name) {
        section = name === "sources" ? "music" : name === "autoswitch" ? "player" : name;
        if (name === "autoswitch")
            toEnd.restart();
    }
    Timer {
        id: toEnd
        interval: 350 // once the dialog has opened and laid out its content
        onTriggered: playerPage.contentItem.contentY = Math.max(0, playerPage.contentItem.contentHeight - playerPage.height)
    }

    component Heading: Label {
        color: Theme.accent
        font.pixelSize: 12
        font.weight: Font.Bold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 1
        Layout.topMargin: 14
    }
    // A plain label above a control: the same size as the switches' text.
    component FieldLabel: Label {
        color: Theme.text
        font.pixelSize: 13
    }
    component Hint: Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.faint
        font.pixelSize: 12
    }
    // A switch with its explanation behind a "?".
    component Toggle: RowLayout {
        id: toggleRow
        property alias text: sw.text
        property alias checked: sw.checked
        property string help: ""
        signal toggled()
        Layout.fillWidth: true
        spacing: 6
        ToggleSwitch {
            id: sw
            Layout.fillWidth: true
            onToggled: toggleRow.toggled()
        }
        HelpTip { visible: toggleRow.help !== ""; tip: toggleRow.help }
    }
    component Page: ScrollView {
        id: page
        default property alias content: column.data
        contentWidth: availableWidth
        clip: true
        ColumnLayout {
            id: column
            width: page.availableWidth - 48
            x: 24
            spacing: 8
        }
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

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // ---- the sections ----
            ColumnLayout {
                Layout.preferredWidth: 196
                Layout.fillHeight: true
                Layout.margins: 12
                spacing: 4
                Repeater {
                    model: dlg.sections
                    delegate: AbstractButton {
                        id: tab
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 38
                        hoverEnabled: true
                        focusPolicy: Qt.TabFocus
                        checkable: true
                        checked: dlg.section === modelData.id
                        onClicked: dlg.section = modelData.id
                        Accessible.name: modelData.label
                        Accessible.role: Accessible.PageTab
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: tab.checked ? Theme.panel3 : tab.hovered ? Theme.hover : "transparent"
                            border.color: tab.visualFocus ? Theme.accent : tab.checked ? Theme.borderStrong : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Icon {
                                Layout.leftMargin: 10
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                name: tab.modelData.icon
                                color: tab.checked ? Theme.accent : Theme.dim
                            }
                            Label {
                                Layout.fillWidth: true
                                text: tab.modelData.label
                                color: tab.checked ? Theme.text : Theme.dim
                                font.pixelSize: 13
                                font.weight: tab.checked ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.border }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: Math.max(0, dlg.sections.findIndex(s => s.id === dlg.section))

                // ================================================================ general
                Page {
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
                    Heading { text: qsTr("System") }
                    Toggle { text: qsTr("Start with the computer"); checked: Floating.autostart; onToggled: Floating.autostart = checked }
                    Toggle {
                        visible: Updates.supported
                        text: qsTr("Check for updates")
                        help: qsTr("Once a day the app asks GitHub which version is the newest, and says so in My players when there is a new one. Nothing is downloaded or installed by itself.")
                        checked: Updates.enabled
                        onToggled: Updates.enabled = checked
                    }
                    Heading { text: qsTr("Getting started") }
                    PillButton {
                        compact: true
                        iconName: "eye"
                        text: qsTr("Where is my player?")
                        onClicked: Floating.flash()
                    }
                    PillButton {
                        compact: true
                        iconName: "info"
                        text: qsTr("Show the welcome tips again")
                        enabled: !AppInfo.welcomeStrip
                        onClicked: { AppInfo.showWelcomeStrip(); dlg.close(); }
                    }
                    Item { Layout.preferredHeight: 16 }
                }

                // ================================================================ floating player
                Page {
                    id: playerPage
                    Heading { text: qsTr("Size and place") }
                    FieldLabel { text: qsTr("Size: %1%").arg(Math.round(Floating.scale * 100)) }
                    ThemeSlider {
                        Layout.fillWidth: true
                        from: 0.5; to: 2.5; stepSize: 0.05
                        value: Floating.scale
                        onMoved: Floating.scale = value
                    }
                    FieldLabel { text: qsTr("Opacity: %1%").arg(Math.round(Floating.playerOpacity * 100)) }
                    ThemeSlider {
                        Layout.fillWidth: true
                        from: 0.2; to: 1; stepSize: 0.05
                        value: Floating.playerOpacity
                        onMoved: Floating.playerOpacity = value
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        FieldLabel { text: qsTr("Monitor"); Layout.fillWidth: true }
                        HelpTip { tip: qsTr("You can also just drag the player to another monitor.") }
                    }
                    ThemeComboBox {
                        Layout.fillWidth: true
                        model: Floating.screenLabels
                        currentIndex: Math.max(0, Floating.screens.indexOf(Floating.screenName))
                        onActivated: (i) => Floating.screenName = Floating.screens[i]
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        FieldLabel { text: qsTr("Window buttons (shrink, hide, menu, resize)"); Layout.fillWidth: true; wrapMode: Text.Wrap }
                        HelpTip { tip: qsTr("Right click always opens the menu. Ctrl + mouse wheel resizes the player.") }
                    }
                    ThemeComboBox {
                        Layout.fillWidth: true
                        readonly property var modes: ["auto", "doubleclick", "hover", "never"]
                        model: [qsTr("Up to the player (double click by default)"), qsTr("Double click the player"),
                                qsTr("When the mouse is over it"), qsTr("Never (use the menu and the tray)")]
                        currentIndex: Math.max(0, modes.indexOf(Floating.chromeMode))
                        onActivated: (i) => Floating.chromeMode = modes[i]
                    }
                    Toggle { text: qsTr("Lock position"); checked: Floating.locked; onToggled: Floating.locked = checked }
                    Toggle { text: qsTr("Pause animations while the music is paused (saves CPU)"); checked: Floating.freezeWhenPaused; onToggled: Floating.freezeWhenPaused = checked }
                    Toggle {
                        text: qsTr("Ignore the mouse (clicks go through the player)")
                        help: qsTr("While clicks go through, turn this off from the tray icon menu.")
                        checked: Floating.clickThrough
                        onToggled: Floating.clickThrough = checked
                    }
                    Toggle {
                        text: qsTr("Stay above fullscreen apps (games, videos)")
                        help: qsTr("Off: fullscreen games and videos cover the player, so it never gets in the way.")
                        checked: Floating.aboveFullscreen
                        onToggled: Floating.aboveFullscreen = checked
                    }
                    PillButton { text: qsTr("Move the player back to the corner"); compact: true; onClicked: Floating.resetPosition() }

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
                        spacing: 10
                        FieldLabel { text: qsTr("Show/hide from anywhere"); Layout.fillWidth: true }
                        KeyRecorder {
                            visible: Floating.shortcutSupported
                            sequence: Floating.toggleShortcut
                            onRecorded: (seq) => Floating.toggleShortcut = seq
                        }
                        HelpTip {
                            tip: (Floating.shortcutSupported
                                  ? qsTr("Click the box and press a new combination. Esc cancels, Backspace removes it.")
                                  : qsTr("This desktop has no system-wide shortcuts for apps. Use the tray icon: a click shows or hides the player."))
                                 + " " + qsTr("The tray icon also hides and shows it: left click toggles, middle click plays/pauses.")
                        }
                    }

                    Heading { text: qsTr("Switch automatically") }
                    AutoSwitchEditor { Layout.fillWidth: true }
                    Item { Layout.preferredHeight: 16 }
                }

                // ================================================================ music
                Page {
                    Heading { text: qsTr("Music sources") }
                    FieldLabel { text: qsTr("Where the music comes from") }
                    ThemeComboBox {
                        Layout.fillWidth: true
                        readonly property var ids: [""].concat(Media.players)
                        model: [qsTr("Automatic (whatever is playing)")].concat(Media.playerNames)
                        currentIndex: Math.max(0, ids.indexOf(Media.preferredPlayer))
                        onActivated: (i) => Media.preferredPlayer = ids[i]
                    }
                    Hint {
                        text: Media.available
                            ? qsTr("Playing now in: %1").arg(Media.playerName || "—")
                            : qsTr("No music app found. Open Spotify, YouTube, YouTube Music, SoundCloud, VLC… (browsers count too).")
                    }
                    Toggle {
                        text: qsTr("Filter what shows up on the player")
                        help: qsTr("Only music: shows songs that come with album info (YouTube Music, Spotify Web…) and skips videos (YouTube, TikTok…), so a random video never replaces your paused song.")
                              + "\n\n" + qsTr("When a video plays in the same browser as your song, the player keeps showing the song. Browsers let only one tab be controlled at a time: to resume the song from the player, pause or close the video first.")
                        checked: Media.filterSources
                        onToggled: Media.filterSources = checked
                    }
                    Repeater {
                        model: Media.filterSources ? Media.sources : []
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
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

                    Heading { text: qsTr("Lyrics") }
                    Toggle {
                        text: qsTr("Fetch lyrics online (lrclib.net)")
                        help: qsTr("For players with a Lyrics element. The song's title, artist, album and length are sent to lrclib.net, a free and open lyrics library, and the lyrics found are kept on this computer. Nothing is sent while this is off.")
                        checked: Lyrics.online
                        onToggled: Lyrics.online = checked
                    }
                    Hint {
                        visible: Lyrics.online
                        text: {
                            switch (Lyrics.status) {
                            case "loading": return qsTr("Looking for the lyrics…");
                            case "synced": return qsTr("Lyrics found for the song that is playing.");
                            case "plain": return qsTr("This song only has lyrics without timing.");
                            case "instrumental": return qsTr("This song is instrumental.");
                            case "notfound": return qsTr("No synced lyrics found for this song.");
                            case "error": return qsTr("Couldn't reach lrclib.net. Lyrics come back with the next song.");
                            default: return qsTr("Add a Lyrics element to a player in the editor to see them.");
                            }
                        }
                    }
                    RowLayout {
                        visible: Lyrics.online
                        Layout.fillWidth: true
                        FieldLabel {
                            Layout.fillWidth: true
                            // A sign always, and the same width for every value (tabular digits).
                            text: Lyrics.globalOffset === 0 ? qsTr("Lyrics timing: on time")
                                : Lyrics.globalOffset > 0 ? qsTr("Lyrics timing: %1 s later").arg((Lyrics.globalOffset / 1000).toLocaleString(Qt.locale(), "f", 2))
                                : qsTr("Lyrics timing: %1 s earlier").arg((-Lyrics.globalOffset / 1000).toLocaleString(Qt.locale(), "f", 2))
                            font.features: { "tnum": 1 }
                        }
                        HelpTip { tip: qsTr("If the lyrics always run ahead of the singing (or behind it), move them here. A single song can be fixed from the player's menu: This song → Lyrics.") }
                    }
                    ThemeSlider {
                        visible: Lyrics.online
                        Layout.fillWidth: true
                        from: -2000; to: 2000; stepSize: 50
                        value: Lyrics.globalOffset
                        onMoved: Lyrics.globalOffset = Math.round(value)
                    }

                    Heading { text: qsTr("Streaming") }
                    Toggle {
                        text: qsTr("Share what's playing with streaming apps")
                        help: qsTr("Keeps two files up to date in a folder: now-playing.txt (\"Artist — Title\") and now-playing.json (everything else). In OBS, add a Text source, tick \"Read from file\" and pick now-playing.txt.")
                        checked: Streaming.enabled
                        onToggled: Streaming.enabled = checked
                    }
                    RowLayout {
                        visible: Streaming.enabled
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            Layout.fillWidth: true
                            text: Streaming.folder
                            color: Theme.dim
                            font.family: Theme.mono
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                            ToolTip.visible: folderHover.hovered
                            ToolTip.text: Streaming.folder
                            HoverHandler { id: folderHover }
                        }
                        PillButton { compact: true; iconName: "folder"; text: qsTr("Open folder"); onClicked: Streaming.openFolder() }
                        PillButton { compact: true; text: qsTr("Change…"); onClicked: folderDialog.open() }
                    }
                    FolderDialog {
                        id: folderDialog
                        title: qsTr("Where to keep the now-playing files")
                        onAccepted: Streaming.setFolder(selectedFolder.toString())
                    }
                    Item { Layout.preferredHeight: 16 }
                }

                // ================================================================ visualizer
                Page {
                    Heading { text: qsTr("Visualizer") }
                    RowLayout {
                        Layout.fillWidth: true
                        FieldLabel { text: qsTr("Frames per second") }
                        HelpTip { tip: qsTr("30 frames per second uses less CPU; 60 is smoother.") }
                        Item { Layout.fillWidth: true }
                        ThemeComboBox {
                            model: [30, 60]
                            currentIndex: Audio.fps >= 60 ? 1 : 0
                            onActivated: Audio.fps = currentValue
                        }
                    }
                    FieldLabel { text: qsTr("Sound sensitivity: %1×").arg(Audio.sensitivity.toFixed(1)) }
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
                    Item { Layout.preferredHeight: 16 }
                }

                // ================================================================ about
                Page {
                    Item { Layout.preferredHeight: 12 }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        Image {
                            source: "qrc:/icons/necos-miniplayer-256.png"
                            fillMode: Image.PreserveAspectFit
                            mipmap: true
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 72
                        }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label { text: "Neco's Miniplayer"; color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold }
                            Label { text: qsTr("Version %1").arg(AppInfo.version); color: Theme.dim; font.pixelSize: 13 }
                            Label { text: qsTr("your player, your way"); color: Theme.faint; font.pixelSize: 12 }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        wrapMode: Text.Wrap
                        color: Theme.text
                        font.pixelSize: 13
                        text: qsTr("Free and open source (MIT license), made with ♥ by CanetaDosBug and contributors. Built with Qt.")
                    }
                    Flow {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        spacing: 8
                        PillButton {
                            visible: AppInfo.websiteUrl !== ""
                            compact: true
                            iconName: "globe"
                            text: qsTr("Website / source code")
                            onClicked: Qt.openUrlExternally(AppInfo.websiteUrl)
                        }
                        PillButton {
                            visible: AppInfo.issuesUrl !== ""
                            compact: true
                            iconName: "bug"
                            text: qsTr("Report a problem")
                            onClicked: Qt.openUrlExternally(AppInfo.issuesUrl)
                        }
                        PillButton {
                            compact: true
                            iconName: "doc"
                            text: qsTr("Licenses")
                            onClicked: licenses.open()
                        }
                        PillButton {
                            visible: AppInfo.supportUrl !== ""
                            compact: true
                            primary: true
                            iconName: "heart"
                            text: qsTr("Support Neco ♥")
                            onClicked: AppInfo.openSupport()
                        }
                    }
                    Hint {
                        Layout.topMargin: 12
                        visible: !(dlg.host && dlg.host.snapshotMode) // the docs pictures are taken offscreen
                        text: qsTr("Platform: %1").arg(Floating.platform)
                            + (Floating.layerShell ? " · " + qsTr("always-on-top overlay (layer-shell)") : "")
                            + (Floating.blurSupported ? " · " + qsTr("KDE glass available") : "")
                    }
                    Item { Layout.preferredHeight: 16 }
                }
            }
        }
    }

    TextDialog {
        id: licenses
        heading: qsTr("Licenses")
        pages: [
            { title: qsTr("This app"), text: AppInfo.licenseText() },
            { title: qsTr("Fonts, icons and Qt"), text: AppInfo.thirdPartyText() }
        ]
    }
}
