import QtQuick
import QtQuick.Controls

// Icon-only button with a tooltip on hover.
AbstractButton {
    id: btn
    property string iconName: "plus"
    property string tip: ""
    property color tint: Theme.text
    property int size: 32
    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    ToolTip.visible: hovered && tip !== ""
    ToolTip.text: tip
    ToolTip.delay: 450
    background: Rectangle {
        radius: width / 2.6
        color: btn.checked ? Theme.panel3 : btn.hovered ? Theme.hover : "transparent"
        border.color: btn.checked ? Theme.accent2 : "transparent"
        opacity: btn.enabled ? 1 : 0.4
    }
    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            width: btn.size * 0.56
            height: width
            name: btn.iconName
            color: btn.checked ? Theme.accent : btn.tint
            opacity: btn.enabled ? 1 : 0.4
        }
    }
}
