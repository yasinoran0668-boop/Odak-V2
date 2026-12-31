import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: mediaRoot
    required property var hud

    property bool active: false
    property string status: "Stopped"
    property string player: ""
    property string selectedPlayerId: ""
    property var players: []
    property string title: ""
    property string artist: ""
    property string album: ""
    property string artUrl: ""
    property bool shuffleOn: false
    property string loopMode: "None"
    property bool canGoNext: false
    property bool canGoPrevious: false
    property bool canSeek: false
    property real positionSec: 0
    property real lengthSec: 0
    property bool inFlight: false
    property int pendingActionId: 0
    property double lastStartMs: 0

    readonly property bool isPlaying: status === "Playing"

    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(Number(sec) || 0));
        var h = Math.floor(s / 3600);
        var m = Math.floor((s % 3600) / 60);
        var r = s % 60;
        var rs = r < 10 ? ("0" + r) : String(r);
        if (h > 0) {
            var ms = m < 10 ? ("0" + m) : String(m);
            return h + ":" + ms + ":" + rs;
        }
        return m + ":" + rs;
    }

    function shortLabel(item) {
        var name = String(item.player || "Medya");
        var t = String(item.title || "").trim();
        if (t.length > 0 && players.length <= 3) {
            var clipped = t.length > 14 ? (t.slice(0, 14) + "…") : t;
            return name + " · " + clipped;
        }
        return name;
    }

    function applyData(d) {
        if (!d || !d.ok) return;
        mediaRoot.players = Array.isArray(d.players) ? d.players : [];
        var incomingId = String(d.selectedId || "");
        if (incomingId.length > 0) {
            mediaRoot.selectedPlayerId = incomingId;
        } else if (mediaRoot.players.length === 0) {
            mediaRoot.selectedPlayerId = "";
        }
        mediaRoot.active = Boolean(d.active && (d.title || d.artist || d.status !== "Stopped"));
        mediaRoot.status = String(d.status || "Stopped");
        mediaRoot.player = String(d.player || "");
        mediaRoot.title = String(d.title || "");
        mediaRoot.artist = String(d.artist || "");
        mediaRoot.album = String(d.album || "");
        mediaRoot.artUrl = String(d.artUrl || "");
        mediaRoot.shuffleOn = Boolean(d.shuffle);
        mediaRoot.loopMode = String(d.loop || "None");
        mediaRoot.canGoNext = Boolean(d.canGoNext);
        mediaRoot.canGoPrevious = Boolean(d.canGoPrevious);
        mediaRoot.canSeek = Boolean(d.canSeek);
        mediaRoot.positionSec = Number(d.positionSec) || 0;
        mediaRoot.lengthSec = Number(d.lengthSec) || 0;
    }

    function pollMedia() {
        var now = Date.now();
        if (mediaRoot.inFlight && now - mediaRoot.lastStartMs < 5000) return;
        mediaRoot.inFlight = true;
        mediaRoot.lastStartMs = now;
        var args = ["media"];
        if (mediaRoot.selectedPlayerId.length > 0) {
            args.push(mediaRoot.selectedPlayerId);
        }
        mediaExec.run(args);
    }

    function sendCmd(action) {
        mediaRoot.pendingActionId += 1;
        mediaRoot.inFlight = true;
        mediaRoot.lastStartMs = Date.now();
        var args = ["media-cmd", action];
        if (mediaRoot.selectedPlayerId.length > 0) {
            args.push(mediaRoot.selectedPlayerId);
        }
        mediaExec.run(args);
    }

    function selectPlayer(pid) {
        var id = String(pid || "");
        if (!id) return;
        mediaRoot.selectedPlayerId = id;
        mediaRoot.pendingActionId += 1;
        mediaRoot.inFlight = true;
        mediaRoot.lastStartMs = Date.now();
        mediaExec.run(["media", id]);
    }

    function seekToSec(sec) {
        if (!mediaRoot.selectedPlayerId || mediaRoot.lengthSec <= 0) return;
        mediaRoot.positionSec = sec;
        mediaRoot.pendingActionId += 1;
        mediaRoot.inFlight = true;
        mediaRoot.lastStartMs = Date.now();
        mediaExec.run(["media-pos", mediaRoot.selectedPlayerId, String(Math.round(sec))]);
    }

    SystemExec {
        id: mediaExec
        onFinished: function(cmd, stdout) {
            mediaRoot.inFlight = false;
            if (!stdout) return;
            try {
                var d = JSON.parse(stdout);
                mediaRoot.applyData(d);
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(1000, Number(Plasmoid.configuration.mediaPollMs) || 2500)
        repeat: true
        running: mediaRoot.visible && mediaExec.available
        triggeredOnStart: true
        onTriggered: mediaRoot.pollMedia()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        // Header + active player raise badge
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                text: (hud.uiLang === "en" ? "MEDIA CONTROLLER" : "ORTAM DENETLEYİCİSİ") + (mediaRoot.players.length > 1 ? (" (" + mediaRoot.players.length + ")") : "")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Rectangle {
                visible: mediaRoot.player.length > 0 && mediaRoot.players.length === 1
                height: 20
                width: Math.min(120, singlePlayerLbl.implicitWidth + 12)
                radius: 6
                color: Theme.rgba(hud.palette.accent, 0.14)
                border.width: 1
                border.color: Theme.rgba(hud.palette.accent, 0.35)
                Text {
                    id: singlePlayerLbl
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaRoot.player
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaRoot.sendCmd("raise")
                }
            }
        }

        // Player switcher bar (shown when 2+ videos/players are active!)
        Flickable {
            visible: mediaRoot.players.length > 1
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            contentWidth: switcherRow.implicitWidth
            contentHeight: 26
            clip: true
            flickableDirection: Flickable.HorizontalFlick

            Row {
                id: switcherRow
                spacing: 6
                height: 26
                Repeater {
                    model: mediaRoot.players
                    delegate: Rectangle {
                        id: pChip
                        required property var modelData
                        readonly property bool isSel: String(modelData.id || "") === mediaRoot.selectedPlayerId
                        readonly property bool pPlaying: String(modelData.status || "") === "Playing"
                        height: 24
                        width: Math.min(180, pChipTxt.implicitWidth + 16)
                        radius: 6
                        color: isSel ? Theme.rgba(hud.palette.accent, 0.24) : hud.palette.buttonBg
                        border.width: 1
                        border.color: isSel ? hud.palette.accent : hud.palette.cardBorder
                        Text {
                            id: pChipTxt
                            anchors.centerIn: parent
                            width: parent.width - 10
                            horizontalAlignment: Text.AlignHCenter
                            text: (pChip.pPlaying ? "▶ " : "⏸ ") + mediaRoot.shortLabel(pChip.modelData)
                            color: pChip.isSel ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(11)
                            font.bold: pChip.isSel
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mediaRoot.selectPlayer(pChip.modelData.id)
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Thumbnail / Cover Art (16:9 friendly for YouTube!) + Track info
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Item { Layout.fillWidth: !mediaRoot.active && mediaRoot.width >= 320 }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowArt !== false
                readonly property bool wideArt: mediaRoot.active && mediaRoot.width >= 300
                width: wideArt ? (mediaRoot.height < 230 ? 96 : 128) : (mediaRoot.height < 220 ? 54 : 74)
                height: wideArt ? (mediaRoot.height < 230 ? 54 : 72) : (mediaRoot.height < 220 ? 54 : 74)
                radius: 9
                color: hud.palette.rowAlt
                border.width: 1
                border.color: mediaRoot.isPlaying ? Theme.rgba(hud.palette.accent, 0.55) : hud.palette.cardBorder
                clip: true
                Layout.alignment: Qt.AlignVCenter

                Image {
                    id: artImg
                    anchors.fill: parent
                    source: mediaRoot.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    cache: mediaRoot.artUrl.indexOf("file:///tmp/odak-hud-art/") === 0
                    sourceSize.width: Math.max(128, Math.round(parent.width * 2))
                    sourceSize.height: Math.max(72, Math.round(parent.height * 2))
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: artImg.status !== Image.Ready
                    text: mediaRoot.isPlaying ? "♪" : "◉"
                    color: mediaRoot.isPlaying ? hud.palette.accent : hud.palette.textMuted
                    font.pixelSize: mediaRoot.height < 220 ? 26 : 34
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                visible: mediaRoot.active || mediaRoot.width >= 240
                Text {
                    text: mediaRoot.active
                        ? (mediaRoot.title || (hud.uiLang === "en" ? "Unknown track" : "Bilinmeyen parça"))
                        : (hud.uiLang === "en" ? "No media playing" : "Oynatılan/Çalınan ortam yok")
                    color: mediaRoot.active ? hud.palette.textPrimary : hud.palette.textSecondary
                    font.pixelSize: hud.fs(14)
                    font.bold: true
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    visible: mediaRoot.active && mediaRoot.artist.length > 0
                    text: mediaRoot.artist + (mediaRoot.album ? (" · " + mediaRoot.album) : "")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                MouseArea {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 14
                    visible: mediaRoot.active && mediaRoot.players.length > 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaRoot.sendCmd("raise")
                    Text {
                        text: (hud.uiLang === "en" ? "Focus: " : "Pencereye git: ") + mediaRoot.player
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(10)
                    }
                }
            }
            Item { Layout.fillWidth: !mediaRoot.active && mediaRoot.width >= 320 }
        }

        // Interactive progress / seek bar (great for YouTube & local videos)
        RowLayout {
            visible: mediaRoot.active && mediaRoot.lengthSec > 0
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: mediaRoot.fmtTime(mediaRoot.positionSec)
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(10)
                font.family: "monospace"
            }

            Item {
                Layout.fillWidth: true
                height: 16
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 5
                    radius: 3
                    color: hud.palette.buttonBg
                    Rectangle {
                        width: mediaRoot.lengthSec > 0
                            ? Math.max(0, Math.min(parent.width, parent.width * (mediaRoot.positionSec / mediaRoot.lengthSec)))
                            : 0
                        height: parent.height
                        radius: 3
                        color: hud.palette.accent
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: mediaRoot.canSeek && mediaRoot.lengthSec > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: function(mouse) {
                        var ratio = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                        mediaRoot.seekToSec(ratio * mediaRoot.lengthSec);
                    }
                }
            }

            Text {
                text: mediaRoot.fmtTime(mediaRoot.lengthSec)
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(10)
                font.family: "monospace"
            }
        }

        Item { Layout.fillHeight: true }

        // Transport controls (Shuffle, Prev, -10s, Play/Pause, +10s, Next, Repeat)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Item { Layout.fillWidth: true }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowExtraControls !== false && mediaRoot.width >= 260
                width: 32; height: 32; radius: 8
                color: mediaRoot.shuffleOn ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                border.width: mediaRoot.shuffleOn ? 1 : 0
                border.color: hud.palette.accent
                opacity: mediaRoot.active ? 1.0 : 0.55
                Text { anchors.centerIn: parent; text: "⇄"; color: mediaRoot.shuffleOn ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(15) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("shuffle") }
            }

            Rectangle {
                width: 36; height: 36; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                opacity: (!mediaRoot.active || mediaRoot.canGoPrevious) ? 1.0 : 0.45
                Text { anchors.centerIn: parent; text: "⏮"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("prev") }
            }

            Rectangle {
                visible: mediaRoot.canSeek && mediaRoot.width >= 320
                width: 36; height: 34; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                Text { anchors.centerIn: parent; text: "−10"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("seek-back") }
            }

            Rectangle {
                width: 46; height: 38; radius: 10
                color: mediaRoot.isPlaying ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.20)
                border.width: 1; border.color: hud.palette.accent
                Text { anchors.centerIn: parent; text: mediaRoot.isPlaying ? "⏸" : "▶"; color: mediaRoot.isPlaying ? hud.palette.onAccent : hud.palette.accent; font.pixelSize: hud.fs(18); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("playpause") }
            }

            Rectangle {
                visible: mediaRoot.canSeek && mediaRoot.width >= 320
                width: 36; height: 34; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                Text { anchors.centerIn: parent; text: "+10"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("seek-fwd") }
            }

            Rectangle {
                width: 36; height: 36; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                opacity: (!mediaRoot.active || mediaRoot.canGoNext) ? 1.0 : 0.45
                Text { anchors.centerIn: parent; text: "⏭"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("next") }
            }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowExtraControls !== false && mediaRoot.width >= 260
                width: 32; height: 32; radius: 8
                color: mediaRoot.loopMode !== "None" ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                border.width: mediaRoot.loopMode !== "None" ? 1 : 0
                border.color: hud.palette.accent
                opacity: mediaRoot.active ? 1.0 : 0.55
                Text { anchors.centerIn: parent; text: mediaRoot.loopMode === "Track" ? "↻¹" : "↻"; color: mediaRoot.loopMode !== "None" ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(14) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaRoot.sendCmd("loop") }
            }

            Item { Layout.fillWidth: true }
        }
    }
}
