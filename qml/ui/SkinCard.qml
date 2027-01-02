import QtQuick
import QtQuick.Controls
import QtQuick.Window
import "Shelf.js" as Shelf

// A player on its shelf, at its real size, its name below: a still picture until you point at it
// or reach it with the keyboard. Then it comes alive, and what you can do with it shows up under
// its name, in room that was already there: nothing moves.
Item {
    id: card
    property string skinId
    property string name
    property string author
    property string description
    property bool builtin
    property bool favorite
    property real k: 1              // 1 = its real size (less only for what is wider than the window)
    property real areaWidth: 0      // the picture, on whole pixels of the screen
    property real areaHeight: 0
    property url picture
    property var shot: null         // the picture itself, while it isn't read from the disk
    property var place: ({})        // {x, w, h, left, top}: see Shelf.places
    property real ratio: 1          // pixels of the screen per pixel
    property real line: 0           // where the row stands: everything in it touches this y
    property real nameWidth: width  // how far the name may reach (past a thin player)
    property real rightEdge: 1e6    // …and the buttons
    property Item after: null       // what Tab reaches after its buttons
    property bool light: false      // the surface is the light one
    property bool chosen: false     // the one pointed at, or with the keyboard (the gallery says so)
    property bool settled: true     // the shelf stands still
    property int tiresAfter: 20000  // ms with the mouse left on it
    signal mouseIsAt(point at) // in the window
    signal keyed() // a key wants its buttons, while the mouse points at another one
    signal use()
    signal edit()
    signal duplicate()
    signal exportSkin()
    signal remove()
    signal star()
    signal move(int key)
    signal pictured(var still)

    readonly property bool active: skinId === Skins.activeSkinId
    readonly property bool pointed: zoneHover.hovered || bodyHover.hovered || actionsHover.hovered
    readonly property bool focusInside: activeFocus || !!actions.item && actions.item.focusInside
    readonly property bool menuOpen: !!actions.item && actions.item.menuOpen
    property bool byKeyboard: false // the focus came from a key: it shows
    // What the live one shows needs the sound or the volume (the window asks for them).
    readonly property var liveSkin: live.item ? live.item.skin : null
    readonly property color ink: light ? Theme.deskText : Theme.text
    readonly property color accent: light ? Theme.deskAccent : Theme.accent

    function take(reason) {
        byKeyboard = reason !== Qt.MouseFocusReason;
        forceActiveFocus(reason);
    }
    function pictureTaken(still, shot) {
        card.shot = shot;
        pictured(still);
    }
    function openMenu() {
        if (!chosen)
            keyed();
        actions.item?.openMenu();
    }
    onChosenChanged: if (!chosen) live.wanted = false
    onUse: if (focusInside) take(byKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason) // (the button that was pressed goes away)

    activeFocusOnTab: focusInside // (Tab goes on from here to its buttons; the shelf is one stop)
    Accessible.role: Accessible.Button
    Accessible.name: card.name + (card.active ? ", " + qsTr("in use") : "")
    Accessible.description: card.description
    Accessible.focusable: true
    Accessible.onPressAction: if (!card.active) card.use()
    Keys.onReturnPressed: if (!card.active) card.use()
    Keys.onEnterPressed: if (!card.active) card.use()
    Keys.onSpacePressed: card.edit()
    Keys.onTabPressed: (e) => {
        if (!chosen)
            keyed(); // bring back this card's buttons before Tab looks for one
        e.accepted = false;
    }
    Keys.onMenuPressed: card.openMenu()
    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_F10 && (e.modifiers & Qt.ShiftModifier))
            openMenu();
        else if (!e.modifiers || e.modifiers === Qt.KeypadModifier) {
            if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down, Qt.Key_Home, Qt.Key_End].indexOf(e.key) < 0)
                return;
            card.move(e.key);
        } else
            return;
        e.accepted = true;
    }

    // ---- the player ----
    Item {
        id: scene
        readonly property real inY: card.place.top
        x: -card.place.left
        y: body.y - inY
        width: card.areaWidth
        height: card.areaHeight
        // The software renderer draws shapes past any clip: there, the live one goes through a
        // texture, so it never paints over the toolbar when the gallery scrolls.
        layer.enabled: live.active && scene.GraphicsInfo.api === GraphicsInfo.Software

        Item {
            // In software even the empty margins are opaque. Keep them off the neighbours.
            clip: scene.GraphicsInfo.api === GraphicsInfo.Software
            x: card.place.left
            y: scene.inY
            width: body.width
            height: body.height
            visible: !live.shown
            Image {
                x: -parent.x
                y: -parent.y
                width: scene.width
                height: scene.height
                source: card.picture
            }
        }
        // Passing over it on the way to another one doesn't count.
        Timer { id: rest; interval: 120; running: card.chosen && card.settled && !live.wanted; onTriggered: live.wanted = true }
        // Left alone with the mouse on it, it stops after a while.
        Timer { id: tired; interval: card.tiresAfter; running: live.active && live.awake; onTriggered: live.awake = false }
        Loader {
            id: live
            enabled: false // to look at: a click or the wheel here is for the shelf, not for the song
            property bool wanted: false
            property bool awake: true
            property bool shown: false // its images are there: it takes the place of the picture
            active: wanted
            opacity: shown ? 1 : 0
            onActiveChanged: {
                shown = false;
                awake = true;
            }
            sourceComponent: SkinRenderer {
                id: player
                skin: { const t = Skins.loadSkin(card.skinId); return t ? Shelf.atOnce(JSON.parse(t)) : null; }
                // Your song, while there is one playing; otherwise its own, as in the picture.
                demo: true
                Component.onCompleted: forceDemo = !Media.playing
                preview: true
                running: live.awake
                active: live.awake
                hovered: true
                reduceMotion: AppInfo.reduceMotion
                pixelScale: card.k
                scale: card.k
                transformOrigin: Item.TopLeft
            }
            FrameAnimation { // (lyrics glide into their places first)
                property real ready: 0
                readonly property real patience: card.liveSkin && card.liveSkin.elements.some(e => e.type === "lyrics") ? 0.6 : 0.03
                running: !!live.item && !live.shown
                onRunningChanged: ready = 0
                onTriggered: if (!Shelf.loading(live.item) && (ready += frameTime) > patience) live.shown = true
            }
        }
    }
    Item {
        id: body // what one sees of it (its canvas may be larger), and where the mouse is on it
        y: Math.round((card.line - height - scene.inY) * card.ratio) / card.ratio + scene.inY
        width: card.place.w
        height: card.place.h
        HoverHandler {
            id: bodyHover
            blocking: true // (the player's own buttons don't light up: they do nothing here)
            cursorShape: card.active ? Qt.ArrowCursor : Qt.PointingHandCursor
            readonly property point at: point.position // ("point" changes with every picture drawn, too)
            readonly property point inWindow: point.scenePosition
            onInWindowChanged: if (hovered) card.mouseIsAt(inWindow) // (not as it enters: the point is still an old one then)
            onAtChanged: { // (moving the mouse wakes it up again)
                live.awake = true;
                if (live.active)
                    tired.restart();
            }
        }
        TapHandler {
            onTapped: {
                card.take(Qt.MouseFocusReason);
                if (tapCount === 2)
                    card.edit();
                else if (!card.active)
                    card.use();
            }
        }
    }
    Rectangle { // the keyboard is here
        visible: card.activeFocus && card.byKeyboard
        x: -8
        y: body.y - 8
        width: body.width + 16
        height: body.height + 16
        radius: Theme.radiusDialog
        color: "transparent"
        border.width: 2
        border.color: card.accent
    }

    // ---- its name ----
    Item {
        id: zone // (between the player and the buttons, the mouse is still on it)
        y: card.line
        width: Math.max(body.width, actions.width)
        height: 64
        HoverHandler { id: zoneHover }
    }
    Label {
        id: title
        y: card.line + 10
        width: Math.min(implicitWidth, Math.max(24, card.nameWidth - (marks.beside ? marks.width : 0)))
        text: card.name
        textFormat: Text.PlainText
        color: card.ink
        elide: Text.ElideRight
    }
    Row {
        id: marks
        // Under the name where there is no room beside it: the buttons take its place there.
        readonly property bool beside: title.implicitWidth + width <= card.nameWidth
        x: beside ? title.width : -6
        y: title.y + (beside ? 0 : 20)
        visible: beside || !card.chosen
        leftPadding: 6
        spacing: 6
        Icon {
            visible: card.favorite
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14
            name: "star"
            color: card.accent
        }
        Icon {
            visible: card.active
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14
            name: "check"
            color: card.accent
        }
        Label {
            visible: card.active
            leftPadding: -2
            text: qsTr("In use")
            color: card.accent
            font.weight: Font.DemiBold
        }
    }

    // ---- what you can do with it ----
    Loader {
        id: actions
        active: card.chosen
        y: card.line + 26
        x: Math.min(0, card.rightEdge - width)
        HoverHandler { id: actionsHover; blocking: true }
        sourceComponent: FocusScope {
            id: bar
            readonly property bool focusInside: useButton.activeFocus || editButton.activeFocus || starButton.activeFocus || moreButton.activeFocus
            readonly property bool menuOpen: menu.visible
            function openMenu() { menu.popup(moreButton, 0, moreButton.height - 4); }
            implicitWidth: buttons.implicitWidth
            implicitHeight: buttons.implicitHeight
            Row {
                id: buttons
                x: useButton.visible ? 0 : -14 // (its text lines up with the name)
                ThemeButton {
                    id: useButton
                    visible: !card.active
                    compact: true
                    primary: true
                    onLight: card.light
                    text: qsTr("Use")
                    onClicked: card.use()
                }
                ThemeButton {
                    id: editButton
                    compact: true
                    quiet: true
                    onLight: card.light
                    text: card.builtin ? qsTr("Customize") : qsTr("Edit")
                    onClicked: card.edit()
                }
                // Starred players are the ones listed in the floating player's menu.
                IconButton {
                    id: starButton
                    hitSize: 34
                    onLight: card.light
                    iconName: card.favorite ? "star" : "starOutline"
                    tint: card.favorite ? card.accent : card.light ? Theme.deskDim : Theme.dim
                    tip: card.favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites (listed in the player's menu)")
                    implicitHeight: Theme.hit
                    onClicked: card.star()
                }
                IconButton {
                    id: moreButton
                    hitSize: 34
                    onLight: card.light
                    iconName: "more"
                    tip: qsTr("More options")
                    implicitHeight: Theme.hit
                    KeyNavigation.tab: card.after
                    onClicked: bar.openMenu()
                }
            }
            ThemeMenu {
                id: menu
                ThemeMenuItem { text: qsTr("Duplicate"); onTriggered: card.duplicate() }
                ThemeMenuItem { text: qsTr("Export .neco…"); onTriggered: card.exportSkin() }
                ThemeMenuSeparator { visible: !card.builtin }
                ThemeMenuItem { text: qsTr("Move to trash"); danger: true; visible: !card.builtin; onTriggered: card.remove() }
            }
            // What it is, for whoever stays a moment (and the whole name, if it was cut).
            ToolTip {
                id: about
                padding: 10
                width: Math.min(340, implicitWidth)
                background: Surface {}
                readonly property string what: [title.truncated ? card.name : "", card.description || (card.author ? qsTr("by %1").arg(card.author) : "")].filter(Boolean).join("\n")
                // Below the buttons; above the player when the window ends there.
                property bool above: false
                onAboutToShow: above = bar.mapToItem(null, 0, bar.height).y + 2 + height > bar.Window.height - 8
                x: 0
                y: above ? -actions.y + body.y - height - 12 : bar.height + 2
                // (on Windows a mouse that lies still goes on "hovering" when another page comes up)
                visible: what !== "" && card.visible && (bodyHover.hovered || card.activeFocus && card.byKeyboard) && !menu.visible
                delay: 700
                contentItem: Text {
                    text: about.what
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.body
                }
            }
        }
    }
}
