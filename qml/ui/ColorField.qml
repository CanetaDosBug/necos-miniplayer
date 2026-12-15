import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// Color: swatch (click = picker), #AARRGGBB code, automatic album-art colors and "none" (if optional).
RowLayout {
    id: field
    property string value: "#ffffffff"
    property bool optional: false
    signal edited(string value)
    spacing: 6

    readonly property bool isAuto: value.startsWith("auto:")
    readonly property color resolved: {
        if (!isAuto)
            return value === "" ? "transparent" : value;
        const m = /^auto:(\w+)(?:\/(\d+))?$/.exec(value);
        if (!m) return "transparent";
        let c = m[1] === "second" ? Media.coverColor2 : m[1] === "dark" ? Media.coverDark
              : m[1] === "light" ? Media.coverLight : m[1] === "text" ? Media.coverText : Media.coverColor;
        if (m[2] !== undefined) c = Qt.rgba(c.r, c.g, c.b, Number(m[2]) / 100);
        return c;
    }

    Rectangle {
        id: swatch
        Layout.preferredWidth: 34
        Layout.preferredHeight: 28
        radius: 7
        border.color: activeFocus ? Theme.accent : Theme.borderStrong
        border.width: activeFocus ? 2 : 1
        clip: true
        // A button for the keyboard and screen readers too: Tab, then Space or Enter.
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Pick a color")
        Accessible.description: field.value
        Keys.onSpacePressed: dialog.open()
        Keys.onReturnPressed: dialog.open()
        Keys.onEnterPressed: dialog.open()
        Grid { // checkerboard, so transparency shows
            anchors.fill: parent
            columns: 6
            Repeater {
                model: 30
                Rectangle {
                    required property int index
                    width: 6; height: 6
                    color: (index + Math.floor(index / 6)) % 2 ? "#9a95a6" : "#e8e5ee"
                }
            }
        }
        Rectangle { anchors.fill: parent; radius: 7; color: field.resolved; border.color: swatch.activeFocus ? Theme.accent : "#55000000"; border.width: swatch.activeFocus ? 2 : 1 }
        Label {
            anchors.centerIn: parent
            visible: field.isAuto
            text: "A"
            font.pixelSize: 11
            font.weight: Font.Black
            color: "white"
            style: Text.Outline
            styleColor: "#aa000000"
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dialog.open() }
    }

    ThemeTextField {
        Layout.fillWidth: true
        text: field.value
        placeholderText: field.optional ? qsTr("none") : "#AARRGGBB"
        font.family: Theme.mono
        font.pixelSize: 12
        selectByMouse: true
        Accessible.name: qsTr("Color code")
        validator: RegularExpressionValidator {
            regularExpression: /^(#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})|auto:(main|second|dark|light|text)(\/\d{1,3})?)?$/
        }
        onEditingFinished: if (acceptableInput && text !== field.value && (text !== "" || field.optional)) field.edited(text)
        onAccepted: focus = false
        Keys.onEscapePressed: focus = false
    }

    IconButton {
        size: 28
        iconName: "sparkle"
        tip: qsTr("Automatic colors taken from the album art")
        checked: field.isAuto
        onClicked: autoMenu.popup()
        Menu {
            id: autoMenu
            MenuItem { text: qsTr("Main album-art color"); onTriggered: field.edited("auto:main") }
            MenuItem { text: qsTr("Second album-art color"); onTriggered: field.edited("auto:second") }
            MenuItem { text: qsTr("Dark album-art tone"); onTriggered: field.edited("auto:dark") }
            MenuItem { text: qsTr("Light album-art tone"); onTriggered: field.edited("auto:light") }
            MenuItem { text: qsTr("Contrasting text"); onTriggered: field.edited("auto:text") }
            MenuSeparator {}
            MenuItem { text: qsTr("Main, 50% transparent"); onTriggered: field.edited("auto:main/50") }
            MenuItem { text: qsTr("Dark, 85% (backgrounds)"); onTriggered: field.edited("auto:dark/85") }
        }
    }
    IconButton {
        visible: field.optional && field.value !== ""
        size: 28
        iconName: "close"
        tip: qsTr("No color")
        onClicked: field.edited("")
    }

    ColorDialog {
        id: dialog
        selectedColor: field.isAuto || field.value === "" ? field.resolved : field.value
        options: ColorDialog.ShowAlphaChannel
        onAccepted: field.edited(selectedColor.toString())
    }
}
