import QtQuick
import QtQuick.Controls

MenuSeparator {
    implicitHeight: visible ? 9 : 0
    topPadding: 4
    bottomPadding: 4
    contentItem: Rectangle {
        implicitHeight: 1
        color: Theme.ring
    }
}
