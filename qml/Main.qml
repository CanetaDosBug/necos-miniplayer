import QtQuick
import QtQml
import "Schema.js" as Schema

// App root: the floating player + the main window (which only exists in memory while open).
QtObject {
    id: app
    property bool ready: false
    property bool windowOpen: false
    property string requestedPage: "gallery"
    property var skin: null
    property bool idleHidden: false
    property bool snapshotMode: false // `--snapshot`: windows rendered hidden, never stealing focus

    // Live preview: while you edit, the player on screen shows your edit.
    property var previewSkin: null
    property int previewRev: 0
    readonly property var shownSkin: previewSkin || skin
    readonly property bool needsAudio: Schema.usesAudio(shownSkin)
    readonly property real bubbleSize: Math.round(64 * Floating.scale)

    function loadActive() {
        const txt = Skins.loadSkin(Skins.activeSkinId);
        if (txt)
            skin = JSON.parse(txt);
    }

    // The main window (Controls, Dialogs…) is only loaded when opened: the player alone stays light.
    property var mainWindow: null
    property Component windowComponent: null
    function openWindow(page) {
        requestedPage = page;
        if (mainWindow) {
            mainWindow.showPage(page);
            mainWindow.raise();
            mainWindow.requestActivate();
            return;
        }
        if (!windowComponent)
            windowComponent = Qt.createComponent("AppWindow.qml");
        if (windowComponent.status !== Component.Ready) {
            console.warn("Could not open the window:", windowComponent.errorString());
            return;
        }
        mainWindow = windowComponent.createObject(app, { host: app, initialPage: page });
        mainWindow.closed.connect(() => Qt.callLater(closeWindow));
        windowOpen = true;
    }
    function openGallery() { openWindow("gallery"); }
    function openEditor() { openWindow("editor"); }
    function openSettings() { openWindow("settings"); }
    function closeWindow() {
        if (mainWindow) {
            mainWindow.destroy();
            mainWindow = null;
        }
        windowOpen = false;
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
        Floating.setCollapsed(on, Math.ceil(renderer.width * Floating.scale), Math.ceil(renderer.height * Floating.scale),
                              bubbleSize, bubbleSize);
        Floating.shown = true;
    }

    Component.onCompleted: loadActive()

    // Shared by the full player and the bubble: drag to move (across monitors), right click
    // for the menu, middle click to play/pause, wheel for the volume, double click to open the
    // music app. Interactive parts of the player (buttons, progress) sit on top and win.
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
        onPressed: (m) => {
            const p = mapToItem(null, m.x, m.y);
            if (m.button === Qt.RightButton) {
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
        onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) Media.raise(); }
        onWheel: (w) => Media.changeSystemVolume(w.angleDelta.y > 0 ? 0.05 : -0.05)
    }

    property Connections skinsWatch: Connections {
        target: Skins
        function onActiveSkinIdChanged() { app.loadActive(); }
        function onSkinSaved(id) { if (id === Skins.activeSkinId) app.loadActive(); }
    }
    property Connections trayWatch: Connections {
        target: Floating
        function onEditorRequested() { app.openEditor(); }
        function onGalleryRequested() { app.openGallery(); }
        function onSettingsRequested() { app.openSettings(); }
        function onCollapseToggleRequested() { app.setCollapsed(!Floating.collapsed); }
        function onHideWhenIdleChanged() { if (!Floating.hideWhenIdle) app.idleHidden = false; }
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

    // Audio and volume are only read when something will show them: saves CPU.
    property Binding audioOn: Binding {
        target: Audio
        property: "active"
        value: (overlay.visible && !Floating.collapsed && app.needsAudio && Media.playing) || app.windowOpen
    }
    property Binding volumeOn: Binding {
        target: Media
        property: "watchSystemVolume"
        value: (overlay.visible && !Floating.collapsed && Schema.usesVolume(app.shownSkin)) || app.windowOpen
    }

    property Window overlay: Window {
        id: overlay
        objectName: "overlay"
        title: "Neco's Miniplayer"
        color: "transparent"
        // fullscreenActive: Windows only, a game/video/slideshow is fullscreen (unless "stay above" is on).
        visible: app.ready && Floating.shown && !(Floating.hideWhenIdle && app.idleHidden) && !Floating.fullscreenActive
        width: Floating.collapsed ? app.bubbleSize : Math.ceil(renderer.width * Floating.scale)
        height: Floating.collapsed ? app.bubbleSize : Math.ceil(renderer.height * Floating.scale)

        // ---------------- the full player ----------------
        Item {
            id: stage
            width: renderer.width
            height: renderer.height
            scale: Floating.scale
            transformOrigin: Item.TopLeft
            visible: !Floating.collapsed
            // While a drag ghost stands in for the player (Wayland), the real one steps aside.
            opacity: Floating.ghosted ? 0 : Floating.playerOpacity

            HoverHandler { id: hover }

            DragArea {}

            SkinRenderer {
                id: renderer
                skin: app.shownSkin
                demo: Media.demoMode
                rev: app.previewSkin ? app.previewRev : 0
                active: overlay.visible && !Floating.collapsed
                // Animations only run while the music plays (or while you edit): a paused player is still.
                running: active && (renderer.now.playing || !Floating.freezeWhenPaused || !!app.previewSkin)
                pixelScale: Floating.scale
                hovered: hover.hovered
                onGalleryRequested: app.openGallery()
                onHideRequested: Floating.shown = false
                onCollapseRequested: app.setCollapsed(true)
            }

            // Minimize / hide / menu: fade in while the mouse rests on the player.
            Rectangle {
                id: chrome
                readonly property bool wanted: Floating.hoverButtons && hover.hovered && !Floating.dragging && !app.snapshotMode
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 6
                width: chromeRow.implicitWidth + 6
                height: 24
                radius: 12
                color: "#d9141019"
                border.color: "#33ffffff"
                border.width: 1
                scale: 1 / Math.max(0.5, Floating.scale) // same on-screen size at any player scale
                transformOrigin: Item.TopRight
                opacity: 0
                visible: opacity > 0
                states: State {
                    when: chrome.wanted
                    PropertyChanges { chrome.opacity: 1 }
                }
                transitions: [
                    Transition {
                        to: "*"
                        SequentialAnimation {
                            PauseAnimation { duration: chrome.wanted ? 250 : 0 } // passing by doesn't flash it
                            NumberAnimation { property: "opacity"; duration: 140; easing.type: Easing.OutCubic }
                        }
                    }
                ]

                Row {
                    id: chromeRow
                    anchors.centerIn: parent
                    spacing: 0
                    Repeater {
                        model: [
                            { icon: "minimize", act: "collapse" },
                            { icon: "eyeoff", act: "hide" },
                            { icon: "more", act: "menu" }
                        ]
                        Rectangle {
                            id: chromeButton
                            required property var modelData
                            width: 24
                            height: 20
                            radius: 10
                            color: chromeMouse.pressed ? "#40ffffff" : chromeMouse.containsMouse ? "#26ffffff" : "transparent"
                            Icon {
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                name: chromeButton.modelData.icon
                                color: "#f2eef8"
                            }
                            MouseArea {
                                id: chromeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => {
                                    const act = chromeButton.modelData.act;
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
        }

        // ---------------- collapsed: the bubble ----------------
        Loader {
            active: Floating.collapsed
            anchors.fill: parent
            sourceComponent: Item {
                opacity: Floating.ghosted ? 0 : Floating.playerOpacity
                Bubble {
                    anchors.fill: parent
                    now: renderer.now
                }
                DragArea {
                    onTapped: app.setCollapsed(false)
                }
            }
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
                        masks.push({ image: result.image, x: h.x, y: h.y, w: h.width, h: h.height });
                        if (--pending === 0)
                            Floating.setBlurMasks(masks);
                    });
                }
            }
        }
        onVisibleChanged: if (visible) blurUpdate.restart()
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
