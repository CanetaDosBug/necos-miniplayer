import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Window
import QtCore
import "Schema.js" as Schema
import "Shelf.js" as Shelf

// Players: a shelf. Yours first, then one shelf per family, every player at its real size and all
// of a row on one line. They are pictures; only the one you point at (or have the keyboard on) is
// alive.
Item {
    id: gallery
    property var toast
    property var confirm
    property bool onScreen: true
    property real ratio: Screen.devicePixelRatio // pixels of the screen per pixel
    property var skins: []
    property string search: ""
    property bool forceWelcome: false // `--snapshot` shows the first-run welcome
    property string showActionsOf: ""  // `--snapshot`: this one shows its actions, as under the mouse
    onShowActionsOfChanged: {
        const at = placeOf(showActionsOf), card = at ? cardAt(at[0], at[1]) : null;
        if (card)
            choose(card);
    }
    signal editRequested(string id)
    signal newRequested(string templateId)
    signal settingsRequested(string section)

    // What the live one needs while it is.
    property Item chosen: null
    readonly property var liveSkin: chosen ? chosen.liveSkin : null
    readonly property bool showsAudio: !!liveSkin && Schema.usesAudio(liveSkin)
    readonly property bool showsVolume: !!liveSkin && Schema.usesVolume(liveSkin)

    // Many players have no box of their own: how they look on light and on dark. Remembered.
    property alias light: kept.light
    Settings {
        id: kept
        category: "gallery"
        property bool light: false
    }

    // ---- who stands where ----
    readonly property int gap: 40 // between what one sees of two neighbours
    readonly property real column: Math.max(200, list.width - 2 * Theme.margin)
    readonly property color surface: light ? Theme.desk : Theme.bg
    // Without a graphics card pictures have no transparency: there, the surface is part of them.
    readonly property color behind: gallery.GraphicsInfo.api === GraphicsInfo.Software ? surface : "transparent"
    readonly property string look: Lang.language + (behind.a ? behind : "")
    property var rows: [] // [{title} or {items: [{id, name, …}], pictures}], top to bottom
    property string arranged: ""
    readonly property int found: rows.reduce((n, r) => n + (r.items ? r.items.length : 0), 0)
    onColumnChanged: arrange()
    onLookChanged: arrange()
    onRatioChanged: arrange()
    onSearchChanged: { arrange(); list.positionViewAtBeginning(); }
    onSkinsChanged: arrange()

    function item(s) {
        const k = Math.min(1, column / s.reach.width), areaW = Shelf.whole(s.width * k), areaH = Shelf.whole(s.height * k);
        return { id: s.id, name: s.displayName, author: s.author, description: s.displayDescription, builtin: s.builtin, stamp: s.stamp,
                 k: k, areaW: areaW, areaH: areaH, // the picture, and the room at its edges that always stays empty
                 left: Math.floor(s.reach.left * k), top: Math.floor(s.reach.top * k),
                 right: Math.floor(areaW - s.reach.right * k), foot: Math.floor(areaH - s.reach.bottom * k),
                 w: Math.ceil(s.reach.width * k) + 2, h: Math.ceil(s.reach.height * k) };
    }
    // Only what really changed builds the shelf again.
    function arrange() {
        if (list.width <= 0)
            return;
        const next = [];
        const put = (title, rows) => {
            if (title && rows.length)
                next.push({ title: title });
            for (const row of rows) // (pictures taken for another screen aren't sharp on this one)
                next.push({ items: row, pictures: look + "@" + ratio });
        };
        const all = skins.map(s => item(s));
        // Copies of the app's own players that an earlier version left in your folder aren't what
        // you made: they come last, and don't stand between you and the players of today.
        const today = s => Shelf.families.some(f => f[0] === s.tags[0]);
        const family = s => s.builtin ? s.tags[0] || "" : s.author === "Neco's Miniplayer" && !today(s) ? "old" : "own";
        const shelves = [["own", qsTr("Yours")]].concat(Shelf.families.map(f => [f[0], qsTranslate("Shelf", f[1])]),
                                                        [["old", qsTr("From earlier versions")]]);
        const q = Shelf.plain(search.trim());
        const results = [];
        for (const [key, title] of shelves) {
            const full = Shelf.fill(all.filter((it, i) => family(skins[i]) === key), column, gap);
            if (!q)
                put(title, full);
            else // in the order they stand on the shelf
                for (const it of [].concat(...full))
                    if (Shelf.plain([it.name, it.description, it.author, title].join(" ")).indexOf(q) >= 0)
                        results.push(it);
        }
        if (q)
            put("", Shelf.flow(results, column, gap));
        const key = JSON.stringify(next);
        if (key === arranged)
            return;
        // Whoever was at the top of the window stays there.
        const top = list.indexAt(1, list.contentY + 1), down = top < 0 ? 0 : list.contentY - list.itemAtIndex(top).y;
        const first = top >= 0 && rows[top] ? (rows[top].items || [rows[top]])[0] : null;
        if (focused && focused.focusInside)
            Qt.callLater(keepKeyboard);
        arranged = key;
        rows = next;
        const now = first ? next.findIndex(r => r.items ? r.items.some(it => it.id === first.id) : r.title === first.title) : -1;
        if (now > 0 || down > 0 && now === 0) {
            list.positionViewAtIndex(now, ListView.Beginning);
            list.contentY += down;
            list.returnToBounds();
        }
    }
    function refresh() { skins = Skins.listSkins(); }
    Component.onCompleted: refresh()
    Connections {
        target: Skins
        function onSkinsChanged() { gallery.refresh(); }
    }
    Connections {
        target: Lang
        function onLanguageChanged() { gallery.refresh(); }
    }

    // ---- the one you point at, or the one with the keyboard: whichever came last ----
    function choose(card) {
        if (chosen === card)
            return;
        if (chosen)
            chosen.chosen = false;
        chosen = card;
        if (card)
            card.chosen = true;
    }
    function leave(card) { // (the mouse may only have gone from the player to its buttons)
        Qt.callLater(() => {
            if (chosen && !chosen.pointed && !chosen.focusInside && !chosen.menuOpen && chosen.skinId !== showActionsOf)
                choose(focused && focused.focusInside ? focused : null);
        });
    }
    // The keyboard may scroll another player under a mouse that lies still: nobody points at that
    // one until the mouse moves.
    property bool mouseLies: false
    property point mouseAt // in the window
    function mouseIsAt(at) {
        if (at.x === mouseAt.x && at.y === mouseAt.y)
            return;
        mouseAt = at;
        mouseLies = false;
    }
    HoverHandler { onPointChanged: if (hovered) gallery.mouseIsAt(point.scenePosition) } // (a player keeps it to itself, and says it)
    property Item focused: null     // the last one that had the keyboard
    property string focusedId: ""   // (its row may be gone by now)
    property bool byKeys: false     // it came to it by a key
    function cardAt(row, n) { const r = list.itemAtIndex(row); return r ? r.cardAt(n) : null; }
    function goTo(row, n) {
        mouseLies = true;
        // The title of a shelf comes along with its first row.
        if (row > 0 && rows[row - 1].title)
            list.positionViewAtIndex(row - 1, ListView.Contain);
        list.positionViewAtIndex(row, ListView.Contain);
        const card = cardAt(row, n);
        if (card)
            card.take(Qt.TabFocusReason);
    }
    function placeOf(id) { // [row, n]
        for (let r = 0; r < rows.length; ++r) {
            const n = (rows[r].items || []).findIndex(it => it.id === id);
            if (n >= 0)
                return [r, n];
        }
        return null;
    }
    function goToId(id) { // (or to the first one)
        const at = placeOf(id) || [rows.findIndex(r => !!r.items), 0];
        if (at[0] >= 0)
            goTo(at[0], at[1]);
    }
    // Nobody has the keyboard when the window opens: the first arrow key goes to the shelf.
    readonly property bool inFront: visible && Window.active
    onInFrontChanged: if (inFront) Qt.callLater(keepKeyboard)
    // The player with the keyboard is gone: the shelf was built again (a wider window), or its row
    // was scrolled away. It gets it back where it stands now; out of sight, the shelf waits for a
    // key, so that nobody is pulled back to it.
    function keepKeyboard() {
        if (!Window.active || !visible)
            return;
        const has = Window.activeFocusItem;
        let nobody = !has || has.parent === list.contentItem; // (a list hands it to a row of its own)
        for (let i = list; i && !nobody; i = i.parent)
            nobody = i === has;
        if (!nobody)
            return;
        list.forceLayout();
        const at = placeOf(focusedId), card = at ? cardAt(at[0], at[1]) : null;
        mouseLies = byKeys;
        if (card)
            card.take(byKeys ? Qt.TabFocusReason : Qt.MouseFocusReason);
        else
            entry.wait();
    }
    function move(row, n, key) {
        const step = dir => { let r = row + dir; while (rows[r] && !rows[r].items) r += dir; return rows[r] ? r : -1; };
        const items = rows[row].items;
        if (key === Qt.Key_Home) {
            goTo(rows.findIndex(r => !!r.items), 0);
        } else if (key === Qt.Key_End) {
            goTo(rows.length - 1, rows[rows.length - 1].items.length - 1);
        } else if (key === Qt.Key_Right && n + 1 < items.length) {
            goTo(row, n + 1);
        } else if (key === Qt.Key_Left && n > 0) {
            goTo(row, n - 1);
        } else {
            const r = step(key === Qt.Key_Left || key === Qt.Key_Up ? -1 : 1);
            if (r < 0)
                return;
            if (key === Qt.Key_Right) {
                goTo(r, 0);
            } else if (key === Qt.Key_Left) {
                goTo(r, rows[r].items.length - 1);
            } else { // up and down: whoever stands closest
                goTo(r, Shelf.nearest(items, n, rows[r].items, gap));
            }
        }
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
    // (Not in the card: the shelf is built again as soon as the copy is there, and the card goes.)
    function duplicate(id, name) {
        const copy = Skins.duplicateSkin(id);
        toast.show(copy ? qsTr("Duplicated “%1”").arg(name) : qsTr("Couldn't duplicate it"), !copy);
        if (copy)
            reveal(copy);
    }
    // To the trash; where there is none (some disks), deleting for good is asked about on its own.
    function removeSkin(id, name) {
        // The keyboard stands on it: it goes on to the one beside (or to the one in use).
        const at = focusedId === id && focused && focused.byKeyboard ? placeOf(id) : null;
        const items = at ? rows[at[0]].items : [], next = at ? items[at[1] + 1] || items[at[1] - 1] : null;
        const goOn = () => { if (at) heir = next ? next.id : Skins.activeSkinId; };
        confirm.ask(qsTr("Move “%1” to the trash?").arg(name), { yes: qsTr("Move to trash"), danger: true }, () => {
            if (Skins.removeSkin(id).ok) {
                toast.show(qsTr("Moved to trash"));
                goOn();
                return;
            }
            confirm.ask(qsTr("“%1” couldn't be moved to the trash. Delete it for good? You can't get it back.").arg(name),
                        { yes: qsTr("Delete for good"), danger: true },
                        () => {
                            const gone = Skins.deleteSkin(id);
                            toast.show(gone ? qsTr("Deleted") : qsTr("Couldn't delete it"), !gone);
                            if (gone)
                                goOn();
                        });
        });
    }
    // Who has the keyboard next. Not before the question is gone: as it closes, it hands the
    // keyboard to the page, whoever had taken it in the meantime.
    property string heir: ""
    readonly property bool heirsTurn: heir !== "" && !confirm?.visible
    onHeirsTurnChanged: if (heirsTurn) Qt.callLater(() => { goToId(heir); heir = ""; })
    function openImport() { importDialog.open(); }
    // One message for whatever came in: a player, several, a template pack.
    function importFiles(urls) {
        let players = 0, last = "", newest = "";
        for (const f of urls) {
            const r = Skins.importSkin(f);
            if (!r.ok) {
                gallery.toast.show(r.error, true);
                continue;
            }
            players += r.count || 1;
            last = r.count > 1 ? r.pack : r.name;
            newest = r.id || newest;
            if (r.count > 1)
                gallery.toast.show(qsTr("Imported %n player(s) from “%1”", "", r.count).arg(r.pack));
        }
        if (players === 1)
            gallery.toast.show(qsTr("Imported “%1”").arg(last));
        else if (players > 1 && urls.length > 1)
            gallery.toast.show(qsTr("Imported %n player(s)", "", players));
        if (newest)
            reveal(newest);
    }
    // Somebody new on the shelf: there it is.
    function reveal(id) {
        clearSearch();
        Qt.callLater(goToId, id);
    }
    function clearSearch() { search = ""; searchField.text = ""; }
    function find() { searchField.forceActiveFocus(Qt.ShortcutFocusReason); searchField.selectAll(); }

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

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // A line of its own at the top: how it works (the first time), a new version.
        component Strip: Rectangle {
            id: strip
            property alias text: stripText.text
            default property alias actions: stripActions.data
            signal closed()
            property string closeTip
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.leftMargin: Theme.margin
            Layout.rightMargin: Theme.margin
            implicitHeight: Math.max(48, stripText.implicitHeight + 24)
            radius: Theme.radiusDialog
            color: Theme.panel
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 4
                spacing: 8
                Label {
                    id: stripText
                    Layout.fillWidth: true
                    color: Theme.text
                    font.features: { "tnum": 1 }
                    wrapMode: Text.Wrap
                }
                RowLayout { id: stripActions; spacing: 8 }
                IconButton { iconName: "close"; tip: strip.closeTip; onClicked: strip.closed() }
            }
        }
        Strip {
            visible: AppInfo.welcomeStrip || gallery.forceWelcome
            text: qsTr("Click a player to use it: it stays above your other windows, and a right click on it opens its menu.")
            closeTip: qsTr("Got it, hide this")
            onClosed: { AppInfo.dismissWelcomeStrip(); gallery.forceWelcome = false; }
            ThemeButton { compact: true; text: qsTr("Show me where"); onClicked: Floating.flash() }
        }
        Strip { // (only builds that check)
            visible: Updates.available
            text: qsTr("Neco's Miniplayer %1 is out (you have %2).").arg(Updates.latestVersion).arg(AppInfo.version)
            closeTip: qsTr("Not now")
            onClosed: Updates.dismiss()
            ThemeButton { compact: true; text: qsTr("What's new"); onClicked: Updates.openRelease() }
        }

        RowLayout { // what is playing, and the page's own controls
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            Layout.leftMargin: Theme.margin
            Layout.rightMargin: Theme.margin
            spacing: 8
            Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                name: "note"
                color: Media.playing ? Theme.accent : Theme.dim
            }
            Label {
                visible: !(Media.available && Media.title)
                text: qsTr("No music playing")
                color: Theme.dim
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
                visible: Media.available && !!Media.artist && gallery.width >= 1100
                Layout.fillWidth: true
                Layout.maximumWidth: Math.ceil(implicitWidth)
                text: Media.artist
                textFormat: Text.PlainText
                color: Theme.dim
                elide: Text.ElideRight
            }
            Label {
                visible: Media.available && Media.playerName !== "" && gallery.width >= 1300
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
            ToggleSwitch {
                id: lightSwitch
                visible: gallery.width >= 960
                text: qsTr("Light background")
                checked: gallery.light
                onToggled: gallery.light = checked
            }
            ThemeButton { // the same, where there is no room for its name
                visible: !lightSwitch.visible
                quiet: true
                iconName: "contrast"
                Accessible.name: lightSwitch.text
                checkable: true
                checked: gallery.light
                onToggled: gallery.light = checked
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: lightSwitch.text
            }
            ThemeTextField {
                id: searchField
                Layout.leftMargin: 8
                Layout.preferredWidth: Math.max(160, Math.min(240, gallery.width / 5))
                leftPadding: 34
                placeholderText: qsTr("Search players…")
                Accessible.name: qsTr("Search players")
                text: gallery.search
                onTextEdited: gallery.search = text
                Keys.onEscapePressed: if (text) gallery.clearSearch(); else gallery.goToId(gallery.focusedId || Skins.activeSkinId)
                Keys.onDownPressed: gallery.goToId("")
                Keys.onReturnPressed: gallery.goToId("")
                Keys.onEnterPressed: gallery.goToId("")
                Icon {
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    name: "search"
                    color: Theme.dim
                }
            }
            ThemeButton {
                text: qsTr("Import")
                quiet: true
                onClicked: importDialog.open()
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: qsTr(".neco players and .necopack template packs (Ctrl+O)")
            }
            ThemeButton {
                id: newButton
                text: qsTr("New player")
                iconName: "plus"
                primary: true
                KeyNavigation.tab: gallery.found ? entry : showAll // (said here too, or every player below would put itself there)
                onClicked: gallery.newRequested("")
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: qsTr("Start from an empty canvas (Ctrl+N)")
            }
        }

        // ---- the shelf ----
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: gallery.surface

            // The shelf is one stop for Tab: it leads to the player you were on (or the one in
            // use), the arrow keys go on from there. Its order is set by hand, since a list keeps
            // its rows in the order they were made: New player, a player and its buttons, the footer.
            Item {
                id: entry
                activeFocusOnTab: !(gallery.focused && gallery.focused.focusInside) && gallery.found > 0
                property bool waiting: false
                function wait() { waiting = true; forceActiveFocus(); }
                function go() { gallery.goToId(gallery.focusedId || Skins.activeSkinId); }
                onActiveFocusChanged: if (!activeFocus) waiting = false; else if (!waiting) go()
                Keys.onPressed: (e) => {
                    if (!gallery.found)
                        return;
                    if (e.key === Qt.Key_Home || e.key === Qt.Key_End) {
                        const first = gallery.rows.findIndex(r => !!r.items);
                        gallery.move(first, 0, e.key);
                        e.accepted = true;
                        return;
                    }
                    if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].indexOf(e.key) < 0)
                        return;
                    go();
                    e.accepted = true;
                }
            }
            ListView {
                id: list
                anchors.fill: parent
                clip: true
                model: gallery.rows
                boundsBehavior: Flickable.StopAtBounds
                pixelAligned: true
                // At rest, pictures fall on whole pixels of the screen at 125 and 150 % too.
                onMovingChanged: if (!moving && gallery.ratio % 1) contentY = originY + Math.round((contentY - originY) / 4) * 4
                cacheBuffer: 320
                keyNavigationEnabled: false
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var items: modelData.items || []
                    // A row shows up whole, once it has the pictures of all its players: only they
                    // tell how much of each is empty at its edges.
                    property var stills: items.map(it => Skins.still(it.id, gallery.look, Qt.size(it.areaW, it.areaH), gallery.ratio))
                    readonly property bool complete: stills.every(s => s.foot !== undefined)
                    readonly property var places: Shelf.places(items, stills, gallery.gap, gallery.ratio)
                    readonly property real line: Shelf.whole(Math.max(0, ...places.map(p => p.h)))
                    // What is found has no title to keep it, and its focus ring, off the toolbar.
                    readonly property real air: index || modelData.title ? 0 : Theme.margin
                    function cardAt(n) { return cards.itemAt(n); }
                    width: list.width
                    height: modelData.title ? (index ? 72 : 52) : air + line + 64
                    // The buttons of a thin player reach over its neighbours.
                    z: gallery.chosen && gallery.chosen.shelfRow === row ? 1 : 0
                    Label {
                        visible: !!row.modelData.title
                        x: Theme.margin
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 20
                        text: row.modelData.title || ""
                        color: gallery.light ? Theme.deskText : Theme.text
                        font.pixelSize: Theme.title
                        font.weight: Font.DemiBold
                        Accessible.role: Accessible.Heading
                    }
                    Repeater {
                        id: cards
                        model: row.items
                        delegate: SkinCard {
                            id: card
                            required property var modelData
                            required property int index
                            readonly property Item shelfRow: row
                            place: row.places[index]
                            x: Theme.margin + place.x
                            y: row.air
                            z: chosen ? 1 : 0
                            width: place.w
                            height: row.height - row.air
                            opacity: row.complete ? 1 : 0
                            line: row.line
                            picture: row.stills[index].url || ""
                            ratio: gallery.ratio
                            nameWidth: index + 1 < row.items.length ? place.w + gallery.gap / 2 : gallery.column - place.x
                            rightEdge: gallery.column - place.x
                            k: modelData.k
                            areaWidth: modelData.areaW
                            areaHeight: modelData.areaH
                            skinId: modelData.id
                            readonly property string stamp: modelData.stamp
                            name: modelData.name
                            author: modelData.author
                            description: modelData.description
                            builtin: modelData.builtin
                            favorite: { Skins.favorites; return Skins.isFavorite(modelData.id); }
                            light: gallery.light
                            settled: !list.moving
                            after: list.footerItem ? list.footerItem.button : null
                            KeyNavigation.backtab: newButton
                            onPictured: (still) => row.stills = row.stills.map((s, i) => i === index ? still : s)
                            Component.onCompleted: {
                                if (row.stills[index].foot === undefined)
                                    stillMaker.want(card);
                                if (modelData.id === gallery.showActionsOf)
                                    gallery.choose(card);
                            }
                            Component.onDestruction: stillMaker.forget(card)
                            readonly property bool pointedAt: pointed && !gallery.mouseLies
                            onPointedAtChanged: if (pointedAt && !list.moving) gallery.choose(card); else gallery.leave(card)
                            onFocusInsideChanged: {
                                if (!focusInside) {
                                    gallery.leave(card);
                                    Qt.callLater(gallery.keepKeyboard);
                                    return;
                                }
                                gallery.focused = card;
                                gallery.focusedId = skinId;
                                gallery.byKeys = card.byKeyboard;
                                gallery.choose(card);
                            }
                            onMenuOpenChanged: if (!menuOpen) gallery.leave(card)
                            onMove: (key) => gallery.move(row.index, index, key)
                            onMouseIsAt: (at) => gallery.mouseIsAt(at)
                            onKeyed: { gallery.mouseLies = true; gallery.choose(card); }
                            onUse: gallery.useSkin(skinId, name)
                            onEdit: gallery.editRequested(skinId)
                            onStar: Skins.setFavorite(skinId, !favorite)
                            onDuplicate: gallery.duplicate(skinId, name)
                            onExportSkin: {
                                exportDialog.skinId = skinId;
                                exportDialog.selectedFile = Skins.suggestedFileName(Skins.loadSkin(skinId));
                                exportDialog.open();
                            }
                            onRemove: gallery.removeSkin(skinId, name)
                        }
                    }
                }

                footer: RowLayout {
                    width: list.width
                    height: 72
                    visible: gallery.found > 0
                    spacing: 4
                    readonly property alias button: folderButton
                    Label {
                        Layout.leftMargin: Theme.margin
                        text: qsTr("Drop .neco files here to add them, or put them in the players folder.")
                        color: gallery.light ? Theme.deskDim : Theme.dim
                    }
                    ThemeButton {
                        id: folderButton
                        compact: true
                        quiet: true
                        onLight: gallery.light
                        text: qsTr("Open folder")
                        KeyNavigation.backtab: entry
                        onActiveFocusChanged: if (visualFocus) list.positionViewAtEnd()
                        onClicked: Skins.openSkinsFolder()
                    }
                    Item { Layout.fillWidth: true }
                }
            }

            ColumnLayout { // nothing matches
                visible: gallery.found === 0 && gallery.search !== ""
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 420)
                spacing: 12
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("No player matches “%1”.").arg(gallery.search.trim())
                    textFormat: Text.PlainText
                    color: gallery.light ? Theme.deskText : Theme.text
                    font.pixelSize: Theme.title
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                ThemeButton {
                    Layout.alignment: Qt.AlignHCenter
                    onLight: gallery.light
                    id: showAll
                    text: qsTr("Show all players")
                    onClicked: gallery.clearSearch()
                }
            }

            StillMaker {
                id: stillMaker
                active: gallery.visible && gallery.onScreen && !list.moving
                look: gallery.look
                ratio: gallery.ratio
                behind: gallery.behind
            }
        }
    }
}
