import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: mediaRoot
    required property var hud

    property bool active: false
    property string status: "Stopped"
    property string player: ""
    property string title: ""
    property string artist: ""
    property string album: ""
    property string artUrl: ""
    property bool shuffleOn: false
    property string loopMode: "None"

    readonly property bool isPlaying: status === "Playing"

    SystemExec {
        id: mediaExec
        onFinished: function(cmd, stdout) {
            if (!stdout) return;
            try {
                var d = JSON.parse(stdout);
                if (!d || !d.ok) return;
                mediaRoot.active = Boolean(d.active && (d.title || d.artist || d.status !== "Stopped"));
                mediaRoot.status = String(d.status || "Stopped");
                mediaRoot.player = String(d.player || "");
                mediaRoot.title = String(d.title || "");
                mediaRoot.artist = String(d.artist || "");
                mediaRoot.album = String(d.album || "");
                mediaRoot.artUrl = String(d.artUrl || "");
                mediaRoot.shuffleOn = Boolean(d.shuffle);
                mediaRoot.loopMode = String(d.loop || "None");
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(1000, Number(Plasmoid.configuration.mediaPollMs) || 2500)
        repeat: true
        running: mediaRoot.visible && mediaExec.available
        triggeredOnStart: true
        onTriggered: mediaExec.run(["media"])
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: hud.uiLang === "en" ? "MEDIA CONTROLLER" : "ORTAM DENETLEYİCİSİ"
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
            }
            Text {
                visible: mediaRoot.player.length > 0
                text: mediaRoot.player
                color: hud.palette.accent
                font.pixelSize: hud.fs(11)
                font.bold: true
            }
        }

        Item { Layout.fillHeight: true }

        // Album art / Idle disc placeholder
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Item { Layout.fillWidth: !mediaRoot.active && mediaRoot.width >= 300 }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowArt !== false
                width: mediaRoot.height < 220 ? 54 : 74
                height: mediaRoot.height < 220 ? 54 : 74
                radius: 10
                color: hud.palette.rowAlt
                border.width: 1
                border.color: mediaRoot.isPlaying ? Theme.rgba(hud.palette.accent, 0.55) : hud.palette.cardBorder
                clip: true
                Layout.alignment: Qt.AlignHCenter

                Image {
                    anchors.fill: parent
                    source: mediaRoot.artUrl
                    fillMode: Image.PreserveAspectCrop
                    visible: mediaRoot.artUrl.length > 0 && status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: !(mediaRoot.artUrl.length > 0)
                    text: mediaRoot.isPlaying ? "♪" : "◉"
                    color: mediaRoot.isPlaying ? hud.palette.accent : hud.palette.textMuted
                    font.pixelSize: mediaRoot.height < 220 ? 28 : 38
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                visible: mediaRoot.active || mediaRoot.width >= 260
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
            }
            Item { Layout.fillWidth: !mediaRoot.active && mediaRoot.width >= 300 }
        }

        Item { Layout.fillHeight: true }

        // Transport controls (Shuffle, Prev, Play/Pause, Next, Repeat)
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item { Layout.fillWidth: true }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowExtraControls !== false
                width: 34; height: 34; radius: 8
                color: mediaRoot.shuffleOn ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                border.width: mediaRoot.shuffleOn ? 1 : 0
                border.color: hud.palette.accent
                Text { anchors.centerIn: parent; text: "⇄"; color: mediaRoot.shuffleOn ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(16) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaExec.run(["media-cmd", "shuffle"]) }
            }

            Rectangle {
                width: 38; height: 38; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                Text { anchors.centerIn: parent; text: "⏮"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(16) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaExec.run(["media-cmd", "prev"]) }
            }

            Rectangle {
                width: 46; height: 40; radius: 10
                color: mediaRoot.isPlaying ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.20)
                border.width: 1; border.color: hud.palette.accent
                Text { anchors.centerIn: parent; text: mediaRoot.isPlaying ? "⏸" : "▶"; color: mediaRoot.isPlaying ? hud.palette.onAccent : hud.palette.accent; font.pixelSize: hud.fs(18); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaExec.run(["media-cmd", "playpause"]) }
            }

            Rectangle {
                width: 38; height: 38; radius: 8
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                Text { anchors.centerIn: parent; text: "⏭"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(16) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaExec.run(["media-cmd", "next"]) }
            }

            Rectangle {
                visible: Plasmoid.configuration.mediaShowExtraControls !== false
                width: 34; height: 34; radius: 8
                color: mediaRoot.loopMode !== "None" ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                border.width: mediaRoot.loopMode !== "None" ? 1 : 0
                border.color: hud.palette.accent
                Text { anchors.centerIn: parent; text: mediaRoot.loopMode === "Track" ? "↻¹" : "↻"; color: mediaRoot.loopMode !== "None" ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(15) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mediaExec.run(["media-cmd", "loop"]) }
            }

            Item { Layout.fillWidth: true }
        }
    }
}
