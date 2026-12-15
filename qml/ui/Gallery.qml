import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "Schema.js" as Schema

// "My players": every look, with live previews. Hover a card to see it move. Yours (the one in
// use, the ones you made and your favorites) come first, the templates after.
Item {
    id: gallery
    property var toast
    property var confirm
    property var skins: []
    property string filter: "all"
    property string search: ""
    property bool forceWelcome: false // `--snapshot` shows the first-run strip
    signal editRequested(string id)
    signal newRequested(string templateId)
    signal settingsRequested(string section)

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
    function isYours(s) { return s.id === Skins.activeSkinId || !s.builtin || s.favorite; }
    // Wide cards, so most players preview at 1:1 (pixel-exact).
    readonly property int columns: Math.max(1, Math.floor((list.width - 16) / 420))
    readonly property real cellWidth: Math.floor((list.width - 16) / columns)
    readonly property int cellHeight: 402
    // The list is made of rows: a section title, then that section's cards, a row at a time.
    readonly property var rows: {
        const out = [];
        const add = (kind, items) => {
            if (!items.length)
                return;
            out.push({ kind: kind, count: items.length });
            for (let i = 0; i < items.length; i += columns)
                out.push({ cards: items.slice(i, i + columns) });
        };
        add("yours", shown.filter(s => isYours(s)));
        add("templates", shown.filter(s => !isYours(s)));
        return out;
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
        // A player that sings along stays empty until lyrics are turned on: say where.
        const txt = Lyrics.online ? "" : Skins.loadSkin(id);
        if (txt && Schema.usesLyrics(JSON.parse(txt)))
            toast.show(qsTr("\"%1\" is your player now. Its lyrics need “Fetch lyrics online”.").arg(name), false,
                       qsTr("Turn on…"), () => gallery.settingsRequested("music"));
        else
            toast.show(qsTr("\"%1\" is your player now ✨").arg(name));
    }
    function openImport() { importDialog.open(); }
    // One message for whatever came in: a player, several, a template pack.
    function importFiles(urls) {
        let players = 0, last = "";
        for (const f of urls) {
            const r = Skins.importSkin(f);
            if (!r.ok) {
                gallery.toast.show(r.error, true);
                continue;
            }
            players += r.count || 1;
            last = r.count > 1 ? r.pack : r.name;
            if (r.count > 1)
                gallery.toast.show(qsTr("Pack \"%1\": %n player(s) imported 🎉", "", r.count).arg(r.pack));
        }
        if (players === 1)
            gallery.toast.show(qsTr("Imported: %1 🎉").arg(last));
        else if (players > 1 && urls.length > 1)
            gallery.toast.show(qsTr("%1 players imported 🎉").arg(players));
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import players")
        fileMode: FileDialog.OpenFiles
        nameFilters: [qsTr("Neco players and packs (*.neco *.necopack)"), qsTr("All files (*)")]
        onAccepted: gallery.importFiles(selectedFiles)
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

    // Players and packs dropped anywhere on the gallery.
    DropArea {
        id: drop
        anchors.fill: parent
        keys: ["text/uri-list"]
        onEntered: (d) => d.accepted = d.urls.some(u => /\.neco(pack)?$/i.test(String(u)))
        onDropped: (d) => {
            gallery.importFiles(d.urls.filter(u => /\.neco(pack)?$/i.test(String(u))));
            d.accept();
        }
    }
    Rectangle { // the drop target, while something is dragged over
        anchors.fill: parent
        anchors.margins: 10
        z: 10
        radius: Theme.radius + 6
        color: "#1aff8fc7"
        border.color: Theme.accent
        border.width: 2
        visible: drop.containsDrag
        Label {
            anchors.centerIn: parent
            text: qsTr("Drop to import")
            color: Theme.text
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
    }

    // A small numbered step of the welcome strip.
    component Step: RowLayout {
        id: step
        property int number
        property alias text: stepLabel.text
        default property alias actions: stepActions.data
        spacing: 10
        Rectangle {
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            radius: 12
            color: "#33ff8fc7"
            border.color: Theme.accent
            Label { anchors.centerIn: parent; text: step.number; color: Theme.accent; font.pixelSize: 12; font.weight: Font.Bold }
        }
        Label {
            id: stepLabel
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            color: Theme.text
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        RowLayout { id: stepActions; spacing: 6 }
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 12
        clip: true
        model: gallery.rows
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: gallery.cellHeight
        // Keyboard: Tab goes from card to card; the list follows the focused one.
        keyNavigationEnabled: false
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        // A strip that comes or goes at the top (welcome, a new version) doesn't scroll the page
        // when you are at the top.
        property real lastOriginY: 0
        Component.onCompleted: lastOriginY = originY
        onOriginYChanged: {
            if (contentY <= lastOriginY + 2)
                contentY = originY;
            lastOriginY = originY;
        }

        header: ColumnLayout {
            width: list.width - 16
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
                PillButton { text: qsTr("Import"); iconName: "download"; onClicked: importDialog.open()
                    ToolTip.visible: hovered; ToolTip.delay: 500; ToolTip.text: qsTr(".neco players and .necopack template packs") }
                PillButton { text: qsTr("Open folder"); iconName: "folder"; onClicked: Skins.openSkinsFolder() }
                PillButton { text: qsTr("Create from scratch"); iconName: "plus"; primary: true; onClicked: gallery.newRequested("") }
            }

            // ---- first run: how it works, in three steps ----
            Rectangle {
                id: welcomeStrip
                visible: AppInfo.welcomeStrip || gallery.forceWelcome
                Layout.fillWidth: true
                Layout.preferredHeight: welcomeRow.implicitHeight + 28
                radius: Theme.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#2a2036" }
                    GradientStop { position: 1; color: "#231d33" }
                }
                border.color: Theme.borderStrong
                RowLayout {
                    id: welcomeRow
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 10
                    anchors.topMargin: 14
                    anchors.bottomMargin: 14
                    spacing: 22
                    Step {
                        number: 1
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        text: qsTr("Your player is floating on your screen.")
                        PillButton { compact: true; text: qsTr("Show me"); iconName: "eye"; onClicked: Floating.flash() }
                    }
                    Step {
                        number: 2
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        text: qsTr("Right-click it for everything: players, monitor, sleep timer…")
                    }
                    Step {
                        number: 3
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        text: Media.available ? qsTr("Music found! Try another look below.") : qsTr("No music playing? Try it with a sample song.")
                        PillButton {
                            visible: !Media.available
                            compact: true
                            checkable: true
                            checked: Audio.simulate
                            text: qsTr("Simulate music")
                            iconName: "notes"
                            onToggled: { Audio.simulate = checked; if (checked) Floating.flash(); }
                        }
                    }
                    IconButton {
                        Layout.alignment: Qt.AlignTop
                        size: 28
                        iconName: "close"
                        tip: qsTr("Got it, hide this")
                        onClicked: { AppInfo.dismissWelcomeStrip(); gallery.forceWelcome = false; }
                    }
                }
            }

            // ---- a new version is out (only builds that check) ----
            Rectangle {
                visible: Updates.available
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 22
                color: "#1f2a24"
                border.color: "#3c6b52"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 6
                    spacing: 10
                    Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; name: "download"; color: Theme.ok }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Neco's Miniplayer %1 is out (you have %2).").arg(Updates.latestVersion).arg(AppInfo.version)
                        color: Theme.text
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                    PillButton { compact: true; text: qsTr("What's new"); onClicked: Updates.openRelease() }
                    IconButton { size: 28; iconName: "close"; tip: qsTr("Not now"); onClicked: Updates.dismiss() }
                }
            }

            Rectangle { // what is playing
                Layout.preferredHeight: 44
                Layout.preferredWidth: Math.min(list.width - 16, nowRow.implicitWidth + 28)
                radius: 22
                color: Theme.panel
                border.color: Theme.border
                RowLayout {
                    id: nowRow
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 20)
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
                        Layout.maximumWidth: list.width - (Media.available ? 220 : 420)
                    }
                    Label {
                        visible: Media.available && Media.playerName !== ""
                        text: "· " + Media.playerName
                        color: Theme.dim
                        font.pixelSize: 12
                    }
                    // Nothing found: two ways forward, right here (the welcome strip already
                    // offers the sample song while it is there).
                    PillButton {
                        visible: !Media.available && !welcomeStrip.visible
                        compact: true
                        checkable: true
                        checked: Audio.simulate
                        text: qsTr("Simulate music")
                        iconName: "notes"
                        onToggled: Audio.simulate = checked
                        ToolTip.visible: hovered
                        ToolTip.delay: 400
                        ToolTip.text: qsTr("The floating player shows a sample song and dances to a pretend beat")
                    }
                    PillButton {
                        visible: !Media.available
                        compact: true
                        text: qsTr("Choose source…")
                        iconName: "tune"
                        onClicked: gallery.settingsRequested("music")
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
                    Accessible.name: qsTr("Search players")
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
            width: list.width - 16
            height: 70
            Label {
                anchors.centerIn: parent
                text: gallery.shown.length === 0
                    ? qsTr("Nothing here yet. Try another category, or create your own player ✨")
                    : qsTr("Tip: .neco files you drop here or in the players folder show up by themselves.")
                color: Theme.faint
                font.pixelSize: 12
            }
        }

        delegate: Item {
            id: rowItem
            required property var modelData
            width: list.width - 16
            height: modelData.kind ? (modelData.kind === "yours" ? 46 : 62) : gallery.cellHeight

            // ---- a section title ----
            RowLayout {
                visible: !!rowItem.modelData.kind
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                spacing: 10
                Label {
                    text: rowItem.modelData.kind === "yours" ? qsTr("Yours") : qsTr("Templates")
                    color: Theme.text
                    font.pixelSize: 17
                    font.weight: Font.Bold
                }
                Label {
                    Layout.alignment: Qt.AlignBaseline
                    text: rowItem.modelData.kind === "yours" ? qsTr("in use, made by you and your favorites")
                                                             : qsTr("start from one and make it yours")
                    color: Theme.faint
                    font.pixelSize: 12
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.alignment: Qt.AlignVCenter; color: Theme.border }
                Label { text: rowItem.modelData.count || ""; color: Theme.faint; font.pixelSize: 12 }
            }

            // ---- a row of cards ----
            Row {
                visible: !rowItem.modelData.kind
                Repeater {
                    model: rowItem.modelData.cards || []
                    delegate: Item {
                        id: cell
                        required property var modelData
                        width: gallery.cellWidth
                        height: gallery.cellHeight
                        SkinCard {
                            anchors.fill: parent
                            anchors.rightMargin: 16
                            anchors.bottomMargin: 16
                            skinId: cell.modelData.id
                            name: cell.modelData.displayName
                            author: cell.modelData.author
                            description: cell.modelData.displayDescription
                            builtin: cell.modelData.builtin
                            favorite: cell.modelData.favorite
                            active: cell.modelData.id === Skins.activeSkinId
                            onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(gallery.rows.indexOf(rowItem.modelData), ListView.Contain)
                            onUse: gallery.useSkin(cell.modelData.id, cell.modelData.displayName)
                            onEdit: gallery.editRequested(cell.modelData.id)
                            onDuplicate: {
                                const id = Skins.duplicateSkin(cell.modelData.id);
                                gallery.toast.show(id ? qsTr("Copy created") : qsTr("Could not duplicate it"), !id);
                            }
                            onExportSkin: {
                                exportDialog.skinId = cell.modelData.id;
                                exportDialog.selectedFile = Skins.suggestedFileName(Skins.loadSkin(cell.modelData.id));
                                exportDialog.open();
                            }
                            onRemove: gallery.confirm.ask(qsTr("Move \"%1\" to the trash?").arg(cell.modelData.displayName),
                                                          { yes: qsTr("Move to trash"), danger: true },
                                                          () => {
                                                              const r = Skins.removeSkin(cell.modelData.id);
                                                              if (r.ok)
                                                                  gallery.toast.show(r.trashed ? qsTr("Moved to trash") : qsTr("Deleted"));
                                                              else
                                                                  gallery.toast.show(qsTr("Could not delete it"), true);
                                                          })
                        }
                    }
                }
            }
        }
    }
}
