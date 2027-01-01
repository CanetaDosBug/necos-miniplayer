import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The app's button. `primary` = the one main action (solid accent), `danger` = destructive,
// `quiet` = text only (secondary actions in a row), otherwise a soft filled button.
// The visible button is 36 px tall (32 when `compact`); the click target is always 40.
AbstractButton {
    id: btn
    property bool primary: false
    property bool danger: false
    property bool quiet: false
    property bool compact: false
    property bool onLight: false // it stands on the light surface (Theme.desk)
    property string iconName: ""
    readonly property int visualHeight: compact ? 32 : 36
    implicitHeight: Theme.hit
    implicitWidth: Math.max(Theme.hit, row.implicitWidth + (iconName !== "" && text !== "" ? 26 : 28))
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    font.family: Theme.font
    font.pixelSize: Theme.body
    font.weight: quiet && !checked ? Font.Normal : Font.DemiBold
    Accessible.name: text
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    readonly property color ink: !enabled ? Theme.disabled
                                 : primary ? Theme.accentInk
                                 : danger ? Theme.danger
                                 : onLight ? (checked ? Theme.deskAccent : Theme.deskText)
                                 : checked ? Theme.accent : Theme.text

    scale: pressed ? Theme.pressScale : 1
    Behavior on scale { Ease { duration: Theme.pressTime } }

    background: Item {
        Rectangle {
            id: face
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: btn.visualHeight
            radius: Theme.radius
            readonly property color hover: btn.onLight ? Theme.deskHover : Theme.hover
            readonly property color press: btn.onLight ? Theme.deskPress : Theme.press
            color: !btn.enabled ? (btn.quiet ? "transparent" : hover)
                 : btn.primary ? (btn.hovered ? Theme.accentHover : Theme.accent)
                 : btn.danger ? (btn.hovered ? hover : Theme.dangerSoft)
                 : btn.checked ? Theme.accentSoft
                 : btn.quiet ? (btn.hovered ? hover : "transparent")
                 : (btn.hovered ? press : hover)
            Behavior on color { EaseColor {} }
        }
        Rectangle { // keyboard focus: a 2 px ring just outside
            visible: btn.visualFocus
            anchors.fill: face
            anchors.margins: -3
            radius: Theme.radius + 3
            color: "transparent"
            border.width: 2
            border.color: btn.onLight ? Theme.deskAccent : Theme.accent
        }
    }
    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        RowLayout {
            id: row
            anchors.centerIn: parent
            // Icon on the left: 2 px less padding on that side looks centered.
            anchors.horizontalCenterOffset: btn.iconName !== "" && btn.text !== "" ? -1 : 0
            spacing: 6
            Icon {
                visible: btn.iconName !== ""
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                name: btn.iconName
                color: btn.ink
            }
            Label {
                visible: btn.text !== ""
                text: btn.text
                font: btn.font
                color: btn.ink
            }
        }
    }
}
