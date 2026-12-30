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
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    Accessible.name: qsTr("More about this")
    Accessible.description: tip
    // Its own tooltip: these are whole paragraphs, and the shared one runs them across the window.
    ToolTip {
        visible: help.hovered || help.visualFocus || help.checked
        delay: help.hovered && !help.checked ? 250 : 0
        timeout: help.checked ? -1 : 12000
        width: Math.min(360, implicitWidth)
        contentItem: Text {
            text: help.tip
            wrapMode: Text.Wrap
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.body
        }
        background: Surface {}
        padding: 10
    }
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
