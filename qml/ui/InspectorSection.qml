import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Collapsible section of the properties panel: a 40 px header (the whole row toggles it, Space
// and Enter too), then the rows. `badge` marks a section that is doing something ("On").
ColumnLayout {
    id: sec
    property string title
    property bool open: true
    property string badge: ""
    default property alias content: body.data
    spacing: 0
    Layout.fillWidth: true

    AbstractButton {
        id: head
        Layout.fillWidth: true
        implicitHeight: Theme.hit
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.role: Accessible.Button
        Accessible.name: sec.title
        Accessible.description: sec.open ? qsTr("Expanded") : qsTr("Collapsed")
        onClicked: sec.open = !sec.open
        background: Rectangle {
            radius: Theme.radius
            color: head.hovered ? Theme.hover : "transparent"
            border.width: head.visualFocus ? 2 : 0
            border.color: Theme.accent
        }
        contentItem: RowLayout {
            spacing: 8
            Label {
                Layout.leftMargin: 6
                text: sec.title
                color: Theme.text
                font.pixelSize: Theme.body
                font.weight: Font.DemiBold
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Rectangle {
                visible: sec.badge !== ""
                radius: Theme.radiusTag
                Layout.preferredHeight: 18
                Layout.preferredWidth: badgeLabel.implicitWidth + 10
                color: Theme.accentSoft
                Label { id: badgeLabel; anchors.centerIn: parent; text: sec.badge; color: Theme.accent; font.pixelSize: Theme.small; font.weight: Font.DemiBold }
            }
            Icon {
                Layout.rightMargin: 6
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                name: "chevron"
                color: Theme.dim
                rotation: sec.open ? 0 : -90
            }
        }
    }
    ColumnLayout {
        id: body
        visible: sec.open
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 2
        Layout.topMargin: 2
        Layout.bottomMargin: 12
        spacing: 6
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.ring }
}
