import QtQuick

// Dialogs come in from the middle of the window: a fade and a slight grow (just the fade when
// motion is reduced).
Transition {
    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
    NumberAnimation { property: "scale"; from: Theme.enterScale; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
}
