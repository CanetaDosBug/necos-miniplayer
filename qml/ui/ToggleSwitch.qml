import QtQuick
import QtQuick.Controls

// The app's switch: a pill with a sliding knob, easy to read on the dark theme.
Switch {
    id: sw
    font.pixelSize: 13
    spacing: 10
    hoverEnabled: true
    Accessible.name: text
    Accessible.role: Accessible.CheckBox

    indicator: Rectangle {
        implicitWidth: 38
        implicitHeight: 22
        x: sw.leftPadding
        y: (sw.height - height) / 2
        radius: height / 2
        color: sw.checked ? Theme.accent : sw.hovered ? Theme.hover : Theme.panel3
        border.color: sw.visualFocus ? Theme.text : sw.checked ? Theme.accent : Theme.borderStrong
        border.width: sw.visualFocus ? 2 : 1
        opacity: sw.enabled ? 1 : 0.45
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            width: 16
            height: 16
            radius: 8
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? Theme.accentInk : Theme.dim
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }
    contentItem: Label {
        text: sw.text
        font: sw.font
        color: sw.enabled ? Theme.text : Theme.faint
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
        leftPadding: sw.indicator.width + sw.spacing
    }
}
