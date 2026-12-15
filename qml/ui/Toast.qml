import QtQuick
import QtQuick.Controls

Rectangle {
    id: toast
    property bool error: false
    // A button next to the message (optional): its text, and what it does.
    property string actionText: ""
    property var action: null
    function show(msg, isError, actionText, action) {
        label.text = msg;
        error = !!isError;
        toast.actionText = actionText || "";
        toast.action = action || null;
        opacity = 1;
        hideTimer.interval = toast.action ? 7000 : 3200; // time to read it and reach the button
        hideTimer.restart();
    }
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 40
    width: Math.min(parent.width - 40, content.implicitWidth + (actionButton.visible ? 28 : 40))
    height: 42
    radius: 21
    color: error ? "#3a1f2a" : "#2a2438"
    border.color: error ? Theme.danger : Theme.accent2
    opacity: 0
    visible: opacity > 0
    z: 1000
    Behavior on opacity { NumberAnimation { duration: 200 } }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: 12
        Label {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, toast.parent ? toast.parent.width - 80 - (actionButton.visible ? actionButton.width + 12 : 0) : implicitWidth)
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: 13
        }
        PillButton {
            id: actionButton
            anchors.verticalCenter: parent.verticalCenter
            visible: toast.actionText !== "" && !!toast.action
            compact: true
            primary: true
            text: toast.actionText
            onClicked: {
                const run = toast.action;
                toast.opacity = 0;
                if (run)
                    run();
            }
        }
    }
    HoverHandler { id: hover } // stays while the mouse is over it
    Timer { id: hideTimer; interval: 3200; onTriggered: if (hover.hovered) restart(); else toast.opacity = 0 }
}
