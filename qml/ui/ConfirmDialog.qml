import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Generic question: ask(text, {yes, no, danger}, onYes, onNo)
Dialog {
    id: dlg
    property string message
    property string yesText: qsTr("Yes")
    property string noText: ""
    property bool danger: false
    property var onYes: null
    property var onNo: null

    function ask(msg, opts, yes, no) {
        message = msg;
        yesText = opts && opts.yes ? opts.yes : qsTr("Yes");
        noText = opts && opts.no ? opts.no : "";
        danger = !!(opts && opts.danger);
        onYes = yes || null;
        onNo = no || null;
        open();
    }

    parent: Overlay.overlay
    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: Math.round(((parent ? parent.height : 0) - height) / 2)
    modal: true
    padding: 24
    width: 440
    background: Surface {}
    Overlay.modal: ModalShade {}
    header: null
    enter: DialogEnter {}
    exit: DialogExit {}
    // Enter is the answer most people want; where something would be lost, it is Cancel.
    onOpened: (danger ? cancelButton : yesButton).forceActiveFocus()
    contentItem: ColumnLayout {
        spacing: 20
        Label {
            Layout.fillWidth: true
            text: dlg.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.text
            font.pixelSize: Theme.title
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 8
            ThemeButton { id: cancelButton; quiet: true; text: qsTr("Cancel"); onClicked: dlg.close() }
            ThemeButton {
                visible: dlg.noText !== ""
                text: dlg.noText
                onClicked: { dlg.close(); if (dlg.onNo) dlg.onNo(); }
            }
            ThemeButton {
                id: yesButton
                text: dlg.yesText
                primary: !dlg.danger
                danger: dlg.danger
                onClicked: { dlg.close(); if (dlg.onYes) dlg.onYes(); }
            }
        }
    }
}
