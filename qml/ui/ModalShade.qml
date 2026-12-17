import QtQuick

// What covers the window behind a dialog: graphite, not a coloured tint.
Rectangle {
    color: "#b3121314"
    Behavior on opacity { Ease { duration: Theme.enter } }
}
