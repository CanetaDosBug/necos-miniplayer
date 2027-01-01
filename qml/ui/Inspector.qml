import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema
import "Layout.js" as Sizing

// Right panel: properties of the selected element (or of the player, when nothing is selected),
// one "label | control" row per setting.
Rectangle {
    id: insp
    property var editor
    readonly property int labelWidth: 112
    color: Theme.panel
    Rectangle { width: 1; height: parent.height; color: Theme.ring }

    // A row of the panel for controls that aren't a Schema field: the label, then the control.
    component LabeledRow: RowLayout {
        id: lrow
        property string label
        default property alias content: lrowBody.data
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.minimumWidth: insp.labelWidth
            Layout.maximumWidth: insp.labelWidth
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 8
            text: lrow.label
            color: Theme.dim
            wrapMode: Text.Wrap
        }
        RowLayout { id: lrowBody; Layout.fillWidth: true; spacing: 6 }
    }

    readonly property var el: editor.selEl
    // By its name: for Qt 6.8 the same catalog entry handed over again is a new one, and every edit
    // would build the rows below again, the slider being dragged among them.
    readonly property string typeName: el ? el.type : ""
    readonly property var type: Schema.types[typeName] || null
    // Values with defaults filled in, to decide which fields to show.
    readonly property var propsFull: { editor.rev; return el && type ? Schema.withDefaults(type.fields, el.props || {}) : ({}); }
    readonly property var animFull: { editor.rev; return el ? Schema.withDefaults(Schema.animFields, el.anim || {}) : ({}); }
    readonly property var fxFull: { editor.rev; return el ? Schema.withDefaults(Schema.fxFields, el.fx || {}) : ({}); }
    readonly property var reactFull: { editor.rev; return el ? Schema.withDefaults(Schema.reactFields, el.react || {}) : ({}); }
    readonly property var followFull: { editor.rev; return el ? Schema.withDefaults(Schema.followFields, el.follow || {}) : ({}); }
    // What is stored in the player: handed over anew when something came in, not at every edit (the
    // lists of fonts and pictures are made from it).
    readonly property string assetNames: { editor.rev; return editor.skin ? Object.keys(editor.skin.assets).join("\n") : ""; }
    readonly property var assets: { assetNames; return editor.skin ? Object.assign({}, editor.skin.assets) : ({}); }
    readonly property var fieldGroups: {
        if (!type)
            return [];
        const seen = [];
        for (const f of type.fields)
            if (f.t !== "hidden" && seen.indexOf(Schema.groupOf(f)) < 0)
                seen.push(Schema.groupOf(f));
        return seen;
    }

    ScrollView {
        anchors.fill: parent
        anchors.leftMargin: 1
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: insp.width - 30
            x: 14
            spacing: 6

            Item { Layout.preferredHeight: 6 }

            // ---------------- nothing selected: the player itself ----------------
            ColumnLayout {
                visible: !insp.el && !!insp.editor.skin
                Layout.fillWidth: true
                spacing: 6

                Label { text: qsTr("Your player"); color: Theme.text; font.pixelSize: Theme.heading; font.weight: Font.DemiBold; Layout.topMargin: 6 }
                Label {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 6
                    wrapMode: Text.Wrap
                    color: Theme.dim
                    text: qsTr("Click an element on the stage or in the layer list to edit it.")
                }
                LabeledRow {
                    label: qsTr("Name")
                    ThemeTextField {
                        Layout.fillWidth: true
                        Accessible.name: qsTr("Name")
                        text: { insp.editor.rev; return insp.editor.skin ? insp.editor.skin.meta.name : ""; }
                        onTextEdited: insp.editor.setMeta("name", text)
                    }
                }
                LabeledRow {
                    label: qsTr("Author")
                    ThemeTextField {
                        Layout.fillWidth: true
                        Accessible.name: qsTr("Author")
                        placeholderText: qsTr("Your @, for whoever gets it")
                        text: { insp.editor.rev; return insp.editor.skin ? insp.editor.skin.meta.author || "" : ""; }
                        onTextEdited: insp.editor.setMeta("author", text)
                    }
                }
                LabeledRow {
                    label: qsTr("Description")
                    TextArea {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(72, implicitHeight) // never half a line
                        wrapMode: TextEdit.Wrap
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentInk
                        Accessible.name: qsTr("Description")
                        // Tab moves on, like in every other field (a TextArea would type it).
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        Keys.onTabPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
                        Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
                        background: Rectangle { radius: Theme.radius; color: Theme.field; border.width: parent.activeFocus ? 2 : 1; border.color: parent.activeFocus ? Theme.accent : Theme.ring }
                        text: { insp.editor.rev; return insp.editor.skin ? insp.editor.skin.meta.description || "" : ""; }
                        onTextChanged: if (activeFocus) insp.editor.setMeta("description", text)
                    }
                }
                LabeledRow {
                    label: qsTr("Canvas size")
                    ThemeSpinBox {
                        Layout.fillWidth: true
                        prefix: qsTr("W")
                        from: 40; to: 2000; editable: true
                        Accessible.name: qsTr("Canvas width")
                        value: { insp.editor.rev; return insp.editor.skin ? insp.editor.skin.canvas.width : 0; }
                        onValueModified: insp.editor.setCanvas(value, insp.editor.skin.canvas.height)
                    }
                    ThemeSpinBox {
                        Layout.fillWidth: true
                        prefix: qsTr("H")
                        from: 40; to: 2000; editable: true
                        Accessible.name: qsTr("Canvas height")
                        value: { insp.editor.rev; return insp.editor.skin ? insp.editor.skin.canvas.height : 0; }
                        onValueModified: insp.editor.setCanvas(insp.editor.skin.canvas.width, value)
                    }
                }
                Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: insp.labelWidth + 8
                    wrapMode: Text.Wrap
                    color: Theme.dim
                    font.pixelSize: Theme.small
                    text: qsTr("The whole canvas becomes the floating window. Leave some room at the edges for glows, waves and stickers that stick out.")
                }
                Label {
                    readonly property int count: Object.keys(insp.assets).length
                    visible: count > 0
                    Layout.fillWidth: true // without it, the one long line widens the whole panel
                    Layout.leftMargin: insp.labelWidth + 8
                    wrapMode: Text.Wrap
                    text: qsTr("%n image(s)/font(s) stored inside the player", "", count)
                    color: Theme.dim
                    font.pixelSize: Theme.small
                    font.features: { "tnum": 1 }
                }
                Item { Layout.preferredHeight: 6 }

                // ---- how the player behaves on screen ----
                InspectorSection {
                    id: onScreen
                    title: qsTr("On screen")
                    readonly property var win: { insp.editor.rev; return insp.editor.skin && insp.editor.skin.window ? insp.editor.skin.window : ({}); }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "chrome", l: QT_TR_NOOP("Window buttons (shrink, hide, menu)"), t: "enum", ctx: "Inspector", opts: [
                            ["doubleclick", QT_TR_NOOP("Show on double click (recommended)")],
                            ["hover", QT_TR_NOOP("Show on hover")],
                            ["never", QT_TR_NOOP("Never: this player has its own buttons")]],
                            hint: QT_TR_NOOP("Your own buttons can shrink, hide or open the menu too (Button → Action).") })
                        value: onScreen.win.chrome || "doubleclick"
                        onEdited: (v) => insp.editor.setWindow("chrome", v === "doubleclick" ? "" : v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "resize", l: QT_TR_NOOP("Resizing"), t: "enum", ctx: "Inspector", opts: [
                            ["fixed", QT_TR_NOOP("Fixed size")],
                            ["scale", QT_TR_NOOP("Zoom (everything grows together)")],
                            ["free", QT_TR_NOOP("Free (the layout adapts)")]],
                            hint: QT_TR_NOOP("Free: set each element's constraints in Position and size. People resize it with the corner grip or Ctrl + mouse wheel.") })
                        value: onScreen.win.resize || "fixed"
                        onEdited: (v) => insp.editor.setWindow("resize", v === "fixed" ? "" : v)
                    }
                    Repeater {
                        model: insp.editor.resizeMode === "fixed" ? []
                             : insp.editor.resizeMode === "free" ? [[qsTr("Width"), "minWidth", "maxWidth"], [qsTr("Height"), "minHeight", "maxHeight"]]
                             : [[qsTr("Width"), "minWidth", "maxWidth"]]
                        delegate: LabeledRow {
                            id: limits
                            required property var modelData
                            label: modelData[0]
                            readonly property var info: { insp.editor.rev; return Sizing.resizeInfo(insp.editor.skin); }
                            ThemeSpinBox {
                                Layout.fillWidth: true
                                prefix: qsTr("min")
                                from: 40; to: 4000; editable: true
                                Accessible.name: limits.modelData[0] + " " + qsTr("min")
                                value: limits.info[limits.modelData[1]]
                                onValueModified: insp.editor.setWindow(limits.modelData[1], value)
                            }
                            ThemeSpinBox {
                                Layout.fillWidth: true
                                prefix: qsTr("max")
                                from: 40; to: 4000; editable: true
                                Accessible.name: limits.modelData[0] + " " + qsTr("max")
                                value: limits.info[limits.modelData[2]]
                                onValueModified: insp.editor.setWindow(limits.modelData[2], value)
                            }
                        }
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "albumTint", l: QT_TR_NOOP("Tint with album colors"), t: "bool", ctx: "Inspector",
                                  hint: QT_TR_NOOP("Every color of the player turns toward the album art's, song after song. Grays stay gray.") })
                        value: !!onScreen.win.albumTint
                        onEdited: (v) => insp.editor.setWindow("albumTint", v ? true : "")
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: !!onScreen.win.albumTint
                        field: ({ k: "albumTintAmount", l: QT_TR_NOOP("How much"), t: "slider", min: 0, max: 1, step: 0.05, ctx: "Inspector" })
                        value: onScreen.win.albumTintAmount !== undefined ? onScreen.win.albumTintAmount : 1
                        onEdited: (v) => insp.editor.setWindow("albumTintAmount", v === 1 ? "" : v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "songChange", l: QT_TR_NOOP("When the song changes"), t: "enum", ctx: "Inspector", opts: [
                            ["ripple", QT_TR_NOOP("A ripple from the middle")], ["pulse", QT_TR_NOOP("A soft pulse")],
                            ["pop", QT_TR_NOOP("A pop")], ["bounce", QT_TR_NOOP("A bounce")], ["jelly", QT_TR_NOOP("A jelly wobble")],
                            ["shake", QT_TR_NOOP("A shake")], ["spin", QT_TR_NOOP("A little twist")], ["shine", QT_TR_NOOP("A glassy shine sweeps across")],
                            ["flash", QT_TR_NOOP("A flash of color")], ["colorwave", QT_TR_NOOP("A wave of color")], ["wave", QT_TR_NOOP("A wavy wobble")],
                            ["zoomblur", QT_TR_NOOP("A zoom blur")], ["split", QT_TR_NOOP("Colors split apart")], ["glitch", QT_TR_NOOP("A glitch")], ["flicker", QT_TR_NOOP("A neon flicker")],
                            ["pixelate", QT_TR_NOOP("Big pixels")], ["sparkles", QT_TR_NOOP("A burst of sparkles")], ["hearts", QT_TR_NOOP("A burst of hearts")],
                            ["stars", QT_TR_NOOP("A burst of stars")], ["notes", QT_TR_NOOP("A burst of music notes")], ["none", QT_TR_NOOP("Nothing")]] })
                        value: onScreen.win.songChange || "ripple"
                        onEdited: (v) => insp.editor.setWindow("songChange", v === "ripple" ? "" : v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: (onScreen.win.songChange || "ripple") !== "none"
                        field: ({ k: "songChangeStrength", l: QT_TR_NOOP("How strong"), t: "slider", min: 0.2, max: 2, step: 0.05, ctx: "Inspector" })
                        value: onScreen.win.songChangeStrength !== undefined ? onScreen.win.songChangeStrength : 1
                        onEdited: (v) => insp.editor.setWindow("songChangeStrength", v === 1 ? "" : v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: (onScreen.win.songChange || "ripple") !== "none"
                        field: ({ k: "songChangeTime", l: QT_TR_NOOP("How long (ms, 0 = its own)"), t: "num", min: 0, max: 4000, ctx: "Inspector" })
                        value: onScreen.win.songChangeTime || 0
                        onEdited: (v) => insp.editor.setWindow("songChangeTime", v > 0 ? v : "")
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: (onScreen.win.songChange || "ripple") !== "none"
                        field: ({ k: "songChangeColor", l: QT_TR_NOOP("Effect color (empty = from the album art)"), t: "color", optional: true, ctx: "Inspector" })
                        value: onScreen.win.songChangeColor || ""
                        editor: insp.editor
                        onEdited: (v) => insp.editor.setWindow("songChangeColor", v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "clickEffect", l: QT_TR_NOOP("When a button is pressed"), t: "enum", ctx: "Inspector", opts: [
                            ["ripple", QT_TR_NOOP("A ripple across the player")], ["ring", QT_TR_NOOP("A ring")], ["glow", QT_TR_NOOP("A glow")],
                            ["shine", QT_TR_NOOP("A glassy shine")], ["sparkles", QT_TR_NOOP("Sparkles")], ["hearts", QT_TR_NOOP("Hearts")],
                            ["stars", QT_TR_NOOP("Stars")], ["notes", QT_TR_NOOP("Music notes")], ["none", QT_TR_NOOP("Nothing")]] })
                        value: onScreen.win.clickEffect || (onScreen.win.clickRipple === false ? "none" : "ripple")
                        onEdited: (v) => { insp.editor.setWindow("clickRipple", ""); insp.editor.setWindow("clickEffect", v === "ripple" ? "" : v); }
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: (onScreen.win.clickEffect || "ripple") !== "none" && onScreen.win.clickRipple !== false
                        field: ({ k: "clickSize", l: QT_TR_NOOP("Size"), t: "slider", min: 0.4, max: 2.5, step: 0.05, ctx: "Inspector" })
                        value: onScreen.win.clickSize !== undefined ? onScreen.win.clickSize : 1
                        onEdited: (v) => insp.editor.setWindow("clickSize", v === 1 ? "" : v)
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: (onScreen.win.clickEffect || "ripple") !== "none" && onScreen.win.clickRipple !== false
                        field: ({ k: "clickColor", l: QT_TR_NOOP("Effect color (empty = the button's)"), t: "color", optional: true, ctx: "Inspector" })
                        value: onScreen.win.clickColor || ""
                        editor: insp.editor
                        onEdited: (v) => insp.editor.setWindow("clickColor", v)
                    }
                }
            }

            // ---------------- selected element ----------------
            ColumnLayout {
                visible: !!insp.el
                Layout.fillWidth: true
                spacing: 4

                Label {
                    Layout.topMargin: Theme.unit
                    text: insp.type ? qsTranslate("Schema", insp.type.label) : ""
                    color: Theme.text
                    font.pixelSize: Theme.heading
                    font.weight: Font.DemiBold
                    Accessible.description: insp.type ? qsTranslate("Schema", insp.type.description) : ""
                }
                LabeledRow {
                    Layout.topMargin: 6
                    Layout.bottomMargin: 6
                    label: qsTr("Layer name")
                    ThemeTextField {
                        objectName: "layerNameField"
                        Layout.fillWidth: true
                        Accessible.name: qsTr("Layer name")
                        text: insp.el ? insp.el.name || "" : ""
                        onTextEdited: insp.editor.mutate(e => e.name = text, "name")
                    }
                }

                InspectorSection {
                    title: qsTr("Position and size")
                    LabeledRow {
                        label: qsTr("Position")
                        Repeater {
                            model: [["x", "X"], ["y", "Y"]]
                            delegate: ThemeSpinBox {
                                required property var modelData
                                Layout.fillWidth: true
                                prefix: modelData[1]
                                from: -4000; to: 4000; editable: true
                                Accessible.name: modelData[1]
                                value: insp.el ? insp.el[modelData[0]] : 0
                                onValueModified: { const k = modelData[0], v = value; insp.editor.mutate(e => e[k] = v, k); }
                            }
                        }
                    }
                    LabeledRow {
                        label: qsTr("Size")
                        Repeater {
                            model: [["w", qsTr("W"), qsTr("Width")], ["h", qsTr("H"), qsTr("Height")]] // (the first letters)
                            delegate: ThemeSpinBox {
                                required property var modelData
                                Layout.fillWidth: true
                                prefix: modelData[1]
                                from: 1; to: 4000; editable: true
                                Accessible.name: modelData[2]
                                value: insp.el ? insp.el[modelData[0]] : 0
                                onValueModified: { const k = modelData[0], v = value; insp.editor.mutate(e => e[k] = v, k); }
                            }
                        }
                    }
                    RowLayout { // align on the canvas: a toolbar row
                        Layout.fillWidth: true
                        spacing: 0
                        Label { text: qsTr("Align"); color: Theme.dim }
                        Item { Layout.fillWidth: true }
                        IconButton { size: 28; iconName: "alignLeft"; tip: qsTr("Align left"); onClicked: insp.editor.align("left") }
                        IconButton { size: 28; iconName: "alignHCenter"; tip: qsTr("Center horizontally"); onClicked: insp.editor.align("hcenter") }
                        IconButton { size: 28; iconName: "alignRight"; tip: qsTr("Align right"); onClicked: insp.editor.align("right") }
                        IconButton { size: 28; iconName: "alignTop"; tip: qsTr("Align top"); onClicked: insp.editor.align("top") }
                        IconButton { size: 28; iconName: "alignVCenter"; tip: qsTr("Center vertically"); onClicked: insp.editor.align("vcenter") }
                        IconButton { size: 28; iconName: "alignBottom"; tip: qsTr("Align bottom"); onClicked: insp.editor.align("bottom") }
                    }
                    // Constraints (free resizing): where this element goes when the player is resized.
                    Label {
                        visible: insp.editor.resizeMode === "free"
                        Layout.topMargin: 6
                        text: qsTr("When the player is resized")
                        color: Theme.text
                        font.weight: Font.DemiBold
                    }
                    LabeledRow {
                        visible: insp.editor.resizeMode === "free"
                        label: qsTr("Horizontally")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            readonly property var modes: ["left", "right", "center", "stretch", "scale"]
                            model: [qsTr("Stay on the left"), qsTr("Follow the right edge"), qsTr("Stay centered"), qsTr("Stretch with it"), qsTr("Scale with it")]
                            currentIndex: Math.max(0, modes.indexOf(insp.el && insp.el.pin ? insp.el.pin.h || "left" : "left"))
                            onActivated: (i) => { const m = modes[i]; insp.editor.mutate(e => e.pin = Object.assign({}, e.pin || {}, { h: m }), "pin.h"); }
                        }
                    }
                    LabeledRow {
                        visible: insp.editor.resizeMode === "free"
                        label: qsTr("Vertically")
                        ThemeComboBox {
                            Layout.fillWidth: true
                            readonly property var modes: ["top", "bottom", "center", "stretch", "scale"]
                            model: [qsTr("Stay at the top"), qsTr("Follow the bottom edge"), qsTr("Stay centered"), qsTr("Stretch with it"), qsTr("Scale with it")]
                            currentIndex: Math.max(0, modes.indexOf(insp.el && insp.el.pin ? insp.el.pin.v || "top" : "top"))
                            onActivated: (i) => { const m = modes[i]; insp.editor.mutate(e => e.pin = Object.assign({}, e.pin || {}, { v: m }), "pin.v"); }
                        }
                    }
                    LabeledRow {
                        visible: insp.editor.resizeMode === "free"
                        label: qsTr("Hide when smaller than")
                        ThemeSpinBox {
                            Layout.fillWidth: true
                            prefix: qsTr("W")
                            from: 0; to: 4000; editable: true
                            Accessible.name: qsTr("Hide when narrower than")
                            value: insp.el ? insp.el.hideBelowW || 0 : 0
                            onValueModified: { const v = value; insp.editor.mutate(e => e.hideBelowW = v, "hideBelowW"); }
                        }
                        ThemeSpinBox {
                            Layout.fillWidth: true
                            prefix: qsTr("H")
                            from: 0; to: 4000; editable: true
                            Accessible.name: qsTr("Hide when shorter than")
                            value: insp.el ? insp.el.hideBelowH || 0 : 0
                            onValueModified: { const v = value; insp.editor.mutate(e => e.hideBelowH = v, "hideBelowH"); }
                        }
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "rotation", l: QT_TR_NOOP("Rotation (degrees)"), t: "num", min: -360, max: 360, ctx: "Inspector" })
                        value: insp.el ? insp.el.rotation || 0 : 0
                        onEdited: (v) => insp.editor.mutate(e => e.rotation = v, "rotation")
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "opacity", l: QT_TR_NOOP("Opacity"), t: "slider", min: 0, max: 1, step: 0.05, ctx: "Inspector" })
                        value: insp.el ? (insp.el.opacity === undefined ? 1 : insp.el.opacity) : 1
                        onEdited: (v) => insp.editor.mutate(e => e.opacity = v, "opacity")
                    }
                }

                // One section per group of the element's catalog (Shape, Fill, Border, Typography…),
                // like a regular graphic editor. Sections with nothing to show disappear.
                Repeater {
                    model: insp.type ? insp.fieldGroups : []
                    delegate: InspectorSection {
                        id: groupSection
                        required property string modelData
                        readonly property var groupFields: insp.type.fields.filter(f => Schema.groupOf(f) === modelData && f.t !== "hidden")
                        readonly property bool anyVisible: { insp.editor.rev; return groupFields.some(f => !f.when || !!f.when(insp.propsFull)); }
                        visible: anyVisible
                        title: qsTranslate("Schema", Schema.groups[modelData] || modelData)
                        Repeater {
                            model: groupSection.groupFields
                            delegate: FieldRow {
                                required property var modelData
                                Layout.fillWidth: true
                                visible: !modelData.when || !!modelData.when(insp.propsFull)
                                field: modelData
                                assets: insp.assets
                                editor: insp.editor
                                props: insp.propsFull
                                value: insp.propsFull[modelData.k]
                                onEdited: (v) => { const k = modelData.k; insp.editor.mutate(e => e.props[k] = v, "p." + k); }
                                onEditedProp: (k, v) => insp.editor.mutate(e => e.props[k] = v, "p." + k)
                                onPickFile: (f) => insp.editor.pickFile(f)
                            }
                        }
                    }
                }

                InspectorSection {
                    title: qsTr("Animation")
                    open: false
                    badge: insp.animFull.type && insp.animFull.type !== "none" ? qsTr("On") : ""
                    Repeater {
                        model: Schema.animFields
                        delegate: FieldRow {
                            required property var modelData
                            Layout.fillWidth: true
                            visible: !modelData.when || !!modelData.when(insp.animFull)
                            field: modelData
                            editor: insp.editor
                            value: insp.animFull[modelData.k]
                            onEdited: (v) => { const k = modelData.k; insp.editor.mutate(e => { e.anim = e.anim || {}; e.anim[k] = v; }, "anim." + k); }
                        }
                    }
                }

                InspectorSection {
                    title: qsTr("React to sound")
                    open: false
                    badge: insp.reactFull.source && insp.reactFull.source !== "none" ? qsTr("On") : ""
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Theme.dim
                        font.pixelSize: Theme.small
                        text: qsTr("Makes any element dance to the music: grow on the bass, flash on the treble, jump on the beats…")
                    }
                    Repeater {
                        model: Schema.reactFields
                        delegate: FieldRow {
                            required property var modelData
                            Layout.fillWidth: true
                            visible: !modelData.when || !!modelData.when(insp.reactFull)
                            field: modelData
                            value: insp.reactFull[modelData.k]
                            onEdited: (v) => { const k = modelData.k; insp.editor.mutate(e => { e.react = e.react || {}; e.react[k] = v; }, "react." + k); }
                        }
                    }
                }

                InspectorSection {
                    title: qsTr("Follows the song")
                    open: false
                    badge: insp.followFull.source && insp.followFull.source !== "none" ? qsTr("On") : ""
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Theme.dim
                        font.pixelSize: Theme.small
                        text: qsTr("Moves, turns, grows or fades the element little by little as the song goes on: a tape that winds, the hand of a dial. The values say where it ends up.")
                    }
                    Repeater {
                        model: Schema.followFields
                        delegate: FieldRow {
                            required property var modelData
                            Layout.fillWidth: true
                            visible: !modelData.when || !!modelData.when(insp.followFull)
                            field: modelData
                            value: insp.followFull[modelData.k]
                            onEdited: (v) => { const k = modelData.k; insp.editor.mutate(e => { e.follow = e.follow || {}; e.follow[k] = v; }, "follow." + k); }
                        }
                    }
                }

                InspectorSection {
                    title: qsTr("Visibility and clicks")
                    open: false
                    badge: insp.el && ((insp.el.show && insp.el.show !== "always") || (insp.el.click && insp.el.click !== "none")) ? qsTr("On") : ""
                    FieldRow {
                        Layout.fillWidth: true
                        field: ({ k: "show", l: QT_TR_NOOP("Shows up"), t: "enum", opts: Schema.showOptions, ctx: "Inspector" })
                        value: insp.el ? insp.el.show || "always" : "always"
                        onEdited: (v) => insp.editor.mutate(e => e.show = v, "show")
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        visible: insp.el && insp.el.type !== "button"
                        field: ({ k: "click", l: QT_TR_NOOP("On click"), t: "enum", opts: Schema.clickOptions, ctx: "Inspector",
                                  hint: QT_TR_NOOP("E.g. clicking the cover pauses the music") })
                        value: insp.el ? insp.el.click || "none" : "none"
                        onEdited: (v) => insp.editor.mutate(e => e.click = v, "click")
                    }
                }

                InspectorSection {
                    title: qsTr("Glow and shadow")
                    open: false
                    badge: insp.fxFull.glow > 0 || insp.fxFull.shadowY > 0 ? qsTr("On") : ""
                    Repeater {
                        model: Schema.fxFields
                        delegate: FieldRow {
                            required property var modelData
                            Layout.fillWidth: true
                            visible: !modelData.when || !!modelData.when(insp.fxFull)
                            field: modelData
                            value: insp.fxFull[modelData.k]
                            onEdited: (v) => { const k = modelData.k; insp.editor.mutate(e => { e.fx = e.fx || {}; e.fx[k] = v; }, "fx." + k); }
                        }
                    }
                }
                Item { Layout.preferredHeight: 30 }
            }
        }
    }
}
