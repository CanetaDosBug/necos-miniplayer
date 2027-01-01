import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// "Add to the player": every element type, grouped by what it is for, one line each.
// The arrow keys walk the rows, Enter adds.
Popup {
    id: pop
    property var editor
    readonly property var groups: [
        { title: qsTr("Basics"), types: ["text", "cover", "button", "progress", "volume"] },
        { title: qsTr("Shapes and images"), types: ["frame", "sticker"] },
        { title: qsTr("Motion and sound"), types: ["visualizer", "particles", "orb", "liquid", "lyrics"] },
        { title: qsTr("Advanced"), types: ["html"] }
    ]
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: 560
    height: Math.min(implicitHeight, (parent ? parent.height : 720) - 32)
    padding: 8
    modal: true
    focus: true
    background: Surface {}
    Overlay.modal: ModalShade {}
    enter: DialogEnter {}
    exit: DialogExit {}
    onOpened: move(null, 1)

    function add(type) {
        close();
        editor.addElement(type);
    }
    function move(from, step) {
        // Changing language rebuilds the delegates, so use the buttons currently on screen.
        const rows = [];
        for (let g = 0; g < sections.count; ++g) {
            const options = sections.itemAt(g).options;
            for (let n = 0; n < options.count; ++n)
                rows.push(options.itemAt(n));
        }
        const i = rows.indexOf(from) + step;
        if (i >= 0 && i < rows.length) {
            rows[i].forceActiveFocus();
            const y = rows[i].mapToItem(list, 0, 0).y; // in a small window the list scrolls
            view.contentY = Math.max(0, Math.min(Math.max(view.contentY, y + rows[i].height - view.height), i < 2 ? 0 : y));
        }
    }

    contentItem: ColumnLayout {
        spacing: 0
        DialogTitle {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.topMargin: 4
            text: qsTr("Add to the player")
            dialog: pop
        }
        Flickable {
            id: view
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: list.implicitHeight
            contentHeight: list.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: contentHeight > height
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: list
                width: view.width
                spacing: 0
                Repeater {
                    id: sections
                    model: pop.groups
                    delegate: ColumnLayout {
                        id: group
                        readonly property alias options: choices
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            Layout.leftMargin: 16
                            Layout.topMargin: group.index === 0 ? 4 : 12
                            Layout.bottomMargin: 2
                            text: group.modelData.title
                            color: Theme.text
                            font.pixelSize: Theme.title
                            font.weight: Font.DemiBold
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 0
                            rowSpacing: 0
                            Repeater {
                                id: choices
                                model: group.modelData.types
                                delegate: AbstractButton {
                                    id: option
                                    required property string modelData
                                    readonly property var t: Schema.types[modelData]
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    implicitHeight: Theme.hit
                                    hoverEnabled: true
                                    focusPolicy: Qt.TabFocus
                                    Accessible.role: Accessible.Button
                                    Accessible.name: qsTranslate("Schema", t.label)
                                    Accessible.description: qsTranslate("Schema", t.description)
                                    ToolTip.visible: hovered || visualFocus
                                    ToolTip.delay: 900
                                    ToolTip.text: qsTranslate("Schema", t.description)
                                    onClicked: pop.add(modelData)
                                    Keys.onReturnPressed: click()
                                    Keys.onEnterPressed: click()
                                    Keys.onDownPressed: pop.move(option, 1)
                                    Keys.onRightPressed: pop.move(option, 1)
                                    Keys.onUpPressed: pop.move(option, -1)
                                    Keys.onLeftPressed: pop.move(option, -1)
                                    scale: pressed ? Theme.pressScale : 1
                                    Behavior on scale { Ease { duration: Theme.pressTime } }
                                    background: Rectangle {
                                        radius: Theme.radius
                                        color: option.pressed ? Theme.press : option.hovered || option.activeFocus ? Theme.hover : "transparent"
                                        border.width: option.activeFocus ? 2 : 0
                                        border.color: Theme.accent
                                    }
                                    contentItem: RowLayout {
                                        spacing: 12
                                        Icon {
                                            Layout.leftMargin: 16
                                            Layout.preferredWidth: 20
                                            Layout.preferredHeight: 20
                                            name: option.t.icon
                                            color: option.hovered || option.activeFocus ? Theme.accent : Theme.dim
                                        }
                                        Label {
                                            Layout.fillWidth: true
                                            text: qsTranslate("Schema", option.t.label)
                                            color: option.hovered || option.activeFocus ? Theme.text : Theme.dim
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.topMargin: 8; color: Theme.ring }
        ThemeButton {
            Layout.alignment: Qt.AlignLeft
            Layout.topMargin: 4
            quiet: true
            text: qsTr("Use an image or GIF from your computer…")
            onClicked: { pop.close(); pop.editor.openImagePicker(); }
            ToolTip.visible: hovered || visualFocus
            ToolTip.delay: 600
            ToolTip.text: "Ctrl+I"
        }
    }
}
