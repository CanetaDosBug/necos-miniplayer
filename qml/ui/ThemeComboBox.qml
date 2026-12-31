import QtQuick
import QtQuick.Controls

// The app's drop-down: a quiet box with a chevron, and a raised list that opens right under it
// (growing from the box). Works with any model ComboBox accepts (strings, numbers, objects with
// textRole).
ComboBox {
    id: control
    hoverEnabled: true
    font.family: Theme.font
    font.pixelSize: Theme.body
    leftPadding: 10
    rightPadding: 30
    implicitHeight: Math.max(32, implicitContentHeight + 10)

    // Space already opens it; Enter does too, like on every other control here. On release: the
    // control itself takes the release as "choose" once the list is open.
    Keys.onReleased: (e) => {
        e.accepted = !popup.visible && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter);
        if (e.accepted)
            popup.open();
    }

    background: Rectangle {
        implicitWidth: 140
        implicitHeight: 32
        color: control.hovered ? Theme.hover : Theme.field
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: control.activeFocus ? 2 : 1
            color: control.activeFocus ? Theme.accent : control.hovered ? Theme.dim : Theme.fieldLine
        }
    }

    contentItem: Text {
        text: control.displayText
        textFormat: Text.PlainText
        font: control.font
        color: control.enabled ? Theme.text : Theme.disabled
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    indicator: Icon {
        x: control.width - width - 9
        y: (control.height - height) / 2
        width: 16
        height: 16
        name: "chevron"
        color: control.enabled ? Theme.dim : Theme.disabled
    }

    delegate: ItemDelegate {
        id: option
        required property int index
        width: ListView.view ? ListView.view.width : control.width
        height: Math.max(32, implicitContentHeight + 12)
        hoverEnabled: true
        highlighted: control.highlightedIndex === index
        leftPadding: 10
        rightPadding: 10
        contentItem: Text {
            text: control.textAt(option.index)
            textFormat: Text.PlainText
            font.family: Theme.font
            font.pixelSize: control.font.pixelSize
            font.weight: control.currentIndex === option.index ? Font.DemiBold : Font.Normal
            color: control.currentIndex === option.index ? Theme.accent : Theme.text
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
        }
        background: Rectangle {
            radius: Theme.radius
            color: option.highlighted || option.hovered ? Theme.hover : "transparent"
        }
    }

    popup: Popup {
        y: control.height + 4
        width: Math.max(control.width, 232)
        margins: Theme.gap
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 336)
        padding: 4
        transformOrigin: Item.Top

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
            NumberAnimation { property: "scale"; from: Theme.enterScale; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.exit; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
        }

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        }

        background: Surface { radius: Theme.radiusDialog }
    }
}
