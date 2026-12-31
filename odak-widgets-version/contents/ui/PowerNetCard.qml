import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: pnRoot
    required property var hud

    property var battery: ({ present: false, percent: 0, status: "AC", minutesLeft: -1 })
    property var powerProfile: ({ available: false, active: "balanced", profiles: [] })
    property var bluetooth: ({ available: false, powered: false, devices: [] })
    property var network: ({ ssid: "", signal: 0, iface: "", rxBps: 0, txBps: 0 })
    property bool inFlight: false
    property string btBusyMac: ""

    function formatSpeed(bps) {
        var b = Math.max(0, Number(bps) || 0);
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s";
        return Math.round(b / 1024) + " KB/s";
    }

    function pollPowerNet() {
        if (!pnExec.available || inFlight) return;
        inFlight = true;
        pnExec.run(["powernet"]);
    }

    SystemExec {
        id: pnExec
        onAvailableChanged: {
            if (available && pnRoot.visible) pnRoot.pollPowerNet();
        }
        onFinished: function(cmd, stdout) {
            pnRoot.inFlight = false;
            if (cmd.indexOf("powernet-profile") >= 0 || cmd.indexOf("bt-toggle") >= 0) {
                pnRoot.btBusyMac = "";
                pnRoot.pollPowerNet();
                return;
            }
            if (!stdout) return;
            var d = Format.safeJsonParse(stdout, null);
            if (!d || !d.ok) return;
            if (cmd.indexOf("'powernet'") >= 0) {
                if (d.battery) pnRoot.battery = d.battery;
                if (d.powerProfile) pnRoot.powerProfile = d.powerProfile;
                if (d.bluetooth) pnRoot.bluetooth = d.bluetooth;
                if (d.network) pnRoot.network = d.network;
            }
        }
    }

    onVisibleChanged: {
        if (visible) pollPowerNet();
    }
    Component.onCompleted: {
        if (visible) pollPowerNet();
    }

    Timer {
        interval: 4000
        running: pnRoot.visible && pnExec.available
        repeat: true
        onTriggered: pnRoot.pollPowerNet()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                text: hud.tr("POWERNET")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Rectangle {
                width: 26
                height: 26
                radius: 6
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(14)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pnRoot.pollPowerNet()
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
                spacing: 8

                // Battery + Power Profile card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: pwrCol.implicitHeight + 16
                    radius: 8
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        id: pwrCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: pnRoot.battery.present
                                    ? ((pnRoot.battery.status === "Charging" ? "⚡ " : "🔋 ") + pnRoot.battery.percent + "% · " + pnRoot.battery.status)
                                    : (hud.uiLang === "en" ? "🔌 AC Desktop Power" : "🔌 AC Şebeke Gücü")
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: pnRoot.battery.present && pnRoot.battery.minutesLeft > 0
                                text: {
                                    var m = Number(pnRoot.battery.minutesLeft) || 0;
                                    var h = Math.floor(m / 60);
                                    var rm = m % 60;
                                    return h > 0 ? (h + "s " + rm + "dk") : (rm + " dk");
                                }
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(11)
                                font.bold: true
                                font.family: "monospace"
                            }
                        }

                        RowLayout {
                            visible: pnRoot.powerProfile.available
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: [
                                    { id: "power-saver", label: hud.uiLang === "en" ? "Saver" : "Tasarruf" },
                                    { id: "balanced",    label: hud.uiLang === "en" ? "Balanced" : "Dengeli" },
                                    { id: "performance", label: hud.uiLang === "en" ? "Perf" : "Performans" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: String(pnRoot.powerProfile.active || "") === modelData.id
                                    Layout.fillWidth: true
                                    height: 26
                                    radius: 6
                                    color: active ? hud.palette.accent : hud.palette.buttonBg
                                    border.width: 1
                                    border.color: active ? hud.palette.accent : hud.palette.cardBorder
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: active ? hud.palette.onAccent : hud.palette.textSecondary
                                        font.pixelSize: hud.fs(11)
                                        font.bold: active
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pnExec.run(["powernet-profile", modelData.id])
                                    }
                                }
                            }
                        }
                    }
                }

                // Network Speed & Wi-Fi
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: netRow.implicitHeight + 14
                    radius: 8
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    RowLayout {
                        id: netRow
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8
                        Text {
                            text: pnRoot.network.ssid
                                ? ("📶 " + pnRoot.network.ssid + " (" + pnRoot.network.signal + "%)")
                                : ("🌐 " + (pnRoot.network.iface || (hud.uiLang === "en" ? "Network" : "Ağ")))
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "↓ " + pnRoot.formatSpeed(pnRoot.network.rxBps)
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                            font.family: "monospace"
                        }
                        Text {
                            text: "↑ " + pnRoot.formatSpeed(pnRoot.network.txBps)
                            color: hud.palette.textSecondary
                            font.pixelSize: hud.fs(11)
                            font.family: "monospace"
                        }
                    }
                }

                // Bluetooth Paired Devices
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: btCol.implicitHeight + 14
                    radius: 8
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        id: btCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Bluetooth (" + (pnRoot.bluetooth.powered ? (hud.uiLang === "en" ? "On" : "Açık") : (hud.uiLang === "en" ? "Off" : "Kapalı")) + ")"
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                                font.bold: true
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            visible: !pnRoot.bluetooth.devices || pnRoot.bluetooth.devices.length === 0
                            text: hud.uiLang === "en" ? "No paired Bluetooth devices found." : "Eşleşmiş Bluetooth cihazı bulunamadı."
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(11)
                        }

                        Repeater {
                            model: pnRoot.bluetooth.devices || []
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6
                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: modelData.connected ? "#22C55E" : hud.palette.textMuted
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: String(modelData.name || modelData.mac || "")
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(12)
                                    font.bold: Boolean(modelData.connected)
                                    elide: Text.ElideRight
                                }
                                Rectangle {
                                    height: 24
                                    width: btBtnTxt.implicitWidth + 14
                                    radius: 6
                                    color: modelData.connected ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                                    border.width: 1
                                    border.color: modelData.connected ? hud.palette.accent : hud.palette.cardBorder
                                    Text {
                                        id: btBtnTxt
                                        anchors.centerIn: parent
                                        text: pnRoot.btBusyMac === String(modelData.mac)
                                            ? "..."
                                            : (modelData.connected
                                                ? (hud.uiLang === "en" ? "Disconnect" : "Kes")
                                                : (hud.uiLang === "en" ? "Connect" : "Bağlan"))
                                        color: modelData.connected ? hud.palette.accent : hud.palette.textPrimary
                                        font.pixelSize: hud.fs(10)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            pnRoot.btBusyMac = String(modelData.mac);
                                            pnExec.run(["bt-toggle", String(modelData.mac), modelData.connected ? "disconnect" : "connect"]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
