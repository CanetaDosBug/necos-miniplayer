import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "Schema.js" as Schema

// Players: every look, each at its real size, in rows that fill the window.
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

    // The card that moves (the one under the mouse), and what it needs while it does.
    property Item movingCard: null
    readonly property bool showsAudio: !!movingCard && Schema.usesAudio(movingCard.skinData)
    readonly property bool showsVolume: !!movingCard && Schema.usesVolume(movingCard.skinData)

    readonly property var categories: [
        { id: "all", label: qsTr("All") },
        { id: "favorites", label: qsTr("Favorites") },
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

    // Pack by actual size. A short personal collection shares its first shelf with templates.
    readonly property real rowWidth: list.width - Theme.inset
    readonly property var rows: {
        if (rowWidth < 100)
            return [];
        const yours = shown.filter(s => isYours(s));
        const templates = shown.filter(s => !isYours(s));
        const out = [];
        let row = [], used = 0, height = 0;
        function flush(last) {
            if (!row.length)
                return;
            const extra = rowWidth - used;
            const share = last && extra > rowWidth / 4 ? 0 : Math.floor(extra / row.length);
            let x = 0;
            for (const tile of row) {
                tile.width += share;
                tile.x = x;
                x += tile.width + Theme.inset;
            }
            if (out.length === 1 && out[0].templates)
                out[0].split = row[out[0].count].x;
            out.push({ tiles: row, matHeight: height + 32 });
            used = height = 0;
            row = [];
        }
        function add(items, kind) {
            for (const [i, skin] of items.entries()) {
                const w = skin.width || 200, h = skin.height || 100;
                const k = Math.min(w > 480 || h > 360 ? 0.75 : 1, (rowWidth - 32) / w, 360 / h);
                const width = Math.min(rowWidth, Math.max(232, Math.round(w * k) + 32));
                if (used && used + Theme.inset + width > rowWidth)
                    flush(false);
                if (!i) {
                    if (kind === "templates" && out.length > 1)
                        flush(true);
                    if (!row.length)
                        out.push({ kind: kind, count: items.length });
                    else
                        out[0].templates = items.length;
                }
                used += (used ? Theme.inset : 0) + width;
                height = Math.max(height, Math.round(h * k));
                row.push({ skin, k, width });
            }
        }
        add(yours, "yours");
        add(templates, "templates");
        flush(true);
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
    // To the trash; where there is none (some disks), deleting for good is asked about on its own.
    function removeSkin(id, name) {
        confirm.ask(qsTr("Move “%1” to the trash?").arg(name), { yes: qsTr("Move to trash"), danger: true }, () => {
            if (Skins.removeSkin(id).ok) {
                toast.show(qsTr("Moved to trash"));
                return;
            }
            confirm.ask(qsTr("“%1” couldn't be moved to the trash. Delete it for good? You can't get it back.").arg(name),
                        { yes: qsTr("Delete for good"), danger: true },
                        () => {
                            const gone = Skins.deleteSkin(id);
                            toast.show(gone ? qsTr("Deleted") : qsTr("Couldn't delete it"), !gone);
                        });
        });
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
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2
        visible: drop.containsDrag
        Label {
            anchors.centerIn: parent
            text: qsTr("Drop to import")
            color: Theme.text
            font.pixelSize: Theme.heading
            font.weight: Font.DemiBold
        }
    }

    component Step: ColumnLayout {
        property alias text: stepLabel.text
        default property alias actions: stepActions.data
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        spacing: Theme.gap
        Label { id: stepLabel; Layout.fillWidth: true; color: Theme.text; wrapMode: Text.Wrap }
        RowLayout { id: stepActions; visible: implicitWidth > 0 }
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: Theme.margin
        anchors.rightMargin: 8
        clip: true
        model: gallery.rows
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 144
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
            Item { Layout.preferredHeight: 12 }

            // ---- first run: how it works, three tips (Neco's voice) ----
            Rectangle {
                id: welcomeStrip
                visible: AppInfo.welcomeStrip || gallery.forceWelcome
                Layout.fillWidth: true
                Layout.bottomMargin: 16
                Layout.preferredHeight: welcomeColumn.implicitHeight + 24
                radius: Theme.radiusDialog
                color: Theme.panel
                ColumnLayout {
                    id: welcomeColumn
                    anchors.fill: parent
                    anchors.margins: Theme.inset
                    anchors.rightMargin: 8
                    anchors.topMargin: Theme.gap
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Your floating player")
                            color: Theme.text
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
                            text: qsTr("The player stays above your windows.")
                            ThemeButton { compact: true; text: qsTr("Show me where"); onClicked: Floating.flash() }
                        }
                        Step {
                            text: qsTr("Right-click it to switch players, move to another monitor or set a sleep timer.")
                        }
                        Step {
                            text: Media.available ? qsTr("Pick a look below and press Use.")
                                                  : qsTr("Try a player with the sample song, even when nothing is playing.")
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
                radius: Theme.radiusDialog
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
                    text: qsTr("No music playing")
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
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    text: Media.title
                    textFormat: Text.PlainText
                    color: Theme.text
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    visible: Media.available && !!Media.artist
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    text: Media.artist
                    textFormat: Text.PlainText
                    color: Theme.dim
                    elide: Text.ElideRight
                }
                Label {
                    visible: Media.available && Media.playerName !== ""
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    elide: Text.ElideRight
                    text: qsTr("on %1").arg(Media.playerName)
                    textFormat: Text.PlainText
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
                    quiet: true
                    onClicked: importDialog.open()
                    ToolTip.visible: hovered
                    ToolTip.delay: 500
                    ToolTip.text: qsTr(".neco players and .necopack template packs (Ctrl+O)")
                }
                ThemeButton { text: qsTr("Open folder"); quiet: true; onClicked: Skins.openSkinsFolder() }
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
                    spacing: 0
                    Repeater {
                        model: gallery.categories
                        delegate: Chip {
                            required property var modelData
                            checked: gallery.filter === modelData.id
                            text: modelData.label
                            onClicked: gallery.filter = modelData.id
                        }
                    }
                }
                ThemeTextField {
                    id: searchField
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: Theme.unit
                    Layout.preferredWidth: Math.min(240, gallery.width / 5)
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
                    font.pixelSize: Theme.heading
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: gallery.rowWidth - 48
                    elide: Text.ElideRight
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

        component Section: RowLayout {
            property string title
            property int count
            height: parent.height
            spacing: Theme.gap
            Label { text: parent.title; color: Theme.text; font.pixelSize: Theme.heading; font.weight: Font.DemiBold }
            Label { text: parent.count; color: Theme.dim; font.features: { "tnum": 1 } }
            Rectangle { Layout.fillWidth: true; Layout.leftMargin: Theme.gap; height: 1; color: Theme.ring }
        }

        delegate: Item {
            id: rowItem
            required property var modelData
            required property int index
            readonly property int tileHeight: (modelData.matHeight || 0) + 64
            width: gallery.rowWidth
            height: modelData.kind ? 48 : tileHeight + Theme.gap

            Loader {
                anchors.fill: parent
                active: !!rowItem.modelData.kind
                sourceComponent: Item {
                    readonly property var section: rowItem.modelData
                    readonly property real split: section.split || width
                    Section {
                        width: parent.split - (parent.section.templates ? Theme.margin : 0)
                        title: parent.section.kind === "yours" ? qsTr("Yours") : qsTr("Templates")
                        count: parent.section.count
                    }
                    Section {
                        visible: !!parent.section.templates
                        x: parent.split
                        width: parent.width - x
                        title: qsTr("Templates")
                        count: parent.section.templates || 0
                    }
                }
            }

            // ---- a row of tiles ----
            Row {
                visible: !rowItem.modelData.kind
                spacing: Theme.inset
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
                        onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(rowItem.index, ListView.Contain)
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
                        onRemove: gallery.removeSkin(s.id, s.displayName)
                        onMovingChanged: {
                            if (moving)
                                gallery.movingCard = tile;
                            else if (gallery.movingCard === tile)
                                gallery.movingCard = null;
                        }
                    }
                }
            }
        }
    }
}
