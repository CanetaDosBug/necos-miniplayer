import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// Color: swatch (click = picker), the code as on the web (#RRGGBB, or #RRGGBBAA when it is see-through),
// automatic album-art colors and "none" (if optional). Players keep storing #AARRGGBB.
RowLayout {
    id: field
    property string value: "#ffffffff"
    property bool optional: false
    signal edited(string value)
    spacing: 4

    readonly property bool isAuto: value.startsWith("auto:")
    // #AARRGGBB (stored) <-> #RRGGBB / #RRGGBBAA (shown and typed, the CSS order)
    function shown(v) {
        const m = /^#([0-9a-fA-F]{2})([0-9a-fA-F]{6})$/.exec(v);
        if (!m)
            return v;
        return "#" + m[2] + (m[1].toLowerCase() === "ff" ? "" : m[1]);
    }
    function stored(t) {
        const m = /^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})$/.exec(t);
        if (m)
            return "#" + m[2] + m[1];
        return t;
    }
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
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        radius: Theme.radius
        color: "transparent"
        // A button for the keyboard and screen readers too: Tab, then Space or Enter.
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Pick a color")
        Accessible.description: field.shown(field.value)
        Keys.onSpacePressed: dialog.open()
        Keys.onReturnPressed: dialog.open()
        Keys.onEnterPressed: dialog.open()
        Canvas { // checkerboard, so transparency shows (rounded like the swatch)
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.beginPath();
                ctx.roundedRect(0, 0, width, height, Theme.radius, Theme.radius);
                ctx.clip();
                for (let y = 0; y < height; y += 6)
                    for (let x = 0; x < width; x += 6) {
                        ctx.fillStyle = (x + y) / 6 % 2 ? "#8c8d88" : "#e4e2db";
                        ctx.fillRect(x, y, 6, 6);
                    }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: field.resolved
            border.width: swatch.activeFocus ? 2 : 1
            border.color: swatch.activeFocus ? Theme.accent : "#29ffffff"
        }
        Label {
            anchors.centerIn: parent
            visible: field.isAuto
            text: "A"
            font.pixelSize: Theme.small
            font.weight: Font.DemiBold
            color: "white"
            style: Text.Outline
            styleColor: "#aa000000"
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dialog.open() }
    }

    ThemeTextField {
        Layout.fillWidth: true
        Layout.minimumWidth: 60
        text: field.shown(field.value)
        placeholderText: field.optional ? qsTr("none") : "#RRGGBB"
        tabular: true
        selectByMouse: true
        Accessible.name: qsTr("Color code")
        validator: RegularExpressionValidator {
            regularExpression: /^(#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})|auto:(main|second|dark|light|text)(\/\d{1,3})?)?$/
        }
        onEditingFinished: if (acceptableInput && field.stored(text) !== field.value && text !== field.shown(field.value)
                                   && (text !== "" || field.optional)) field.edited(field.stored(text))
        // Half a code, and away: the box says the color there is again.
        onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => field.shown(field.value))
        onAccepted: focus = false
        Keys.onEscapePressed: focus = false
    }

    IconButton {
        id: autoButton
        size: 28
        iconName: "album"
        tip: qsTr("Automatic colors taken from the album art")
        checked: field.isAuto
        onClicked: autoMenu.popup(autoButton, 0, autoButton.height)
        ThemeMenu {
            id: autoMenu
            ThemeMenuItem { text: qsTr("Main album-art color"); onTriggered: field.edited("auto:main") }
            ThemeMenuItem { text: qsTr("Second album-art color"); onTriggered: field.edited("auto:second") }
            ThemeMenuItem { text: qsTr("Dark album-art tone"); onTriggered: field.edited("auto:dark") }
            ThemeMenuItem { text: qsTr("Light album-art tone"); onTriggered: field.edited("auto:light") }
            ThemeMenuItem { text: qsTr("Contrasting text"); onTriggered: field.edited("auto:text") }
            ThemeMenuSeparator {}
            ThemeMenuItem { text: qsTr("Main, 50% transparent"); onTriggered: field.edited("auto:main/50") }
            ThemeMenuItem { text: qsTr("Dark, 85% (backgrounds)"); onTriggered: field.edited("auto:dark/85") }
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
