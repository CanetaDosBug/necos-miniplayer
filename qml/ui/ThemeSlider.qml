import QtQuick
import QtQuick.Controls

// The app's slider: a thin track that fills with the accent and a chalk knob. The whole
// 24 px band answers the mouse, not only the knob.
Slider {
    id: control
    hoverEnabled: true
    implicitHeight: 28

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 160
        implicitHeight: 4
        width: control.availableWidth
        height: implicitHeight
        radius: 2
        color: Theme.ringStrong
        Rectangle {
            width: Math.max(height, control.visualPosition * parent.width)
            height: parent.height
            radius: 2
            color: control.enabled ? Theme.accent : Theme.disabled
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 16
        implicitHeight: 16
        radius: 8
        color: control.enabled ? Theme.text : Theme.disabled
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.accent
        scale: control.pressed && !Theme.reduceMotion ? 1.12 : 1
        Behavior on scale { Ease { duration: Theme.pressTime } }
    }
}
