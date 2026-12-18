import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "Schema.js" as Schema

// Players: every look, each at its real size on the cutting mat, in rows that fill the window.
// Yours (the one in use, the ones you made and your favorites) come first, the templates after.
Item {
    id: gallery
    property var toast
    property var confirm
    property var skins: []
    property string filter: "all"
    property string search: ""
    property bool forceWelcome: false // `--snapshot` shows the first-run welcome
    property string showActionsOf: ""  // `--snapshot`: this tile shows its actions, as under the mouse
    signal editRequested(string id)
    signal newRequested(string templateId)
    signal settingsRequested(string section)

    readonly property var categories: [
        { id: "all", label: qsTr("All") },
        { id: "favorites", label: qsTr("Favorites"), icon: "star" },
        { id: "mine", label: qsTr("Mine") },
        { id: "cute", label: qsTr("Cute") },
        { id: "futuristic", label: qsTr("Futuristic") },
        { id: "minimal", label: qsTr("Minimal") },
        { id: "retro", label: qsTr("Retro") },
        { id: "aero", label: qsTr("Aero & glossy") },
        { id: "chill", label: qsTr("Chill") },
        { id: "lyrics", label: qsTr("Lyrics") },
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

    // ---- tiles in justified rows ----
    // Each tile is as wide as its player (true size; big ones at 3/4) plus the mat around it; a
    // row takes as many as fit, then the leftover width is shared out so the row fills the window.
    readonly property int gap: 12
    readonly property int matSide: 16      // mat on each side of the player
    readonly property int matTopBottom: 40 // ruler marks above + size tag below
    readonly property int infoHeight: 70   // name + description/actions under the mat
    readonly property real rowWidth: list.width - 16
    function scaleFor(s) { return s.width > 480 || s.height > 360 ? 0.75 : 1; }
    function naturalWidth(s) { return Math.round(Math.max(120, s.width || 200) * scaleFor(s)) + 2 * matSide + 12; }
    function layoutRows(items) {
        const rows = [];
        let row = [], used = 0;
        const flush = (last) => {
            if (!row.length)
                return;
            const extra = Math.max(0, rowWidth - used - gap * 0);
            // The last row keeps its natural widths unless it is nearly full.
            const share = last && extra > rowWidth * 0.25 ? 0 : extra / (used - gap * (row.length - 1));
            let matH = 0;
            const tiles = row.map(s => {
                const k = scaleFor(s);
                matH = Math.max(matH, Math.round((s.height || 100) * k) + matTopBottom);
                return { skin: s, k: k, width: Math.floor(naturalWidth(s) * (1 + share)) };
            });
            rows.push({ tiles: tiles, matHeight: matH });
            row = [];
            used = 0;
        };
        for (const s of items) {
            const w = naturalWidth(s);
            if (row.length && used + gap + w > rowWidth)
                flush(false);
            used += (row.length ? gap : 0) + w;
            row.push(s);
        }
        flush(true);
        return rows;
    }
    // The list is made of rows: a section label, then that section's tiles, a row at a time.
    readonly property var rows: {
        const out = [];
        if (rowWidth < 100)
            return out;
        const add = (kind, items) => {
            if (!items.length)
                return;
            out.push({ kind: kind, count: items.length });
            for (const r of layoutRows(items))
                out.push(r);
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
            toast.show(qsTr("Using “%1” now. Its lyrics need “Fetch lyrics online”.").arg(name), false,
                       qsTr("Turn it on…"), () => gallery.settingsRequested("music"));
        else
            toast.show(qsTr("Using “%1” now").arg(name));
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
                gallery.toast.show(qsTr("Imported %n player(s) from “%1”", "", r.count).arg(r.pack));
        }
        if (players === 1)
            gallery.toast.show(qsTr("Imported “%1”").arg(last));
        else if (players > 1 && urls.length > 1)
            gallery.toast.show(qsTr("Imported %n player(s)", "", players));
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
            gallery.toast.show(err ? err : qsTr("Exported. Send the file to share the player."), !!err);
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
        anchors.margins: 12
        z: 10
        radius: Theme.radiusDialog
        color: "#e01e1f21"
        border.color: Theme.accent
        border.width: 2
        visible: drop.containsDrag
        Label {
            anchors.centerIn: parent
            text: qsTr("Drop to import")
            color: Theme.text
            font.family: Theme.voice
            font.pixelSize: Theme.heading
            font.weight: Font.DemiBold
        }
    }

    // One step of the first-run welcome: a real sequence, so it is numbered.
    component Step: ColumnLayout {
        id: step
        property string icon
        property alias text: stepLabel.text
        default property alias actions: stepActions.data
        spacing: 6
        RowLayout {
            spacing: 10
            Layout.fillWidth: true
            // What the tip is about (not an order: the three can be read in any order).
            Icon {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 2
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: step.icon
                color: Theme.accent
            }
            Label {
                id: stepLabel
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                color: Theme.text
                wrapMode: Text.Wrap
            }
        }
        RowLayout { id: stepActions; spacing: 6; Layout.leftMargin: 28; Layout.preferredHeight: children.length ? implicitHeight : 0 }
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 8
        clip: true
        model: gallery.rows
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400
        // Keyboard: Tab goes from tile to tile; the list follows the focused one.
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
            width: gallery.rowWidth
            spacing: 0
            Item { Layout.preferredHeight: 16 }

            // ---- first run: how it works, three tips (Neco's voice) ----
            Rectangle {
                id: welcomeStrip
                visible: AppInfo.welcomeStrip || gallery.forceWelcome
                Layout.fillWidth: true
                Layout.bottomMargin: 16
                Layout.preferredHeight: welcomeColumn.implicitHeight + 40
                radius: Theme.radiusTile
                color: Theme.panel
                ColumnLayout {
                    id: welcomeColumn
                    anchors.fill: parent
                    anchors.margins: 20
                    anchors.rightMargin: 8
                    anchors.topMargin: 14
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Three things to get you going")
                            color: Theme.text
                            font.family: Theme.voice
                            font.pixelSize: Theme.heading
                            font.weight: Font.DemiBold
                        }
                        IconButton {
                            iconName: "close"
                            tip: qsTr("Got it, hide this")
                            onClicked: { AppInfo.dismissWelcomeStrip(); gallery.forceWelcome = false; }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.rightMargin: 12
                        spacing: 32
                        Step {
                            icon: "monitor"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            text: qsTr("Your player floats on your desktop, above your windows.")
                            ThemeButton { compact: true; text: qsTr("Show me where"); onClicked: Floating.flash() }
                        }
                        Step {
                            icon: "more"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            text: qsTr("Right-click it for everything else: players, monitor, sleep timer.")
                        }
                        Step {
                            icon: "brush"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            text: Media.available ? qsTr("Pick a look below and press Use.")
                                                  : qsTr("Pick a look below. No music on? Try them with a sample song.")
                            ThemeButton {
                                compact: true
                                visible: !Media.available && !Audio.simulate
                                text: qsTr("Play the sample song")
                                onClicked: Audio.simulate = true
                            }
                        }
                    }
                }
            }

            // ---- a new version is out (only builds that check) ----
            Rectangle {
                visible: Updates.available
                Layout.fillWidth: true
                Layout.bottomMargin: 12
                Layout.preferredHeight: 48
                radius: Theme.radiusTile
                color: Theme.panel
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 4
                    spacing: 10
                    Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; name: "download"; color: Theme.accent }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Neco's Miniplayer %1 is out (you have %2).").arg(Updates.latestVersion).arg(AppInfo.version)
                        color: Theme.text
                        font.features: { "tnum": 1 }
                        elide: Text.ElideRight
                    }
                    ThemeButton { compact: true; text: qsTr("What's new"); onClicked: Updates.openRelease() }
                    IconButton { iconName: "close"; tip: qsTr("Not now"); onClicked: Updates.dismiss() }
                }
            }

            // ---- what is playing, and the page's own actions ----
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                spacing: 8
                Icon {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    name: "note"
                    color: Media.playing ? Theme.accent : Theme.dim
                }
                Label { // nothing found
                    visible: !(Media.available && Media.title)
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    text: qsTr("No music playing. Open Spotify, YouTube, VLC… and the player finds it on its own.")
                    color: Theme.dim
                    elide: Text.ElideRight
                }
                Label {
                    visible: Media.available && !!Media.title && !Media.playing
                    text: qsTr("Paused")
                    color: Theme.dim
                }
                Label {
                    visible: Media.available && !!Media.title
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    text: Media.title
                    color: Theme.text
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    visible: Media.available && !!Media.artist
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    text: Media.artist
                    color: Theme.dim
                    elide: Text.ElideRight
                }
                Label {
                    visible: Media.available && Media.playerName !== ""
                    text: qsTr("on %1").arg(Media.playerName)
                    color: Theme.dim
                }
                ThemeButton {
                    quiet: true
                    compact: true
                    text: qsTr("Choose source…")
                    onClicked: gallery.settingsRequested("music")
                }
                Item { Layout.fillWidth: true }
                ThemeButton {
                    text: qsTr("Import")
                    iconName: "download"
                    onClicked: importDialog.open()
                    ToolTip.visible: hovered
                    ToolTip.delay: 500
                    ToolTip.text: qsTr(".neco players and .necopack template packs (Ctrl+O)")
                }
                ThemeButton { text: qsTr("Open folder"); iconName: "folder"; onClicked: Skins.openSkinsFolder() }
                ThemeButton {
                    text: qsTr("New player")
                    iconName: "plus"
                    primary: true
                    onClicked: gallery.newRequested("")
                    ToolTip.visible: hovered
                    ToolTip.delay: 500
                    ToolTip.text: qsTr("Start from an empty canvas (Ctrl+N)")
                }
            }

            RowLayout { // filters + search
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 12
                // The filters wrap onto a second line when the window is narrow.
                Flow {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100 // takes what is left, then wraps
                    spacing: 6
                    Repeater {
                        model: gallery.categories
                        delegate: Chip {
                            required property var modelData
                            checked: gallery.filter === modelData.id
                            text: modelData.label
                            iconName: modelData.icon || ""
                            onClicked: gallery.filter = modelData.id
                        }
                    }
                }
                ThemeTextField {
                    id: searchField
                    Layout.preferredWidth: 240
                    leftPadding: 34
                    placeholderText: qsTr("Search players…")
                    Accessible.name: qsTr("Search players")
                    text: gallery.search
                    onTextEdited: gallery.search = text
                    Keys.onEscapePressed: { text = ""; gallery.search = ""; focus = false; }
                    Icon {
                        x: 11
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        name: "search"
                        color: Theme.dim
                    }
                }
            }
            Item { Layout.preferredHeight: 4 }
        }

        footer: Item {
            width: gallery.rowWidth
            height: gallery.shown.length === 0 ? 260 : 64
            // Nothing matches: say so, and offer the way forward.
            ColumnLayout {
                visible: gallery.shown.length === 0
                anchors.centerIn: parent
                spacing: 10
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Nothing here yet")
                    color: Theme.text
                    font.family: Theme.voice
                    font.pixelSize: Theme.heading
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: gallery.search !== "" ? qsTr("No player matches “%1”.").arg(gallery.search)
                                                : qsTr("Try another filter, or make a player of your own.")
                    color: Theme.dim
                }
                ThemeButton {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    text: qsTr("New player")
                    iconName: "plus"
                    onClicked: gallery.newRequested("")
                }
            }
            Label {
                visible: gallery.shown.length > 0
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Players you drop here, or put in the players folder, show up on their own.")
                color: Theme.dim
            }
        }

        delegate: Item {
            id: rowItem
            required property var modelData
            readonly property int tileHeight: (modelData.matHeight || 0) + 12 + gallery.infoHeight
            width: gallery.rowWidth
            height: modelData.kind ? 52 : tileHeight + gallery.gap

            // ---- a section label: quiet, with how many ----
            RowLayout {
                visible: !!rowItem.modelData.kind
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                spacing: 8
                Label {
                    text: rowItem.modelData.kind === "yours" ? qsTr("Yours") : qsTr("Templates")
                    color: Theme.text
                    font.pixelSize: Theme.title
                    font.weight: Font.DemiBold
                }
                Label {
                    text: rowItem.modelData.count || ""
                    color: Theme.dim
                    font.features: { "tnum": 1 }
                }
            }

            // ---- a row of tiles ----
            Row {
                visible: !rowItem.modelData.kind
                spacing: gallery.gap
                Repeater {
                    model: rowItem.modelData.tiles || []
                    delegate: SkinCard {
                        id: tile
                        required property var modelData
                        readonly property var s: modelData.skin
                        width: modelData.width
                        height: rowItem.tileHeight
                        matHeight: rowItem.modelData.matHeight
                        k: modelData.k
                        skinWidth: s.width
                        skinHeight: s.height
                        skinId: s.id
                        name: s.displayName
                        author: s.author
                        description: s.displayDescription
                        builtin: s.builtin
                        favorite: s.favorite
                        active: s.id === Skins.activeSkinId
                        showActions: s.id === gallery.showActionsOf
                        onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(gallery.rows.indexOf(rowItem.modelData), ListView.Contain)
                        onUse: gallery.useSkin(s.id, s.displayName)
                        onEdit: gallery.editRequested(s.id)
                        onDuplicate: {
                            const id = Skins.duplicateSkin(s.id);
                            gallery.toast.show(id ? qsTr("Duplicated “%1”").arg(s.displayName) : qsTr("Couldn't duplicate it"), !id);
                        }
                        onExportSkin: {
                            exportDialog.skinId = s.id;
                            exportDialog.selectedFile = Skins.suggestedFileName(Skins.loadSkin(s.id));
                            exportDialog.open();
                        }
                        onRemove: gallery.confirm.ask(qsTr("Move “%1” to the trash?").arg(s.displayName),
                                                      { yes: qsTr("Move to trash"), danger: true },
                                                      () => {
                                                          const r = Skins.removeSkin(s.id);
                                                          if (r.ok)
                                                              gallery.toast.show(r.trashed ? qsTr("Moved to trash") : qsTr("Deleted"));
                                                          else
                                                              gallery.toast.show(qsTr("Couldn't move it to the trash"), true);
                                                      })
                    }
                }
            }
        }
    }
}
