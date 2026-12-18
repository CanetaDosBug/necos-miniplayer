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
    height: Math.min(parent ? parent.height - 64 : 760, 760)
    padding: 0
    header: null
    background: Surface {}
    Overlay.modal: ModalShade {}
    enter: DialogEnter {}
    exit: DialogExit {}

    // The floating player answers the mouse: the same list, with mouse gestures for keys.
    readonly property var playerGroup: ({ title: qsTr("On the floating player"), mouse: true, items: [
        { keys: [qsTr("Drag")], label: qsTr("Move it (even to another monitor)") },
        { keys: [qsTr("Right click")], label: qsTr("Open the menu") },
        { keys: [qsTr("Middle click")], label: qsTr("Play or pause") },
        { keys: [qsTr("Wheel")], label: qsTr("Change the volume") },
        { keys: ["Ctrl+" + qsTr("Wheel")], label: qsTr("Resize it") },
        { keys: [qsTr("Double click")], label: qsTr("Show its window buttons") }
    ].concat(Floating.shortcutSupported && Floating.toggleShortcut
             ? [{ keys: [Floating.toggleShortcut], label: qsTr("Show or hide it from anywhere") }] : []) })

    component KeyCap: Rectangle {
        property string text
        implicitWidth: Math.max(24, capLabel.implicitWidth + 14)
        implicitHeight: 24
        radius: Theme.radiusTag
        color: "#14ffffff"
        border.width: 1
        border.color: Theme.ringStrong
        Rectangle { // a little lip, like a real key
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 2
            height: 2
            radius: 1
            color: "#33000000"
        }
        Label {
            id: capLabel
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: parent.text
            color: Theme.text
            font.pixelSize: Theme.small
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }

    contentItem: ColumnLayout {
        spacing: 0
        DialogTitle {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 12
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            text: qsTr("Keyboard shortcuts")
            dialog: dlg
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.ring }

        ScrollView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.bottomMargin: Theme.radiusDialog / 2
            contentWidth: availableWidth
            clip: true

            GridLayout {
                width: dlg.width - 48
                x: 24
                columns: dlg.width > 760 ? 2 : 1
                columnSpacing: 32
                rowSpacing: 0

                Repeater {
                    model: dlg.groups.concat([dlg.playerGroup])
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.topMargin: 16
                        Layout.bottomMargin: 8
                        spacing: 0
                        Label {
                            text: modelData.title
                            color: Theme.text
                            font.pixelSize: Theme.title
                            font.weight: Font.DemiBold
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
                                        Label { visible: index > 0; text: qsTr("or"); color: Theme.dim; font.pixelSize: Theme.small }
                                        Repeater {
                                            model: modelData === "Ctrl++" || modelData.endsWith("+") ? [modelData] : modelData.split("+")
                                            // (the key is labelled Enter on keyboards)
                                            delegate: KeyCap { required property string modelData; text: modelData === "Return" ? "Enter" : modelData }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Item { Layout.columnSpan: dlg.width > 760 ? 2 : 1; Layout.preferredHeight: 16 }
            }
            // More below: the list fades out at the bottom instead of cutting a row in half.
            Rectangle {
                parent: list
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 12 // (clear of the scroll bar)
                height: 36
                visible: list.contentItem && !list.contentItem.atYEnd
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0) }
                    GradientStop { position: 1; color: Theme.panel }
                }
            }
        }
    }
}
