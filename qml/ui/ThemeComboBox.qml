import QtQuick
import QtQuick.Controls

// The app's drop-down: a rounded field with a chevron, and a list that opens right under it.
// Works with any model ComboBox accepts (strings, numbers, objects with textRole).
ComboBox {
    id: control
    hoverEnabled: true
    font.pixelSize: 13
    leftPadding: 12
    rightPadding: 32
    implicitHeight: 32

    background: Rectangle {
        implicitWidth: 140
        implicitHeight: 32
        radius: Theme.radiusSmall
        color: control.down || control.popup.visible ? Theme.panel3 : control.hovered ? Theme.hover : Theme.panel2
        border.width: 1
        border.color: control.visualFocus || control.popup.visible ? Theme.accent2 : Theme.border
        opacity: control.enabled ? 1 : 0.5
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    contentItem: Text {
        text: control.displayText
        font: control.font
        color: control.enabled ? Theme.text : Theme.faint
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Icon {
        x: control.width - width - 10
        y: (control.height - height) / 2
        width: 16
        height: 16
        name: "chevron"
        color: control.enabled ? Theme.dim : Theme.faint
        rotation: control.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    delegate: ItemDelegate {
        id: option
        required property int index
        width: ListView.view ? ListView.view.width : control.width
        height: 30
        hoverEnabled: true
        highlighted: control.highlightedIndex === index
        leftPadding: 10
        rightPadding: 10
        contentItem: Text {
            text: control.textAt(option.index)
            font.pixelSize: control.font.pixelSize
            font.weight: control.currentIndex === option.index ? Font.DemiBold : Font.Normal
            color: control.currentIndex === option.index ? Theme.accent : Theme.text
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 7
            color: option.highlighted || option.hovered ? Theme.hover : "transparent"
        }
    }

    popup: Popup {
        y: control.height + 4
        width: Math.max(control.width, 160)
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 320)
        padding: 4
        transformOrigin: Item.Top

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110 }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 140; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 90 }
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

        background: Rectangle {
            radius: Theme.radiusSmall + 2
            color: Theme.panel2
            border.color: Theme.borderStrong
        }
    }
}
