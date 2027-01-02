import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Main window: Players (gallery), Editor and Liked songs.
ApplicationWindow {
    id: win
    property var host
    property string initialPage: "gallery"
    property string page: "gallery"
    // The editor and the liked songs are made the first time they are opened: the gallery is on
    // screen sooner without them, and lighter.
    readonly property EditorPage editor: editorLoader.item as EditorPage
    readonly property bool shortcutsOpen: shortcutsHelp.opened
    WindowWatch { id: watch; window: win }
    // (the pictures of the docs are taken of a hidden window)
    readonly property bool onScreen: (visible && visibility !== Window.Minimized && watch.exposed) || !!(host && host.snapshotMode)
    // What is shown needs the sound, the volume or the lyrics: the editor's stage, or the player
    // under the mouse in the gallery.
    readonly property bool showsAudio: !!editor?.showsAudio || gallery.showsAudio || settings.showsAudio
    readonly property bool showsVolume: !!editor?.showsVolume || gallery.showsVolume
    readonly property bool showsLyrics: !!editor?.showsLyrics
    signal closed()
    onSceneGraphError: (error, message) => Floating.graphicsFailed(message)

    readonly property size room: host && host.snapshotMode ? Qt.size(10000, 10000) : AppInfo.roomForWindow()
    width: Math.min(1380, room.width)
    height: Math.min(880, room.height)
    minimumWidth: Math.min(900, room.width)
    minimumHeight: Math.min(680, room.height)
    visible: !(host && host.snapshotMode)
    color: Theme.bg
    font.family: Theme.font
    font.pixelSize: Theme.body

    palette.window: Theme.bg
    palette.windowText: Theme.text
    palette.base: Theme.field
    palette.alternateBase: Theme.panel
    palette.text: Theme.text
    palette.button: Theme.panel
    palette.buttonText: Theme.text
    palette.brightText: "white"
    palette.highlight: Theme.accent
    palette.highlightedText: Theme.accentInk
    palette.accent: Theme.accent
    palette.link: Theme.accent
    palette.placeholderText: Theme.dim
    palette.toolTipBase: Theme.panel
    palette.toolTipText: Theme.text
    palette.light: "#4a4b50"
    palette.midlight: "#36373b"
    palette.mid: "#2f3033"
    palette.dark: "#141516"
    palette.shadow: "black"
    title: { editor?.rev; return page === "editor" && editor?.skin
        ? editor.skin.meta.name + (editor.dirty ? " •" : "") + " — Neco's Miniplayer"
        : "Neco's Miniplayer"; }

    function showPage(p) {
        if (p === "settings") {
            settings.open();
            return;
        }
        if (p === "editor") {
            editorLoader.active = true;
            if (!editor.skin)
                editor.openSkin(Skins.activeSkinId);
        } else if (p === "liked") {
            likedLoader.active = true;
        }
        if (p !== "editor" && editor)
            editor.livePreview = false; // a player picked in the gallery must be the one shown
        page = p;
        if (p === "editor")
            editor.takeFocus();
    }
    function inTheEditor(then) { // (what was being edited is asked about first)
        editorLoader.active = true;
        editor.guard(then);
    }
    function editSkin(id) {
        inTheEditor(() => {
            editor.openSkin(id);
            showPage("editor");
        });
    }
    // From Liked songs: the player in use opens in the editor with a like button added.
    function addLikeButton() {
        inTheEditor(() => {
            editor.openSkin(Skins.activeSkinId);
            showPage("editor");
            editor.addLikeButton();
        });
    }
    function newFrom(templateId) {
        inTheEditor(() => {
            editor.startFrom(templateId);
            showPage("editor");
        });
    }
    // Used by `--snapshot` to show the app in interesting states.
    function prepareSnapshot(step) {
        settings.close();
        shortcutsHelp.close();
        editor?.closeAddPopup();
        gallery.forceWelcome = false;
        gallery.showActionsOf = "";
        if (step === "gallery") {
            showPage("gallery");
            gallery.showActionsOf = Skins.activeSkinId;
        } else if (step === "editor") {
            editorLoader.active = true;
            editor.openSkin(Skins.activeSkinId);
            page = "editor";
            editor.sel = Math.max(0, editor.skin.elements.findIndex(e => e.type === "frame"));
        } else if (step === "add") {
            prepareSnapshot("editor");
            editor.openAddPopup();
        } else if (step === "shortcuts") {
            prepareSnapshot("editor");
            shortcutsHelp.open();
        } else if (step === "settings") {
            showPage("gallery");
            settings.open("general");
        } else if (step === "liked") {
            showPage("liked");
        } else if (step === "sources" || step === "player-settings" || step === "about" || step === "autoswitch") {
            showPage("gallery");
            settings.open(step === "player-settings" ? "player" : step);
        } else if (step === "welcome") {
            showPage("gallery");
            gallery.forceWelcome = true;
        }
    }
    function importFinished(r) {
        if (r.ok && r.count > 1)
            toast.show(qsTr("Imported %n player(s) from “%1”", "", r.count).arg(r.pack));
        else if (r.ok)
            toast.show(qsTr("Imported “%1”").arg(r.name));
        else
            toast.show(r.error || qsTr("Couldn't import it"), true);
    }

    // With nothing playing, a sample beat moves what is shown here: until music plays, unless it
    // was you who switched it on.
    property bool beatPicked: false
    Connections {
        target: Media
        function onStatusChanged() {
            if (Media.playing && !win.beatPicked)
                Audio.simulate = false;
        }
    }

    Component.onCompleted: {
        Audio.simulate = !Media.playing;
        showPage(initialPage === "settings" ? "gallery" : initialPage);
        if (initialPage === "settings")
            settings.open();
    }
    // In front of the other windows, and back from the taskbar as large as it was.
    property int shape: Window.Windowed
    onVisibilityChanged: (now) => { if (now !== Window.Minimized && now !== Window.Hidden) shape = now; }
    function comeForward() {
        if (visibility === Window.Minimized)
            visibility = shape;
        raise();
        requestActivate();
    }
    function requestQuit() { // from the keyboard, or from the menu of the player or the tray
        editor?.finishField();
        if (!editor?.dirty) {
            Qt.quit();
            return;
        }
        comeForward();
        editor.guard(() => Qt.quit());
    }
    onClosing: (close) => {
        editor?.finishField();
        if (editor?.dirty) {
            close.accepted = false;
            confirm.ask(qsTr("Save the changes to “%1” before closing?").arg(editor.skin.meta.name),
                        { yes: qsTr("Save"), no: qsTr("Discard") },
                        () => { if (editor.save()) win.close(); },
                        () => { editor.dirty = false; win.close(); });
            return;
        }
        if (editor)
            editor.livePreview = false;
        Audio.simulate = false;
        closed();
    }

    // ------------------------------------------------------------------ header
    // A control of the page you left mustn't keep the keyboard (Space would still press it).
    onPageChanged: Qt.callLater(() => {
        if (activeFocusItem && !activeFocusItem.visible)
            contentItem.forceActiveFocus();
    })

    // A tab of the header: plain text, a line under the page you are on. Switching is
    // instant (no animation): it happens dozens of times a day.
    component PageTab: AbstractButton {
        id: tab
        property string shortcut
        implicitHeight: 56
        implicitWidth: tabLabel.implicitWidth + (win.width < 1100 ? 16 : 24)
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        Accessible.role: Accessible.PageTab
        Accessible.name: text
        ToolTip.visible: hovered && !pressed
        ToolTip.delay: 700
        ToolTip.text: shortcut
        background: Item {
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 32
                radius: Theme.radius
                color: tab.hovered && !tab.checked ? Theme.hover : "transparent"
                border.width: tab.visualFocus ? 2 : 0
                border.color: Theme.accent
            }
            Rectangle {
                visible: tab.checked
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: tabLabel.implicitWidth
                height: 2
                radius: 1
                color: Theme.accent
            }
        }
        contentItem: Label {
            id: tabLabel
            text: tab.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: Theme.body
            font.weight: Font.DemiBold
            color: tab.checked || tab.hovered ? Theme.text : Theme.dim
        }
    }

    header: Rectangle {
        height: 56
        color: Theme.bg
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ring }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.margin
            anchors.rightMargin: 12
            spacing: win.width < 1100 ? 4 : 8

            Image {
                // Decoded at the size it is shown (times the screen's scale), averaged down from the
                // big icon: a mipmap would do that too, but the software renderer ignores mipmaps
                // and picks scattered pixels, breaking the cat's thin outline.
                source: "qrc:/icons/necos-miniplayer-256.png"
                sourceSize: Qt.size(28, 28)
                fillMode: Image.PreserveAspectFit
                smooth: true
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Accessible.ignored: true
            }
            Label {
                visible: win.width >= 1360 || win.page !== "editor" && win.width >= 960 // the editor needs the room
                text: "Neco's Miniplayer"
                color: Theme.text
                font.pixelSize: Theme.title
                font.weight: Font.DemiBold
            }
            Item { Layout.preferredWidth: win.width < 1100 ? 0 : Theme.inset }

            RowLayout {
                spacing: 0
                Layout.fillHeight: true
                PageTab {
                    text: qsTr("Players")
                    shortcut: "Ctrl+1"
                    checked: win.page === "gallery"
                    onClicked: win.showPage("gallery")
                }
                PageTab {
                    text: qsTr("Editor")
                    shortcut: "Ctrl+2"
                    checked: win.page === "editor"
                    onClicked: win.showPage("editor")
                }
                PageTab {
                    text: qsTr("Liked songs")
                    shortcut: "Ctrl+3"
                    checked: win.page === "liked"
                    onClicked: win.showPage("liked")
                }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                visible: win.page === "editor"
                spacing: 0
                IconButton { iconName: "undo"; tip: qsTr("Undo (Ctrl+Z)"); enabled: !!editor?.canUndo; onClicked: editor.undo() }
                IconButton { iconName: "redo"; tip: qsTr("Redo (Ctrl+Shift+Z)"); enabled: !!editor?.canRedo; onClicked: editor.redo() }
                Item { Layout.preferredWidth: 8 }
                ThemeButton {
                    text: win.width >= 1180 ? qsTr("Preview on screen") : ""
                    Accessible.name: qsTr("Preview on screen")
                    iconName: "monitor"
                    quiet: true
                    checkable: true
                    checked: !!editor?.livePreview
                    onToggled: editor.livePreview = checked
                    ToolTip.visible: hovered
                    ToolTip.delay: 500
                    ToolTip.text: qsTr("Shows what you are editing on the floating player, live (Ctrl+P)")
                }
                Item { Layout.preferredWidth: 4 }
                ThemeButton {
                    text: qsTr("Save")
                    onClicked: editor.save()
                    ToolTip.visible: hovered
                    ToolTip.delay: 700
                    ToolTip.text: "Ctrl+S"
                }
                Item { Layout.preferredWidth: 8 }
                ThemeButton {
                    text: win.width >= 1100 ? qsTr("Use this player") : ""
                    Accessible.name: qsTr("Use this player")
                    iconName: "check"
                    primary: true
                    onClicked: editor.apply()
                    ToolTip.visible: hovered
                    ToolTip.delay: 700
                    ToolTip.text: qsTr("Saves it and puts it on your screen (Ctrl+Enter)")
                }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 24; color: Theme.ring; Layout.leftMargin: 12; Layout.rightMargin: 4 }
            }
            ToggleSwitch {
                text: qsTr("Sample song")
                checked: Audio.simulate
                onToggled: {
                    win.beatPicked = true;
                    Audio.simulate = checked;
                }
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: qsTr("With no music on, the player shows a sample song, and visualizers dance to a pretend beat")
            }
            Item { Layout.preferredWidth: 4 }
            IconButton {
                visible: AppInfo.supportUrl !== ""
                iconName: "heart"
                tint: Theme.accent
                tip: qsTr("Support Neco's Miniplayer")
                onClicked: AppInfo.openSupport()
            }
            IconButton { iconName: "keyboard"; tip: qsTr("Keyboard shortcuts (F1)"); onClicked: shortcutsHelp.open() }
            IconButton { iconName: "settings"; tip: qsTr("Settings (Ctrl+,)"); onClicked: settings.open() }
        }
    }

    StackLayout {
        anchors.fill: parent
        currentIndex: win.page === "editor" ? 1 : win.page === "liked" ? 2 : 0
        // The tooltip every item shares: names and descriptions of players others made are plain text,
        // and it looks like the menus (the style's own is a square with a hard white edge).
        Component.onCompleted: {
            const tip = ToolTip.toolTip, body = tip.background;
            tip.contentItem.textFormat = Text.PlainText;
            tip.horizontalPadding = 10;
            tip.verticalPadding = 7;
            body.color = Theme.panel;
            body.radius = Theme.radius;
            body.border.color = Theme.ringStrong;
            for (const shadow of body.children) {
                shadow.x = 0;
                shadow.y = 2;
                shadow.radius = Theme.radius;
                shadow.color = "#48000000";
                shadow.opacity = 1;
            }
        }

        Gallery {
            id: gallery
            toast: toast
            confirm: confirm
            onScreen: win.onScreen
            ratio: watch.ratio
            onEditRequested: (id) => win.editSkin(id)
            onNewRequested: (id) => win.newFrom(id)
            onSettingsRequested: (section) => settings.open(section)
        }
        Loader {
            id: editorLoader
            active: false
            onLoaded: { item.toast = toast; item.confirm = confirm; }
            sourceComponent: EditorPage {
                host: win.host
                active: win.page === "editor" && win.onScreen
            }
        }
        Loader {
            id: likedLoader
            active: false
            onLoaded: item.toast = toast
            sourceComponent: LikedPage {
                onAddLikeButtonRequested: win.addLikeButton()
            }
        }
    }

    // ------------------------------------------------------------------ keyboard
    // One list feeds both the real shortcuts and the F1 help, so they never disagree.
    //  editor: only in the editor          bare: also not while typing in a text field
    //  canvas: only after clicking the stage or the layer list (Tab and arrows belong to the
    //          focused control otherwise)
    readonly property bool anyPopupOpen: settings.opened || shortcutsHelp.opened || confirm.opened || !!editor?.popupOpen
    readonly property bool inEditor: page === "editor" && !anyPopupOpen
    readonly property bool typing: !!activeFocusItem && activeFocusItem.cursorPosition !== undefined
    function allowed(s) {
        if (s.when && !s.when())
            return false;
        if (s.canvas)
            return inEditor && editor.keyFocus;
        if (s.bare)
            return inEditor && !typing;
        return s.editor ? inEditor : true;
    }
    readonly property var shortcutGroups: [
        { title: qsTr("Everywhere"), items: [
            { keys: ["F1"], label: qsTr("Show keyboard shortcuts"), run: () => shortcutsHelp.open(), when: () => !shortcutsHelp.opened },
            { keys: ["Ctrl+1"], label: qsTr("Players"), run: () => win.showPage("gallery") },
            { keys: ["Ctrl+2"], label: qsTr("Editor"), run: () => win.showPage("editor") },
            { keys: ["Ctrl+3"], label: qsTr("Liked songs"), run: () => win.showPage("liked") },
            { keys: ["Ctrl+F"], label: qsTr("Search the players or the liked songs"), run: () => (win.page === "liked" ? likedLoader.item : gallery).find(),
              when: () => !win.anyPopupOpen && win.page !== "editor" },
            { keys: ["Ctrl+,"], label: qsTr("Settings"), run: () => settings.open() },
            { keys: ["Ctrl+N"], label: qsTr("New player from scratch"), run: () => win.newFrom(""), when: () => !win.anyPopupOpen },
            { keys: ["Ctrl+O"], label: qsTr("Import .neco players"), run: () => gallery.openImport(), when: () => !win.anyPopupOpen },
            { keys: ["Ctrl+Shift+H"], label: qsTr("Show or hide the floating player"), run: () => Floating.toggleShown() },
            { keys: ["Ctrl+Shift+B"], label: qsTr("Shrink the player to a bubble (or back)"), run: () => win.host.setCollapsed(!Floating.collapsed) },
            { keys: ["Ctrl+W"], label: qsTr("Close this window"), run: () => win.close() },
            { keys: ["Ctrl+Q"], label: qsTr("Quit Neco's Miniplayer"), run: () => win.requestQuit() }
        ] },
        { title: qsTr("Editor"), items: [
            { keys: ["Ctrl+Z"], label: qsTr("Undo"), run: () => editor.undo(), editor: true },
            { keys: ["Ctrl+Shift+Z", "Ctrl+Y"], label: qsTr("Redo"), run: () => editor.redo(), editor: true },
            { keys: ["Ctrl+S"], label: qsTr("Save"), run: () => editor.save(), editor: true },
            { keys: ["Ctrl+Return", "Ctrl+Enter"], label: qsTr("Save and use this player"), run: () => editor.apply(), editor: true },
            { keys: ["Ctrl+E"], label: qsTr("Export .neco"), run: () => editor.exportCurrent(), editor: true },
            { keys: ["A"], label: qsTr("Add an element"), run: () => editor.openAddPopup(), bare: true },
            { keys: ["Ctrl+I"], label: qsTr("Add an image or GIF"), run: () => editor.openImagePicker(), editor: true },
            { keys: ["Del", "Backspace"], label: qsTr("Delete the selected element"), run: () => editor.removeSelected(), bare: true },
            { keys: ["Ctrl+D"], label: qsTr("Duplicate"), run: () => editor.duplicateSelected(), editor: true },
            { keys: ["Ctrl+X"], label: qsTr("Cut"), run: () => editor.cutSelected(), bare: true },
            { keys: ["Ctrl+C"], label: qsTr("Copy"), run: () => editor.copySelected(), bare: true },
            { keys: ["Ctrl+V"], label: qsTr("Paste"), run: () => editor.paste(), bare: true },
            { keys: ["Esc"], label: qsTr("Deselect"), run: () => editor.sel = -1, bare: true },
            { keys: ["Tab"], label: qsTr("Select the next element"), run: () => editor.selectNext(1), canvas: true },
            { keys: ["Shift+Tab", "Shift+Backtab", "Backtab"], label: qsTr("Select the previous element"), run: () => editor.selectNext(-1), canvas: true },
            { keys: ["← → ↑ ↓"], label: qsTr("Move 1 pixel") },
            { keys: ["Shift+← → ↑ ↓"], label: qsTr("Move 10 pixels") },
            { keys: ["Ctrl+]"], label: qsTr("Bring forward"), run: () => editor.moveLayer(1), editor: true },
            { keys: ["Ctrl+["], label: qsTr("Send backward"), run: () => editor.moveLayer(-1), editor: true },
            { keys: ["Ctrl+Shift+]", "Ctrl+}"], label: qsTr("Bring to front"), run: () => editor.moveLayerToEnd(true), editor: true },
            { keys: ["Ctrl+Shift+[", "Ctrl+{"], label: qsTr("Send to back"), run: () => editor.moveLayerToEnd(false), editor: true },
            { keys: ["Ctrl+H"], label: qsTr("Hide or show the element"), run: () => editor.toggleVisible(), editor: true },
            { keys: ["Ctrl+L"], label: qsTr("Lock or unlock the element"), run: () => editor.toggleLock(), editor: true },
            { keys: ["Ctrl+=", "Ctrl++"], label: qsTr("Zoom in"), run: () => editor.setZoom(editor.zoom * 1.2), editor: true },
            { keys: ["Ctrl+-"], label: qsTr("Zoom out"), run: () => editor.setZoom(editor.zoom / 1.2), editor: true },
            { keys: ["Ctrl+0"], label: qsTr("Fit to the window"), run: () => editor.fitZoom(), editor: true },
            { keys: ["Ctrl+P"], label: qsTr("Preview on screen on/off"), run: () => editor.livePreview = !editor.livePreview, editor: true }
        ] }
    ]
    readonly property var allShortcuts: shortcutGroups.reduce((all, g) => all.concat(g.items), [])

    // Shortcuts live inside items, so they always know their window.
    Repeater {
        model: win.allShortcuts.filter(s => !!s.run)
        delegate: Item {
            required property var modelData
            Shortcut {
                sequences: modelData.keys
                context: Qt.WindowShortcut
                autoRepeat: false
                enabled: win.allowed(modelData)
                onActivated: modelData.run()
            }
        }
    }
    // Arrow keys move the selection (Shift = 10 px) and repeat while held.
    Repeater {
        model: [["Left", -1, 0], ["Right", 1, 0], ["Up", 0, -1], ["Down", 0, 1]]
        delegate: Item {
            required property var modelData
            Shortcut {
                sequence: modelData[0]
                enabled: win.inEditor && editor.keyFocus && !!editor.selEl
                onActivated: editor.nudge(modelData[1], modelData[2])
            }
            Shortcut {
                sequence: "Shift+" + modelData[0]
                enabled: win.inEditor && editor.keyFocus && !!editor.selEl
                onActivated: editor.nudge(modelData[1] * 10, modelData[2] * 10)
            }
        }
    }

    // Keep the gallery's first frame independent of the settings pages and the keyboard guide.
    component DeferredDialog: Loader {
        active: false
        readonly property bool opened: !!item && item.opened
        readonly property bool showsAudio: opened && item.showsAudio === true
        function open(section) {
            active = true;
            if (section)
                item.showSection(section);
            item.open();
        }
        function close() { if (item) item.close(); }
    }
    DeferredDialog { id: settings; sourceComponent: SettingsDialog { host: win.host; onGalleryRequested: win.showPage("gallery") } }
    DeferredDialog { id: shortcutsHelp; sourceComponent: ShortcutsDialog { groups: win.shortcutGroups } }

    // After your third own player, once ever (and only in builds with a support link).
    Surface {
        id: nudge
        visible: AppInfo.supportNudge && AppInfo.supportUrl !== ""
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        width: 340
        height: nudgeColumn.implicitHeight + 40
        z: 900
        ColumnLayout {
            id: nudgeColumn
            anchors.fill: parent
            anchors.margins: 20
            spacing: 8
            Label {
                Layout.fillWidth: true
                text: qsTr("You've made three players")
                color: Theme.text
                font.pixelSize: Theme.heading
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.dim
                text: qsTr("Neco's Miniplayer is free and made in spare time. If you enjoy it, a small tip helps it grow. You won't see this again.")
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: 4
                spacing: 8
                ThemeButton { quiet: true; text: qsTr("Not now"); onClicked: AppInfo.dismissSupportNudge() }
                ThemeButton {
                    primary: true
                    iconName: "heart"
                    text: qsTr("Support Neco")
                    onClicked: { AppInfo.openSupport(); AppInfo.dismissSupportNudge(); }
                }
            }
        }
    }
    ConfirmDialog { id: confirm }
    Toast { id: toast }
}
