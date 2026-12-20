import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One player in the gallery, sitting at its real size on a plain dark mat (big players at 3/4),
// with its size in pixels. Still at rest, alive under the
// mouse. Below: its name and description, which give way to the actions on hover or focus.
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

    // Mat margins: room for the star above, the size tag below.
    readonly property int padTop: 18
    readonly property int padBottom: 22
    readonly property bool focusInside: activeFocus || useButton.activeFocus || editButton.activeFocus
                                        || moreButton.activeFocus || starButton.activeFocus
    readonly property bool lively: hh.hovered || focusInside || showActions
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: card.name + (card.active ? ", " + qsTr("in use") : "")
    Accessible.description: card.description
    Keys.onReturnPressed: if (!card.active) card.use()
    Keys.onEnterPressed: if (!card.active) card.use()
    Keys.onSpacePressed: card.edit()
    Keys.onMenuPressed: moreButton.openMenu()
    Keys.onPressed: (e) => { if (e.key === Qt.Key_F10 && (e.modifiers & Qt.ShiftModifier)) { moreButton.openMenu(); e.accepted = true; } }

    radius: Theme.radiusTile
    color: card.lively ? "#313236" : Theme.panel
    Behavior on color { EaseColor {} }
    scale: matMouse.pressed ? Theme.pressScale : 1
    Behavior on scale { Ease { duration: Theme.pressTime } }

    Rectangle { // keyboard focus: a pink ring just outside the tile
        anchors.fill: parent
        anchors.margins: -3
        radius: card.radius + 3
        color: "transparent"
        border.color: Theme.accent
        border.width: 2
        visible: card.activeFocus
    }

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

    // ---- the mat, with the player on it ----
    Mat {
        id: mat
        x: 6
        y: 6
        width: parent.width - 12
        height: card.matHeight
        radius: Theme.radiusTile - 6
        grid: false // a plain stage: the player is the picture (the editor keeps the grid to measure)
        unit: card.k
        originX: fit.x
        originY: fit.y
        // The software renderer draws shapes past any clip: there, the mat goes through a texture,
        // so a player never paints over the toolbar when the gallery scrolls.
        layer.enabled: mat.GraphicsInfo.api === GraphicsInfo.Software

        Item {
            id: fit
            width: Math.round(preview.width * card.k)
            height: Math.round(preview.height * card.k)
            x: Math.round((mat.width - width) / 2)
            y: Math.round(card.padTop + (mat.height - card.padTop - card.padBottom - height) / 2)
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
                running: card.lively && card.visible
                active: card.lively && card.visible
                hovered: card.lively
                reduceMotion: AppInfo.reduceMotion
                pixelScale: card.k
                scale: card.k
                transformOrigin: Item.TopLeft
            }
        }

        // Its size, like a label on the mat's edge (tabular figures).
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 4
            width: sizeLabel.implicitWidth + 10
            height: 16
            radius: Theme.radiusTag
            color: Theme.matTag
            Text {
                id: sizeLabel
                anchors.centerIn: parent
                text: Math.round(card.skinWidth) + " × " + Math.round(card.skinHeight)
                color: Theme.matInk
                font.family: Theme.font
                font.pixelSize: Theme.small
                font.features: { "tnum": 1 }
            }
        }

        MouseArea { // clicking the player uses it; double click opens it in the editor
            id: matMouse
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
            visible: card.favorite || card.lively
            iconName: card.favorite ? "star" : "starOutline"
            tint: Theme.matInk
            tip: card.favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites (listed in the player's menu)")
            onClicked: Skins.setFavorite(card.skinId, !card.favorite)
        }
    }

    // ---- name, then the description or (hover, focus) the actions ----
    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: mat.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 6
        anchors.topMargin: 8
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 6
            spacing: 8
            Label {
                Layout.fillWidth: true
                text: card.name
                color: Theme.text
                font.pixelSize: Theme.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Rectangle {
                visible: card.active
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: Theme.accent
            }
            Label {
                visible: card.active
                text: qsTr("In use")
                color: Theme.accent
                font.pixelSize: Theme.body
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.hit
            Label {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: card.description || (card.author ? qsTr("by %1").arg(card.author) : "")
                color: Theme.dim
                elide: Text.ElideRight
                opacity: card.lively ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { Ease { duration: Theme.hoverTime } }
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: -6
                spacing: 4
                opacity: card.lively ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { Ease { duration: Theme.hoverTime } }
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
    }
}
