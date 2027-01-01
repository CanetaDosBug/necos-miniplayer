import QtQuick

// A color as a small square; see-through ones show a checkerboard behind.
Item {
    id: swatch
    property color color: "white"
    property alias line: outline.border
    Checker {
        anchors.fill: parent
        visible: swatch.color.a < 1
        radius: Theme.radius
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: swatch.color
    }
    Rectangle { // (over the color: a see-through line beside it would show what is behind both)
        id: outline
        anchors.fill: parent
        radius: Theme.radius
        color: "transparent"
    }
}
