import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// "Add to the player": every element type, grouped by what it is for, one compact row each (icon,
// name, one short line). The arrow keys walk the rows, Enter adds.
Popup {
    id: pop
    property var editor
    readonly property var groups: [
        { title: qsTr("Basics"), types: ["text", "cover", "button", "progress", "volume"] },
        { title: qsTr("Shapes and images"), types: ["frame", "sticker"] },
        { title: qsTr("Motion and sound"), types: ["visualizer", "particles", "orb", "liquid", "lyrics"] },
        { title: qsTr("Advanced"), types: ["html"] }
    ]
    property var rows: [] // every row, in reading order (for the arrow keys)
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: 660
    padding: 8
    modal: true
    focus: true
    background: Surface {}
    Overlay.modal: ModalShade {}
    enter: DialogEnter {}
    exit: DialogExit {}
    onOpened: if (rows.length) rows[0].forceActiveFocus()

    function add(type) {
        close();
        editor.addElement(type);
    }
    function move(from, step) {
        const i = rows.indexOf(from) + step;
        if (i >= 0 && i < rows.length)
            rows[i].forceActiveFocus();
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
        Repeater {
            model: pop.groups
            delegate: ColumnLayout {
                id: group
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.leftMargin: 16
                    Layout.topMargin: group.index === 0 ? 4 : 12
                    Layout.bottomMargin: 2
                    text: group.modelData.title
                    color: Theme.dim
                    font.weight: Font.DemiBold
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 0
                    rowSpacing: 0
                    Repeater {
                        model: group.modelData.types
                        delegate: AbstractButton {
                            id: option
                            required property string modelData
                            readonly property var t: Schema.types[modelData]
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 52
                            hoverEnabled: true
                            focusPolicy: Qt.TabFocus
                            Accessible.role: Accessible.Button
                            Accessible.name: qsTranslate("Schema", t.label)
                            Accessible.description: qsTranslate("Schema", t.description)
                            ToolTip.visible: hovered
                            ToolTip.delay: 900
                            ToolTip.text: qsTranslate("Schema", t.description)
                            Component.onCompleted: { const r = pop.rows.slice(); r.push(option); pop.rows = r; }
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
                                border.width: option.visualFocus ? 2 : 0
                                border.color: Theme.accent
                            }
                            contentItem: RowLayout {
                                spacing: 12
                                Icon {
                                    Layout.leftMargin: 8
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    name: option.t.icon
                                    color: option.hovered || option.activeFocus ? Theme.accent : Theme.dim
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Label {
                                        Layout.fillWidth: true
                                        text: qsTranslate("Schema", option.t.label)
                                        color: Theme.text
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: qsTranslate("Schema", option.t.short || "")
                                        color: Theme.dim
                                        elide: Text.ElideRight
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
            iconName: "image"
            onClicked: { pop.close(); pop.editor.openImagePicker(); }
            ToolTip.visible: hovered
            ToolTip.delay: 600
            ToolTip.text: "Ctrl+I"
        }
    }
}
