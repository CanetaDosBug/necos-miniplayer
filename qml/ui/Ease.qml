import QtQuick

// The app's one curve (a strong ease-out), at the "enter" length unless told otherwise.
NumberAnimation {
    duration: Theme.enter
    easing.type: Easing.Bezier
    easing.bezierCurve: Theme.curve
}
