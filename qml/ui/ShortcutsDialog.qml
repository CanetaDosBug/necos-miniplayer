import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// F1: every keyboard shortcut, straight from the list that drives them.
Dialog {
    id: dlg
    property var groups: []
    modal: true
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: Math.min(parent ? parent.width - 80 : 900, 900)
    height: Math.min(parent ? parent.height - 60 : 760, 760)
    padding: 0
    header: null
    background: Rectangle { radius: Theme.radius + 4; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }

    component KeyCap: Rectangle {
        property string text
        implicitWidth: Math.max(24, capLabel.implicitWidth + 14)
        implicitHeight: 24
        radius: 6
        color: Theme.panel3
        border.color: Theme.borderStrong
        Rectangle { // little 3D lip
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            radius: 6
            color: "#26000000"
        }
        Label {
            id: capLabel
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: parent.text
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 18
            spacing: 10
            Icon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; name: "keyboard"; color: Theme.accent }
            Label { text: qsTr("Keyboard shortcuts"); color: Theme.text; font.pixelSize: 18; font.weight: Font.Bold; Layout.fillWidth: true }
            IconButton { iconName: "close"; tip: qsTr("Close (Esc)"); onClicked: dlg.close() }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            GridLayout {
                width: dlg.width - 44
                x: 22
                columns: dlg.width > 760 ? 2 : 1
                columnSpacing: 28
                rowSpacing: 0

                Repeater {
                    model: dlg.groups
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.topMargin: 14
                        Layout.bottomMargin: 14
                        spacing: 2
                        Label {
                            text: modelData.title
                            color: Theme.accent
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            font.capitalization: Font.AllUppercase
                            font.letterSpacing: 1
                            Layout.bottomMargin: 6
                        }
                        Repeater {
                            model: modelData.items
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                spacing: 6
                                Label {
                                    text: modelData.label
                                    color: Theme.text
                                    font.pixelSize: 13
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                Repeater {
                                    // Show the first spelling (and a second one only if it is really different).
                                    model: modelData.keys.filter((k, i) => i === 0 || (i === 1 && !k.startsWith("Shift+Backtab") && k !== "Ctrl+Enter" && k !== "Ctrl+}" && k !== "Ctrl+{" && k !== "Ctrl++"))
                                    delegate: RowLayout {
                                        required property string modelData
                                        required property int index
                                        spacing: 3
                                        Label { visible: index > 0; text: qsTr("or"); color: Theme.faint; font.pixelSize: 11 }
                                        Repeater {
                                            model: modelData === "Ctrl++" || modelData.endsWith("+") ? [modelData] : modelData.split("+")
                                            delegate: KeyCap { required property string modelData; text: modelData }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.columnSpan: dlg.width > 760 ? 2 : 1
                    Layout.fillWidth: true
                    Layout.bottomMargin: 18
                    spacing: 6
                    Label {
                        text: qsTr("On the floating player")
                        color: Theme.accent
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        font.capitalization: Font.AllUppercase
                        font.letterSpacing: 1
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Theme.dim
                        font.pixelSize: 13
                        text: qsTr("Drag to move it (even to another monitor) · right click for the menu · middle click plays/pauses · mouse wheel changes the volume · double click opens the music app.")
                              + (Floating.shortcutSupported && Floating.toggleShortcut
                                 ? " " + qsTr("%1 shows or hides it from anywhere (change it in Settings).").arg(Floating.toggleShortcut)
                                 : "")
                    }
                }
            }
        }
    }
}
