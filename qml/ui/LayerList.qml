import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// Layers panel: the top of the list is the layer in front.
Rectangle {
    id: panel
    property var editor
    color: Theme.panel
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.border }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; name: "layers"; color: Theme.accent }
            Label { text: qsTr("Layers"); color: Theme.text; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
            PillButton { text: qsTr("Add"); iconName: "plus"; primary: true; compact: true; onClicked: panel.editor.openAddPopup() }
        }

        ListView {
            id: layers
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            boundsBehavior: Flickable.StopAtBounds
            model: { panel.editor.rev; return panel.editor.skin ? panel.editor.skin.elements.length : 0; }
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: row
                required property int index
                readonly property int ei: layers.count - 1 - index // top of the list = front layer
                readonly property var e: { panel.editor.rev; return panel.editor.skin ? panel.editor.skin.elements[ei] : null; }
                readonly property bool selected: panel.editor.sel === ei
                width: layers.width
                height: 40
                radius: 10
                color: selected ? Theme.panel3 : rowHover.hovered ? Theme.panel2 : "transparent"
                border.color: selected ? Theme.accent2 : "transparent"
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
                    anchors.rightMargin: 6
                    spacing: 8
                    Icon {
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
                            text: row.e ? (row.e.name || qsTranslate("Schema", Schema.types[row.e.type].label)) : ""
                            color: Theme.text
                            elide: Text.ElideRight
                            opacity: row.e && row.e.visible === false ? 0.4 : 1
                            font.pixelSize: 13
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
                    IconButton {
                        size: 26
                        iconName: row.e && row.e.locked ? "lock" : "unlock"
                        tint: row.e && row.e.locked ? Theme.accent : Theme.faint
                        tip: row.e && row.e.locked ? qsTr("Unlock (clickable on the stage again)") : qsTr("Lock in place")
                        visible: row.selected || rowHover.hovered || !!(row.e && row.e.locked)
                        onClicked: panel.editor.mutate(x => x.locked = !x.locked, "lock", row.ei)
                    }
                    IconButton {
                        size: 26
                        iconName: row.e && row.e.visible === false ? "eyeoff" : "eye"
                        tint: row.e && row.e.visible === false ? Theme.faint : Theme.dim
                        tip: row.e && row.e.visible === false ? qsTr("Show") : qsTr("Hide")
                        onClicked: panel.editor.mutate(x => x.visible = x.visible === false, "visible", row.ei)
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: layers.count === 0
                text: qsTr("No layers yet.\nClick Add ✨")
                horizontalAlignment: Text.AlignHCenter
                color: Theme.faint
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 4
            enabled: panel.editor.sel >= 0
            IconButton { Layout.alignment: Qt.AlignHCenter; iconName: "up"; tip: qsTr("Bring forward (Ctrl+])"); onClicked: panel.editor.moveLayer(1) }
            IconButton { Layout.alignment: Qt.AlignHCenter; iconName: "down"; tip: qsTr("Send backward (Ctrl+[)"); onClicked: panel.editor.moveLayer(-1) }
            IconButton { Layout.alignment: Qt.AlignHCenter; iconName: "copy"; tip: qsTr("Duplicate (Ctrl+D)"); onClicked: panel.editor.duplicateSelected() }
            IconButton { Layout.alignment: Qt.AlignHCenter; iconName: "trash"; tint: Theme.danger; tip: qsTr("Delete (Del)"); onClicked: panel.editor.removeSelected() }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }
        PillButton { Layout.fillWidth: true; text: qsTr("Export .neco"); iconName: "upload"; compact: true; enabled: !!panel.editor.skin; onClicked: panel.editor.exportCurrent() }
    }
}
