import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import "Schema.js" as Schema
import "Layout.js" as Sizing

// Editor: layers on the left, stage in the middle, properties on the right.
Item {
    id: page
    property var host
    property var toast
    property var confirm
    property bool active: true // false = another page is open, or the window can't be seen

    // ------------------------------------------------------------------ state
    property var skin: null
    property int rev: 0
    property int sel: -1
    property bool dirty: false
    property string saved: "" // the player as its file has it, or as it was before you touched it
    // The stage shows a lyrics element right now (the song's real lyrics, while music plays).
    readonly property bool showsLyrics: { rev; return active && Schema.usesLyrics(skin); }
    // …and something that dances to the sound, or shows the volume.
    readonly property bool showsAudio: { rev; return active && stageMoves && Schema.usesAudio(skin); }
    readonly property bool showsVolume: { rev; return active && Schema.usesVolume(skin); }
    readonly property var now: stageRenderer.now // the song on the stage
    property real zoom: 2
    property bool autoZoom: true // keeps fitting the window until the zoom is changed by hand
    // Where the canvas sits: centered, plus however far it was moved by hand (pixels on screen).
    property real panX: 0
    property real panY: 0
    property bool spacePan: false // Space held: dragging moves the canvas
    // "Try a song change": for a moment the stage plays the transitions and effects of a new song.
    // With real music playing it switches to the sample songs instead, so your song is never skipped.
    property bool tryingSong: false
    // The stage moves along with something: your music, the sample song, or a song change being
    // tried. With none, it is a still picture and costs nothing.
    readonly property bool stageMoves: Media.playing || Audio.simulate || tryingSong
    // The stage shows the player with the mouse away or over it: layers that swap places then
    // would otherwise be drawn on top of each other.
    property bool mouseOver: false
    readonly property bool mouseMatters: { rev; return !!skin && skin.elements.some(e => ["hover", "nothover", "pausedrest", "songchange"].includes(e.show)); }
    Binding {
        target: stageRenderer.now
        property: "demoPlaying"
        value: page.stageMoves
    }
    property bool tryingDemo: false
    function trySongChange() {
        tryingSong = true;
        if (stageRenderer.now.useDemo)
            stageRenderer.now.act("next");
        else
            tryingDemo = true;
        tryTimer.restart();
    }
    Timer {
        id: tryTimer
        interval: 2600
        onTriggered: { page.tryingSong = false; page.tryingDemo = false; }
    }
    // What the stage shows behind the player: the mat, a light desk, a checkerboard (to see what
    // is transparent) or a picture of yours. Remembered, with the picture.
    property alias stageBg: stageSettings.background
    Settings {
        id: stageSettings
        category: "editor"
        property string background: "mat"
        property string picture: ""
    }
    Component.onCompleted: if (["mat", "light", "checker", "picture"].indexOf(stageBg) < 0 || (stageBg === "picture" && !stageSettings.picture)) stageBg = "mat"
    FileDialog {
        id: pictureDialog
        title: qsTr("Choose a picture for behind the player")
        nameFilters: [qsTr("Images (*.png *.jpg *.jpeg *.webp *.bmp)"), qsTr("All files (*)")]
        onAccepted: {
            stageSettings.picture = selectedFile.toString();
            page.stageBg = "picture";
        }
    }
    property bool livePreview: false
    property var clipboard: null

    property var undoStack: []
    property var redoStack: []
    property int historyRev: 0
    property string lastTag: ""
    property real lastTime: 0
    readonly property bool canUndo: { historyRev; return undoStack.length > 0; }
    readonly property bool canRedo: { historyRev; return redoStack.length > 0; }

    readonly property var selEl: {
        rev;
        return skin && sel >= 0 && sel < skin.elements.length ? skin.elements[sel] : null;
    }

    // Live preview on the floating player.
    // (Off says null itself: a Binding that only ends leaves the last player there.)
    Binding { target: page.host || null; property: "previewSkin"; value: page.livePreview ? page.skin : null; when: !!page.host }
    Binding { target: page.host || null; property: "previewRev"; value: page.rev; when: !!page.host && page.livePreview }

    // ------------------------------------------------------------- history
    function snapshot() {
        // (assets stay out: they can be megabytes, and the editor never drops one, see fileCopy())
        return JSON.stringify({ meta: skin.meta, canvas: skin.canvas, window: skin.window || {}, elements: skin.elements });
    }
    // Groups consecutive changes to the same field (e.g. dragging a slider) into a single undo step.
    function remember(tag, separate = false) {
        const now = Date.now();
        if (separate || tag !== lastTag || now < lastTime || now - lastTime > 900) {
            undoStack.push(snapshot());
            if (undoStack.length > 100) undoStack.shift();
            redoStack = [];
            historyRev++;
        }
        lastTag = tag;
        lastTime = now;
    }
    function restore(json) {
        const s = JSON.parse(json);
        skin.meta = s.meta;
        skin.canvas = s.canvas;
        skin.window = s.window || {};
        skin.elements = s.elements;
        if (sel >= skin.elements.length) sel = skin.elements.length - 1;
        lastTag = "";
        rev++;
        dirty = json !== saved;
    }
    function undo() { if (undoStack.length) { redoStack.push(snapshot()); restore(undoStack.pop()); historyRev++; } }
    function redo() { if (redoStack.length) { undoStack.push(snapshot()); restore(redoStack.pop()); historyRev++; } }
    function touch() { rev++; dirty = snapshot() !== saved; }
    function resetHistory() { undoStack = []; redoStack = []; lastTag = ""; historyRev++; }

    // --------------------------------------------------------------- editing
    function mutate(fn, tag, index) {
        const i = index === undefined ? sel : index;
        if (!skin || i < 0 || i >= skin.elements.length) return;
        remember(tag + "@" + i);
        const copy = JSON.parse(JSON.stringify(skin.elements[i]));
        copy.props = copy.props || {};
        fn(copy);
        skin.elements[i] = copy;
        touch();
    }
    function setMeta(key, value) {
        remember("meta." + key);
        skin.meta = Object.assign({}, skin.meta, { [key]: value });
        touch();
    }
    function setCanvas(w, h) {
        remember("canvas");
        skin.canvas = { width: Math.max(40, Math.min(2000, w)), height: Math.max(40, Math.min(2000, h)) };
        touch();
    }
    // Player-level behavior (window buttons, resizing, effects): skin.window.
    function setWindow(key, value) {
        remember("window." + key);
        const w = Object.assign({}, skin.window || {});
        if (value === undefined || value === null || value === "")
            delete w[key];
        else
            w[key] = value;
        skin.window = w;
        touch();
    }
    readonly property string resizeMode: { rev; return skin && skin.window && skin.window.resize ? skin.window.resize : "fixed"; }
    // Try a size (free resizing): the stage shows the player laid out at that size.
    property real previewW: 0
    property real previewH: 0
    readonly property bool previewing: { rev; return resizeMode === "free" && previewW > 0
                                                     && (previewW !== skin.canvas.width || previewH !== skin.canvas.height); }
    onResizeModeChanged: { previewW = 0; previewH = 0; }
    function addElement(type, init) {
        if (!skin) return -1;
        remember("add", true);
        const el = Schema.create(type, skin.canvas, qsTranslate("Schema", Schema.types[type].label));
        if (init) init(el);
        skin.elements.push(el);
        sel = skin.elements.length - 1;
        touch();
        if (Schema.types[type].heavy)
            toast.show(qsTr("The HTML and CSS element runs on Chromium: it needs more memory than the others."));
        return sel;
    }
    function removeSelected() {
        if (sel < 0 || !skin) return;
        remember("remove", true);
        skin.elements.splice(sel, 1);
        sel = Math.min(sel, skin.elements.length - 1);
        touch();
    }
    function duplicateSelected() {
        if (sel < 0) return;
        remember("dup", true);
        const copy = JSON.parse(JSON.stringify(skin.elements[sel]));
        copy.x += 10; copy.y += 10;
        copy.locked = false;
        copy.name = qsTr("%1 copy").arg(copy.name || "");
        skin.elements.splice(sel + 1, 0, copy);
        sel++;
        touch();
    }
    function moveLayer(dir) { // +1 = forward
        const to = sel + dir;
        if (sel < 0 || to < 0 || to >= skin.elements.length) return;
        remember("order", true);
        const e = skin.elements.splice(sel, 1)[0];
        skin.elements.splice(to, 0, e);
        sel = to;
        touch();
    }
    function moveLayerTo(from, to) {
        if (from === to || from < 0 || to < 0 || from >= skin.elements.length || to >= skin.elements.length) return;
        remember("order", true);
        const e = skin.elements.splice(from, 1)[0];
        skin.elements.splice(to, 0, e);
        sel = to;
        touch();
    }
    function nudge(dx, dy) { if (selEl && !selEl.locked) mutate(e => { e.x += dx; e.y += dy; }, "nudge"); }
    function toggleLock() { mutate(e => e.locked = !e.locked, "lock"); }
    function toggleVisible() { mutate(e => e.visible = e.visible === false, "visible"); }
    function moveLayerToEnd(front) { if (sel >= 0) moveLayerTo(sel, front ? skin.elements.length - 1 : 0); }
    function cutSelected() { if (!selEl) return; copySelected(); removeSelected(); }
    function selectNext(step) {
        if (!skin || !skin.elements.length) return;
        const n = skin.elements.length;
        sel = sel < 0 ? (step > 0 ? 0 : n - 1) : (sel + step + n) % n;
    }
    // Clicking the stage or the layer list takes the keyboard back from text fields,
    // so Del, arrows and the other shortcuts act on the selected element.
    function takeFocus() { keyCatcher.forceActiveFocus(); }
    Item {
        id: keyCatcher
        focus: true
        // Space held + drag moves the canvas (like in drawing apps).
        Keys.onPressed: (k) => {
            if (k.key === Qt.Key_Space && !k.isAutoRepeat) { page.spacePan = true; k.accepted = true; }
        }
        Keys.onReleased: (k) => {
            if (k.key === Qt.Key_Space && !k.isAutoRepeat) { page.spacePan = false; k.accepted = true; }
        }
        onActiveFocusChanged: if (!activeFocus) page.spacePan = false
    }
    readonly property bool keyFocus: keyCatcher.activeFocus
    // A field let go of (Enter, Esc), or gone, leaves the keyboard with the Loader around it, where
    // it does nothing: back to the stage, so that Del and the arrows act on the element again.
    Connections {
        target: page.Window.window
        function onActiveFocusItemChanged() {
            let at = page.Window.activeFocusItem;
            if (!page.visible || !(at instanceof Loader))
                return;
            while (at && at !== page)
                at = at.parent;
            if (at)
                page.takeFocus();
        }
    }
    readonly property bool popupOpen: addPopup.opened || stageMenu.opened
    function align(where) {
        if (!selEl) return;
        const cw = skin.canvas.width, ch = skin.canvas.height;
        mutate(e => {
            if (where === "left") e.x = 0;
            else if (where === "hcenter") e.x = Math.round((cw - e.w) / 2);
            else if (where === "right") e.x = cw - e.w;
            else if (where === "top") e.y = 0;
            else if (where === "vcenter") e.y = Math.round((ch - e.h) / 2);
            else if (where === "bottom") e.y = ch - e.h;
        }, "align");
    }
    function copySelected() {
        if (!selEl) return;
        const assets = {};
        for (const k in selEl.props)
            if (typeof selEl.props[k] === "string" && selEl.props[k].startsWith("asset:") && skin.assets[selEl.props[k].slice(6)])
                assets[selEl.props[k].slice(6)] = skin.assets[selEl.props[k].slice(6)];
        clipboard = { el: JSON.parse(JSON.stringify(selEl)), assets: assets };
        toast.show(qsTr("Copied"));
    }
    function paste() {
        if (!clipboard || !skin) return;
        remember("paste", true);
        const el = JSON.parse(JSON.stringify(clipboard.el));
        // What it brings along may get another name here (another picture has it already).
        for (const k in el.props) {
            const ref = el.props[k];
            if (typeof ref === "string" && ref.startsWith("asset:") && clipboard.assets[ref.slice(6)])
                el.props[k] = "asset:" + storeAsset(ref.slice(6), clipboard.assets[ref.slice(6)]);
        }
        el.x += 12; el.y += 12;
        el.locked = false;
        skin.elements.push(el);
        sel = skin.elements.length - 1;
        touch();
    }
    // Asks the drawn elements: one that is turned, or that follows the song, isn't where its box was put.
    function hitTest(px, py) {
        for (let i = skin.elements.length - 1; i >= 0; --i) {
            const e = skin.elements[i], h = stageRenderer.hostAt(i);
            if (e.visible === false || e.locked || !h || h.gone || !h.shownNow || h.followScale === 0)
                continue;
            const p = h.mapFromItem(stageRenderer, px, py);
            if (p.x >= 0 && p.y >= 0 && p.x <= e.w && p.y <= e.h)
                return i;
        }
        return -1;
    }

    // ----------------------------------------------------------- files
    function openSkin(id) {
        const txt = Skins.loadSkin(id);
        if (!txt) {
            toast.show(qsTr("Couldn't open this player"), true);
            return;
        }
        skin = JSON.parse(txt);
        sel = -1;
        mouseOver = false;
        resetHistory();
        saved = snapshot();
        dirty = false;
        rev++;
        Qt.callLater(fitZoom);
    }
    function startFrom(id) {
        if (id === "") {
            skin = Schema.blankSkin(qsTr("My player"), qsTr("Background"));
        } else {
            const txt = Skins.loadSkin(id);
            if (!txt) return;
            skin = JSON.parse(txt);
            skin.id = "";
            skin.meta = Object.assign({}, skin.meta, { name: qsTr("%1 (mine)").arg(qsTranslate("Templates", skin.meta.name)), author: "" });
        }
        sel = -1;
        mouseOver = false;
        resetHistory();
        saved = snapshot(); // (as it is, nobody would miss it)
        dirty = false;
        rev++;
        Qt.callLater(fitZoom);
    }
    // The player as it goes into a file: without the images and fonts no element uses. The editor
    // itself keeps them all, so undoing a deletion (even after saving) brings the picture back too.
    function fileCopy() {
        const used = {};
        for (const e of skin.elements)
            for (const k in (e.props || {}))
                if (typeof e.props[k] === "string" && e.props[k].startsWith("asset:"))
                    used[e.props[k].slice(6)] = true;
        const assets = {};
        for (const name in skin.assets)
            if (used[name]) assets[name] = skin.assets[name];
        return Object.assign({}, skin, { assets: assets });
    }
    // Color codes and numbers are handed in when their box loses the keyboard. Saving takes it away
    // for a moment only: with it gone for good, the next Backspace would remove a layer.
    function finishField(stay = false) {
        const box = visible ? Window.activeFocusItem : null;
        if (box?.cursorPosition === undefined)
            return;
        takeFocus();
        if (stay)
            box.forceActiveFocus();
    }
    function save() {
        if (!skin) return "";
        finishField(true);
        if (Skins.isBuiltin(skin.id || "")) skin.id = "";
        const isNew = !skin.id;
        const id = Skins.saveSkin(JSON.stringify(fileCopy()));
        if (!id) {
            toast.show(Skins.saveError() || qsTr("Couldn't save the player. Is the players folder writable?"), true);
            return "";
        }
        if (isNew)
            AppInfo.notePlayerCreated();
        skin.id = id;
        lastTag = "";
        saved = snapshot();
        dirty = false;
        toast.show(qsTr("Saved"));
        return id;
    }
    function apply() {
        const id = save();
        if (id) {
            Skins.activeSkinId = id;
            Floating.shown = true;
            toast.show(qsTr("Using “%1” now").arg(skin.meta.name));
        }
    }
    // With unsaved changes, asks before switching players.
    function guard(action) {
        finishField();
        if (!dirty) {
            action();
            return;
        }
        confirm.ask(qsTr("“%1” has unsaved changes. Save them first?").arg(skin.meta.name),
                    { yes: qsTr("Save and continue"), no: qsTr("Discard") },
                    () => { if (save()) action(); },
                    () => { dirty = false; action(); });
    }
    function fitZoom() {
        if (!skin) return;
        if (stageArea.width < 200 || stageArea.height < 200) { // no layout yet: try again shortly
            fitRetry.restart();
            return;
        }
        zoom = Math.max(0.25, Math.min(4, (stageArea.width - 112) / skin.canvas.width, (stageArea.height - 96) / skin.canvas.height));
        panX = 0;
        panY = 0;
        autoZoom = true;
    }
    // Zooms keeping the canvas point under (ax, ay) — a point of the stage area, by default its
    // middle — exactly where it is, like any drawing app.
    function setZoom(z, ax, ay) {
        const z2 = Math.max(0.25, Math.min(8, z));
        if (ax === undefined) { ax = stageArea.width / 2; ay = stageArea.height / 2; }
        const px = (ax - stage.x) / zoom, py = (ay - stage.y) / zoom;
        zoom = z2;
        panX = ax - px * z2 - (stageArea.width - stage.viewW * z2) / 2;
        panY = ay - py * z2 - (stageArea.height - stage.viewH * z2) / 2;
        autoZoom = false;
    }
    function panBy(dx, dy) {
        panX += dx;
        panY += dy;
        autoZoom = false;
    }
    // Shrinks or grows the canvas around everything on it, with a small margin.
    function fitCanvasToContent() {
        if (!skin || skin.elements.length === 0) return;
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        for (const e of skin.elements) {
            if (e.visible === false) continue;
            x0 = Math.min(x0, e.x); y0 = Math.min(y0, e.y);
            x1 = Math.max(x1, e.x + e.w); y1 = Math.max(y1, e.y + e.h);
        }
        if (x1 < x0) return;
        const m = 10, dx = m - x0, dy = m - y0;
        remember("canvas");
        for (const e of skin.elements) { e.x = Math.round(e.x + dx); e.y = Math.round(e.y + dy); }
        skin.canvas = { width: Math.max(40, Math.round(x1 - x0 + 2 * m)), height: Math.max(40, Math.round(y1 - y0 + 2 * m)) };
        touch();
        lastTag = "";
    }
    Timer { id: fitRetry; interval: 60; onTriggered: page.fitZoom() }
    onActiveChanged: if (active) Qt.callLater(fitZoom)

    // The colors chosen for this player, the most used first: offered while picking one.
    function usedColors() {
        const times = {};
        const see = (fields, given) => {
            const values = given || {}, all = Schema.withDefaults(fields, values);
            for (const f of fields) {
                const m = f.t === "color" && (!f.when || f.when(all)) ? /^#([0-9a-f]{2})?([0-9a-f]{6})$/i.exec(values[f.k]) : null;
                if (!m || m[1] === "00")
                    continue;
                const c = ("#" + (m[1] || "ff") + m[2]).toLowerCase();
                times[c] = (times[c] || 0) + 1;
            }
        };
        for (const e of skin.elements.filter(e => !!Schema.types[e.type])) {
            see(Schema.types[e.type].fields, e.props);
            see(Schema.animFields, e.anim);
        }
        return Object.keys(times).sort((a, b) => times[b] - times[a]).slice(0, 18);
    }

    // Keeps a picture or font in the player and says under which name. Nothing that is there is
    // ever replaced: other data under the same name gets a name of its own ("2-logo.png"). Long
    // names are cut (they would be when saving), keeping the ending.
    function storeAsset(name, data) {
        for (const k in skin.assets)
            if (skin.assets[k] === data) return k;
        const dot = name.lastIndexOf("."), ending = dot > 0 && name.length - dot <= 10 ? name.slice(dot) : "";
        const brief = name.length <= 100 ? name : name.slice(0, 100 - ending.length).replace(/[\ud800-\udbff]$/, "") + ending;
        let free = brief, n = 2;
        while (skin.assets[free]) free = (n++) + "-" + brief;
        skin.assets[free] = data;
        return free;
    }
    // Stores a file (image/GIF/font) inside the player and returns "asset:name".
    function addAsset(url) {
        const r = Skins.fileToAsset(url);
        if (!r.ok) {
            toast.show(r.error, true);
            return null;
        }
        return { ref: "asset:" + storeAsset(r.name, r.data), info: r };
    }
    function addImageElement(url, x, y) {
        const a = addAsset(url);
        if (!a) return;
        if (a.info.kind === "font") {
            if (selEl && selEl.type === "text") {
                mutate(e => e.props.font = a.ref, "font");
                toast.show(qsTr("Font applied to the selected text"));
            } else {
                toast.show(qsTr("Font stored in the player: pick it in the Font field of a text"));
            }
            return;
        }
        // Natural image size, fitted to the canvas.
        let w = a.info.width || 96, h = a.info.height || 96;
        const k = Math.min(1, skin.canvas.width * 0.6 / w, skin.canvas.height * 0.9 / h);
        w = Math.max(8, Math.round(w * k));
        h = Math.max(8, Math.round(h * k));
        addElement("sticker", (el) => {
            el.name = a.info.name;
            el.props.src = a.ref;
            el.w = w; el.h = h;
            el.x = x === undefined ? Math.round((skin.canvas.width - w) / 2) : Math.round(x - w / 2);
            el.y = y === undefined ? Math.round((skin.canvas.height - h) / 2) : Math.round(y - h / 2);
            el.props.pixelated = Math.max(a.info.width, a.info.height) <= 128; // small GIFs are usually pixel art
        });
    }

    // An "Image or GIF" that has none yet.
    function withoutImage(i) { const e = i >= 0 ? skin.elements[i] : null; return !!e && e.type === "sticker" && e.props.src === ""; }

    property var pendingField: null // {key, group}: where the picked file goes
    function pickFile(field) {
        pendingField = field;
        if (field.t === "font") fontDialog.open();
        else if (field.t === "path") svgDialog.open();
        else imageDialog.open();
    }
    function applyPicked(url) {
        const f = pendingField;
        if (!f) {
            addImageElement(url);
            return;
        }
        if (f.t === "path") {
            const r = Skins.importSvgShape(url);
            if (!r.ok) { toast.show(r.error, true); return; }
            mutate(e => { e.props.shape = "custom"; e.props.path = r.path; e.props.viewBox = r.viewBox; e.props.fillRule = r.fillRule; }, "svg");
            toast.show(r.warning ? r.warning : qsTr("Shape imported from the SVG"), !!r.warning);
            return;
        }
        const a = addAsset(url);
        if (a)
            mutate(e => {
                if (f.k === "src" && e.props.src === "") // (small GIFs are usually pixel art)
                    e.props.pixelated = Math.max(a.info.width, a.info.height) <= 128;
                e.props[f.k] = a.ref;
            }, "p." + f.k);
    }

    FileDialog {
        id: imageDialog
        title: qsTr("Choose an image or GIF")
        nameFilters: [qsTr("Images and GIFs (*.png *.gif *.webp *.jpg *.jpeg *.svg *.bmp)"), qsTr("All files (*)")]
        onAccepted: page.applyPicked(selectedFile)
    }
    FileDialog {
        id: svgDialog
        title: qsTr("Import a shape from an SVG")
        nameFilters: ["SVG (*.svg)"]
        onAccepted: page.applyPicked(selectedFile)
    }
    FileDialog {
        id: fontDialog
        title: qsTr("Import a font")
        nameFilters: [qsTr("Fonts (*.ttf *.otf)")]
        onAccepted: page.applyPicked(selectedFile)
    }
    FileDialog {
        id: exportDialog
        title: qsTr("Export player")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "neco"
        nameFilters: [qsTr("Neco players (*.neco)")]
        onAccepted: {
            const err = Skins.exportSkin(JSON.stringify(page.fileCopy()), selectedFile);
            page.toast.show(err ? err : qsTr("Exported. Send the file to share the player."), !!err);
        }
    }
    function exportCurrent() {
        finishField(true);
        exportDialog.selectedFile = Skins.suggestedFileName(JSON.stringify(skin));
        exportDialog.open();
    }

    // ---------------------------------------------------------------- layout
    RowLayout {
        anchors.fill: parent
        spacing: 0

        LayerList {
            Layout.preferredWidth: Math.min(248, Math.max(212, page.width / 5))
            Layout.fillHeight: true
            editor: page
        }

        // ---- stage: the player on the cutting mat, with rulers in its own pixels ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Rectangle { Layout.preferredWidth: 22; Layout.preferredHeight: 22; color: Theme.ruler }
                Ruler {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    origin: stage.x
                    unit: page.zoom
                    extent: stage.viewW
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                Ruler {
                    Layout.preferredWidth: 22
                    Layout.fillHeight: true
                    vertical: true
                    origin: stage.y
                    unit: page.zoom
                    extent: stage.viewH
                }

        Rectangle {
            id: stageArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: page.stageBg === "light" ? "#ecebe6" : Theme.mat
            clip: true
            onWidthChanged: if (page.autoZoom) Qt.callLater(page.fitZoom)
            onHeightChanged: if (page.autoZoom) Qt.callLater(page.fitZoom)

            Mat { // the grid, counted from the player's top-left corner
                anchors.fill: parent
                visible: page.stageBg === "mat"
                originX: stage.x
                originY: stage.y
                unit: page.zoom
            }
            Canvas { // checkerboard: shows exactly what is transparent
                anchors.fill: parent
                visible: page.stageBg === "checker"
                // A Canvas only paints when asked: again whenever it is shown or resized.
                onVisibleChanged: if (visible) requestPaint()
                onWidthChanged: if (visible) requestPaint()
                onHeightChanged: if (visible) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.fillStyle = "#3b3c40";
                    ctx.fillRect(0, 0, width, height);
                    ctx.fillStyle = "#57585d";
                    for (let y = 0; y < height; y += 12)
                        for (let x = (Math.floor(y / 12) % 2) * 12; x < width; x += 24)
                            ctx.fillRect(x, y, 12, 12);
                }
            }
            Image { // a picture of yours (your wallpaper, say), to see the player against it
                anchors.fill: parent
                visible: page.stageBg === "picture" && status === Image.Ready
                source: page.stageBg === "picture" ? stageSettings.picture : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 2560
            }

            // Navigation: Ctrl + wheel zooms where the mouse is, the wheel scrolls (Shift + wheel
            // sideways), and the middle button (or Space + drag) moves the canvas.
            MouseArea {
                id: navMouse
                anchors.fill: parent
                acceptedButtons: Qt.MiddleButton
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                property point last
                onPressed: (m) => { last = Qt.point(m.x, m.y); page.takeFocus(); }
                onPositionChanged: (m) => {
                    page.panBy(m.x - last.x, m.y - last.y);
                    last = Qt.point(m.x, m.y);
                }
                onWheel: (w) => {
                    if (w.modifiers & Qt.ControlModifier) {
                        const steps = (w.angleDelta.y || w.pixelDelta.y / 8) / 120;
                        page.setZoom(page.zoom * Math.pow(1.15, steps), w.x, w.y);
                    } else if (w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0) { // touchpad: both ways
                        page.panBy(w.pixelDelta.x, w.pixelDelta.y);
                    } else if (w.modifiers & Qt.ShiftModifier) {
                        page.panBy(w.angleDelta.y / 3 || w.angleDelta.x / 3, 0);
                    } else {
                        page.panBy(w.angleDelta.x / 3, w.angleDelta.y / 3);
                    }
                }
            }

            Item {
                id: stage
                // The canvas size changes in place: page.rev makes the stage follow it right away.
                readonly property real viewW: { page.rev; return page.previewing ? page.previewW : (page.skin ? page.skin.canvas.width : 0); }
                readonly property real viewH: { page.rev; return page.previewing ? page.previewH : (page.skin ? page.skin.canvas.height : 0); }
                readonly property color ink: page.stageBg === "light" ? "#5d5e59" : Theme.matInk
                width: viewW * page.zoom
                height: viewH * page.zoom
                x: Math.round((stageArea.width - width) / 2 + page.panX)
                y: Math.round((stageArea.height - height) / 2 + page.panY)

                Rectangle { // bounds of the player window
                    anchors.fill: parent
                    anchors.margins: -1
                    color: "transparent"
                    border.color: canvasGrips.active ? Theme.accent : Qt.rgba(stage.ink.r, stage.ink.g, stage.ink.b, 0.55)
                    border.width: 1
                }

                // Canvas size: drag the right edge, the bottom edge or the corner. The top-left
                // corner stays put while dragging, so the edge follows the mouse exactly.
                Item {
                    id: canvasGrips
                    anchors.fill: parent
                    visible: !page.previewing && !!page.skin
                    z: 40
                    property bool active: false
                    property point start
                    property size startSize
                    property point startPan
                    function begin(m, item) {
                        page.takeFocus();
                        start = item.mapToItem(stageArea, m.x, m.y);
                        startSize = Qt.size(page.skin.canvas.width, page.skin.canvas.height);
                        startPan = Qt.point(page.panX, page.panY);
                        active = true;
                    }
                    function drag(m, item, wx, hy) {
                        const p = item.mapToItem(stageArea, m.x, m.y);
                        let w = startSize.width, h = startSize.height;
                        if (wx) w = Math.round(startSize.width + (p.x - start.x) / page.zoom);
                        if (hy) h = Math.round(startSize.height + (p.y - start.y) / page.zoom);
                        if (m.modifiers & Qt.ShiftModifier && wx && hy) { // Shift keeps the proportions
                            const k = Math.max(w / startSize.width, h / startSize.height);
                            w = Math.round(startSize.width * k);
                            h = Math.round(startSize.height * k);
                        }
                        w = Math.max(40, Math.min(2000, w));
                        h = Math.max(40, Math.min(2000, h));
                        page.setCanvas(w, h);
                        // The stage is centered: move it back by half the growth.
                        page.panX = startPan.x + (w - startSize.width) * page.zoom / 2;
                        page.panY = startPan.y + (h - startSize.height) * page.zoom / 2;
                        page.autoZoom = false;
                    }
                    function end() { active = false; page.lastTag = ""; }

                    // Inline components can't see the ids around them: the grips get their owner.
                    // Small to look at, 40 px to grab.
                    component Grip: Rectangle {
                        id: grip
                        property Item host
                        property bool wx
                        property bool hy
                        property alias hovered: gripArea.containsMouse
                        color: gripArea.pressed || gripArea.containsMouse ? Theme.accent : Theme.text
                        border.color: "#66000000"
                        border.width: 1
                        MouseArea {
                            id: gripArea
                            anchors.centerIn: parent
                            width: Math.max(parent.width, 40)
                            height: Math.max(parent.height, 40)
                            hoverEnabled: true
                            cursorShape: grip.wx && grip.hy ? Qt.SizeFDiagCursor : grip.wx ? Qt.SizeHorCursor : Qt.SizeVerCursor
                            onPressed: (m) => grip.host.begin(m, gripArea)
                            onPositionChanged: (m) => { if (pressed) grip.host.drag(m, gripArea, grip.wx, grip.hy); }
                            onReleased: grip.host.end()
                        }
                        ToolTip.visible: gripArea.containsMouse && !gripArea.pressed
                        ToolTip.delay: 500
                        ToolTip.text: qsTr("Drag to change the canvas size (Shift keeps the proportions)")
                    }
                    // One look for the three: a small square handle just outside the edge.
                    Grip { host: canvasGrips; wx: true; hy: false; x: parent.width + 4; y: parent.height / 2 - height / 2; width: 9; height: 9; radius: 2 }
                    Grip { host: canvasGrips; wx: false; hy: true; y: parent.height + 4; x: parent.width / 2 - width / 2; width: 9; height: 9; radius: 2 }
                    Grip { host: canvasGrips; wx: true; hy: true; x: parent.width + 4; y: parent.height + 4; width: 9; height: 9; radius: 2 }
                }
                Label { // its size (or the size being tried), just above it
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 6
                    text: { page.rev; return !page.skin ? "" : page.previewing ? qsTr("Trying %1 × %2 (made at %3 × %4)").arg(Math.round(stage.viewW)).arg(Math.round(stage.viewH)).arg(page.skin.canvas.width).arg(page.skin.canvas.height)
                                                             : page.skin.canvas.width + " × " + page.skin.canvas.height; }
                    color: canvasGrips.active ? Theme.accent : Theme.matInk
                    padding: 2
                    background: Rectangle { color: Theme.mat }
                    font.pixelSize: Theme.small
                    font.features: { "tnum": 1 }
                }

                Item {
                    scale: page.zoom
                    transformOrigin: Item.TopLeft
                    SkinRenderer {
                        id: stageRenderer
                        objectName: "stageRenderer"
                        skin: page.skin
                        rev: page.rev
                        demo: true
                        forceDemo: page.tryingDemo
                        editMode: !page.previewing && !page.tryingSong
                        picked: editMode ? page.sel : -1
                        hovered: page.mouseOver && page.mouseMatters
                        active: page.active // on another page, not even the clock ticks
                        running: page.active && page.stageMoves
                        pixelScale: page.zoom
                        viewWidth: stage.viewW
                        viewHeight: stage.viewH
                    }
                }

                // Free resizing: a labelled chip under the corner; drag it to try the player at other
                // sizes (unlike the canvas handles, it doesn't change the design).
                Rectangle {
                    visible: page.resizeMode === "free" || page.previewing
                    x: stage.width - width
                    y: stage.height + 34
                    width: tryRow.implicitWidth + 20
                    height: 28
                    radius: Theme.radius
                    color: previewGrip.pressed ? Theme.accent : previewGrip.containsMouse ? Qt.lighter(Theme.panel, 1.4) : Theme.panel
                    border.color: previewGrip.pressed ? Theme.accent : Theme.ringStrong
                    border.width: 1
                    z: 50
                    ToolTip.visible: previewGrip.containsMouse && !previewGrip.pressed
                    ToolTip.delay: 500
                    ToolTip.text: qsTr("Drag to try other sizes (double click to go back)")
                    Row {
                        id: tryRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            name: "expand"
                            color: previewGrip.pressed ? Theme.accentInk : Theme.text
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Try sizes")
                            color: previewGrip.pressed ? Theme.accentInk : Theme.text
                            font.pixelSize: Theme.small
                            font.weight: Font.DemiBold
                        }
                    }
                    MouseArea {
                        id: previewGrip
                        anchors.fill: parent
                        anchors.margins: -6 // (a little more to grab than to see)
                        hoverEnabled: true
                        cursorShape: Qt.SizeFDiagCursor
                        property point start
                        property size startSize
                        onPressed: (m) => {
                            start = mapToItem(stageArea, m.x, m.y);
                            startSize = Qt.size(stage.viewW, stage.viewH);
                        }
                        onPositionChanged: (m) => {
                            if (!pressed)
                                return;
                            const p = mapToItem(stageArea, m.x, m.y);
                            // The stage is centered: it grows both ways, so the pointer moves half as much.
                            const c = Sizing.clampSize(Sizing.resizeInfo(page.skin), startSize.width + (p.x - start.x) * 2 / page.zoom,
                                                       startSize.height + (p.y - start.y) * 2 / page.zoom);
                            page.previewW = c[0];
                            page.previewH = c[1];
                        }
                        onDoubleClicked: { page.previewW = 0; page.previewH = 0; }
                    }
                }

                // Snap guides
                Rectangle { id: guideV; visible: false; width: 1; height: stage.height + 40; y: -20; color: Theme.accent }
                Rectangle { id: guideH; visible: false; height: 1; width: stage.width + 40; x: -20; color: Theme.accent }

                MouseArea {
                    id: stageMouse
                    enabled: !page.previewing && !page.tryingSong // editing happens at the designed size
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property point start
                    property point origin
                    property bool dragging: false

                    // Magnetic snapping: edges/center of the canvas and of the other elements.
                    function snap(v, size, axis) {
                        const th = 6 / page.zoom;
                        const cands = [0, axis === "x" ? page.skin.canvas.width : page.skin.canvas.height,
                                       (axis === "x" ? page.skin.canvas.width : page.skin.canvas.height) / 2];
                        for (let i = 0; i < page.skin.elements.length; ++i) {
                            if (i === page.sel) continue;
                            const e = page.skin.elements[i];
                            if (e.visible === false) continue;
                            const a = axis === "x" ? e.x : e.y, s = axis === "x" ? e.w : e.h;
                            cands.push(a, a + s, a + s / 2);
                        }
                        let best = null;
                        for (const c of cands) {
                            for (const [off, kind] of [[0, 0], [size, 1], [size / 2, 2]]) {
                                const d = Math.abs(v + off - c);
                                if (d < th && (!best || d < best.d))
                                    best = { d: d, v: c - off, line: c };
                            }
                        }
                        return best;
                    }

                    onPressed: (m) => {
                        page.takeFocus();
                        const i = page.hitTest(m.x / page.zoom, m.y / page.zoom);
                        page.sel = i;
                        if (m.button === Qt.RightButton) {
                            stageMenu.popup();
                            return;
                        }
                        dragging = i >= 0;
                        if (dragging) {
                            start = Qt.point(m.x, m.y);
                            origin = Qt.point(page.skin.elements[i].x, page.skin.elements[i].y);
                        }
                    }
                    onPositionChanged: (m) => {
                        if (!dragging || !page.selEl) return;
                        let nx = origin.x + (m.x - start.x) / page.zoom;
                        let ny = origin.y + (m.y - start.y) / page.zoom;
                        guideV.visible = guideH.visible = false;
                        if (!(m.modifiers & Qt.AltModifier)) {
                            const sx = snap(nx, page.selEl.w, "x"), sy = snap(ny, page.selEl.h, "y");
                            if (sx) { nx = sx.v; guideV.x = sx.line * page.zoom; guideV.visible = true; }
                            if (sy) { ny = sy.v; guideH.y = sy.line * page.zoom; guideH.visible = true; }
                        }
                        nx = Math.round(nx);
                        ny = Math.round(ny);
                        if (nx !== page.selEl.x || ny !== page.selEl.y)
                            page.mutate(e => { e.x = nx; e.y = ny; }, "drag");
                    }
                    onReleased: {
                        dragging = false;
                        guideV.visible = guideH.visible = false;
                        page.lastTag = "";
                    }
                    onWheel: (w) => { w.accepted = false; } // the navigation area below handles it
                }

                // Selection + handles on the four corners (10 px to see, 36 to grab)
                Rectangle {
                    id: selBox
                    objectName: "selBox"
                    visible: !!page.selEl && !page.previewing
                    // Around the element as it is drawn: turned as it is, and wherever the song has taken it.
                    readonly property var host: { page.rev; stageRenderer.hostCount; return page.sel >= 0 ? stageRenderer.hostAt(page.sel) : null; }
                    readonly property real k: page.zoom * (host ? host.followScale : 1)
                    readonly property point middle: {
                        const e = page.selEl;
                        if (!e)
                            return Qt.point(0, 0);
                        const p = host ? host.restPoint(0.5, 0.5, e.w, e.h) : Qt.point(e.w / 2, e.h / 2);
                        return Qt.point((e.x + p.x) * page.zoom, (e.y + p.y) * page.zoom);
                    }
                    x: middle.x - width / 2
                    y: middle.y - height / 2
                    width: page.selEl ? page.selEl.w * k + 2 : 0
                    height: page.selEl ? page.selEl.h * k + 2 : 0
                    rotation: host ? host.restRotation : 0
                    color: "transparent"
                    border.color: Theme.accent
                    border.width: 1.5

                    Repeater {
                        model: [[0, 0], [1, 0], [0, 1], [1, 1]]
                        Rectangle {
                            required property var modelData
                            readonly property int hx: modelData[0]
                            readonly property int hy: modelData[1]
                            width: 10; height: 10; radius: 2
                            x: hx * selBox.width - 5
                            y: hy * selBox.height - 5
                            color: Theme.text
                            border.color: Theme.accent
                            border.width: 2
                            visible: !!selBox.host && selBox.k > 0 && !(page.selEl && page.selEl.locked)
                            MouseArea {
                                anchors.centerIn: parent
                                // As big as it can be without two handles overlapping.
                                width: Math.max(16, Math.min(36, selBox.width - 4, selBox.height - 4))
                                height: width
                                cursorShape: (parent.hx === parent.hy) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                                property point start
                                property rect orig
                                property point anchor // the corner across, which stays where it is
                                onPressed: (m) => {
                                    page.takeFocus();
                                    const e = page.selEl, a = selBox.host.restPoint(1 - parent.hx, 1 - parent.hy, e.w, e.h);
                                    start = mapToItem(stage, m.x, m.y);
                                    orig = Qt.rect(e.x, e.y, e.w, e.h);
                                    anchor = Qt.point(e.x + a.x, e.y + a.y);
                                }
                                onPositionChanged: (m) => {
                                    const p = mapToItem(stage, m.x, m.y);
                                    if (!selBox.host || selBox.k <= 0)
                                        return;
                                    // How far along the element's own sides (it may be turned).
                                    const px = (p.x - start.x) / selBox.k, py = (p.y - start.y) / selBox.k;
                                    const a = selBox.rotation * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
                                    let dx = px * c + py * s, dy = py * c - px * s;
                                    const hx = parent.hx, hy = parent.hy;
                                    if (m.modifiers & Qt.ShiftModifier) { // Shift keeps proportions
                                        const k = Math.max((hx ? dx : -dx) / orig.width, (hy ? dy : -dy) / orig.height);
                                        dx = (hx ? 1 : -1) * k * orig.width;
                                        dy = (hy ? 1 : -1) * k * orig.height;
                                    }
                                    const w = Math.max(4, Math.round(orig.width + (hx ? dx : -dx)));
                                    const h = Math.max(4, Math.round(orig.height + (hy ? dy : -dy)));
                                    const at = selBox.host.restPoint(1 - hx, 1 - hy, w, h);
                                    page.mutate(e => { e.x = Math.round(anchor.x - at.x); e.y = Math.round(anchor.y - at.y); e.w = w; e.h = h; }, "resize");
                                }
                                onReleased: page.lastTag = ""
                            }
                        }
                    }
                    Row { // its size, under it
                        y: parent.height + 8
                        spacing: 4
                        Label {
                            padding: 2
                            background: Rectangle { color: Theme.mat }
                            text: page.selEl ? page.selEl.w + " × " + page.selEl.h : ""
                            font.pixelSize: Theme.small
                            font.features: { "tnum": 1 }
                            color: Theme.accent
                        }
                        Icon {
                            visible: !!(page.selEl && page.selEl.locked)
                            width: 12; height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            name: "lock"
                            color: Theme.accent
                        }
                    }
                }
                ThemeButton {
                    objectName: "chooseImage"
                    visible: { page.rev; return selBox.visible && page.withoutImage(page.sel); }
                    x: selBox.middle.x - width / 2
                    y: selBox.middle.y + selBox.height / 2 + 32
                    compact: true
                    iconName: "image"
                    text: qsTr("Choose an image…")
                    onClicked: page.pickFile({ t: "image", k: "src" })
                }
            }

            MouseArea { // Space held: drag to move the canvas
                anchors.fill: parent
                z: 200
                enabled: page.spacePan
                visible: enabled
                acceptedButtons: Qt.LeftButton
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property point last
                onPressed: (m) => last = Qt.point(m.x, m.y)
                onPositionChanged: (m) => {
                    page.panBy(m.x - last.x, m.y - last.y);
                    last = Qt.point(m.x, m.y);
                }
            }

            ThemeMenu {
                id: stageMenu
                ThemeMenuItem { text: qsTr("Add element…"); onTriggered: addPopup.open() }
                ThemeMenuItem { text: qsTr("Add image or GIF…"); onTriggered: { page.pendingField = null; imageDialog.open(); } }
                ThemeMenuSeparator {}
                ThemeMenuItem { text: qsTr("Cut"); enabled: !!page.selEl; onTriggered: page.cutSelected() }
                ThemeMenuItem { text: qsTr("Copy"); enabled: !!page.selEl; onTriggered: page.copySelected() }
                ThemeMenuItem { text: qsTr("Paste"); enabled: !!page.clipboard; onTriggered: page.paste() }
                ThemeMenuItem { text: qsTr("Duplicate"); enabled: !!page.selEl; onTriggered: page.duplicateSelected() }
                ThemeMenuSeparator {}
                ThemeMenuItem { text: qsTr("Bring forward"); enabled: !!page.selEl; onTriggered: page.moveLayer(1) }
                ThemeMenuItem { text: qsTr("Send backward"); enabled: !!page.selEl; onTriggered: page.moveLayer(-1) }
                ThemeMenuItem { text: page.selEl && page.selEl.locked ? qsTr("Unlock") : qsTr("Lock in place"); enabled: !!page.selEl; onTriggered: page.toggleLock() }
                ThemeMenuItem { text: page.selEl && page.selEl.visible === false ? qsTr("Show") : qsTr("Hide"); enabled: !!page.selEl; onTriggered: page.toggleVisible() }
                ThemeMenuSeparator {}
                ThemeMenuItem { text: qsTr("Delete"); danger: true; enabled: !!page.selEl; onTriggered: page.removeSelected() }
            }

            DropArea { // drop files from the file manager straight onto the stage
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: (drop) => {
                    for (const url of drop.urls) {
                        const s = String(url).toLowerCase();
                        if (s.endsWith(".neco")) {
                            const r = Skins.importSkin(url);
                            page.toast.show(r.ok ? qsTr("Imported “%1”: it's in Players").arg(r.name) : r.error, !r.ok);
                        } else if (s.endsWith(".svg") && page.selEl && page.selEl.type === "frame") {
                            page.pendingField = { t: "path", k: "path" };
                            page.applyPicked(url);
                        } else {
                            const p = stage.mapFromItem(stageArea, drop.x, drop.y);
                            const i = page.hitTest(p.x / page.zoom, p.y / page.zoom);
                            if (page.withoutImage(i)) { // onto an element that waits for one
                                page.sel = i;
                                page.pendingField = { t: "image", k: "src" };
                                page.applyPicked(url);
                            } else {
                                page.addImageElement(url, p.x / page.zoom, p.y / page.zoom);
                            }
                        }
                    }
                    drop.accept();
                }
            }
        }
            }

            // ---- the mat's lower edge: how the stage looks, zoom, trying things out ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: tools.implicitHeight + 8
                color: Theme.panel
                Rectangle { width: parent.width; height: 1; color: Theme.ring }
                Flow {
                    id: tools
                    x: Theme.gap
                    y: Theme.unit
                    width: parent.width - 2 * Theme.gap
                    spacing: Theme.unit
                    Segmented {
                        Accessible.name: qsTr("Stage")
                        model: [{ value: "mat", text: qsTr("Mat") }, { value: "light", text: qsTr("Light") },
                                { value: "checker", text: qsTr("Checker") }, { value: "picture", text: qsTr("Picture…") }]
                        current: page.stageBg
                        onPicked: (v) => {
                            if (v === "picture" && (stageSettings.picture === "" || page.stageBg === "picture"))
                                pictureDialog.open();
                            else
                                page.stageBg = v;
                        }
                    }
                    RowLayout {
                        spacing: 0
                        IconButton { size: 28; iconName: "minus"; tip: qsTr("Zoom out (Ctrl+-)"); onClicked: page.setZoom(page.zoom / 1.2) }
                        Label {
                            text: Math.round(page.zoom * 100) + "%"
                            color: Theme.text
                            font.features: { "tnum": 1 }
                            horizontalAlignment: Text.AlignHCenter
                            Layout.preferredWidth: 44
                        }
                        IconButton { size: 28; iconName: "plus"; tip: qsTr("Zoom in (Ctrl+=)"); onClicked: page.setZoom(page.zoom * 1.2) }
                        ThemeButton {
                            quiet: true
                            compact: true
                            text: qsTr("Fit")
                            onClicked: page.fitZoom()
                            ToolTip.visible: hovered
                            ToolTip.delay: 600
                            ToolTip.text: "Ctrl+0"
                        }
                        ThemeButton {
                            quiet: true
                            compact: true
                            iconName: "next"
                            // Just the icon when the stage is narrow (the tooltip still says it all).
                            text: stageArea.width >= (page.mouseMatters ? 860 : 700) ? qsTr("Try a song change") : ""
                            Accessible.name: qsTr("Try a song change")
                            enabled: !page.tryingSong
                            onClicked: page.trySongChange()
                            ToolTip.visible: hovered
                            ToolTip.delay: 600
                            ToolTip.text: qsTr("Try a song change") + ": " + qsTr("Plays the text transitions and the song-change effect of this player")
                        }
                    }
                    ThemeButton {
                        objectName: "mouseOverButton"
                        visible: page.mouseMatters
                        quiet: true
                        compact: true
                        iconName: "pointer"
                        text: qsTr("Mouse over it")
                        checkable: true
                        checked: page.mouseOver
                        onClicked: page.mouseOver = !page.mouseOver
                        ToolTip.visible: hovered
                        ToolTip.delay: 600
                        ToolTip.text: qsTr("Show what comes up when the mouse is over the player")
                    }
                    ThemeButton {
                        visible: page.previewing
                        compact: true
                        text: qsTr("Back to the designed size")
                        onClicked: { page.previewW = 0; page.previewH = 0; }
                    }
                }
            }
        }

        Inspector {
            Layout.preferredWidth: 360
            Layout.fillHeight: true
            editor: page
        }
    }

    AddElementPopup {
        id: addPopup
        editor: page
    }
    function openAddPopup() { addPopup.open(); }
    function closeAddPopup() { addPopup.close(); }
    // Liked songs → "Add a like button to my player": a like button on the player being edited,
    // in its top-right corner, selected so it can be dragged where it looks best.
    function addLikeButton() {
        if (!skin) return;
        const size = Math.max(24, Math.min(36, Math.round(Math.min(skin.canvas.width, skin.canvas.height) / 4)));
        addElement("button", el => {
            el.name = qsTr("Like");
            el.w = size;
            el.h = size;
            el.x = Math.max(0, skin.canvas.width - size - 16);
            el.y = 16;
            el.props.action = "like";
        });
        toast.show(qsTr("Like button added. Drag it where you want it, then save."));
    }
    function openImagePicker() { pendingField = null; imageDialog.open(); }
}
