import QtQuick
import QtQml
import "Schema.js" as Schema
import "Layout.js" as Sizing

// App root: the floating player + the main window (which only exists in memory while open).
QtObject {
    id: app
    property bool ready: false
    // Whether somebody can see the main window, and the player as a player (not as a bubble).
    readonly property bool windowOpen: !!mainWindow && mainWindow.onScreen
    readonly property bool playerOpen: overlay.visible && overlay.visibility !== Window.Minimized && !Floating.collapsed
    property string requestedPage: "gallery"
    property var skin: null
    property bool idleHidden: false
    property bool snapshotMode: false // `--snapshot`: windows rendered hidden, never stealing focus

    // Live preview: while you edit, the player on screen shows your edit.
    property var previewSkin: null
    property int previewRev: 0
    readonly property var shownSkin: previewSkin || skin
    // The editor's live preview changes `previewSkin` in place and bumps `previewRev`: everything
    // read from the player follows that nudge, or it would stay as it was (size, buttons…).
    readonly property int shownRev: previewSkin ? previewRev : 0
    readonly property bool needsAudio: { shownRev; return Schema.usesAudio(shownSkin); }
    readonly property real bubbleSize: Math.round(64 * Floating.scale)

    // ---- size: fixed players keep their designed size; resizable ones remember yours ----
    readonly property var resize: { shownRev; return Sizing.resizeInfo(shownSkin); }
    readonly property string skinKey: shownSkin && shownSkin.id ? shownSkin.id : Skins.activeSkinId
    property size chosenSize: Qt.size(0, 0)
    readonly property var viewSize: {
        if (resize.mode === "fixed" || chosenSize.width <= 0)
            return [resize.width, resize.height];
        return Sizing.clampSize(resize, chosenSize.width, chosenSize.height);
    }
    // Proportional players are zoomed; free ones lay out again at the new size.
    readonly property real playerZoom: resize.mode === "scale" ? viewSize[0] / resize.width : 1
    readonly property real layoutWidth: resize.mode === "free" ? viewSize[0] : resize.width
    readonly property real layoutHeight: resize.mode === "free" ? viewSize[1] : resize.height
    readonly property real totalScale: Floating.scale * playerZoom
    function loadChosenSize() {
        const s = Floating.playerSize(skinKey);
        chosenSize = s.width > 0 ? s : Qt.size(0, 0);
    }
    onSkinKeyChanged: loadChosenSize()
    function setChosenSize(w, h, save) {
        const c = Sizing.clampSize(resize, w, h);
        chosenSize = Qt.size(c[0], c[1]);
        if (save)
            Floating.setPlayerSize(skinKey, c[0], c[1]);
    }

    // The active player can't be read (half-written by a sync tool, mid-edit in a text editor…):
    // the default one is shown meanwhile, but your choice stays, and comes back once it loads.
    property bool showingFallback: false
    property string loaded: "" // what was read: a save of ours changes the file too, and the player doesn't start over twice
    function loadActive() {
        const txt = Skins.loadSkin(Skins.activeSkinId), now = txt ? Qt.md5(txt) : "";
        if (txt) {
            if (now !== loaded)
                skin = JSON.parse(txt);
            loaded = now;
            showingFallback = false;
        } else if (Skins.activeSkinId === Skins.defaultSkinId) {
            showingFallback = false;
        } else if (Skins.hasFile(Skins.activeSkinId)) {
            const fallback = Skins.loadSkin(Skins.defaultSkinId);
            if (fallback)
                skin = JSON.parse(fallback);
            loaded = "";
            showingFallback = true;
        } else {
            showingFallback = false;
            Skins.activeSkinId = Skins.defaultSkinId; // gone for good: the default player (loads it again)
        }
    }

    // The main window (Controls, Dialogs…) is only loaded when opened: the player alone stays light.
    property var mainWindow: null
    property Component windowComponent: null
    function openWindow(page) {
        requestedPage = page;
        if (mainWindow) {
            mainWindow.showPage(page);
            mainWindow.comeForward();
            return;
        }
        if (!windowComponent)
            windowComponent = Qt.createComponent("AppWindow.qml");
        if (windowComponent.status !== Component.Ready) {
            console.warn("Could not open the window:", windowComponent.errorString());
            return;
        }
        mainWindow = windowComponent.createObject(app, { host: app, initialPage: page });
        mainWindow.closed.connect(closeWindow); // destroy() already waits until control returns to Qt
    }
    function openGallery() { openWindow("gallery"); }
    function openEditor() { openWindow("editor"); }
    function openSettings() { openWindow("settings"); }
    function openLiked() { openWindow("liked"); }
    function closeWindow() {
        if (mainWindow) {
            mainWindow.destroy();
            mainWindow = null;
            AppInfo.releaseMemory();
        }
    }
    function importFile(url) {
        const r = Skins.importSkin(url);
        openWindow("gallery");
        Qt.callLater(() => {
            if (mainWindow)
                mainWindow.importFinished(r);
        });
    }

    // Shrinks the player into a small bubble (or back), keeping it in the same corner.
    function setCollapsed(on) {
        Floating.setCollapsed(on, overlay.fullWidth, overlay.fullHeight, bubbleSize, bubbleSize);
        Floating.shown = true;
        peek();
    }

    // ---- "only with music": with nothing playing the player stays out of sight, but when you
    // ask to see it (switching players, the shortcut, the tray) it shows up for a few seconds ----
    property bool peeking: false
    property Timer peekTimer: Timer {
        interval: 6000
        onTriggered: app.peeking = false
    }
    function peek() {
        peeking = true;
        peekTimer.restart();
    }
    // "Simulate music" with nothing really playing: the player shows a sample song meanwhile.
    readonly property bool simulating: Audio.simulate && !Media.available
    readonly property bool hasMusic: Media.available || Media.demoMode || simulating || !!previewSkin || peeking
    // (asked for by name, "Show me", or shown for the editor's preview, it comes out of hiding too)
    readonly property bool wantVisible: ready && Floating.shown && !(Floating.hideWhenIdle && idleHidden && !peeking && !previewSkin)
                                        && !Floating.fullscreenActive && (hasMusic || !Floating.onlyWithMusic)

    Component.onCompleted: {
        loadActive();
        loadChosenSize();
    }
    onReadyChanged: if (ready) peek() // say hello for a moment, even with nothing playing

    // Window buttons: the player decides (double click unless it says otherwise), unless you
    // picked a mode in Settings.
    readonly property string chromeMode: {
        shownRev;
        return Floating.chromeMode !== "auto" ? Floating.chromeMode
            : (shownSkin && shownSkin.window && ["doubleclick", "hover", "never"].indexOf(shownSkin.window.chrome) >= 0
               ? shownSkin.window.chrome : "doubleclick");
    }
    property bool chromeOpen: false // double-click mode
    onChromeModeChanged: chromeOpen = false

    // Shared by the full player and the bubble: drag to move (across monitors), right click
    // for the menu, middle click to play/pause, wheel for the volume (Ctrl + wheel resizes),
    // double click for the window buttons. Interactive parts of the player sit on top and win.
    component DragArea: MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        hoverEnabled: true
        cursorShape: Floating.dragging ? Qt.ClosedHandCursor : Floating.locked ? Qt.ArrowCursor : Qt.OpenHandCursor
        property point pressAt
        property point lastAt
        property bool armed: false
        signal tapped()
        signal doubleTapped()
        onPressed: (m) => {
            const p = mapToItem(null, m.x, m.y);
            if (m.button === Qt.RightButton) {
                m.accepted = false; // the menu gets the release: waiting here for it, the next right click is lost
                Floating.showMenu(p.x, p.y);
                return;
            }
            if (m.button === Qt.MiddleButton) {
                Media.playPause();
                return;
            }
            pressAt = p;
            lastAt = p;
            armed = !Floating.locked;
        }
        onPositionChanged: (m) => {
            if (!armed || !(m.buttons & Qt.LeftButton))
                return;
            const p = mapToItem(null, m.x, m.y);
            lastAt = p;
            if (!Floating.dragging) {
                if (Math.abs(p.x - pressAt.x) + Math.abs(p.y - pressAt.y) < 5)
                    return;
                Floating.beginDrag(pressAt.x, pressAt.y);
                if (!Floating.dragging) { // moved by the compositor instead (plain Wayland window)
                    armed = false;
                    return;
                }
            }
            Floating.updateDrag(p.x, p.y);
        }
        onReleased: (m) => {
            if (m.button !== Qt.LeftButton)
                return;
            const wasDrag = Floating.dragging;
            if (wasDrag) {
                const p = mapToItem(null, m.x, m.y);
                Floating.endDrag(p.x, p.y);
            }
            armed = false;
            if (!wasDrag)
                tapped();
        }
        onCanceled: {
            if (Floating.dragging)
                Floating.endDrag(lastAt.x, lastAt.y);
            armed = false;
        }
        onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) doubleTapped(); }
        onWheel: (w) => {
            if (w.modifiers & Qt.ControlModifier) {
                app.wheelResize(w.angleDelta.y > 0 ? 1.06 : 1 / 1.06);
                return;
            }
            Media.changeAppVolume(w.angleDelta.y > 0 ? 0.05 : -0.05);
        }
    }

    // Ctrl + wheel: resizable players grow or shrink; fixed ones change the global zoom.
    function wheelResize(k) {
        if (resize.mode === "fixed") {
            Floating.scale = Floating.scale * k;
            return;
        }
        setChosenSize(viewSize[0] * k, viewSize[1] * k, true);
    }

    property Connections skinsWatch: Connections {
        target: Skins
        function onActiveSkinIdChanged() {
            app.loadActive();
            app.peek();
        }
        function onSkinSaved(id) { if (id === Skins.activeSkinId) app.loadActive(); }
        function onActiveFileChanged() { app.loadActive(); }
        function onSkinsChanged() { if (app.showingFallback) app.loadActive(); } // fixed (or deleted) meanwhile
    }
    property Connections trayWatch: Connections {
        target: Floating
        function onQuitRequested() {
            if (app.mainWindow)
                app.mainWindow.requestQuit();
            else
                Qt.quit();
        }
        function onEditorRequested() { app.openEditor(); }
        function onGalleryRequested() { app.openGallery(); }
        function onSettingsRequested() { app.openSettings(); }
        function onLikedRequested() { app.openLiked(); }
        function onCollapseToggleRequested() { app.setCollapsed(!Floating.collapsed); }
        function onHideWhenIdleChanged() { if (!Floating.hideWhenIdle) app.idleHidden = false; }
        function onShownChanged() { if (Floating.shown) app.peek(); }
        function onAttentionRequested() {
            app.peek();
            attention.restart();
        }
    }

    // "Hide when nothing is playing" waits a few seconds before disappearing.
    property Timer idleTimer: Timer {
        interval: 4000
        running: Floating.hideWhenIdle && !Media.playing
        onTriggered: app.idleHidden = true
    }
    property Connections playWatch: Connections {
        target: Media
        function onStatusChanged() { if (Media.playing) app.idleHidden = false; }
    }

    // Audio and volume are only read while something on screen shows them, in the player or in the
    // main window (minimized, it shows nothing): saves CPU.
    property Binding audioOn: Binding {
        target: Audio
        property: "active"
        value: (app.playerOpen && app.needsAudio && (Media.playing || app.simulating)) || (app.windowOpen && app.mainWindow.showsAudio)
    }
    // Lyrics are only looked up while something on screen shows them: the player, or the editor's stage.
    property Binding lyricsOn: Binding {
        target: Lyrics
        property: "active"
        value: (app.playerOpen && (app.shownRev, Schema.usesLyrics(app.shownSkin))) || (app.windowOpen && app.mainWindow.showsLyrics)
    }
    property Binding volumeOn: Binding {
        target: Media
        property: "watchSystemVolume"
        value: (app.playerOpen && (app.shownRev, Schema.usesVolume(app.shownSkin))) || (app.windowOpen && app.mainWindow.showsVolume)
    }

    property Window overlay: Window {
        id: overlay
        objectName: "overlay"
        title: "Neco's Miniplayer"
        color: "transparent"
        onSceneGraphError: (error, message) => Floating.graphicsFailed(message)
        readonly property int fullWidth: Math.ceil(app.layoutWidth * app.totalScale)
        readonly property int fullHeight: Math.ceil(app.layoutHeight * app.totalScale)
        width: Floating.collapsed ? app.bubbleSize : fullWidth
        height: Floating.collapsed ? app.bubbleSize : fullHeight

        // Fades in and out instead of popping.
        property real shownT: app.wantVisible ? 1 : 0
        Behavior on shownT { NumberAnimation { duration: app.wantVisible ? Theme.enter : Theme.exit; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve } }
        visible: app.wantVisible || shownT > 0.01

        // ---------------- the full player ----------------
        Item {
            id: stage
            width: app.layoutWidth
            height: app.layoutHeight
            scale: app.totalScale
            transformOrigin: Item.TopLeft
            visible: !Floating.collapsed
            // While a drag ghost stands in for the player (Wayland), the real one steps aside.
            opacity: (Floating.ghosted ? 0 : Floating.playerOpacity) * overlay.shownT

            HoverHandler { id: hover }

            DragArea {
                onDoubleTapped: {
                    if (app.chromeMode === "doubleclick")
                        app.chromeOpen = !app.chromeOpen;
                    else
                        Media.raise();
                }
            }

            SkinRenderer {
                id: renderer
                skin: app.shownSkin
                demo: Media.demoMode || app.simulating
                rev: app.previewSkin ? app.previewRev : 0
                viewWidth: app.layoutWidth
                viewHeight: app.layoutHeight
                active: app.playerOpen
                frozen: !overlay.visible // (the bubble shows how far the song is, from here)
                // Animations only run while the music plays (or while you edit): a paused player is still.
                running: active && (renderer.now.playing || !Floating.freezeWhenPaused || (app.windowOpen && !!app.previewSkin))
                pixelScale: app.totalScale
                hovered: hover.hovered
                reduceMotion: AppInfo.reduceMotion
                onGalleryRequested: app.openGallery()
                onHideRequested: Floating.shown = false
                onCollapseRequested: app.setCollapsed(true)
                onMenuRequested: (p) => Floating.showMenu(p.x, p.y)
                onHintRequested: (text) => hintBubble.show(text)
            }

            // A short note over the player (why a button can't do anything here), gone in a moment.
            Rectangle {
                id: hintBubble
                function show(text) {
                    hintText.text = text;
                    hintTimer.restart();
                }
                readonly property real s: 1 / Math.max(0.5, app.totalScale) // same size on screen at any scale
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6 * s
                width: Math.min(parent.width / s - 12, hintText.implicitWidth + 20)
                height: hintText.implicitHeight + 12
                scale: s
                transformOrigin: Item.Bottom
                radius: Theme.radius
                color: Theme.bg
                border.color: Theme.ringStrong
                border.width: 1
                opacity: hintTimer.running ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.enter; easing.type: Easing.OutCubic } }
                Text {
                    id: hintText
                    textFormat: Text.PlainText
                    anchors.fill: parent
                    anchors.margins: 6
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.text
                    font.pixelSize: Theme.small
                    font.family: Theme.font
                }
                Timer { id: hintTimer; interval: 3500 }
            }

            // Window buttons: shrink to a bubble, hide, menu (+ a resize grip for resizable players).
            Item {
                id: chrome
                anchors.fill: parent
                readonly property bool wanted: !app.snapshotMode && !Floating.dragging
                    && (app.chromeMode === "hover" ? hover.hovered : app.chromeMode === "doubleclick" ? app.chromeOpen : false)
                opacity: 0
                visible: opacity > 0
                states: State {
                    when: chrome.wanted
                    PropertyChanges { chrome.opacity: 1 }
                }
                transitions: Transition {
                    SequentialAnimation {
                        PauseAnimation { duration: chrome.wanted && app.chromeMode === "hover" ? 250 : 0 } // passing by doesn't flash it
                        NumberAnimation { property: "opacity"; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
                    }
                }
                // Double-click mode: the buttons go away by themselves once the mouse leaves.
                Timer {
                    interval: 1400
                    running: app.chromeOpen && !hover.hovered && !gripMouse.pressed
                    onTriggered: app.chromeOpen = false
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 6
                    width: chromeRow.implicitWidth + 4
                    height: 24
                    radius: Theme.radius
                    color: Theme.bg
                    border.color: Theme.ringStrong
                    border.width: 1
                    scale: 1 / Math.max(0.5, app.totalScale) // same on-screen size at any player scale
                    transformOrigin: Item.TopRight

                    Row {
                        id: chromeRow
                        anchors.centerIn: parent
                        Repeater {
                            model: [
                                { icon: "minimize", act: "collapse", label: qsTr("Shrink to a bubble") },
                                { icon: "eyeoff", act: "hide", label: qsTr("Hide the player") },
                                { icon: "more", act: "menu", label: qsTr("Menu") }
                            ]
                            Rectangle {
                                id: chromeButton
                                required property var modelData
                                width: 26
                                height: 20
                                radius: Theme.radius
                                color: chromeMouse.pressed ? Theme.accent : chromeMouse.containsMouse ? Theme.press : "transparent"
                                Accessible.role: Accessible.Button
                                Accessible.name: chromeButton.modelData.label
                                Icon {
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    name: chromeButton.modelData.icon
                                    color: chromeMouse.pressed ? Theme.accentInk : Theme.text
                                }
                                MouseArea {
                                    id: chromeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (m) => {
                                        const act = chromeButton.modelData.act;
                                        app.chromeOpen = false;
                                        if (act === "collapse")
                                            app.setCollapsed(true);
                                        else if (act === "hide")
                                            Floating.shown = false;
                                        else {
                                            const p = mapToItem(null, m.x, m.y);
                                            Floating.showMenu(p.x, p.y);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Resize grip (resizable players only).
                Rectangle {
                    visible: app.resize.mode !== "fixed"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    width: 22
                    height: 22
                    radius: Theme.radius
                    color: gripMouse.pressed ? Theme.accent : Theme.bg
                    border.color: Theme.ringStrong
                    scale: 1 / Math.max(0.5, app.totalScale)
                    transformOrigin: Item.BottomRight
                    Icon {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        name: "grip"
                        color: gripMouse.pressed ? Theme.accentInk : Theme.text
                    }
                    MouseArea {
                        id: gripMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.SizeFDiagCursor
                        property point start
                        property var startSize
                        onPressed: (m) => {
                            start = mapToItem(null, m.x, m.y);
                            startSize = app.viewSize.slice();
                        }
                        onPositionChanged: (m) => {
                            if (!pressed)
                                return;
                            // Window grows to the bottom-right: the pointer stays on the grip.
                            const p = mapToItem(null, m.x, m.y);
                            const dx = (p.x - start.x) / Floating.scale, dy = (p.y - start.y) / Floating.scale;
                            if (app.resize.mode === "scale") {
                                const k = Math.max((startSize[0] + dx) / startSize[0], (startSize[1] + dy) / startSize[1]);
                                app.setChosenSize(startSize[0] * k, startSize[1] * k, false);
                            } else {
                                app.setChosenSize(startSize[0] + dx, startSize[1] + dy, false);
                            }
                        }
                        onReleased: app.setChosenSize(app.viewSize[0], app.viewSize[1], true)
                    }
                }
            }
        }

        // ---------------- collapsed: the bubble ----------------
        Loader {
            active: Floating.collapsed
            anchors.fill: parent
            sourceComponent: Item {
                opacity: (Floating.ghosted ? 0 : Floating.playerOpacity) * overlay.shownT
                Bubble {
                    anchors.fill: parent
                    now: renderer.now
                }
                DragArea {
                    onTapped: app.setCollapsed(false)
                }
            }
        }

        // "Where is it?" (Floating.flash()): a few soft pulses around the player.
        Rectangle {
            id: attentionRing
            anchors.fill: parent
            z: 100
            radius: Floating.collapsed ? width / 2 : Math.min(16, width / 6)
            color: Theme.accentSoft
            border.color: Theme.accent
            border.width: 3
            opacity: 0
            visible: opacity > 0.01
        }
        // Three quick pulses, each in and out on the app's ease-out; with "Reduce motion", one
        // steady ring that fades after a moment.
        SequentialAnimation {
            id: attention
            loops: AppInfo.reduceMotion ? 1 : 3
            NumberAnimation { target: attentionRing; property: "opacity"; from: 0; to: 1; duration: Theme.enter; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
            PauseAnimation { duration: AppInfo.reduceMotion ? 1600 : 120 }
            NumberAnimation { target: attentionRing; property: "opacity"; to: 0; duration: 150; easing.type: Easing.Bezier; easing.bezierCurve: Theme.curve }
        }

        // Real glass (KDE): tells the compositor the shape of the frames that asked for blur.
        Timer {
            id: blurUpdate
            interval: 350
            onTriggered: {
                const hosts = Floating.collapsed ? [] : renderer.blurHosts();
                if (!hosts.length) {
                    Floating.setBlurMasks([]);
                    return;
                }
                const masks = [];
                let pending = hosts.length;
                for (const h of hosts) {
                    const target = h.content;
                    if (!target) {
                        if (--pending === 0)
                            Floating.setBlurMasks(masks);
                        continue;
                    }
                    target.grabToImage((result) => {
                        // Positions in the window, scaled like the player.
                        masks.push({ image: result.image, x: h.x * app.playerZoom, y: h.y * app.playerZoom,
                                     w: h.width * app.playerZoom, h: h.height * app.playerZoom });
                        if (--pending === 0)
                            Floating.setBlurMasks(masks);
                    });
                }
            }
        }
        onVisibleChanged: if (visible) blurUpdate.restart()
        onWidthChanged: blurUpdate.restart()
        onHeightChanged: blurUpdate.restart()
    }
    property Connections blurWatch: Connections {
        target: app
        function onShownSkinChanged() { blurUpdate.restart(); }
        function onPreviewRevChanged() { blurUpdate.restart(); }
    }
    property Connections scaleWatch: Connections {
        target: Floating
        function onScaleChanged() { blurUpdate.restart(); }
        function onCollapsedChanged() { blurUpdate.restart(); }
    }
}
