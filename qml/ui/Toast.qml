import QtQuick
import QtQuick.Controls

// A short message at the bottom of the window, in Neco's voice. It rises a few pixels as it comes
// in, fades out on its own (later while the mouse is over it) and can carry one button.
Item {
    id: toast
    property bool error: false
    // A button next to the message (optional): its text, and what it does.
    property string actionText: ""
    property var action: null
    property bool shown: false
    function show(msg, isError, actionText, action) {
        label.text = msg;
        error = !!isError;
        toast.actionText = actionText || "";
        toast.action = action || null;
        shown = true;
        hideTimer.interval = toast.action ? 7000 : 3600; // time to read it and reach the button
        hideTimer.restart();
    }
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 32
    width: Math.min(parent.width - 48, content.implicitWidth + 36)
    height: Math.max(48, label.implicitHeight + Theme.margin)
    z: 1000
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { Ease { duration: toast.shown ? Theme.enter : Theme.exit } }
    transform: Translate {
        y: toast.shown || Theme.reduceMotion ? 0 : 8
        Behavior on y { Ease { duration: toast.shown ? Theme.enter : Theme.exit } }
    }
    Accessible.role: Accessible.AlertMessage
    Accessible.name: label.text

    Surface {
        anchors.fill: parent
        border.color: toast.error ? Theme.danger : Theme.ringStrong
    }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: 14
        Label {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, toast.parent ? toast.parent.width - 110 - (actionButton.visible ? actionButton.width + 14 : 0) : implicitWidth)
            wrapMode: Text.Wrap
            textFormat: Text.PlainText // (it may name a player or a song)
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: Theme.body
        }
        ThemeButton {
            id: actionButton
            anchors.verticalCenter: parent.verticalCenter
            visible: toast.actionText !== "" && !!toast.action
            compact: true
            primary: true
            text: toast.actionText
            onClicked: {
                const run = toast.action;
                toast.shown = false;
                if (run)
                    run();
            }
        }
    }
    HoverHandler { id: hover } // stays while the mouse is over it
    Timer { id: hideTimer; interval: 3600; onTriggered: if (hover.hovered || actionButton.activeFocus) restart(); else toast.shown = false }
}
