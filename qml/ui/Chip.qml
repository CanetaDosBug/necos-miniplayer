import QtQuick
import QtQuick.Controls

AbstractButton {
    id: chip
    implicitHeight: Theme.hit
    implicitWidth: caption.implicitWidth + 20
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.role: Accessible.RadioButton
    Accessible.checked: checked
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    background: Rectangle {
        radius: Theme.radius
        color: chip.hovered ? Theme.hover : "transparent"
        border.width: chip.visualFocus ? 2 : 0
        border.color: Theme.accent
        Rectangle {
            visible: chip.checked
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.unit
            width: caption.implicitWidth
            height: 2
            color: Theme.accent
        }
    }
    contentItem: Label {
        id: caption
        text: chip.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: chip.checked ? Theme.accent : chip.hovered ? Theme.text : Theme.dim
    }
}
