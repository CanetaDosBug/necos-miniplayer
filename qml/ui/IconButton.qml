import QtQuick
import QtQuick.Controls

// Icon-only button with a tooltip on hover. The tooltip is also its accessible name, so screen
// readers say what it does; Tab reaches it, Space/Enter press it, and focus shows as a ring.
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
    text: tip
    display: AbstractButton.IconOnly
    Accessible.name: tip
    Accessible.role: checkable ? Accessible.CheckBox : Accessible.Button
    ToolTip.visible: (hovered || visualFocus) && tip !== ""
    ToolTip.text: tip
    ToolTip.delay: visualFocus ? 0 : 450
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Rectangle {
        radius: width / 2.6
        color: btn.checked ? Theme.panel3 : btn.hovered ? Theme.hover : "transparent"
        border.color: btn.visualFocus ? Theme.accent : btn.checked ? Theme.accent2 : "transparent"
        border.width: btn.visualFocus ? 2 : 1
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
