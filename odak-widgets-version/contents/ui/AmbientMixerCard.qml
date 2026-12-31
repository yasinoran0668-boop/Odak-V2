import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: mixRoot
    required property var hud

    property var volumes: ({ rain: 0, cafe: 0, fireplace: 0, white: 0, brown: 0 })
    property int activeCount: 0
    property bool syncingState: false

    readonly property var channels: [
        { id: "rain",      icon: "🌧", label: hud.uiLang === "en" ? "Rain" : "Yağmur" },
        { id: "cafe",      icon: "☕", label: hud.uiLang === "en" ? "Cafe" : "Kafe" },
        { id: "fireplace", icon: "🔥", label: hud.uiLang === "en" ? "Fireplace" : "Şömine" },
        { id: "white",     icon: "〰", label: hud.uiLang === "en" ? "White Noise" : "Beyaz Gürültü" },
        { id: "brown",     icon: "🌊", label: hud.uiLang === "en" ? "Brown Noise" : "Kahverengi Gürültü" }
    ]

    function applyChannelVol(chId, val) {
        var next = Object.assign({}, volumes);
        next[chId] = Math.max(0, Math.min(100, Math.round(Number(val) || 0)));
        volumes = next;
        if (!syncingState) mixDebounce.restart();
    }

    function applyPreset(presetVols) {
        mixDebounce.stop();
        var next = { rain: 0, cafe: 0, fireplace: 0, white: 0, brown: 0 };
        for (var k in presetVols) {
            if (next.hasOwnProperty(k)) next[k] = Number(presetVols[k]) || 0;
        }
        volumes = next;
        if (mixExec.available) mixExec.run(["ambient-set", JSON.stringify(next)]);
    }

    SystemExec {
        id: mixExec
        onAvailableChanged: {
            if (available && mixRoot.visible) mixExec.run(["ambient-state"]);
        }
        onFinished: function(cmd, stdout) {
            if (!stdout) return;
            var d = Format.safeJsonParse(stdout, null);
            if (!d || !d.ok) return;
            if (cmd.indexOf("ambient-state") >= 0 && d.volumes) {
                mixRoot.syncingState = true;
                mixRoot.volumes = {
                    rain: Number(d.volumes.rain) || 0,
                    cafe: Number(d.volumes.cafe) || 0,
                    fireplace: Number(d.volumes.fireplace) || 0,
                    white: Number(d.volumes.white) || 0,
                    brown: Number(d.volumes.brown) || 0
                };
                mixRoot.activeCount = Number(d.activeCount) || 0;
                mixRoot.syncingState = false;
            } else if (cmd.indexOf("ambient-set") >= 0) {
                mixRoot.activeCount = Number(d.activeCount) || 0;
            }
        }
    }

    Timer {
        id: mixDebounce
        interval: 180
        repeat: false
        onTriggered: {
            if (mixExec.available) mixExec.run(["ambient-set", JSON.stringify(mixRoot.volumes)]);
        }
    }

    onVisibleChanged: {
        if (visible && mixExec.available) mixExec.run(["ambient-state"]);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.tr("MIXER") + (mixRoot.activeCount > 0 ? (" · " + mixRoot.activeCount) : "")
                color: mixRoot.activeCount > 0 ? hud.palette.accent : hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Rectangle {
                height: 24
                width: stopAllTxt.implicitWidth + 12
                radius: 6
                color: mixRoot.activeCount > 0 ? Qt.rgba(0.95, 0.3, 0.3, 0.18) : hud.palette.buttonBg
                border.width: 1
                border.color: mixRoot.activeCount > 0 ? "#F87171" : hud.palette.cardBorder
                Text {
                    id: stopAllTxt
                    anchors.centerIn: parent
                    text: hud.uiLang === "en" ? "Mute All" : "Tümünü Durdur"
                    color: mixRoot.activeCount > 0 ? "#F87171" : hud.palette.textMuted
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mixRoot.applyPreset({})
                }
            }
        }

        // Quick Mix Presets
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: [
                    { label: hud.uiLang === "en" ? "Rain Focus" : "Yağmur Odak", vals: { rain: 65, brown: 25 } },
                    { label: hud.uiLang === "en" ? "Library" : "Kütüphane", vals: { cafe: 45, rain: 20 } },
                    { label: hud.uiLang === "en" ? "Cozy Fire" : "Şömine", vals: { fireplace: 65, rain: 25 } },
                    { label: hud.uiLang === "en" ? "Deep Brown" : "Derin Odak", vals: { brown: 70 } }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 24
                    radius: 6
                    color: Theme.rgba(hud.palette.accent, 0.12)
                    border.width: 1
                    border.color: Theme.rgba(hud.palette.accent, 0.30)
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(10)
                        font.bold: true
                        elide: Text.ElideRight
                        width: parent.width - 8
                        horizontalAlignment: Text.AlignHCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mixRoot.applyPreset(modelData.vals)
                    }
                }
            }
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: mixRoot.channels
                    delegate: Rectangle {
                        required property var modelData
                        readonly property int curVol: Number(mixRoot.volumes[modelData.id]) || 0
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: curVol > 0 ? Theme.rgba(hud.palette.accent, 0.12) : hud.palette.rowAlt
                        border.width: 1
                        border.color: curVol > 0 ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: modelData.icon
                                font.pixelSize: hud.fs(14)
                            }
                            Text {
                                text: modelData.label
                                color: curVol > 0 ? hud.palette.textPrimary : hud.palette.textSecondary
                                font.pixelSize: hud.fs(12)
                                font.bold: curVol > 0
                                Layout.preferredWidth: 112
                                elide: Text.ElideRight
                            }

                            QQC2.Slider {
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                stepSize: 5
                                value: curVol
                                onMoved: mixRoot.applyChannelVol(modelData.id, value)
                            }

                            Text {
                                Layout.preferredWidth: 36
                                horizontalAlignment: Text.AlignRight
                                text: curVol + "%"
                                color: curVol > 0 ? hud.palette.accent : hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                                font.bold: curVol > 0
                                font.family: "monospace"
                            }
                        }
                    }
                }
            }
        }
    }
}
