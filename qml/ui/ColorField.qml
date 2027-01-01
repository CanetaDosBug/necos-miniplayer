import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

// Color: swatch (click = picker), the code as on the web (#RRGGBB, or #RRGGBBAA when it is see-through),
// automatic album-art colors and "none" (if optional). Players keep storing #AARRGGBB.
RowLayout {
    id: field
    property string value: "#ffffffff"
    property bool optional: false
    property var editor: null
    signal edited(string value)
    spacing: 4

    readonly property bool isAuto: value.startsWith("auto:")
    // (the automatic colors are those of the album on the stage)
    readonly property color resolved: isAuto && editor ? editor.now.color(value) : isAuto || value === "" ? "transparent" : value
    function pick() {
        picker.active = true;
        const p = picker.item;
        p.room = swatch.Window.height - swatch.mapToItem(null, 0, swatch.height).y;
        p.from = resolved;
        p.others = editor ? editor.usedColors() : [];
        p.open();
    }

    Swatch {
        id: swatch
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        color: field.resolved
        line.width: activeFocus ? 2 : 1
        line.color: activeFocus ? Theme.accent : Theme.ringStrong
        // A button for the keyboard and screen readers too: Tab, then Space or Enter.
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Pick a color")
        Accessible.description: code.text
        Keys.onSpacePressed: field.pick()
        Keys.onReturnPressed: field.pick()
        Keys.onEnterPressed: field.pick()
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
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: field.pick() }
        Loader {
            id: picker
            active: false
            anchors.fill: parent // (the picker opens beside it)
            sourceComponent: ColorPicker {
                onEdited: (v) => field.edited(v)
                onClosed: picker.active = false
            }
        }
    }

    ColorCode {
        id: code
        Layout.fillWidth: true
        Layout.minimumWidth: 60
        value: field.value
        optional: field.optional
        onEdited: (v) => field.edited(v)
        onDone: focus = false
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
}
