import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A filter chip: a pill that is on or off (one of a row). 32 px pill, 40 px click target.
AbstractButton {
    id: chip
    property string iconName: ""
    checkable: true
    implicitHeight: Theme.hit
    implicitWidth: row.implicitWidth + (iconName !== "" ? 24 : 26)
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    font.family: Theme.font
    font.pixelSize: Theme.body
    Accessible.name: text
    Accessible.role: Accessible.RadioButton
    Accessible.checked: checked
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    scale: pressed ? Theme.pressScale : 1
    Behavior on scale { Ease { duration: Theme.pressTime } }

    background: Item {
        Rectangle {
            id: face
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 32
            radius: 16
            color: chip.checked ? Theme.accentSoft : chip.hovered ? Theme.hover : "transparent"
            border.width: chip.visualFocus ? 2 : 1
            border.color: chip.visualFocus || chip.checked ? Theme.accent : Theme.ringStrong
            Behavior on color { EaseColor {} }
        }
    }
    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        RowLayout {
            id: row
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: chip.iconName !== "" ? -1 : 0
            spacing: 5
            Icon {
                visible: chip.iconName !== ""
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                name: chip.iconName
                color: chip.checked ? Theme.accent : Theme.dim
            }
            Label {
                text: chip.text
                font: chip.font
                color: chip.checked ? Theme.accent : Theme.text
            }
        }
    }
}
