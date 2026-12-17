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
    background: Surface {}
    Overlay.modal: ModalShade {}
    enter: DialogEnter {}
    exit: DialogExit {}
    onOpened: page = 0

    contentItem: ColumnLayout {
        spacing: 0
        DialogTitle {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 12
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            text: dlg.heading
            dialog: dlg
            Repeater {
                model: dlg.pages.length > 1 ? dlg.pages : []
                delegate: Chip {
                    required property var modelData
                    required property int index
                    checked: dlg.page === index
                    text: modelData.title
                    onClicked: dlg.page = index
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.ring }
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
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentInk
                font.family: Theme.mono // license texts are laid out for a fixed-width font
                font.pixelSize: Theme.body
                leftPadding: 24
                rightPadding: 24
                topPadding: 16
                bottomPadding: 16
                background: null
            }
        }
    }
}
