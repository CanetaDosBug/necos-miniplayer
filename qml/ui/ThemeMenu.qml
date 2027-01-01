import QtQuick
import QtQuick.Controls

// The app's context menu: a raised surface that grows from where it opened, rows of 32 px.
// Use ThemeMenuItem and ThemeMenuSeparator inside.
Menu {
    id: menu
    padding: 4
    margins: 8 // off the edges of the window
    implicitWidth: Math.max(200, contentItem.implicitWidth + leftPadding + rightPadding)
    transformOrigin: Item.TopLeft
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
        NumberAnimation { property: "scale"; from: Theme.enterScale; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.exit; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
    }
    background: Surface {
        implicitWidth: 200
        radius: Theme.radiusDialog
    }
}
