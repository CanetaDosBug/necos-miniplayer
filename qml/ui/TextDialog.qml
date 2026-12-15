import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A long text to read (the licenses): a title, tabs if there are several, and a scrollable,
// selectable text.
Dialog {
    id: dlg
    property string heading
    property var pages: [] // [{title, text}]
    property int page: 0
    modal: true
    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    width: Math.min(parent ? parent.width - 80 : 720, 720)
    height: Math.min(parent ? parent.height - 80 : 640, 640)
    padding: 0
    header: null
    background: Rectangle { radius: Theme.radius + 4; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }
    onOpened: page = 0

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 18
            spacing: 10
            Icon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; name: "doc"; color: Theme.accent }
            Label { text: dlg.heading; color: Theme.text; font.pixelSize: 18; font.weight: Font.Bold; Layout.fillWidth: true }
            Repeater {
                model: dlg.pages.length > 1 ? dlg.pages : []
                delegate: PillButton {
                    required property var modelData
                    required property int index
                    compact: true
                    checkable: true
                    checked: dlg.page === index
                    text: modelData.title
                    onClicked: dlg.page = index
                }
            }
            IconButton { iconName: "close"; tip: qsTr("Close (Esc)"); onClicked: dlg.close() }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            TextArea {
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                text: dlg.pages.length ? dlg.pages[Math.min(dlg.page, dlg.pages.length - 1)].text : ""
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
                leftPadding: 22
                rightPadding: 22
                topPadding: 16
                bottomPadding: 16
                background: null
            }
        }
    }
}
