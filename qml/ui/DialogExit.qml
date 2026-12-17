import QtQuick

Transition {
    NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.exit; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
}
