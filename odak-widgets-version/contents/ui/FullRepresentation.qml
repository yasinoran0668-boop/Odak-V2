import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: full
    required property var hud

    Layout.minimumWidth: 540
    Layout.minimumHeight: 400
    Layout.preferredWidth: 800
    Layout.preferredHeight: 520

    focus: true

    property string activeTabId: {
        var savedId = String(Plasmoid.configuration.activeTabId || "");
        if (savedId && hud.menuMetaFor(savedId)) return savedId;
        var legacy = Math.max(0, Math.min(7, Number(Plasmoid.configuration.activeTab) || 0));
        return hud.coreTabIds[legacy] || "countdown";
    }
    readonly property int coreIndex: {
        var idx = hud.coreTabIds.indexOf(activeTabId);
        return idx;
    }
    readonly property string menuPos: {
        var p = String(Plasmoid.configuration.menuPosition || "top");
        if (p === "bottom" || p === "left" || p === "right") return p;
        return "top";
    }
    readonly property bool isSideMenu: menuPos === "left" || menuPos === "right"

    function selectTabById(tabId) {
        var meta = hud.menuMetaFor(tabId);
        var cleanId = meta ? meta.id : "countdown";
        activeTabId = cleanId;
        Plasmoid.configuration.activeTabId = cleanId;
        if (meta && meta.legacyIdx >= 0) {
            Plasmoid.configuration.activeTab = meta.legacyIdx;
        }
    }

    function selectTab(idx) {
        var clamped = Math.max(0, Math.min(7, Number(idx) || 0));
        selectTabById(hud.coreTabIds[clamped]);
    }

    Connections {
        target: full.hud
        function onRequestedTab(idx) {
            var clamped = Math.max(0, Math.min(7, Number(idx) || 0));
            full.activeTabId = full.hud.coreTabIds[clamped];
        }
        function onRequestedTabId(tabId) {
            if (full.hud.menuMetaFor(tabId)) {
                full.activeTabId = tabId;
            }
        }
    }

    Keys.onPressed: function(event) {
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) {
            hud.commandPaletteOpen = !hud.commandPaletteOpen;
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) {
            if (hud.commandPaletteOpen) {
                hud.commandPaletteOpen = false;
                event.accepted = true;
                return;
            }
            if (hud.menuCustomizerOpen) {
                hud.menuCustomizerOpen = false;
                event.accepted = true;
                return;
            }
            if (hud.shortcutsOpen) {
                hud.shortcutsOpen = false;
                event.accepted = true;
                return;
            }
            if (hud.zenOpen) {
                hud.zenOpen = false;
                event.accepted = true;
                return;
            }
            return;
        }
        // Ignore shortcuts with Ctrl/Alt/Meta modifiers, Numpad keys, editable text inputs, or dedicated Calculator view
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
        if (event.modifiers & Qt.KeypadModifier) return;
        var fi = Window.window ? Window.window.activeFocusItem : null;
        if (fi && ("text" in fi) && ("cursorPosition" in fi)) return;
        if (full.activeTabId === "calculator" && !hud.zenOpen && !hud.shortcutsOpen && !hud.menuCustomizerOpen && !hud.commandPaletteOpen) return;

        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && !hud.zenOpen && !hud.shortcutsOpen && !hud.menuCustomizerOpen && !hud.commandPaletteOpen) {
            var vis = hud.visibleMenuItems || [];
            var kIdx = event.key - Qt.Key_1;
            if (kIdx < vis.length) {
                selectTabById(vis[kIdx].id);
            } else if (kIdx < 8) {
                selectTab(kIdx);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Z && !hud.shortcutsOpen && !hud.menuCustomizerOpen && !hud.commandPaletteOpen) {
            hud.zenOpen = !hud.zenOpen;
            event.accepted = true;
            return;
        }
        if (event.text === "?" && !hud.menuCustomizerOpen && !hud.commandPaletteOpen) {
            hud.shortcutsOpen = !hud.shortcutsOpen;
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Space && (hud.zenOpen || activeTabId === "focus") && !hud.shortcutsOpen && !hud.menuCustomizerOpen && !hud.commandPaletteOpen) {
            hud.toggleFocus();
            event.accepted = true;
            return;
        }
    }

    readonly property int frameRadius: hud.palette.cardRadius !== undefined ? Number(hud.palette.cardRadius) : 16
    readonly property string glowMode: String(Plasmoid.configuration.ambientGlowMode || "off")
    readonly property bool glowEnabled: glowMode !== "off"
    readonly property string glowHex: glowMode === "theme"
        ? String(hud.palette.accent)
        : Theme.safeHex(Plasmoid.configuration.ambientGlowColor || hud.palette.accent)
    readonly property real glowStrength: {
        var v = Number(Plasmoid.configuration.ambientGlowIntensity);
        if (isNaN(v)) return 0.45;
        return Math.max(0.10, Math.min(1.0, v));
    }
    readonly property bool glowBreathing: Boolean(Plasmoid.configuration.ambientGlowBreathing)

    Rectangle {
        anchors.fill: parent
        radius: full.frameRadius
        color: hud.palette.cardBg
        border.width: full.glowEnabled ? 2 : 1
        border.color: full.glowEnabled
            ? Theme.rgba(full.glowHex, Math.min(0.95, 0.35 + full.glowStrength * 0.55))
            : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.12))
        clip: true

        // Dynamic Session-State Ambient Light (Focus=accent, Break=warm amber, Idle=calm indigo)
        Canvas {
            id: sessionAmbientCanvas
            anchors.fill: parent
            readonly property string moodHex: hud.wbActive === "break"
                ? "#F59E0B"
                : (hud.wbActive === "work" ? String(hud.palette.accent || "#00E599") : "#6366F1")
            readonly property real moodAlpha: hud.palette.isLight
                ? (hud.wbActive === "idle" ? 0.05 : 0.09)
                : (hud.wbActive === "idle" ? 0.09 : 0.16)
            onMoodHexChanged: requestPaint()
            onMoodAlphaChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 0 || height <= 0) return;
                ctx.clearRect(0, 0, width, height);
                var c = Theme.hexToRgb(moodHex);
                var r = Math.max(260, Math.min(width, height) * 0.72);
                var g = ctx.createRadialGradient(width * 0.5, height * 0.28, 12, width * 0.5, height * 0.28, r);
                g.addColorStop(0.0, "rgba(" + c.r + "," + c.g + "," + c.b + "," + moodAlpha + ")");
                g.addColorStop(0.55, "rgba(" + c.r + "," + c.g + "," + c.b + "," + (moodAlpha * 0.28) + ")");
                g.addColorStop(1.0, "rgba(" + c.r + "," + c.g + "," + c.b + ",0)");
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
            }
        }

        // Xenon Theme Surface Texture (Pixel Retro scanlines, Limnograph blueprint grid, Kintsugi seam, Liquid Glass prism sheen)
        Canvas {
            id: xenonTextureCanvas
            anchors.fill: parent
            visible: String(hud.palette.texture || "none") !== "none"
            readonly property string texType: String(hud.palette.texture || "none")
            readonly property string texAccent: String(hud.palette.accent || "#00E599")
            onTexTypeChanged: requestPaint()
            onTexAccentChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                if (texType === "scanline") {
                    ctx.fillStyle = "rgba(74, 222, 128, 0.038)";
                    for (var y = 0; y < height; y += 4) {
                        ctx.fillRect(0, y, width, 1);
                    }
                } else if (texType === "grid") {
                    ctx.strokeStyle = "rgba(147, 197, 253, 0.065)";
                    ctx.lineWidth = 1;
                    for (var gx = 24; gx < width; gx += 24) {
                        ctx.beginPath();
                        ctx.moveTo(gx, 0);
                        ctx.lineTo(gx, height);
                        ctx.stroke();
                    }
                    for (var gy = 24; gy < height; gy += 24) {
                        ctx.beginPath();
                        ctx.moveTo(0, gy);
                        ctx.lineTo(width, gy);
                        ctx.stroke();
                    }
                } else if (texType === "kintsugi") {
                    ctx.strokeStyle = String(Theme.rgba(texAccent, 0.24));
                    ctx.lineWidth = 1.4;
                    ctx.beginPath();
                    ctx.moveTo(0, height * 0.14);
                    ctx.lineTo(width * 0.08, height * 0.09);
                    ctx.lineTo(width * 0.16, height * 0.12);
                    ctx.lineTo(width * 0.26, 0);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(width, height * 0.82);
                    ctx.lineTo(width * 0.90, height * 0.89);
                    ctx.lineTo(width * 0.83, height);
                    ctx.stroke();
                } else if (texType === "prism") {
                    var grad = ctx.createLinearGradient(0, 0, width, height * 0.35);
                    grad.addColorStop(0.0, "rgba(56, 189, 248, 0.10)");
                    grad.addColorStop(0.45, "rgba(129, 140, 248, 0.06)");
                    grad.addColorStop(1.0, "rgba(255, 255, 255, 0.00)");
                    ctx.fillStyle = grad;
                    ctx.fillRect(0, 0, width, height * 0.40);
                }
            }
        }

        // Subtle time-of-day atmospheric tint overlay
        Rectangle {
            anchors.fill: parent
            radius: full.frameRadius
            visible: Boolean(Plasmoid.configuration.atmosphericTint)
            color: Theme.atmosphericTintColor(hud.currentHour, hud.palette.isLight)
        }

        // RGB Ambient Frame Glow (inner multi-stop perimeter halo + optional breathing pulse)
        Item {
            id: ambientGlowLayer
            anchors.fill: parent
            visible: full.glowEnabled
            property real breathFactor: 1.0

            SequentialAnimation on breathFactor {
                running: full.glowEnabled && full.glowBreathing && full.visible
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.48; duration: 2200; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.48; to: 1.0; duration: 2200; easing.type: Easing.InOutSine }
            }

            readonly property real effAlpha: full.glowStrength * (full.glowBreathing ? breathFactor : 1.0)

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(2, full.frameRadius - 2)
                color: "transparent"
                border.width: 4
                border.color: Theme.rgba(full.glowHex, Math.min(0.42, ambientGlowLayer.effAlpha * 0.34))
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: Math.max(2, full.frameRadius - 5)
                color: "transparent"
                border.width: 8
                border.color: Theme.rgba(full.glowHex, Math.min(0.20, ambientGlowLayer.effAlpha * 0.14))
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 28
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.rgba(full.glowHex, Math.min(0.24, ambientGlowLayer.effAlpha * 0.22)) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 24
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Theme.rgba(full.glowHex, Math.min(0.20, ambientGlowLayer.effAlpha * 0.18)) }
                }
            }
        }

        // Top subtle specular glass reflection line
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: full.glowEnabled
                ? Theme.rgba(full.glowHex, 0.78)
                : (hud.palette.isLight ? Qt.rgba(1, 1, 1, 0.85) : Theme.rgba("#FFFFFF", 0.16))
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8

            // Header bar (strict 8pt grid)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 8

                Rectangle {
                    width: 9
                    height: 9
                    radius: 5
                    color: hud.wbActive === "work" ? hud.palette.accent
                         : hud.wbActive === "break" ? "#F5A623"
                         : Theme.rgba(hud.palette.accent, 0.55)
                }

                Text {
                    text: (Plasmoid.configuration.customTitle || "ODAK").toUpperCase()
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(15)
                    font.bold: true
                    font.family: hud.palette.fontMono ? "monospace" : undefined
                    font.letterSpacing: 1.6
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: hud.clockHours + ":" + hud.clockMinutes
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(13)
                    font.family: "monospace"
                    visible: full.activeTabId !== "clock"
                    Layout.rightMargin: 4
                }

                // Command Palette button (Ctrl+K)
                Rectangle {
                    height: 32
                    width: cmdLbl.implicitWidth + 16
                    radius: 8
                    color: hud.commandPaletteOpen || cmdMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.commandPaletteOpen || cmdMouse.containsMouse ? hud.palette.accent : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.10))

                    Text {
                        id: cmdLbl
                        anchors.centerIn: parent
                        text: "⌘K"
                        color: hud.commandPaletteOpen ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                        font.family: "monospace"
                    }
                    MouseArea {
                        id: cmdMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.commandPaletteOpen = !hud.commandPaletteOpen
                    }
                }

                // Zen quick button
                Rectangle {
                    height: 32
                    width: zenLbl.implicitWidth + 16
                    radius: 8
                    color: zenMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                    border.width: 1
                    border.color: zenMouse.containsMouse ? hud.palette.accent : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.10))

                    Text {
                        id: zenLbl
                        anchors.centerIn: parent
                        text: hud.tr("ZEN")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        font.letterSpacing: 0.8
                    }
                    MouseArea {
                        id: zenMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.zenOpen = true
                    }
                }

                // Native Book tab shortcut (local storage in ~/.local/share/odak-hud/book)
                Rectangle {
                    height: 32
                    width: bookLbl.implicitWidth + 16
                    radius: 8
                    color: full.activeTabId === "book"
                        ? Theme.rgba(hud.palette.accent, 0.22)
                        : (bookMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg)
                    border.width: 1
                    border.color: full.activeTabId === "book" ? hud.palette.accent : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.10))

                    Text {
                        id: bookLbl
                        anchors.centerIn: parent
                        text: hud.tr("BOOK")
                        color: full.activeTabId === "book" ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        id: bookMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: full.selectTabById("book")
                    }
                }

                // Web app external launcher (for Google Auth sync, YouTube/Spotify embeds)
                Rectangle {
                    height: 32
                    width: webLbl.implicitWidth + 16
                    radius: 8
                    color: webMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.10)

                    Text {
                        id: webLbl
                        anchors.centerIn: parent
                        text: hud.tr("WEB")
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        id: webMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.openExternal(Plasmoid.configuration.webAppUrl)
                    }
                }

                // Keyboard shortcuts button
                Rectangle {
                    width: 28
                    height: 28
                    radius: 7
                    color: hud.shortcutsOpen || helpMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.shortcutsOpen ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: "?"
                        color: hud.shortcutsOpen ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(13)
                        font.bold: true
                    }

                    MouseArea {
                        id: helpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.shortcutsOpen = !hud.shortcutsOpen
                    }
                }

                // Settings button
                Rectangle {
                    width: 28
                    height: 28
                    radius: 7
                    color: settingsMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: "⚙"
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(14)
                    }

                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }
            }

            // Top tab strip
            MenuHorizontalBar {
                Layout.fillWidth: true
                visible: full.menuPos === "top"
                hud: full.hud
                menuItemsModel: hud.visibleMenuItems
                activeTabId: full.activeTabId
                onTabSelected: function(tabId) { full.selectTabById(tabId) }
                onCustomizeRequested: hud.menuCustomizerOpen = !hud.menuCustomizerOpen
            }

            // Middle body (direct left/right MenuSidebar + main active view)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                MenuSidebar {
                    visible: full.menuPos === "left"
                    Layout.fillHeight: true
                    Layout.preferredWidth: 164
                    Layout.minimumWidth: 132
                    Layout.maximumWidth: 184
                    hud: full.hud
                    menuItemsModel: hud.visibleMenuItems
                    activeTabId: full.activeTabId
                    onTabSelected: function(tabId) { full.selectTabById(tabId) }
                    onCustomizeRequested: hud.menuCustomizerOpen = !hud.menuCustomizerOpen
                }

                // Main content stage (core 8 tabs OR standalone widget view)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    StackLayout {
                        anchors.fill: parent
                        visible: full.coreIndex >= 0
                        currentIndex: Math.max(0, full.coreIndex)

                        CountdownTab { hud: full.hud }
                        ClockTab { hud: full.hud }
                        StopwatchTab { hud: full.hud }
                        FocusTab { hud: full.hud }
                        CalendarTab { hud: full.hud }
                        NotesTab { hud: full.hud }
                        DashboardTab { hud: full.hud }
                        ProgressTab { hud: full.hud }
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: full.coreIndex < 0
                        radius: 12
                        color: hud.palette.subCardBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        clip: true

                        DashboardWidgetContent {
                            anchors.fill: parent
                            hud: full.hud
                            widgetId: full.coreIndex < 0 ? full.activeTabId : ""
                        }
                    }
                }

                MenuSidebar {
                    visible: full.menuPos === "right"
                    Layout.fillHeight: true
                    Layout.preferredWidth: 164
                    Layout.minimumWidth: 132
                    Layout.maximumWidth: 184
                    hud: full.hud
                    menuItemsModel: hud.visibleMenuItems
                    activeTabId: full.activeTabId
                    onTabSelected: function(tabId) { full.selectTabById(tabId) }
                    onCustomizeRequested: hud.menuCustomizerOpen = !hud.menuCustomizerOpen
                }
            }

            // Bottom tab strip
            MenuHorizontalBar {
                Layout.fillWidth: true
                visible: full.menuPos === "bottom"
                hud: full.hud
                menuItemsModel: hud.visibleMenuItems
                activeTabId: full.activeTabId
                onTabSelected: function(tabId) { full.selectTabById(tabId) }
                onCustomizeRequested: hud.menuCustomizerOpen = !hud.menuCustomizerOpen
            }

            // Quote footer bar (adjustable via Settings -> Görünüm -> Motivasyon Sözü Boyutu)
            Rectangle {
                visible: Boolean(Plasmoid.configuration.showQuoteBar)
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(46, quoteRow.implicitHeight + 18)
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                RowLayout {
                    id: quoteRow
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 14

                    Text {
                        text: "\"" + hud.currentQuote.text + "\""
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.quoteFontPx
                        font.italic: true
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "— " + hud.currentQuote.author
                        color: hud.palette.accent
                        font.pixelSize: Math.max(12, hud.quoteFontPx - 2)
                        font.bold: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.nextQuote()
                }
            }
        }

        // Toast alert banner (Pomodoro completion & 5-minute prayer alert)
        Rectangle {
            id: toastBanner
            visible: hud.toastVisible
            z: 90
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Boolean(Plasmoid.configuration.showQuoteBar) ? 62 : 18
            height: 40
            width: Math.min(parent.width - 40, toastRow.implicitWidth + 30)
            radius: 10
            color: hud.palette.cardBg
            border.width: 1
            border.color: hud.palette.accent

            RowLayout {
                id: toastRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: hud.palette.accent
                }

                Text {
                    text: hud.toastText
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.maximumWidth: toastBanner.parent.width - 96
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: hud.toastVisible = false
            }
        }

        // Distraction-free Zen overlay
        ZenOverlay {
            visible: hud.zenOpen
            hud: full.hud
        }

        // Keyboard shortcuts guide overlay
        ShortcutsOverlay {
            visible: hud.shortcutsOpen
            hud: full.hud
        }

        // Live menu item toggle & reorder overlay
        MenuCustomizerOverlay {
            visible: hud.menuCustomizerOpen
            hud: full.hud
        }

        // Ctrl+K Quick Command Palette overlay
        CommandPaletteOverlay {
            visible: hud.commandPaletteOpen
            hud: full.hud
        }
    }
}
