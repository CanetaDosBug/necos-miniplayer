import QtQuick
import QtQuick.Controls

// The app's text field: a quiet box with a 1 px ring that turns pink while you type.
TextField {
    id: control
    property bool tabular: false // codes and numbers: every digit the same width
    hoverEnabled: true
    font.family: Theme.font
    font.pixelSize: Theme.body
    font.features: tabular ? { "tnum": 1 } : {}
    color: enabled ? Theme.text : Theme.disabled
    placeholderTextColor: Theme.dim
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentInk
    selectByMouse: true
    leftPadding: 10
    rightPadding: 10
    implicitHeight: 32

    background: Rectangle {
        implicitWidth: 120
        implicitHeight: 32
        radius: Theme.radius
        color: Theme.field
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Theme.accent : control.hovered ? Theme.ringStrong : Theme.ring
        opacity: control.enabled ? 1 : 0.6
    }
}
