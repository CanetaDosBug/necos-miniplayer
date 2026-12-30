import QtQuick

// A single offset edge keeps menus distinct over busy player artwork.
Rectangle {
    y: Theme.unit
    width: parent.width
    height: parent.height
    radius: Theme.radiusDialog
    color: "#48000000"
    z: -1
}
