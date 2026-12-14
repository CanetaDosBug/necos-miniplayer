import QtQuick
import QtQuick.Controls

// The app's slider: a thin track that fills with the accent gradient and a round knob that
// grows a little under the mouse.
Slider {
    id: control
    hoverEnabled: true
    implicitHeight: 24

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 160
        implicitHeight: 4
        width: control.availableWidth
        height: implicitHeight
        radius: 2
        color: Theme.panel3
        opacity: control.enabled ? 1 : 0.45

        Rectangle {
            width: Math.max(height, control.visualPosition * parent.width)
            height: parent.height
            radius: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.accent2 }
                GradientStop { position: 1; color: Theme.accent }
            }
        }
    }

    handle: Rectangle {
        property real size: control.pressed ? 18 : control.hovered || control.visualFocus ? 16 : 14
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 14
        implicitHeight: 14
        width: size
        height: size
        radius: size / 2
        color: control.enabled ? Theme.text : Theme.faint
        border.width: 3
        border.color: control.enabled ? Theme.accent : Theme.panel3
        Behavior on size { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }
}
