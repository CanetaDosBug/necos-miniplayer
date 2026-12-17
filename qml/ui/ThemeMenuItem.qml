import QtQuick
import QtQuick.Controls

// One row of a ThemeMenu. `danger` paints it blade red (delete).
MenuItem {
    id: item
    property bool danger: false
    implicitHeight: visible ? 32 : 0
    leftPadding: 10
    rightPadding: 10
    font.family: Theme.font
    font.pixelSize: Theme.body
    contentItem: Text {
        text: item.text
        font: item.font
        color: !item.enabled ? Theme.disabled : item.danger ? Theme.danger : Theme.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: Theme.radius
        color: item.highlighted ? (item.danger ? Theme.dangerSoft : Theme.hover) : "transparent"
    }
}
