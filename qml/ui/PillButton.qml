import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The app's rounded button. `primary` = pink→purple gradient; `danger` = red; otherwise subtle.
AbstractButton {
    id: btn
    property bool primary: false
    property bool danger: false
    property string iconName: ""
    property bool compact: false
    implicitHeight: compact ? 30 : 36
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + (compact ? 20 : 28))
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    font.pixelSize: compact ? 12 : 13
    font.weight: Font.DemiBold
    Accessible.name: text
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    background: Rectangle {
        radius: height / 2
        color: btn.primary ? "transparent" : btn.danger ? (btn.hovered ? "#3a1f2a" : "#2a1820")
             : btn.checked ? Theme.panel3 : btn.hovered ? Theme.hover : Theme.panel2
        border.color: btn.visualFocus ? (btn.primary ? Theme.text : Theme.accent)
                    : btn.primary ? "transparent" : btn.danger ? "#5a2a3a" : btn.checked ? Theme.accent2 : Theme.border
        border.width: btn.visualFocus ? 2 : 1
        opacity: btn.enabled ? 1 : 0.45
        gradient: btn.primary ? grad : null
        Gradient {
            id: grad
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: btn.hovered ? "#ffa3d2" : Theme.accent }
            GradientStop { position: 1; color: btn.hovered ? "#c197ff" : Theme.accent2 }
        }
        scale: btn.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
    }
    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 7
            opacity: btn.enabled ? 1 : 0.5
            Icon {
                visible: btn.iconName !== ""
                Layout.preferredWidth: btn.compact ? 15 : 17
                Layout.preferredHeight: btn.compact ? 15 : 17
                name: btn.iconName
                color: btn.primary ? Theme.accentInk : btn.danger ? Theme.danger : Theme.text
            }
            Label {
                visible: btn.text !== ""
                text: btn.text
                font: btn.font
                color: btn.primary ? Theme.accentInk : btn.danger ? Theme.danger : Theme.text
            }
        }
    }
}
