import QtQuick
import QtQuick.Controls

// The app's switch: a pill with a sliding knob. With a text, the whole row is the click target.
Switch {
    id: sw
    font.family: Theme.font
    font.pixelSize: Theme.body
    spacing: 10
    hoverEnabled: true
    implicitHeight: Math.max(Theme.hit, implicitContentHeight)
    // Without a text it is just the pill (right-aligned in its box), 40 px wide to click.
    implicitWidth: text !== "" ? implicitContentWidth + leftPadding + rightPadding
                               : Math.max(Theme.hit, implicitIndicatorWidth + 4)
    Accessible.name: text
    Accessible.role: Accessible.CheckBox
    Keys.onReturnPressed: { toggle(); toggled(); } // Space is built in; Enter too
    Keys.onEnterPressed: { toggle(); toggled(); }

    indicator: Rectangle {
        implicitWidth: 36
        implicitHeight: 20
        x: sw.text !== "" ? sw.leftPadding : sw.width - width - 2
        y: (sw.height - height) / 2
        radius: height / 2
        color: sw.checked ? Theme.accent : sw.hovered ? "#6bffffff" : Theme.fieldLine
        border.width: sw.visualFocus ? 2 : 0
        border.color: Theme.text
        opacity: sw.enabled ? 1 : 0.45
        Behavior on color { EaseColor {} }
        Rectangle {
            width: 14
            height: 14
            radius: 7
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? Theme.accentInk : Theme.text
            Behavior on x { Ease { duration: Theme.reduceMotion ? 0 : Theme.pressTime } }
        }
    }
    contentItem: Label {
        text: sw.text
        font: sw.font
        color: sw.enabled ? Theme.text : Theme.disabled
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
        leftPadding: sw.indicator.width + sw.spacing
        visible: sw.text !== ""
    }
}
