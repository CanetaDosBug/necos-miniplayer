import QtQuick
import QtQuick.Controls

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
        color: control.hovered ? Theme.hover : Theme.field
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: control.activeFocus ? 2 : 1
            color: control.activeFocus ? Theme.accent : control.hovered ? Theme.dim : Theme.ringStrong
        }
    }
}
