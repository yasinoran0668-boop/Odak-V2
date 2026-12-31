import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: audioRoot
    required property var hud

    property int subTab: 0 // 0 = Aygıtlar, 1 = Uygulamalar
    property bool allowBoost: Boolean(Plasmoid.configuration.audioBoostDefault)
    property var sinks: []
    property var sources: []
    property var apps: []
    property bool userSliding: false

    readonly property int maxVol: allowBoost ? 150 : 100

    function friendlyName(raw) {
        var s = String(raw || "");
        if (s.length > 34) return s.slice(0, 33) + "…";
        return s;
    }

    SystemExec {
        id: audioExec
        onFinished: function(cmd, stdout) {
            if (!stdout || audioRoot.userSliding) return;
            try {
                var d = JSON.parse(stdout);
                if (!d || !d.ok) return;
                audioRoot.sinks = Array.isArray(d.sinks) ? d.sinks : [];
                audioRoot.sources = Array.isArray(d.sources) ? d.sources : [];
                audioRoot.apps = Array.isArray(d.apps) ? d.apps : [];
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(1000, Number(Plasmoid.configuration.audioPollMs) || 2500)
        repeat: true
        running: audioRoot.visible && audioExec.available && !audioRoot.userSliding
        triggeredOnStart: true
        onTriggered: audioExec.run(["audio"])
    }

    readonly property var deviceRows: {
        var out = [];
        var i;
        for (i = 0; i < sinks.length; i++) {
            out.push({ kind: "sink", id: sinks[i].id, label: sinks[i].label, volume: sinks[i].volume, muted: sinks[i].muted, icon: sinks[i].muted ? "🔇" : "🔊" });
        }
        if (Plasmoid.configuration.audioShowSources !== false) {
            for (i = 0; i < sources.length; i++) {
                out.push({ kind: "source", id: sources[i].id, label: sources[i].label, volume: sources[i].volume, muted: sources[i].muted, icon: sources[i].muted ? "🚫" : "🎤" });
            }
        }
        return out;
    }

    readonly property var activeRows: subTab === 0 ? deviceRows : apps

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: Plasmoid.configuration.audioShowAppsTab !== false
                    ? [
                        { idx: 0, l: hud.uiLang === "en" ? "Devices" : "Aygıtlar" },
                        { idx: 1, l: hud.uiLang === "en" ? "Apps" : "Uygulamalar" }
                    ]
                    : [{ idx: 0, l: hud.uiLang === "en" ? "Devices" : "Aygıtlar" }]
                delegate: Rectangle {
                    required property var modelData
                    height: 26
                    width: tabTxt.implicitWidth + 18
                    radius: 6
                    color: audioRoot.subTab === modelData.idx ? Theme.rgba(hud.palette.accent, 0.16) : "transparent"
                    border.width: audioRoot.subTab === modelData.idx ? 1 : 0
                    border.color: hud.palette.accent
                    Text {
                        id: tabTxt
                        anchors.centerIn: parent
                        text: modelData.l
                        color: audioRoot.subTab === modelData.idx ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: audioRoot.subTab = modelData.idx
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "⚙"
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(14)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: audioExec.run(["launch", "audio"])
                }
            }
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: audioRoot.width - 24
                spacing: 8

                Text {
                    visible: audioRoot.activeRows.length === 0
                    text: audioRoot.subTab === 0
                        ? (hud.uiLang === "en" ? "No audio devices found" : "Ses aygıtı bulunamadı")
                        : (hud.uiLang === "en" ? "No apps playing audio" : "Ses çalan uygulama yok")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    Layout.fillWidth: true
                }

                Repeater {
                    model: audioRoot.activeRows
                    delegate: ColumnLayout {
                        id: rowWrap
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: audioRoot.friendlyName(rowWrap.modelData.label)
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "%" + Math.round(Number(rowWrap.modelData.volume || 0))
                                color: Number(rowWrap.modelData.volume || 0) > 100 ? "#F59E0B" : hud.palette.textSecondary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                font.family: "monospace"
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                width: 28; height: 24; radius: 6
                                color: rowWrap.modelData.muted ? Qt.rgba(0.9, 0.25, 0.25, 0.25) : hud.palette.buttonBg
                                Text {
                                    anchors.centerIn: parent
                                    text: rowWrap.modelData.icon || (rowWrap.modelData.muted ? "🔇" : "🔊")
                                    font.pixelSize: hud.fs(13)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: audioExec.run(["audio-mute", String(rowWrap.modelData.kind || "app"), String(rowWrap.modelData.id)])
                                }
                            }

                            QQC2.Slider {
                                id: volSlider
                                Layout.fillWidth: true
                                from: 0
                                to: audioRoot.maxVol
                                stepSize: 2
                                value: Math.min(audioRoot.maxVol, Number(rowWrap.modelData.volume || 0))
                                onPressedChanged: {
                                    audioRoot.userSliding = pressed;
                                    if (!pressed) {
                                        audioExec.run(["audio-vol", String(rowWrap.modelData.kind || "app"), String(rowWrap.modelData.id), String(Math.round(value))]);
                                    }
                                }
                                onMoved: {
                                    if (pressed) {
                                        audioExec.run(["audio-vol", String(rowWrap.modelData.kind || "app"), String(rowWrap.modelData.id), String(Math.round(value))]);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // "Sesi sonuna kadar aç" boost switch (0-150%)
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                width: 34; height: 18; radius: 9
                color: audioRoot.allowBoost ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: audioRoot.allowBoost ? hud.palette.accent : hud.palette.cardBorder
                Rectangle {
                    width: 14; height: 14; radius: 7
                    y: 2
                    x: audioRoot.allowBoost ? 18 : 2
                    color: audioRoot.allowBoost ? hud.palette.onAccent : hud.palette.textSecondary
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: audioRoot.allowBoost = !audioRoot.allowBoost
                }
            }
            Text {
                text: hud.uiLang === "en" ? "Raise maximum volume (150%)" : "Sesi sonuna kadar aç (%150)"
                color: hud.palette.textSecondary
                font.pixelSize: hud.fs(12)
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }
    }
}
