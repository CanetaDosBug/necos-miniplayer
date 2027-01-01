import QtQuick
import QtQuick.Controls

// Icon-only button with a tooltip on hover. The tooltip is also its accessible name, so screen
// readers say what it does; Tab reaches it, Space/Enter press it, and focus shows as a ring.
// `size` is what you see; the click target is at least 40 px (`hitSize`, lower it only where two
// targets would overlap).
AbstractButton {
    id: btn
    property string iconName: "plus"
    property string tip: ""
    property bool onLight: false // it stands on the light surface (Theme.desk)
    property color tint: onLight ? Theme.deskDim : Theme.dim
    property int size: 32
    property int hitSize: Theme.hit
    implicitWidth: Math.max(size, hitSize)
    implicitHeight: Math.max(size, hitSize)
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
    scale: pressed ? Theme.pressScale : 1
    Behavior on scale { Ease { duration: Theme.pressTime } }

    background: Item {
        Rectangle {
            id: face
            anchors.centerIn: parent
            width: btn.size
            height: btn.size
            radius: Theme.radius
            color: btn.checked ? Theme.accentSoft : btn.pressed ? (btn.onLight ? Theme.deskPress : Theme.press)
                 : btn.hovered ? (btn.onLight ? Theme.deskHover : Theme.hover) : "transparent"
            Behavior on color { EaseColor {} }
        }
        Rectangle {
            visible: btn.visualFocus
            anchors.fill: face
            anchors.margins: -2
            radius: Theme.radius + 2
            color: "transparent"
            border.width: 2
            border.color: btn.onLight ? Theme.deskAccent : Theme.accent
        }
    }
    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            width: Math.round(btn.size * 0.56)
            height: width
            name: btn.iconName
            color: !btn.enabled ? Theme.disabled : btn.checked ? Theme.accent : btn.hovered ? (btn.onLight ? Theme.deskText : Theme.text) : btn.tint
        }
    }
}
