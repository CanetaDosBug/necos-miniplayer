import QtQuick
import QtQuick.Controls

// The app's number field: the value in tabular figures (an optional short `prefix` such as "X"
// inside, on the left) and two chevrons on the right. The mouse wheel and arrow keys work too.
SpinBox {
    id: control
    property string prefix: ""
    hoverEnabled: true
    wheelEnabled: activeFocus
    font.family: Theme.font
    font.pixelSize: Theme.body
    font.features: { "tnum": 1 }
    leftPadding: prefix !== "" ? prefixLabel.implicitWidth + 16 : 10
    rightPadding: 26
    implicitWidth: 92
    implicitHeight: 32

    Label {
        id: prefixLabel
        visible: control.prefix !== ""
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        text: control.prefix
        color: Theme.dim
        font.family: Theme.font
        font.pixelSize: Theme.body
    }

    contentItem: TextInput {
        z: 2
        text: control.displayText
        font: control.font
        color: control.enabled ? Theme.text : Theme.disabled
        selectionColor: Theme.accent
        selectedTextColor: Theme.accentInk
        horizontalAlignment: Qt.AlignLeft
        verticalAlignment: Qt.AlignVCenter
        readOnly: !control.editable
        validator: control.validator
        inputMethodHints: control.inputMethodHints
        selectByMouse: true
        clip: true
    }

    component Stepper: Item {
        id: stepper
        property bool up
        property var indicator
        x: control.width - width - 2
        y: up ? 2 : control.height / 2
        width: 22
        height: control.height / 2 - 2
        implicitWidth: 22
        implicitHeight: 14
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius - 2
            color: stepper.indicator.pressed ? Theme.press : stepper.indicator.hovered ? Theme.hover : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            width: 12
            height: 12
            name: "chevron"
            rotation: stepper.up ? 180 : 0
            color: control.enabled ? (stepper.indicator.hovered ? Theme.text : Theme.dim) : Theme.disabled
        }
    }
    up.indicator: Stepper { up: true; indicator: control.up }
    down.indicator: Stepper { up: false; indicator: control.down }

    background: Rectangle {
        implicitWidth: 92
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
