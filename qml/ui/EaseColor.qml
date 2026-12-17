import QtQuick

// Hover and state colours: quick, on the app's curve.
ColorAnimation {
    duration: Theme.hoverTime
    easing.type: Easing.Bezier
    easing.bezierCurve: Theme.curve
}
