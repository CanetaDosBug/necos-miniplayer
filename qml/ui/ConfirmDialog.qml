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
    padding: 22
    width: 440
    background: Rectangle { radius: Theme.radius; color: Theme.panel; border.color: Theme.borderStrong }
    Overlay.modal: Rectangle { color: "#a60a0810" }
    header: null
    contentItem: ColumnLayout {
        spacing: 18
        Label {
            Layout.fillWidth: true
            text: dlg.message
            wrapMode: Text.Wrap
            color: Theme.text
            font.pixelSize: 14
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 8
            PillButton { text: qsTr("Cancel"); onClicked: dlg.close() }
            PillButton {
                visible: dlg.noText !== ""
                text: dlg.noText
                onClicked: { dlg.close(); if (dlg.onNo) dlg.onNo(); }
            }
            PillButton {
                text: dlg.yesText
                primary: !dlg.danger
                danger: dlg.danger
                onClicked: { dlg.close(); if (dlg.onYes) dlg.onYes(); }
            }
        }
    }
}
