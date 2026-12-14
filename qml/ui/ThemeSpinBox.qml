import QtQuick
import QtQuick.Controls

// The app's number field: a rounded box with the value, and two small chevrons on the right
// (the mouse wheel and the arrow keys work too).
SpinBox {
    id: control
    hoverEnabled: true
    wheelEnabled: activeFocus
    font.pixelSize: 13
    leftPadding: 10
    rightPadding: 24
    implicitWidth: 92
    implicitHeight: 30

    contentItem: TextInput {
        z: 2
        text: control.displayText
        font: control.font
        color: control.enabled ? Theme.text : Theme.faint
        selectionColor: Theme.accent2
        selectedTextColor: Theme.text
        horizontalAlignment: Qt.AlignLeft
        verticalAlignment: Qt.AlignVCenter
        readOnly: !control.editable
        validator: control.validator
        inputMethodHints: control.inputMethodHints
        selectByMouse: true
        clip: true
    }

    up.indicator: Item {
        x: control.width - width - 3
        y: 3
        width: 18
        height: control.height / 2 - 3
        implicitWidth: 18
        implicitHeight: 12
        Rectangle {
            anchors.fill: parent
            radius: 5
            color: control.up.pressed ? Theme.panel3 : control.up.hovered ? Theme.hover : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            width: 12
            height: 12
            name: "chevron"
            rotation: 180
            color: control.enabled ? (control.up.hovered ? Theme.text : Theme.dim) : Theme.faint
        }
    }

    down.indicator: Item {
        x: control.width - width - 3
        y: control.height / 2
        width: 18
        height: control.height / 2 - 3
        implicitWidth: 18
        implicitHeight: 12
        Rectangle {
            anchors.fill: parent
            radius: 5
            color: control.down.pressed ? Theme.panel3 : control.down.hovered ? Theme.hover : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            width: 12
            height: 12
            name: "chevron"
            color: control.enabled ? (control.down.hovered ? Theme.text : Theme.dim) : Theme.faint
        }
    }

    background: Rectangle {
        implicitWidth: 92
        implicitHeight: 30
        radius: Theme.radiusSmall
        color: control.hovered && !control.activeFocus ? Theme.hover : Theme.panel2
        border.width: 1
        border.color: control.activeFocus ? Theme.accent2 : Theme.border
        opacity: control.enabled ? 1 : 0.5
    }
}
