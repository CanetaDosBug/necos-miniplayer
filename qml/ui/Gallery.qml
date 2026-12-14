import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// "My players": every look, with live previews. Hover a card to see it move.
Item {
    id: gallery
    property var toast
    property var confirm
    property var skins: []
    property string filter: "all"
    property string search: ""
    signal editRequested(string id)
    signal newRequested(string templateId)

    readonly property var categories: [
        { id: "all", label: qsTr("All") },
        { id: "favorites", label: qsTr("★ Favorites") },
        { id: "mine", label: qsTr("Mine") },
        { id: "cute", label: qsTr("Cute") },
        { id: "futuristic", label: qsTr("Futuristic") },
        { id: "minimal", label: qsTr("Minimal") },
        { id: "retro", label: qsTr("Retro") },
        { id: "aero", label: qsTr("Aero & glossy") },
        { id: "chill", label: qsTr("Chill") },
        { id: "upright", label: qsTr("Square & tall") }
    ]
    readonly property var shown: {
        const q = search.trim().toLowerCase();
        return skins.filter(s => {
            if (filter === "mine" && s.builtin)
                return false;
            if (filter === "favorites" && !s.favorite)
                return false;
            // Square and portrait players, by their real shape (yours count too).
            if (filter === "upright" && !(s.width > 0 && s.width <= s.height * 1.15))
                return false;
            if (["all", "mine", "favorites", "upright"].indexOf(filter) < 0 && (s.tags || []).indexOf(filter) < 0)
                return false;
            return !q || (s.displayName + " " + s.displayDescription + " " + s.author).toLowerCase().indexOf(q) >= 0;
        });
    }

    function refresh() { skins = Skins.listSkins(); }
    Component.onCompleted: refresh()
    Connections {
        target: Skins
        function onSkinsChanged() { gallery.refresh(); }
        function onActiveSkinIdChanged() { gallery.refresh(); }
    }
    Connections {
        target: Lang
        function onLanguageChanged() { gallery.refresh(); }
    }

    function useSkin(id, name) {
        Skins.activeSkinId = id;
        Floating.shown = true;
        toast.show(qsTr("\"%1\" is your player now ✨").arg(name));
    }
    function openImport() { importDialog.open(); }

    FileDialog {
        id: importDialog
        title: qsTr("Import players")
        fileMode: FileDialog.OpenFiles
        nameFilters: [qsTr("Neco players (*.neco)"), qsTr("All files (*)")]
        onAccepted: {
            let ok = 0, last = "";
            for (const f of selectedFiles) {
                const r = Skins.importSkin(f);
                if (r.ok) { ok++; last = r.name; }
                else gallery.toast.show(r.error, true);
            }
            if (ok === 1) gallery.toast.show(qsTr("Imported: %1 🎉").arg(last));
            else if (ok > 1) gallery.toast.show(qsTr("%1 players imported 🎉").arg(ok));
        }
    }
    FileDialog {
        id: exportDialog
        property string skinId
        title: qsTr("Export player")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "neco"
        nameFilters: [qsTr("Neco players (*.neco)")]
        onAccepted: {
            const err = Skins.exportSkin(Skins.loadSkin(skinId), selectedFile);
            gallery.toast.show(err ? err : qsTr("Exported! Now just send the file to whoever you like 💌"), !!err);
        }
    }

    GridView {
        id: grid
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 12
        clip: true
        model: gallery.shown
        // Wide cards, so most players preview at 1:1 (pixel-exact).
        readonly property int columns: Math.max(1, Math.floor((width - 16) / 420))
        cellWidth: Math.floor((width - 16) / columns)
        cellHeight: 402
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 402
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        header: ColumnLayout {
            width: grid.width - 16
            spacing: 14
            Item { Layout.preferredHeight: 10 }
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 4
                    Label { text: qsTr("My players"); color: Theme.text; font.pixelSize: 28; font.weight: Font.Bold }
                    Label {
                        text: qsTr("Pick the look of your floating player, customize one, or build your own from scratch.")
                        color: Theme.dim
                        font.pixelSize: 13
                    }
                }
                Item { Layout.fillWidth: true }
                PillButton { text: qsTr("Import .neco"); iconName: "download"; onClicked: importDialog.open() }
                PillButton { text: qsTr("Open folder"); iconName: "folder"; onClicked: Skins.openSkinsFolder() }
                PillButton { text: qsTr("Create from scratch"); iconName: "plus"; primary: true; onClicked: gallery.newRequested("") }
            }
            Rectangle { // what is playing
                Layout.preferredHeight: 44
                Layout.preferredWidth: Math.min(grid.width - 16, nowRow.implicitWidth + 28)
                radius: 22
                color: Theme.panel
                border.color: Theme.border
                RowLayout {
                    id: nowRow
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 28)
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 10; Layout.preferredHeight: 10; radius: 5
                        color: Media.playing ? Theme.ok : Media.available ? "#f2c66d" : Theme.faint
                    }
                    Label {
                        color: Theme.text
                        font.pixelSize: 13
                        text: Media.available && Media.title
                            ? (Media.playing ? qsTr("Now playing: %1") : qsTr("Paused: %1")).arg(Media.title + (Media.artist ? " — " + Media.artist : ""))
                            : qsTr("No music playing. Open Spotify, YouTube, YouTube Music, VLC… and the player finds it by itself.")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.maximumWidth: grid.width - 220
                    }
                    Label {
                        visible: Media.available && Media.playerName !== ""
                        text: "· " + Media.playerName
                        color: Theme.dim
                        font.pixelSize: 12
                    }
                }
            }
            RowLayout { // categories + search
                Layout.fillWidth: true
                spacing: 12
                // The categories wrap onto a second line when the window is narrow.
                Flow {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100 // takes what is left, then wraps
                    spacing: 6
                    Repeater {
                        model: gallery.categories
                        delegate: PillButton {
                            required property var modelData
                            compact: true
                            checkable: true
                            checked: gallery.filter === modelData.id
                            text: modelData.label
                            onClicked: gallery.filter = modelData.id
                        }
                    }
                }
                TextField {
                    id: searchField
                    Layout.preferredWidth: 240
                    Layout.preferredHeight: 34
                    leftPadding: 34
                    placeholderText: qsTr("Search players…")
                    placeholderTextColor: Theme.faint
                    color: Theme.text
                    background: Rectangle {
                        radius: 17
                        color: Theme.panel
                        border.color: searchField.activeFocus ? Theme.accent2 : Theme.border
                        Icon {
                            x: 11
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            name: "search"
                            color: Theme.dim
                        }
                    }
                    text: gallery.search
                    onTextEdited: gallery.search = text
                    Keys.onEscapePressed: { text = ""; gallery.search = ""; focus = false; }
                }
            }
            Item { Layout.preferredHeight: 2 }
        }

        footer: Item {
            width: grid.width - 16
            height: 70
            Label {
                anchors.centerIn: parent
                text: gallery.shown.length === 0
                    ? qsTr("Nothing here yet. Try another category, or create your own player ✨")
                    : qsTr("Tip: .neco files you drop in the players folder show up here by themselves.")
                color: Theme.faint
                font.pixelSize: 12
            }
        }

        delegate: Item {
            required property var modelData
            width: grid.cellWidth
            height: grid.cellHeight
            SkinCard {
                anchors.fill: parent
                anchors.rightMargin: 16
                anchors.bottomMargin: 16
                skinId: modelData.id
                name: modelData.displayName
                author: modelData.author
                description: modelData.displayDescription
                builtin: modelData.builtin
                favorite: modelData.favorite
                active: modelData.id === Skins.activeSkinId
                onUse: gallery.useSkin(modelData.id, modelData.displayName)
                onEdit: gallery.editRequested(modelData.id)
                onDuplicate: {
                    const id = Skins.duplicateSkin(modelData.id);
                    gallery.toast.show(id ? qsTr("Copy created") : qsTr("Could not duplicate it"), !id);
                }
                onExportSkin: {
                    exportDialog.skinId = modelData.id;
                    exportDialog.selectedFile = Skins.suggestedFileName(Skins.loadSkin(modelData.id));
                    exportDialog.open();
                }
                onRemove: gallery.confirm.ask(qsTr("Delete \"%1\"? This cannot be undone.").arg(modelData.displayName),
                                              { yes: qsTr("Delete"), danger: true },
                                              () => {
                                                  if (Skins.deleteSkin(modelData.id))
                                                      gallery.toast.show(qsTr("Deleted"));
                                              })
            }
        }
    }
}
