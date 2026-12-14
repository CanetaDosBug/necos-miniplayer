import QtQuick
import QtQuick.Controls

// The app's text field: rounded, with the accent outline while you type.
TextField {
    id: control
    hoverEnabled: true
    font.pixelSize: 13
    color: enabled ? Theme.text : Theme.faint
    placeholderTextColor: Theme.faint
    selectionColor: Theme.accent2
    selectedTextColor: Theme.text
    selectByMouse: true
    leftPadding: 10
    rightPadding: 10
    implicitHeight: 32

    background: Rectangle {
        implicitWidth: 120
        implicitHeight: 32
        radius: Theme.radiusSmall
        color: control.activeFocus ? Theme.panel : control.hovered ? Theme.hover : Theme.panel2
        border.width: 1
        border.color: control.activeFocus ? Theme.accent2 : Theme.border
        opacity: control.enabled ? 1 : 0.5
    }
}
