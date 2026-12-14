import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// "Add to player": every element type, with a short description.
Popup {
    id: pop
    property var editor
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: 640
    padding: 18
    modal: true
    focus: true
    background: Rectangle { radius: Theme.radius + 4; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }

    contentItem: ColumnLayout {
        spacing: 14
        RowLayout {
            Label { text: qsTr("Add to the player"); color: Theme.text; font.pixelSize: 18; font.weight: Font.Bold; Layout.fillWidth: true }
            IconButton { iconName: "close"; onClicked: pop.close() }
        }
        GridLayout {
            columns: 2
            columnSpacing: 10
            rowSpacing: 10
            Layout.fillWidth: true
            Repeater {
                model: Schema.order
                delegate: Rectangle {
                    required property string modelData
                    readonly property var t: Schema.types[modelData]
                    Layout.fillWidth: true
                    Layout.preferredHeight: 66
                    radius: 12
                    color: ma.containsMouse ? Theme.panel3 : Theme.panel2
                    border.color: ma.containsMouse ? Theme.accent2 : Theme.border
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 40; Layout.preferredHeight: 40
                            radius: 12
                            gradient: Gradient {
                                GradientStop { position: 0; color: "#33ff8fc7" }
                                GradientStop { position: 1; color: "#33b07cff" }
                            }
                            Icon { anchors.centerIn: parent; width: 22; height: 22; name: t.icon; color: Theme.accent }
                        }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Label { text: qsTranslate("Schema", t.label); color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Label { text: qsTranslate("Schema", t.description); color: Theme.dim; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true; maximumLineCount: 2; elide: Text.ElideRight }
                        }
                    }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { pop.close(); pop.editor.addElement(modelData); }
                    }
                }
            }
        }
        PillButton {
            Layout.fillWidth: true
            text: qsTr("Use an image or GIF from your computer…")
            iconName: "image"
            onClicked: { pop.close(); pop.editor.openImagePicker(); }
        }
    }
}
