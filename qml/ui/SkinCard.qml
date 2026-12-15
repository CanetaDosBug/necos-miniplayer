import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One player in the gallery: a live preview (still at rest, animated while hovered) + actions.
// Keyboard: Tab reaches the card, Enter uses the player, Space customizes it.
Rectangle {
    id: card
    property string skinId
    property string name
    property string author
    property string description
    property bool builtin
    property bool active
    property bool favorite
    property var skinData: null
    signal use()
    signal edit()
    signal duplicate()
    signal exportSkin()
    signal remove()

    readonly property bool lively: hh.hovered || activeFocus
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: card.name + (card.active ? ", " + qsTr("in use") : "")
    Accessible.description: card.description
    Keys.onReturnPressed: if (!card.active) card.use()
    Keys.onEnterPressed: if (!card.active) card.use()
    Keys.onSpacePressed: card.edit()

    radius: Theme.radius
    color: card.lively ? Theme.panel2 : Theme.panel
    border.color: active ? Theme.accent : hh.hovered ? Theme.borderStrong : Theme.border
    border.width: active ? 2 : 1
    Behavior on color { ColorAnimation { duration: 120 } }

    Rectangle { // keyboard focus ring, just outside the card
        anchors.fill: parent
        anchors.margins: -4
        radius: card.radius + 4
        color: "transparent"
        border.color: Theme.selection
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Rectangle { // preview
            id: previewBox
            Layout.fillWidth: true
            Layout.preferredHeight: 276
            radius: 10
            clip: true
            gradient: Gradient {
                GradientStop { position: 0; color: "#2c3554" }
                GradientStop { position: 0.55; color: "#3b2f52" }
                GradientStop { position: 1; color: "#5b3550" }
            }
            Item {
                id: fit
                anchors.centerIn: parent
                // 1:1 whenever it fits: pixel-exact and sharp. Only big players get shrunk.
                readonly property real k: Math.min(1, (parent.width - 16) / Math.max(1, preview.width),
                                                   (parent.height - 16) / Math.max(1, preview.height))
                width: Math.round(preview.width * k)
                height: Math.round(preview.height * k)
                SkinRenderer {
                    id: preview
                    skin: card.skinData
                    demo: true
                    preview: true
                    // Still at rest; comes alive (from where it was) while the mouse is over it.
                    running: card.lively && card.visible
                    active: card.visible
                    hovered: card.lively
                    pixelScale: fit.k
                    scale: fit.k
                    transformOrigin: Item.TopLeft
                }
            }
            // Star: starred players are the ones listed in the floating player's menu.
            IconButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 6
                size: 30
                z: 2
                iconName: card.favorite ? "star" : "starOutline"
                tint: card.favorite ? "#ffd166" : "#ccffffff"
                tip: card.favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites (listed in the player's menu)")
                onClicked: Skins.setFavorite(card.skinId, !card.favorite)
                opacity: card.favorite || card.lively ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            MouseArea { // clicking the preview uses the player; double click edits it
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (!card.active) card.use()
                onDoubleClicked: card.edit()
            }
            Rectangle { // only what matters: the one in use, and the ones you made
                visible: card.active || !card.builtin
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 8
                height: 22
                width: badge.implicitWidth + 16
                radius: 11
                color: card.active ? Theme.accent : "#b3141019"
                Label {
                    id: badge
                    anchors.centerIn: parent
                    text: card.active ? qsTr("✓ In use") : qsTr("Yours")
                    color: card.active ? Theme.accentInk : Theme.text
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: card.name
                color: Theme.text
                font.pixelSize: 15
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Label {
                Layout.fillWidth: true
                text: card.description || (card.author ? qsTr("by %1").arg(card.author) : " ")
                color: Theme.dim
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PillButton {
                compact: true
                primary: !card.active
                enabled: !card.active
                text: card.active ? qsTr("In use") : qsTr("Use")
                iconName: card.active ? "check" : "play"
                onClicked: card.use()
            }
            PillButton {
                compact: true
                text: card.builtin ? qsTr("Customize") : qsTr("Edit")
                iconName: "brush"
                onClicked: card.edit()
            }
            Item { Layout.fillWidth: true }
            IconButton {
                iconName: "more"
                tip: qsTr("More options")
                onClicked: menu.popup()
                Menu {
                    id: menu
                    MenuItem { text: qsTr("Duplicate"); onTriggered: card.duplicate() }
                    MenuItem { text: qsTr("Export .neco…"); onTriggered: card.exportSkin() }
                    MenuSeparator { visible: !card.builtin }
                    MenuItem { text: qsTr("Delete"); visible: !card.builtin; height: visible ? implicitHeight : 0; onTriggered: card.remove() }
                }
            }
        }
    }
}
