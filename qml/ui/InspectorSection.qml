import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Collapsible section of the properties panel.
ColumnLayout {
    id: sec
    property string title
    property string iconName: ""
    property bool open: true
    property string badge: ""
    default property alias content: body.data
    spacing: 0
    Layout.fillWidth: true

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        radius: 10
        color: headMa.containsMouse ? Theme.panel2 : "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8
            Icon { visible: sec.iconName !== ""; Layout.preferredWidth: 16; Layout.preferredHeight: 16; name: sec.iconName; color: Theme.accent }
            Label { text: sec.title; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Rectangle {
                visible: sec.badge !== ""
                radius: 8; Layout.preferredHeight: 16; Layout.preferredWidth: badgeLabel.implicitWidth + 12
                color: "#33ff8fc7"
                Label { id: badgeLabel; anchors.centerIn: parent; text: sec.badge; color: Theme.accent; font.pixelSize: 10 }
            }
            Icon {
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                name: "chevron"
                color: Theme.dim
                rotation: sec.open ? 0 : -90
                Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
        }
        MouseArea { id: headMa; anchors.fill: parent; hoverEnabled: true; onClicked: sec.open = !sec.open }
    }
    ColumnLayout {
        id: body
        visible: sec.open
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        Layout.topMargin: 4
        Layout.bottomMargin: 10
        spacing: 10
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }
}
