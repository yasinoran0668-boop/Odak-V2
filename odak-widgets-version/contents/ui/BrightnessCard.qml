import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: brRoot
    required property var hud

    property var displays: []
    property bool nlRunning: false
    property int nlTempK: 3500
    property string colorScheme: "BreezeDark"
    property bool isDark: true
    property string slidingId: ""
    property var livePct: ({})
    property bool inFlight: false
    property double lastStartMs: 0

    function displayPct(item) {
        var id = String(item.id || "");
        if (slidingId === id && livePct[id] !== undefined) {
            return Math.round(Number(livePct[id]));
        }
        return Math.round(Number(item.percent || 0));
    }

    SystemExec {
        id: brExec
        onFinished: function(cmd, stdout) {
            brRoot.inFlight = false;
            if (!stdout) return;
            try {
                var d = JSON.parse(stdout);
                if (!d || !d.ok) return;
                if (brRoot.slidingId === "") {
                    brRoot.displays = Array.isArray(d.displays) ? d.displays : [];
                }
                if (d.nightLight) {
                    brRoot.nlRunning = Boolean(d.nightLight.running);
                    brRoot.nlTempK = Number(d.nightLight.tempK) || 3500;
                }
                if (d.colorScheme) brRoot.colorScheme = String(d.colorScheme);
                brRoot.isDark = Boolean(d.isDark);
            } catch (e) {}
        }
    }

    readonly property bool forceDdc: Boolean(Plasmoid.configuration.powerEnableDdcFallback)
    readonly property int stepPct: Math.max(1, Number(Plasmoid.configuration.powerStep) || 5)
    readonly property string osdFlag: Boolean(Plasmoid.configuration.powerSilentOsd) ? "1" : "0"
    readonly property string darkScheme: String(Plasmoid.configuration.powerDarkScheme || "BreezeDark")
    readonly property string lightScheme: String(Plasmoid.configuration.powerLightScheme || "BreezeLight")

    function pollPower(force) {
        var now = Date.now();
        if (!force && (brRoot.slidingId !== "" || (brRoot.inFlight && now - brRoot.lastStartMs < 5000))) return;
        brRoot.inFlight = true;
        brRoot.lastStartMs = now;
        var args = ["power"];
        if (forceDdc) args.push("ddc");
        if (force) args.push("refresh");
        brExec.run(args);
    }

    Timer {
        interval: Math.max(2000, Number(Plasmoid.configuration.powerPollMs) || 4000)
        repeat: true
        running: brRoot.visible && brExec.available && brRoot.slidingId === ""
        triggeredOnStart: true
        onTriggered: brRoot.pollPower(false)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: (hud.uiLang === "en" ? "BRIGHTNESS & COLOR" : "PARLAKLIK VE RENK") + (brRoot.displays.length > 0 ? (" (" + brRoot.displays.length + ")") : "")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: "↻"
                color: hud.palette.accent
                font.pixelSize: hud.fs(14)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: brRoot.pollPower(true)
                }
            }
        }

        // Scrollable multi-monitor brightness list (supports 3+ monitors independently!)
        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 60
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: Math.max(100, parent.width)
                spacing: 6

                Repeater {
                    model: brRoot.displays
                    delegate: ColumnLayout {
                        id: dispRow
                        required property var modelData
                        readonly property string dispId: String(modelData.id || "")
                        Layout.fillWidth: true
                        spacing: 1
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: (dispRow.modelData.isInternal ? "💻 " : "🖥 ") + dispRow.modelData.label
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: "%" + brRoot.displayPct(dispRow.modelData)
                                color: brRoot.slidingId === dispRow.dispId ? hud.palette.accent : hud.palette.textSecondary
                                font.pixelSize: hud.fs(11)
                                font.bold: true
                                font.family: "monospace"
                            }
                        }
                        QQC2.Slider {
                            id: bSlider
                            Layout.fillWidth: true
                            implicitHeight: 22
                            from: 5
                            to: 100
                            stepSize: brRoot.stepPct
                            value: brRoot.displayPct(dispRow.modelData)
                            onMoved: {
                                var next = Object.assign({}, brRoot.livePct);
                                next[dispRow.dispId] = Math.round(value);
                                brRoot.livePct = next;
                            }
                            onPressedChanged: {
                                if (pressed) {
                                    brRoot.slidingId = dispRow.dispId;
                                    var next = Object.assign({}, brRoot.livePct);
                                    next[dispRow.dispId] = Math.round(value);
                                    brRoot.livePct = next;
                                } else {
                                    var targetPct = Math.round(value);
                                    brRoot.slidingId = "";
                                    brRoot.inFlight = true;
                                    brRoot.lastStartMs = Date.now();
                                    var cmdArgs = ["power-bright", dispRow.dispId, String(targetPct), brRoot.osdFlag];
                                    if (brRoot.forceDdc) cmdArgs.push("ddc");
                                    brExec.run(cmdArgs);
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: brRoot.displays.length === 0
                    text: hud.uiLang === "en" ? "No controllable backlight detected" : "Kontrol edilebilir ekran parlaklığı bulunamadı"
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(11)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        Rectangle {
            visible: Plasmoid.configuration.powerShowNightLight !== false || Plasmoid.configuration.powerShowTheme !== false
            Layout.fillWidth: true
            height: 1
            color: hud.palette.cardBorder
        }

        // Night Light row
        RowLayout {
            visible: Plasmoid.configuration.powerShowNightLight !== false
            Layout.fillWidth: true
            spacing: 8
            Text { text: "◔"; color: brRoot.nlRunning ? "#F59E0B" : hud.palette.textMuted; font.pixelSize: hud.fs(18) }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: hud.uiLang === "en" ? "Night Light" : "Gece Işığı"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Text {
                        text: (brRoot.nlRunning ? (hud.uiLang === "en" ? "On " : "Açık ") : (hud.uiLang === "en" ? "Off " : "Kapalı ")) + brRoot.nlTempK + " K"
                        color: brRoot.nlRunning ? "#F59E0B" : hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        font.family: "monospace"
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        width: 34; height: 18; radius: 9
                        color: brRoot.nlRunning ? hud.palette.accent : hud.palette.buttonBg
                        border.width: 1
                        border.color: brRoot.nlRunning ? hud.palette.accent : hud.palette.cardBorder
                        Rectangle {
                            width: 14; height: 14; radius: 7
                            y: 2; x: brRoot.nlRunning ? 18 : 2
                            color: brRoot.nlRunning ? hud.palette.onAccent : hud.palette.textSecondary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: brExec.run(["power-night"])
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 22; width: cfgNlTxt.implicitWidth + 12; radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1; border.color: hud.palette.cardBorder
                        Text { id: cfgNlTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Configure…" : "Yapılandır…"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: brExec.run(["launch", "night"]) }
                    }
                }
            }
        }

        // Theme dark/light row
        RowLayout {
            visible: Plasmoid.configuration.powerShowTheme !== false
            Layout.fillWidth: true
            spacing: 8
            Text { text: "◐"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(18) }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: hud.uiLang === "en" ? "Theme" : "Tema"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Text {
                        text: brRoot.colorScheme
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        width: 34; height: 18; radius: 9
                        color: brRoot.isDark ? hud.palette.accent : hud.palette.buttonBg
                        border.width: 1
                        border.color: brRoot.isDark ? hud.palette.accent : hud.palette.cardBorder
                        Rectangle {
                            width: 14; height: 14; radius: 7
                            y: 2; x: brRoot.isDark ? 18 : 2
                            color: brRoot.isDark ? hud.palette.onAccent : hud.palette.textSecondary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: brExec.run(["power-theme", brRoot.isDark ? "light" : "dark", brRoot.darkScheme, brRoot.lightScheme])
                        }
                    }
                    Text {
                        text: hud.uiLang === "en" ? "Dark Mode" : "Koyu Kip"
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 22; width: cfgThTxt.implicitWidth + 12; radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1; border.color: hud.palette.cardBorder
                        Text { id: cfgThTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Configure…" : "Yapılandır…"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: brExec.run(["launch", "theme"]) }
                    }
                }
            }
        }
    }
}
