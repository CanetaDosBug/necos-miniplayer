import QtQuick

// A raised surface (elevation 2): panel colour, a 1 px white/8 % ring and the soft shadow.
// Used as the background of dialogs, popups, menus and toasts.
Rectangle {
    id: surface
    property bool shadow: true
    radius: Theme.radiusDialog
    color: Theme.panel
    border.width: 1
    border.color: Theme.ring
    Elevation {
        visible: surface.shadow
        anchors.fill: parent
        z: -1
        radius: surface.radius
    }
}
