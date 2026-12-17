import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Main window: "My players" (gallery) + Editor.
ApplicationWindow {
    id: win
    property var host
    property string initialPage: "gallery"
    property string page: "gallery"
    readonly property alias editorPage: editor
    readonly property bool shortcutsOpen: shortcutsHelp.opened
    signal closed()

    width: 1380
    height: 880
    minimumWidth: 1100
    minimumHeight: 680
    visible: !(host && host.snapshotMode)
    color: Theme.bg
    font.family: Theme.font

    palette.window: Theme.bg
    palette.windowText: Theme.text
    palette.base: "#120f19"
    palette.alternateBase: Theme.panel2
    palette.text: Theme.text
    palette.button: Theme.panel2
    palette.buttonText: Theme.text
    palette.brightText: "white"
    palette.highlight: Theme.accent
    palette.highlightedText: Theme.accentInk
    palette.accent: Theme.accent
    palette.link: Theme.accent
    palette.placeholderText: Theme.faint
    palette.toolTipBase: Theme.panel3
    palette.toolTipText: Theme.text
    palette.light: "#453f57"
    palette.midlight: "#2e293b"
    palette.mid: "#3a344a"
    palette.dark: "#0e0c14"
    palette.shadow: "black"
    title: { editor.rev; return page === "editor" && editor.skin
        ? editor.skin.meta.name + (editor.dirty ? " •" : "") + " — Neco's Miniplayer"
        : "Neco's Miniplayer"; }

    function showPage(p) {
        if (p === "settings") {
            settings.open();
            return;
        }
        if (p === "editor" && !editor.skin)
            editor.openSkin(Skins.activeSkinId);
        page = p;
        if (p === "editor")
            editor.takeFocus();
    }
    function editSkin(id) {
        editor.guard(() => {
            editor.openSkin(id);
            showPage("editor");
        });
    }
    // From Liked songs: the player in use opens in the editor with a ♥ button added.
    function addLikeButton() {
        editor.guard(() => {
            editor.openSkin(Skins.activeSkinId);
            showPage("editor");
            editor.addLikeButton();
        });
    }
    function newFrom(templateId) {
        editor.guard(() => {
            editor.startFrom(templateId);
            showPage("editor");
        });
    }
    // Used by `--snapshot` to show the app in interesting states.
    function prepareSnapshot(step) {
        settings.close();
        shortcutsHelp.close();
        editor.closeAddPopup();
        gallery.forceWelcome = false;
        if (step === "gallery") {
            showPage("gallery");
        } else if (step === "editor") {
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
            settings.showSection("general");
            settings.open();
        } else if (step === "liked") {
            showPage("liked");
        } else if (step === "sources" || step === "player-settings" || step === "about" || step === "autoswitch") {
            showPage("gallery");
            settings.showSection(step === "player-settings" ? "player" : step);
            settings.open();
        } else if (step === "welcome") {
            showPage("gallery");
            gallery.forceWelcome = true;
        }
    }
    function importFinished(r) {
        if (r.ok && r.count > 1)
            toast.show(qsTr("Pack \"%1\": %n player(s) imported 🎉", "", r.count).arg(r.pack));
        else if (r.ok)
            toast.show(qsTr("Imported: %1 🎉").arg(r.name));
        else
            toast.show(r.error || qsTr("Could not import it"), true);
    }

    Component.onCompleted: {
        Audio.simulate = !Media.playing;
        showPage(initialPage === "settings" ? "gallery" : initialPage);
        if (initialPage === "settings")
            settings.open();
    }
    onClosing: (close) => {
        if (editor.dirty) {
            close.accepted = false;
            confirm.ask(qsTr("Save the changes to \"%1\" before closing?").arg(editor.skin.meta.name),
                        { yes: qsTr("Save"), no: qsTr("Discard") },
                        () => { if (editor.save()) win.close(); },
                        () => { editor.dirty = false; win.close(); });
            return;
        }
        editor.livePreview = false;
        Audio.simulate = false;
        closed();
    }

    // ------------------------------------------------------------------ header
    header: Rectangle {
        height: 64
        color: Theme.panel
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 14
            spacing: 10

            Image {
                source: "qrc:/icons/necos-miniplayer-128.png"
                fillMode: Image.PreserveAspectFit
                mipmap: true
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
            }
            ColumnLayout {
                spacing: 0
                Label { text: "Neco's Miniplayer"; color: Theme.text; font.pixelSize: 16; font.weight: Font.Bold }
                Label { text: qsTr("your player, your way"); color: Theme.dim; font.pixelSize: 12 }
            }
            Item { Layout.preferredWidth: 18 }

            Rectangle { // tabs
                radius: 20
                color: Theme.bg
                border.color: Theme.border
                Layout.preferredHeight: 40
                Layout.preferredWidth: tabs.implicitWidth + 8
                RowLayout {
                    id: tabs
                    anchors.centerIn: parent
                    spacing: 4
                    PillButton {
                        text: qsTr("My players")
                        iconName: "gallery"
                        compact: true
                        checkable: true
                        checked: win.page === "gallery"
                        onClicked: win.showPage("gallery")
                        ToolTip.visible: hovered
                        ToolTip.delay: 600
                        ToolTip.text: "Ctrl+1"
                    }
                    PillButton {
                        text: qsTr("Editor")
                        iconName: "brush"
                        compact: true
                        checkable: true
                        checked: win.page === "editor"
                        onClicked: win.showPage("editor")
                        ToolTip.visible: hovered
                        ToolTip.delay: 600
                        ToolTip.text: "Ctrl+2"
                    }
                    PillButton {
                        text: qsTr("Liked songs")
                        iconName: "heart"
                        compact: true
                        checkable: true
                        checked: win.page === "liked"
                        onClicked: win.showPage("liked")
                        ToolTip.visible: hovered
                        ToolTip.delay: 600
                        ToolTip.text: "Ctrl+3"
                    }
                }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                visible: win.page === "editor"
                spacing: 4
                IconButton { iconName: "undo"; tip: qsTr("Undo (Ctrl+Z)"); enabled: editor.canUndo; onClicked: editor.undo() }
                IconButton { iconName: "redo"; tip: qsTr("Redo (Ctrl+Shift+Z)"); enabled: editor.canRedo; onClicked: editor.redo() }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: Theme.border; Layout.leftMargin: 6; Layout.rightMargin: 6 }
                PillButton {
                    text: qsTr("Preview on screen")
                    iconName: "monitor"
                    compact: true
                    checkable: true
                    checked: editor.livePreview
                    onToggled: editor.livePreview = checked
                    ToolTip.visible: hovered
                    ToolTip.delay: 400
                    ToolTip.text: qsTr("Shows what you are editing on the floating player, live")
                }
            }
            PillButton {
                text: qsTr("Simulate music")
                iconName: "notes"
                compact: true
                checkable: true
                checked: Audio.simulate
                onToggled: Audio.simulate = checked
                ToolTip.visible: hovered
                ToolTip.delay: 400
                ToolTip.text: Audio.simulate ? qsTr("Visualizers dance to a pretend beat (with no music on, the player shows a sample song)")
                                             : qsTr("Visualizers react to your computer's real sound")
            }
            IconButton {
                visible: AppInfo.supportUrl !== ""
                iconName: "heart"
                tint: Theme.accent
                tip: qsTr("Support Neco's Miniplayer ♥")
                onClicked: AppInfo.openSupport()
            }
            IconButton { iconName: "keyboard"; tip: qsTr("Keyboard shortcuts (F1)"); onClicked: shortcutsHelp.open() }
            IconButton { iconName: "settings"; tip: qsTr("Settings (Ctrl+,)"); onClicked: settings.open() }
            PillButton {
                visible: win.page === "editor"
                text: qsTr("Save")
                compact: true
                onClicked: editor.save()
            }
            PillButton {
                visible: win.page === "editor"
                text: qsTr("Use this player")
                iconName: "check"
                primary: true
                onClicked: editor.apply()
            }
        }
    }

    StackLayout {
        anchors.fill: parent
        currentIndex: win.page === "editor" ? 1 : win.page === "liked" ? 2 : 0

        Gallery {
            id: gallery
            toast: toast
            confirm: confirm
            onEditRequested: (id) => win.editSkin(id)
            onNewRequested: (id) => win.newFrom(id)
            onSettingsRequested: (section) => { settings.showSection(section); settings.open(); }
        }
        EditorPage {
            id: editor
            host: win.host
            toast: toast
            confirm: confirm
            active: win.page === "editor"
        }
        LikedPage {
            toast: toast
            onAddLikeButtonRequested: win.addLikeButton()
        }
    }

    // ------------------------------------------------------------------ keyboard
    // One list feeds both the real shortcuts and the F1 help, so they never disagree.
    //  editor: only in the editor          bare: also not while typing in a text field
    //  canvas: only after clicking the stage or the layer list (Tab and arrows belong to the
    //          focused control otherwise)
    readonly property bool anyPopupOpen: settings.opened || shortcutsHelp.opened || confirm.opened || editor.popupOpen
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
            { keys: ["Ctrl+1"], label: qsTr("My players"), run: () => win.showPage("gallery") },
            { keys: ["Ctrl+2"], label: qsTr("Editor"), run: () => win.showPage("editor") },
            { keys: ["Ctrl+3"], label: qsTr("Liked songs"), run: () => win.showPage("liked") },
            { keys: ["Ctrl+,"], label: qsTr("Settings"), run: () => settings.open() },
            { keys: ["Ctrl+N"], label: qsTr("New player from scratch"), run: () => win.newFrom(""), when: () => !win.anyPopupOpen },
            { keys: ["Ctrl+O"], label: qsTr("Import .neco players"), run: () => gallery.openImport(), when: () => !win.anyPopupOpen },
            { keys: ["Ctrl+Shift+H"], label: qsTr("Show or hide the floating player"), run: () => Floating.toggleShown() },
            { keys: ["Ctrl+Shift+B"], label: qsTr("Shrink the player to a bubble (or back)"), run: () => win.host.setCollapsed(!Floating.collapsed) },
            { keys: ["Ctrl+W"], label: qsTr("Close this window"), run: () => win.close() },
            { keys: ["Ctrl+Q"], label: qsTr("Quit Neco's Miniplayer"), run: () => Qt.quit() }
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

    SettingsDialog { id: settings; host: win.host }

    // After your third own player, once ever (and only in builds with a support link).
    Rectangle {
        id: nudge
        visible: AppInfo.supportNudge && AppInfo.supportUrl !== ""
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 20
        width: 340
        height: nudgeColumn.implicitHeight + 32
        radius: Theme.radius
        color: Theme.panel2
        border.color: Theme.accent2
        z: 900
        ColumnLayout {
            id: nudgeColumn
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                spacing: 10
                Icon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; name: "heart"; color: Theme.accent }
                Label { text: qsTr("Three players of your own!"); color: Theme.text; font.pixelSize: 15; font.weight: Font.Bold; Layout.fillWidth: true }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.dim
                font.pixelSize: 13
                text: qsTr("Neco's Miniplayer is free and made in spare time. If you enjoy it, a small tip helps it grow. You won't see this again.")
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                PillButton { compact: true; text: qsTr("Not now"); onClicked: AppInfo.dismissSupportNudge() }
                PillButton {
                    compact: true
                    primary: true
                    iconName: "heart"
                    text: qsTr("Support Neco ♥")
                    onClicked: { AppInfo.openSupport(); AppInfo.dismissSupportNudge(); }
                }
            }
        }
    }
    ShortcutsDialog { id: shortcutsHelp; groups: win.shortcutGroups }
    ConfirmDialog { id: confirm }
    Toast { id: toast }
}
