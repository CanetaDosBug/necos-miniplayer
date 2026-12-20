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
    width: Math.min(parent ? parent.width - 64 : 820, 820)
    height: Math.min(parent ? parent.height - 64 : 680, 680)
    padding: 0
    header: null
    background: Surface {}
    Overlay.modal: ModalShade {}
    enter: DialogEnter {}
    exit: DialogExit {}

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

    // Sentence case, a little air above: what the rows below are about.
    component Heading: Label {
        color: Theme.text
        font.pixelSize: Theme.title
        font.weight: Font.DemiBold
        Layout.topMargin: 20
        Layout.bottomMargin: 2
    }
    component Hint: Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.dim
    }
    // "label | control": the label on the left (it wraps), an optional "?" and the control.
    component SettingRow: RowLayout {
        id: settingRow
        property string label
        property string help: ""
        default property alias control: rowControl.data
        Layout.fillWidth: true
        Layout.minimumHeight: Theme.hit
        spacing: 8
        Label {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            text: settingRow.label
            color: Theme.text
            wrapMode: Text.Wrap
        }
        HelpTip { visible: settingRow.help !== ""; tip: settingRow.help }
        RowLayout { id: rowControl; Layout.preferredWidth: 280; Layout.maximumWidth: 280; spacing: 8 }
    }
    // A switch: the whole label flips it too, and its explanation waits behind a "?".
    component Toggle: RowLayout {
        id: toggleRow
        property string text
        property alias checked: sw.checked
        property string help: ""
        signal toggled()
        Layout.fillWidth: true
        Layout.minimumHeight: Theme.hit
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: toggleRow.text
            color: toggleRow.enabled ? Theme.text : Theme.disabled
            wrapMode: Text.Wrap
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sw.toggle(); toggleRow.toggled(); } }
        }
        HelpTip { visible: toggleRow.help !== ""; tip: toggleRow.help }
        ToggleSwitch {
            id: sw
            Accessible.name: toggleRow.text
            onToggled: toggleRow.toggled()
        }
    }
    // A slider with its value at the end (tabular figures).
    component SliderRow: RowLayout {
        id: sliderRow
        property string label
        property string valueText
        property alias from: slider.from
        property alias to: slider.to
        property alias stepSize: slider.stepSize
        property alias value: slider.value
        signal moved(real value)
        Layout.fillWidth: true
        Layout.minimumHeight: Theme.hit
        spacing: 8
        Label { Layout.fillWidth: true; Layout.preferredWidth: 1; text: sliderRow.label; color: Theme.text; wrapMode: Text.Wrap }
        ThemeSlider {
            id: slider
            Layout.preferredWidth: 224
            Accessible.name: sliderRow.label
            onMoved: sliderRow.moved(value)
        }
        Label {
            Layout.preferredWidth: 48
            horizontalAlignment: Text.AlignRight
            text: sliderRow.valueText
            color: Theme.text
            font.features: { "tnum": 1 }
        }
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
            spacing: 4
            Item { Layout.preferredHeight: 0 }
        }
    }

    contentItem: ColumnLayout {
        spacing: 0
        DialogTitle {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 12
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            text: qsTr("Settings")
            dialog: dlg
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.ring }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // ---- the sections (switching is instant) ----
            ColumnLayout {
                Layout.preferredWidth: 200
                Layout.fillHeight: true
                Layout.margins: 8
                spacing: 2
                Repeater {
                    model: dlg.sections
                    delegate: AbstractButton {
                        id: tab
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Theme.hit
                        hoverEnabled: true
                        focusPolicy: Qt.TabFocus
                        checkable: true
                        checked: dlg.section === modelData.id
                        onClicked: dlg.section = modelData.id
                        Accessible.name: modelData.label
                        Accessible.role: Accessible.PageTab
                        background: Rectangle {
                            radius: Theme.radius
                            color: tab.checked ? Theme.press : tab.hovered ? Theme.hover : "transparent"
                            border.width: tab.visualFocus ? 2 : 0
                            border.color: Theme.accent
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Icon {
                                Layout.leftMargin: 10
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                name: tab.modelData.icon
                                color: tab.checked ? Theme.accent : Theme.dim
                            }
                            Label {
                                Layout.fillWidth: true
                                text: tab.modelData.label
                                color: tab.checked || tab.hovered ? Theme.text : Theme.dim
                                font.weight: tab.checked ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.ring }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: Math.max(0, dlg.sections.findIndex(s => s.id === dlg.section))

                // ================================================================ general
                Page {
                    Heading { text: qsTr("Language and system") }
                    SettingRow {
                        label: qsTr("Language")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Language")
                            model: Lang.languages
                            textRole: "name"
                            valueRole: "code"
                            currentIndex: Math.max(0, Lang.languages.findIndex(l => l.code === Lang.language))
                            onActivated: Lang.language = currentValue
                        }
                    }
                    Toggle { text: qsTr("Start with the computer"); checked: Floating.autostart; onToggled: Floating.autostart = checked }
                    Toggle {
                        visible: Updates.supported
                        text: qsTr("Check for updates")
                        help: qsTr("Once a day the app asks GitHub which version is the newest, and says so in Players when there is a new one. Nothing is downloaded or installed by itself.")
                        checked: Updates.enabled
                        onToggled: Updates.enabled = checked
                    }
                    Toggle {
                        text: qsTr("Reduce motion")
                        help: qsTr("Keeps things still: no zooms or slides in this window. On the floating player and the gallery cards, no song-change or click effects, nothing floats, spins, sways, drifts or grows with the music, and lyrics jump to the next line instead of scrolling. Fades stay, and the editor still plays what you design.")
                        checked: AppInfo.reduceMotion
                        onToggled: AppInfo.reduceMotion = checked
                    }

                    Heading { text: qsTr("Getting started") }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        ThemeButton {
                            iconName: "eye"
                            text: qsTr("Show me my player")
                            onClicked: Floating.flash()
                        }
                        ThemeButton {
                            text: qsTr("Show the welcome tips again")
                            enabled: !AppInfo.welcomeStrip
                            onClicked: { AppInfo.showWelcomeStrip(); dlg.close(); }
                        }
                    }
                    Item { Layout.preferredHeight: 24 }
                }

                // ================================================================ floating player
                Page {
                    id: playerPage
                    Heading { text: qsTr("Size and place") }
                    SliderRow {
                        label: qsTr("Size")
                        valueText: Math.round(Floating.scale * 100) + "%"
                        from: 0.5; to: 2.5; stepSize: 0.05
                        value: Floating.scale
                        onMoved: (v) => Floating.scale = v
                    }
                    SliderRow {
                        label: qsTr("Opacity")
                        valueText: Math.round(Floating.playerOpacity * 100) + "%"
                        from: 0.2; to: 1; stepSize: 0.05
                        value: Floating.playerOpacity
                        onMoved: (v) => Floating.playerOpacity = v
                    }
                    SettingRow {
                        label: qsTr("Monitor")
                        help: qsTr("You can also just drag the player to another monitor.")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Monitor")
                            model: Floating.screenLabels
                            currentIndex: Math.max(0, Floating.screens.indexOf(Floating.screenName))
                            onActivated: (i) => Floating.screenName = Floating.screens[i]
                        }
                    }
                    SettingRow {
                        label: qsTr("Window buttons (shrink, hide, menu, resize)")
                        help: qsTr("“As the player says” shows them the way each player asks (on a double click if it doesn't say). Right click always opens the menu. Ctrl + mouse wheel resizes the player.")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Window buttons")
                            readonly property var modes: ["auto", "doubleclick", "hover", "never"]
                            model: [qsTr("As the player says"), qsTr("On a double click"), qsTr("When the mouse is over it"),
                                    qsTr("Never (menu and tray)")]
                            currentIndex: Math.max(0, modes.indexOf(Floating.chromeMode))
                            onActivated: (i) => Floating.chromeMode = modes[i]
                        }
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
                    ThemeButton {
                        Layout.topMargin: 4
                        text: qsTr("Move the player back to the corner")
                        onClicked: Floating.resetPosition()
                    }

                    Heading { text: qsTr("Hide and bring back") }
                    Toggle { text: qsTr("Show the player"); checked: Floating.shown; onToggled: Floating.shown = checked }
                    Toggle {
                        text: qsTr("Shrink to a bubble")
                        checked: Floating.collapsed
                        onToggled: if (dlg.host) dlg.host.setCollapsed(checked)
                    }
                    Toggle { text: qsTr("Show it only while music is playing or paused"); checked: Floating.onlyWithMusic; onToggled: Floating.onlyWithMusic = checked }
                    Toggle { text: qsTr("Also hide it a few seconds after the music pauses"); checked: Floating.hideWhenIdle; onToggled: Floating.hideWhenIdle = checked }
                    SettingRow {
                        label: qsTr("Show or hide from anywhere")
                        help: (Floating.shortcutSupported
                               ? qsTr("Click the box and press a new combination. Esc cancels, Backspace removes it.")
                               : qsTr("This desktop has no system-wide shortcuts for apps. Use the tray icon: a click shows or hides the player."))
                              + " " + qsTr("The tray icon also hides and shows it: left click toggles, middle click plays/pauses.")
                        KeyRecorder {
                            visible: Floating.shortcutSupported
                            Layout.fillWidth: true
                            sequence: Floating.toggleShortcut
                            onRecorded: (seq) => Floating.toggleShortcut = seq
                        }
                        Label {
                            visible: !Floating.shortcutSupported
                            Layout.fillWidth: true
                            text: qsTr("Use the tray icon")
                            color: Theme.dim
                        }
                    }

                    Heading { text: qsTr("Switch automatically") }
                    AutoSwitchEditor { Layout.fillWidth: true }
                    Item { Layout.preferredHeight: 24 }
                }

                // ================================================================ music
                Page {
                    Heading { text: qsTr("Music sources") }
                    SettingRow {
                        label: qsTr("Where the music comes from")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Where the music comes from")
                            readonly property var ids: [""].concat(Media.players)
                            model: [qsTr("Automatic (whatever is playing)")].concat(Media.playerNames)
                            currentIndex: Math.max(0, ids.indexOf(Media.preferredPlayer))
                            onActivated: (i) => Media.preferredPlayer = ids[i]
                        }
                    }
                    Hint {
                        text: Media.available
                            ? qsTr("Playing now in %1.").arg(Media.playerName || qsTr("an unnamed app"))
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
                            Layout.minimumHeight: Theme.hit
                            Layout.leftMargin: 12
                            spacing: 10
                            Rectangle {
                                Layout.preferredWidth: 8
                                Layout.preferredHeight: 8
                                radius: 4
                                color: modelData.showing ? Theme.ok : modelData.present ? Theme.wait : Theme.disabled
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
                                Layout.preferredWidth: 180
                                Accessible.name: modelData.name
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

                    Heading { text: qsTr("Browser extension") }
                    Hint {
                        text: qsTr("Browsers don't let other apps use their shuffle, repeat or ♥. With the extension, the player's buttons press the site's own (Spotify, YouTube Music, YouTube, SoundCloud…), with the account you're signed in to there, and the sites take your player's colors.")
                    }
                    Toggle {
                        text: qsTr("Connect to the browser extension")
                        help: qsTr("The extension talks to the app on this computer only (127.0.0.1, port %1), never over the internet. Only browser extensions can connect, and only after pairing once with the code below.").arg(Bridge.port)
                        checked: Bridge.enabled
                        onToggled: Bridge.enabled = checked
                    }
                    RowLayout {
                        visible: Bridge.enabled
                        Layout.fillWidth: true
                        Layout.minimumHeight: Theme.hit
                        Layout.leftMargin: 12
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 8
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Bridge.connected ? Theme.ok : Bridge.available && !Bridge.portBusy ? Theme.wait : Theme.danger
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            color: Theme.text
                            text: !Bridge.available ? qsTr("This copy of the app was built without Qt WebSockets: the extension can't connect.")
                                : Bridge.portBusy ? qsTr("Can't wait for the extension: port %1 is taken by another program.").arg(Bridge.port)
                                : Bridge.connected ? qsTr("Connected: %1").arg(Bridge.browsers.join(", "))
                                : Bridge.pairedCount > 0 ? qsTr("Waiting for the browser (paired before)")
                                : qsTr("Waiting for the extension")
                        }
                    }
                    SettingRow {
                        visible: Bridge.enabled && Bridge.available && !Bridge.portBusy
                        label: qsTr("Pairing code")
                        help: qsTr("Type it in the extension's window (its icon in the browser's toolbar). Each code pairs one browser and changes every 10 minutes.")
                        Label {
                            text: Bridge.pairingCode.slice(0, 3) + " " + Bridge.pairingCode.slice(3)
                            color: Theme.text
                            font.pixelSize: Theme.title
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                            font.letterSpacing: 2
                            Accessible.name: qsTr("Pairing code %1").arg(Bridge.pairingCode)
                        }
                        Item { Layout.fillWidth: true }
                        ThemeButton {
                            id: copyCode
                            compact: true
                            quiet: true
                            iconName: copiedTimer.running ? "check" : "copy"
                            text: copiedTimer.running ? qsTr("Copied") : qsTr("Copy")
                            Accessible.name: qsTr("Copy the pairing code")
                            onClicked: { Bridge.copyPairingCode(); copiedTimer.restart(); }
                            Timer { id: copiedTimer; interval: 1600 }
                        }
                        ThemeButton { compact: true; quiet: true; text: qsTr("New code"); onClicked: Bridge.newPairingCode() }
                    }
                    Toggle {
                        visible: Bridge.enabled
                        text: qsTr("Paint music sites like my player")
                        help: qsTr("Spotify and YouTube Music take the colors, corners and font of the player you use, and follow the album colors when the player does. The extension's window can turn it off in one browser.")
                        checked: Bridge.themeSites
                        onToggled: Bridge.themeSites = checked
                    }
                    RowLayout {
                        visible: Bridge.enabled
                        Layout.fillWidth: true
                        spacing: 8
                        Hint {
                            text: Bridge.extensionFolder !== ""
                                ? qsTr("To install it: open the browser's extensions page, turn on developer mode and load the extension folder.")
                                : qsTr("The extension's folder wasn't found next to the app: see the README.")
                        }
                        ThemeButton {
                            visible: Bridge.extensionFolder !== ""
                            compact: true; quiet: true; iconName: "folder"
                            text: qsTr("Extension folder")
                            onClicked: Bridge.openExtensionFolder()
                        }
                        ThemeButton {
                            visible: Bridge.pairedCount > 0
                            compact: true; quiet: true
                            text: qsTr("Forget browsers")
                            onClicked: Bridge.forgetBrowsers()
                        }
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
                        Layout.minimumHeight: Theme.hit
                        spacing: 8
                        Label { Layout.fillWidth: true; Layout.preferredWidth: 1; text: qsTr("Lyrics timing"); color: Theme.text; wrapMode: Text.Wrap }
                        HelpTip { tip: qsTr("If the lyrics always run ahead of the singing (or behind it), move them here. A single song can be fixed from the player's menu: This song → Lyrics.") }
                        ThemeSlider {
                            Layout.preferredWidth: 176
                            Accessible.name: qsTr("Lyrics timing")
                            from: -2000; to: 2000; stepSize: 50
                            value: Lyrics.globalOffset
                            onMoved: Lyrics.globalOffset = Math.round(value)
                        }
                        Label {
                            Layout.preferredWidth: 96
                            horizontalAlignment: Text.AlignRight
                            // A sign always, and the same width for every value (tabular digits).
                            text: Lyrics.globalOffset === 0 ? qsTr("on time")
                                : Lyrics.globalOffset > 0 ? qsTr("%1 s later").arg((Lyrics.globalOffset / 1000).toLocaleString(Qt.locale(), "f", 2))
                                : qsTr("%1 s earlier").arg((-Lyrics.globalOffset / 1000).toLocaleString(Qt.locale(), "f", 2))
                            color: Theme.text
                            font.features: { "tnum": 1 }
                        }
                    }

                    Heading { text: qsTr("Streaming") }
                    Toggle {
                        text: qsTr("Share what's playing with streaming apps")
                        help: qsTr("Keeps two files up to date in a folder: now-playing.txt (“Artist — Title”) and now-playing.json (everything else). In OBS, add a Text source, tick “Read from file” and pick now-playing.txt.")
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
                            elide: Text.ElideMiddle
                            ToolTip.visible: folderHover.hovered
                            ToolTip.text: Streaming.folder
                            HoverHandler { id: folderHover }
                        }
                        ThemeButton { compact: true; quiet: true; iconName: "folder"; text: qsTr("Open folder"); onClicked: Streaming.openFolder() }
                        ThemeButton { compact: true; text: qsTr("Change…"); onClicked: folderDialog.open() }
                    }
                    FolderDialog {
                        id: folderDialog
                        title: qsTr("Where to keep the now-playing files")
                        onAccepted: Streaming.setFolder(selectedFolder.toString())
                    }
                    Item { Layout.preferredHeight: 24 }
                }

                // ================================================================ visualizer
                Page {
                    Heading { text: qsTr("Visualizer") }
                    SettingRow {
                        label: qsTr("Frames per second")
                        help: qsTr("30 frames per second uses less CPU; 60 is smoother.")
                        Segmented {
                            model: [{ value: 30, text: "30" }, { value: 60, text: "60" }]
                            current: Audio.fps >= 60 ? 60 : 30
                            onPicked: (v) => Audio.fps = v
                        }
                        Item { Layout.fillWidth: true }
                    }
                    SliderRow {
                        label: qsTr("Sound sensitivity")
                        valueText: Audio.sensitivity.toLocaleString(Qt.locale(), "f", 1) + "×"
                        from: 0.3; to: 3; stepSize: 0.1
                        value: Audio.sensitivity
                        onMoved: (v) => Audio.sensitivity = v
                    }
                    Label {
                        visible: !Audio.captureAvailable
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        wrapMode: Text.Wrap
                        color: Theme.danger
                        text: qsTr("Couldn't capture the system audio, so visualizers dance to a pretend beat.")
                    }
                    Item { Layout.preferredHeight: 24 }
                }

                // ================================================================ about
                Page {
                    Item { Layout.preferredHeight: 20 }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        Image {
                            source: "qrc:/icons/necos-miniplayer-256.png"
                            sourceSize: Qt.size(64, 64) // see the header's icon (AppWindow)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            Layout.preferredWidth: 64
                            Layout.preferredHeight: 64
                            Accessible.ignored: true
                        }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label { text: "Neco's Miniplayer"; color: Theme.text; font.pixelSize: Theme.heading; font.weight: Font.DemiBold }
                            Label { text: qsTr("Version %1").arg(AppInfo.version); color: Theme.dim }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 16
                        wrapMode: Text.Wrap
                        color: Theme.text
                        text: qsTr("Free and open source (MIT license), made by CanetaDosBug and contributors. Built with\u00a0Qt.")
                    }
                    Flow {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        spacing: 8
                        ThemeButton {
                            visible: AppInfo.websiteUrl !== ""
                            iconName: "globe"
                            text: qsTr("Website")
                            onClicked: Qt.openUrlExternally(AppInfo.websiteUrl)
                        }
                        ThemeButton {
                            visible: AppInfo.issuesUrl !== ""
                            iconName: "bug"
                            text: qsTr("Report a problem")
                            onClicked: Qt.openUrlExternally(AppInfo.issuesUrl)
                        }
                        ThemeButton {
                            iconName: "doc"
                            text: qsTr("Licenses")
                            onClicked: licenses.open()
                        }
                        ThemeButton {
                            visible: AppInfo.supportUrl !== ""
                            primary: true
                            iconName: "heart"
                            text: qsTr("Support Neco")
                            onClicked: AppInfo.openSupport()
                        }
                    }
                    Hint {
                        Layout.topMargin: 16
                        visible: !(dlg.host && dlg.host.snapshotMode) // the docs pictures are taken offscreen
                        text: [qsTr("Platform: %1").arg(Floating.platform)]
                            .concat(Floating.layerShell ? [qsTr("always-on-top overlay (layer-shell)")] : [])
                            .concat(Floating.blurSupported ? [qsTr("KDE glass available")] : []).join(", ")
                    }
                    Item { Layout.preferredHeight: 24 }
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
