import QtQuick
import QtQuick.Controls

Rectangle {
    id: toast
    property bool error: false
    function show(msg, isError) {
        label.text = msg;
        error = !!isError;
        opacity = 1;
        hideTimer.restart();
    }
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 40
    width: Math.min(parent.width - 40, label.implicitWidth + 40)
    height: 42
    radius: 21
    color: error ? "#3a1f2a" : "#2a2438"
    border.color: error ? Theme.danger : Theme.accent2
    opacity: 0
    visible: opacity > 0
    z: 1000
    Behavior on opacity { NumberAnimation { duration: 200 } }
    Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, toast.parent ? toast.parent.width - 80 : implicitWidth)
        elide: Text.ElideRight
        color: Theme.text
        font.pixelSize: 13
    }
    Timer { id: hideTimer; interval: 3200; onTriggered: toast.opacity = 0 }
}
