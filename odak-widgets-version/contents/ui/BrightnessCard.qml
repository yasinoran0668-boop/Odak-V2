import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Item {
    id: brRoot
    required property var hud

    property var displays: []
    property bool nlRunning: false
    property int nlTempK: 3500
    property string colorScheme: "BreezeDark"
    property bool isDark: true
    property bool userSliding: false

    SystemExec {
        id: brExec
        onFinished: function(cmd, stdout) {
            if (!stdout || brRoot.userSliding) return;
            try {
                var d = JSON.parse(stdout);
                if (!d || !d.ok) return;
                brRoot.displays = Array.isArray(d.displays) ? d.displays : [];
                if (d.nightLight) {
                    brRoot.nlRunning = Boolean(d.nightLight.running);
                    brRoot.nlTempK = Number(d.nightLight.tempK) || 3500;
                }
                if (d.colorScheme) brRoot.colorScheme = String(d.colorScheme);
                brRoot.isDark = Boolean(d.isDark);
            } catch (e) {}
        }
    }

    Timer {
        interval: 4000
        repeat: true
        running: brRoot.visible && brExec.available && !brRoot.userSliding
        triggeredOnStart: true
        onTriggered: brExec.run(["power"])
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Text {
            text: hud.uiLang === "en" ? "BRIGHTNESS & COLOR" : "PARLAKLIK VE RENK"
            color: hud.palette.textMuted
            font.pixelSize: hud.fs(12)
            font.bold: true
            font.letterSpacing: 1
        }

        // Display brightness sliders
        Repeater {
            model: brRoot.displays
            delegate: ColumnLayout {
                id: dispRow
                required property var modelData
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "🖥  " + dispRow.modelData.label
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        text: (hud.uiLang === "en" ? "Brightness " : "Parlaklık ") + "%" + dispRow.modelData.percent
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                        font.family: "monospace"
                    }
                }
                QQC2.Slider {
                    Layout.fillWidth: true
                    from: 5
                    to: 100
                    stepSize: 5
                    value: Number(dispRow.modelData.percent || 100)
                    onPressedChanged: {
                        brRoot.userSliding = pressed;
                        if (!pressed) {
                            brExec.run(["power-bright", String(dispRow.modelData.id), String(Math.round(value))]);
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

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: hud.palette.cardBorder
        }

        // Night Light row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { text: "◔"; color: brRoot.nlRunning ? "#F59E0B" : hud.palette.textMuted; font.pixelSize: hud.fs(20) }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: hud.uiLang === "en" ? "Night Light" : "Gece Işığı"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(13)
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
                        height: 24; width: cfgNlTxt.implicitWidth + 14; radius: 6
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
            Layout.fillWidth: true
            spacing: 8
            Text { text: "◐"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(20) }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: hud.uiLang === "en" ? "Theme" : "Tema"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(13)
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
                            onClicked: brExec.run(["power-theme", brRoot.isDark ? "light" : "dark"])
                        }
                    }
                    Text {
                        text: hud.uiLang === "en" ? "Dark Mode" : "Koyu Kip"
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 24; width: cfgThTxt.implicitWidth + 14; radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1; border.color: hud.palette.cardBorder
                        Text { id: cfgThTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Configure…" : "Yapılandır…"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: brExec.run(["launch", "theme"]) }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
