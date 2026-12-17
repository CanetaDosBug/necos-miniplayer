import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The top of a dialog: its title (20/600) and a close button, nothing else.
RowLayout {
    id: bar
    property string text
    property var dialog
    default property alias extra: extraRow.data
    spacing: 8
    Label {
        Layout.fillWidth: true
        text: bar.text
        color: Theme.text
        font.pixelSize: Theme.heading
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }
    RowLayout { id: extraRow; spacing: 4 }
    IconButton { iconName: "close"; tip: qsTr("Close (Esc)"); onClicked: bar.dialog.close() }
}
