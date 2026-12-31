import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Artwork stays still until hovered or focused. Tab reaches the actions below the name.
// Keyboard: Tab reaches the tile, Enter uses the player, Space customizes it, the menu key (or
// Shift+F10) opens "More".
Rectangle {
    id: card
    property string skinId
    property string name
    property string author
    property string description
    property bool builtin
    property bool active
    property bool favorite
    property real skinWidth: 0
    property real skinHeight: 0
    property real k: 1            // 1 = true size
    property real matHeight: 200  // the same for the whole row
    property var skinData: null
    property bool showActions: false // as if the mouse were over it (pictures for the docs)
    signal use()
    signal edit()
    signal duplicate()
    signal exportSkin()
    signal remove()

    readonly property bool focusInside: activeFocus || useButton.activeFocus || editButton.activeFocus
                                        || moreButton.activeFocus || starButton.activeFocus
    readonly property bool lively: hh.hovered || focusInside || showActions || menu.visible
    readonly property bool moving: previewTime.running
    Timer { id: previewTime; interval: 8000; running: card.lively && card.visible && !Theme.reduceMotion }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: card.name + (card.active ? ", " + qsTr("in use") : "")
    Accessible.description: card.description
    Keys.onReturnPressed: if (!card.active) card.use()
    Keys.onEnterPressed: if (!card.active) card.use()
    Keys.onSpacePressed: card.edit()
    Keys.onMenuPressed: moreButton.openMenu()
    Keys.onPressed: (e) => { if (e.key === Qt.Key_F10 && (e.modifiers & Qt.ShiftModifier)) { moreButton.openMenu(); e.accepted = true; } }

    radius: Theme.radiusDialog
    color: card.lively ? Theme.panel : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent

    function load() {
        const t = Skins.loadSkin(skinId);
        skinData = t ? JSON.parse(t) : null;
    }
    onSkinIdChanged: load()
    Connections {
        target: Skins
        function onSkinSaved(id) { if (id === card.skinId) card.load(); }
    }

    HoverHandler { id: hh }
    ToolTip.visible: (activeFocus || matMouse.containsMouse) && !menu.visible && !starButton.hovered
    ToolTip.delay: 800
    ToolTip.text: [name, description || (author ? qsTr("by %1").arg(author) : ""),
                   Math.round(skinWidth) + " × " + Math.round(skinHeight)].filter(Boolean).join("\n")

    Item {
        id: mat
        width: parent.width
        height: card.matHeight
        // The software renderer draws shapes past any clip: there, the mat goes through a texture,
        // so a player never paints over the toolbar when the gallery scrolls.
        layer.enabled: mat.GraphicsInfo.api === GraphicsInfo.Software

        Item {
            id: fit
            width: Math.round(preview.width * card.k)
            height: Math.round(preview.height * card.k)
            x: Math.round((mat.width - width) / 2)
            y: Math.round((mat.height - height) / 2)
            // At rest the player is one still picture (a single texture to draw, however many
            // parts it has); alive, it draws itself.
            layer.enabled: !card.lively && fit.GraphicsInfo.api !== GraphicsInfo.Software
            layer.smooth: true
            SkinRenderer {
                id: preview
                skin: card.skinData
                demo: true
                preview: true
                // Still at rest, clock and all (a still picture costs nothing, sixty of them
                // ticking cost a lot); comes alive (from where it was) while the mouse is over it.
                running: previewTime.running
                active: previewTime.running
                hovered: card.lively
                reduceMotion: AppInfo.reduceMotion
                pixelScale: card.k
                scale: card.k
                transformOrigin: Item.TopLeft
            }
        }

        MouseArea { // clicking the player uses it; double click opens it in the editor
            id: matMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: card.active ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: if (!card.active) card.use()
            onDoubleClicked: card.edit()
        }
        // Star: starred players are the ones listed in the floating player's menu.
        IconButton {
            id: starButton
            anchors.top: parent.top
            anchors.right: parent.right
            size: 28
            visible: card.lively
            iconName: card.favorite ? "star" : "starOutline"
            tint: card.favorite ? Theme.accent : Theme.dim
            tip: card.favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites (listed in the player's menu)")
            onClicked: Skins.setFavorite(card.skinId, !card.favorite)
        }
    }

    RowLayout {
        anchors.top: mat.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, card.width - Theme.margin)
        spacing: Theme.gap
        Icon {
            visible: card.favorite && !card.lively
            Layout.preferredWidth: 16; Layout.preferredHeight: 16
            name: "star"
            color: Theme.dim
        }
        Label {
            Layout.fillWidth: true
            text: card.name
            textFormat: Text.PlainText
            color: Theme.text
            font.pixelSize: Theme.title
            elide: Text.ElideRight
        }
        Icon {
            visible: card.active
            Layout.preferredWidth: 16; Layout.preferredHeight: 16
            name: "check"
            color: Theme.accent
        }
        Label {
            visible: card.active
            text: qsTr("In use")
            color: Theme.accent
            font.weight: Font.DemiBold
        }
    }
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.unit
        visible: card.lively
        spacing: 0
        Item { Layout.fillWidth: true }
        ThemeButton {
            id: useButton
            visible: !card.active
            compact: true
            primary: true
            text: qsTr("Use")
            onClicked: card.use()
        }
        ThemeButton {
            id: editButton
            compact: true
            quiet: true
            text: card.builtin ? qsTr("Customize") : qsTr("Edit")
            onClicked: card.edit()
        }
        Item { Layout.fillWidth: true }
        IconButton {
            id: moreButton
            iconName: "more"
            tip: qsTr("More options")
            function openMenu() { menu.popup(moreButton, 0, moreButton.height); }
            onClicked: openMenu()
            ThemeMenu {
                id: menu
                ThemeMenuItem { text: qsTr("Duplicate"); onTriggered: card.duplicate() }
                ThemeMenuItem { text: qsTr("Export .neco…"); onTriggered: card.exportSkin() }
                ThemeMenuSeparator { visible: !card.builtin }
                ThemeMenuItem { text: qsTr("Move to trash"); danger: true; visible: !card.builtin; onTriggered: card.remove() }
            }
        }
    }
}
