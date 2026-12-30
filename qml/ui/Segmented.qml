import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A few choices side by side, one picked.
// model: [{ value, text }]
Item {
    id: seg
    property var model: []
    property var current
    signal picked(var value)
    implicitWidth: row.implicitWidth + 4
    implicitHeight: Theme.hit
    Accessible.role: Accessible.PageTabList

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 0
        Repeater {
            model: seg.model
            delegate: AbstractButton {
                id: option
                required property var modelData
                readonly property bool on: seg.current === modelData.value
                implicitWidth: optionLabel.implicitWidth + 20
                implicitHeight: Theme.hit
                hoverEnabled: true
                focusPolicy: Qt.TabFocus
                text: modelData.text
                Accessible.role: Accessible.PageTab
                Accessible.name: text
                Accessible.checked: on
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
                onClicked: seg.picked(modelData.value)
                background: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: 26
                        radius: Theme.radius
                        color: option.on ? Theme.accentSoft : option.hovered ? Theme.hover : "transparent"
                        border.width: option.visualFocus ? 2 : 0
                        border.color: Theme.accent
                    }
                }
                contentItem: Label {
                    id: optionLabel
                    text: option.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: option.on ? Theme.accent : option.hovered ? Theme.text : Theme.dim
                    font.weight: option.on ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
}
