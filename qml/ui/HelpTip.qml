import QtQuick
import QtQuick.Controls

// A small "?" next to a setting: the longer explanation shows on hover, on keyboard focus or
// on a click (touchpads and touch screens).
AbstractButton {
    id: help
    property string tip
    implicitWidth: 22
    implicitHeight: 22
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
    background: Rectangle {
        radius: width / 2
        color: help.hovered || help.checked ? Theme.hover : "transparent"
        border.color: help.visualFocus ? Theme.accent : "transparent"
    }
    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            width: 17
            height: 17
            name: "help"
            color: help.hovered || help.checked ? Theme.text : Theme.dim
        }
    }
}
