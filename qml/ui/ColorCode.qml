import QtQuick

// A color's code as on the web: #RRGGBB, or #RRGGBBAA when it is see-through. Players store
// #AARRGGBB; the automatic colors ("auto:main") are typed and shown as they are.
ThemeTextField {
    id: box
    property string value: ""
    property bool optional: false
    signal edited(string value)
    signal done // Enter or Esc

    function shown(v) {
        const m = /^#([0-9a-fA-F]{2})([0-9a-fA-F]{6})$/.exec(v);
        return m ? "#" + m[2] + (m[1].toLowerCase() === "ff" ? "" : m[1]) : v;
    }
    function stored(t) {
        const m = /^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})$/.exec(t);
        return m ? "#" + m[2] + m[1] : t;
    }

    text: shown(value)
    placeholderText: optional ? qsTr("none") : "#RRGGBB"
    tabular: true
    Accessible.name: qsTr("Color code")
    validator: RegularExpressionValidator {
        regularExpression: /^(#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})|auto:(main|second|dark|light|text)(\/\d{1,3})?)?$/
    }
    onEditingFinished: if (acceptableInput && stored(text) !== value && text !== shown(value) && (text !== "" || optional)) edited(stored(text))
    // Half a code, and away: the box says the color there is again.
    onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => shown(value))
    onAccepted: done()
    Keys.onEscapePressed: done()
}
