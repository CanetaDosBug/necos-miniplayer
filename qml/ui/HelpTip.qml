import QtQuick
import QtQuick.Controls

// Keep help available by touch, keyboard and mouse.
AbstractButton {
    id: help
    property string tip
    implicitWidth: Theme.hit
    implicitHeight: Theme.hit
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    checkable: true
    Accessible.name: qsTr("More about this")
    Accessible.description: tip
    ToolTip.visible: hovered || visualFocus || checked
    ToolTip.delay: hovered && !checked ? 250 : 0
    ToolTip.timeout: checked ? -1 : 12000
    ToolTip.text: tip
    onHoveredChanged: if (!hovered) checked = false
    background: Item {
        Rectangle {
            anchors.centerIn: parent
            width: 28
            height: 28
            radius: Theme.radius
            color: help.hovered || help.checked ? Theme.hover : "transparent"
            border.width: help.visualFocus ? 2 : 0
            border.color: Theme.accent
        }
    }
    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            width: 16
            height: 16
            name: "info"
            color: help.hovered || help.checked ? Theme.text : Theme.dim
        }
    }
}
