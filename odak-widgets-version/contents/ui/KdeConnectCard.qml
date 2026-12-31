import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: kcRoot
    required property var hud

    property var devices: []

    SystemExec {
        id: kcExec
        onFinished: function(cmd, stdout) {
            if (!stdout) return;
            try {
                var d = JSON.parse(stdout);
                if (d && d.ok && Array.isArray(d.devices)) {
                    kcRoot.devices = d.devices;
                }
            } catch (e) {}
        }
    }

    Timer {
        interval: Math.max(5000, Number(Plasmoid.configuration.kdeConnectPollMs) || 6000)
        repeat: true
        running: kcRoot.visible && kcExec.available
        triggeredOnStart: true
        onTriggered: kcExec.run(["kdeconnect"])
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "KDE CONNECT"
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
            }
            Text {
                text: (hud.uiLang === "en" ? "Open" : "Aç") + " ↗"
                color: hud.palette.accent
                font.pixelSize: hud.fs(11)
                font.bold: true
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: kcExec.run(["launch", "kdeconnect"])
                }
            }
        }

        Text {
            visible: kcRoot.devices.length === 0
            text: hud.uiLang === "en"
                ? "No reachable paired devices. Pair a phone in KDE Connect."
                : "Bağlı cihaz yok. KDE Connect üzerinden telefonunu eşleştir."
            color: hud.palette.textMuted
            font.pixelSize: hud.fs(12)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Repeater {
            model: kcRoot.devices
            delegate: Rectangle {
                id: devCard
                required property var modelData
                Layout.fillWidth: true
                height: 52
                radius: 8
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8
                    Text { text: "📱"; font.pixelSize: hud.fs(18) }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: devCard.modelData.name
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: Plasmoid.configuration.kdeConnectShowBattery !== false
                            text: Number(devCard.modelData.battery) >= 0
                                ? ((devCard.modelData.charging ? "⚡ " : "🔋 ") + "%" + devCard.modelData.battery)
                                : (hud.uiLang === "en" ? "Connected" : "Bağlı")
                            color: devCard.modelData.charging ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(11)
                        }
                    }
                    Rectangle {
                        height: 28; width: ringTxt.implicitWidth + 16; radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.16)
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.50)
                        Text {
                            id: ringTxt
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? "Ring" : "Çaldır"
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: kcExec.run(["kdeconnect-ring", String(devCard.modelData.id)])
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
