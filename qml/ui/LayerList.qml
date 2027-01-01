import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// Layers panel: the top of the list is the layer in front. Selecting is instant (no animation):
// it happens all the time.
Rectangle {
    id: panel
    property var editor
    color: Theme.panel
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.ring }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 8
        anchors.bottomMargin: 12
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Label {
                text: qsTr("Layers")
                color: Theme.text
                font.pixelSize: Theme.heading
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            ThemeButton {
                quiet: true
                text: panel.width < 236 ? "" : qsTr("Add")
                Accessible.name: qsTr("Add")
                iconName: "plus"
                compact: true
                onClicked: panel.editor.openAddPopup()
                ToolTip.visible: hovered
                ToolTip.delay: 600
                ToolTip.text: qsTr("Add an element (A)")
            }
        }

        ListView {
            id: layers
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: { panel.editor.rev; return panel.editor.skin ? panel.editor.skin.elements.length : 0; }
            // The layer picked on the stage can be seen in the list too.
            function follow() {
                if (panel.editor.sel >= 0)
                    positionViewAtIndex(count - 1 - panel.editor.sel, ListView.Contain);
            }
            onHeightChanged: follow()
            Connections {
                target: panel.editor
                function onSelChanged() { Qt.callLater(layers.follow); }
            }
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: row
                required property int index
                readonly property int ei: layers.count - 1 - index // top of the list = front layer
                readonly property var e: { panel.editor.rev; return panel.editor.skin ? panel.editor.skin.elements[ei] : null; }
                readonly property bool selected: panel.editor.sel === ei
                width: layers.width
                height: Theme.hit
                radius: Theme.radius
                color: selected ? Theme.accentSoft : rowHover.hovered ? Theme.hover : "transparent"
                HoverHandler { id: rowHover }

                MouseArea {
                    anchors.fill: parent
                    onPressed: panel.editor.takeFocus()
                    onClicked: panel.editor.sel = row.ei
                    onDoubleClicked: { panel.editor.sel = row.ei; nameEdit.visible = true; nameEdit.forceActiveFocus(); nameEdit.selectAll(); }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 0
                    spacing: 0
                    Icon {
                        Layout.rightMargin: Theme.gap
                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                        name: row.e && Schema.types[row.e.type] ? Schema.types[row.e.type].icon : "frame"
                        color: row.selected ? Theme.accent : Theme.dim
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            visible: !nameEdit.visible
                            horizontalAlignment: Text.AlignLeft // right-to-left names too
                            text: row.e ? (row.e.name || qsTranslate("Schema", Schema.types[row.e.type].label)) : ""
                            textFormat: Text.PlainText
                            color: row.selected ? Theme.text : row.e && row.e.visible === false ? Theme.disabled : Theme.text
                            ToolTip.visible: truncated && rowHover.hovered
                            ToolTip.text: text
                            ToolTip.delay: 600
                            font.weight: row.selected ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }
                        ThemeTextField {
                            id: nameEdit
                            anchors.fill: parent
                            anchors.topMargin: 4
                            anchors.bottomMargin: 4
                            visible: false
                            text: row.e ? row.e.name || "" : ""
                            onEditingFinished: {
                                if (visible && text !== (row.e.name || ""))
                                    panel.editor.mutate(x => x.name = text, "name", row.ei);
                                visible = false;
                                panel.editor.takeFocus();
                            }
                            Keys.onEscapePressed: { visible = false; panel.editor.takeFocus(); }
                        }
                    }
                    // 28 px icons in 40 px targets, side by side (they never overlap).
                    IconButton {
                        size: 28
                        Layout.preferredWidth: opacity ? Theme.hit : 0
                        iconName: row.e && row.e.locked ? "lock" : "unlock"
                        tint: row.e && row.e.locked ? Theme.accent : Theme.dim
                        tip: row.e && row.e.locked ? qsTr("Unlock (clickable on the stage again)") : qsTr("Lock in place")
                        opacity: row.selected || rowHover.hovered || !!(row.e && row.e.locked) || visualFocus ? 1 : 0
                        onClicked: panel.editor.mutate(x => x.locked = !x.locked, "lock", row.ei)
                    }
                    IconButton {
                        size: 28
                        Layout.preferredWidth: opacity ? Theme.hit : 0
                        opacity: row.selected || rowHover.hovered || !!(row.e && row.e.visible === false) || visualFocus ? 1 : 0
                        iconName: row.e && row.e.visible === false ? "eyeoff" : "eye"
                        tint: row.e && row.e.visible === false ? Theme.disabled : Theme.dim
                        tip: row.e && row.e.visible === false ? qsTr("Show") : qsTr("Hide")
                        onClicked: panel.editor.mutate(x => x.visible = x.visible === false, "visible", row.ei)
                    }
                }
            }

            ColumnLayout { // nothing on the canvas yet
                anchors.centerIn: parent
                width: parent.width - 24
                visible: layers.count === 0
                spacing: 6
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("An empty canvas")
                    color: Theme.text
                    font.pixelSize: Theme.title
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: qsTr("Press Add (or A) to put a shape, a title or a button on it.")
                    color: Theme.dim
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            enabled: panel.editor.sel >= 0
            IconButton { iconName: "up"; tip: qsTr("Bring forward (Ctrl+])"); onClicked: panel.editor.moveLayer(1) }
            IconButton { iconName: "down"; tip: qsTr("Send backward (Ctrl+[)"); onClicked: panel.editor.moveLayer(-1) }
            IconButton { iconName: "copy"; tip: qsTr("Duplicate (Ctrl+D)"); onClicked: panel.editor.duplicateSelected() }
            Item { Layout.fillWidth: true }
            IconButton { iconName: "trash"; tint: Theme.danger; tip: qsTr("Delete (Del)"); onClicked: panel.editor.removeSelected() }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.ring }
        ThemeButton {
            Layout.fillWidth: true
            text: qsTr("Export .neco…")
            iconName: "upload"
            quiet: true
            enabled: !!panel.editor.skin
            onClicked: panel.editor.exportCurrent()
            ToolTip.visible: hovered
            ToolTip.delay: 600
            ToolTip.text: qsTr("Save this player as a file to share it (Ctrl+E)")
        }
    }
}
