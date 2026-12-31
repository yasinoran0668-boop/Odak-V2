import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: sysRoot
    required property var hud

    property var latest: null
    property int overridePollMs: 0
    readonly property int pollMs: overridePollMs > 0 ? overridePollMs : Math.max(500, Number(Plasmoid.configuration.sysmonPollMs) || 1000)
    readonly property int maxSamples: Math.max(20, Math.min(80, Number(Plasmoid.configuration.sysmonSamples) || 40))
    readonly property int cfgCols: Number(Plasmoid.configuration.sysmonColumns) || 0
    readonly property bool showGrid: Plasmoid.configuration.sysmonShowGrid !== false
    readonly property bool showFill: Plasmoid.configuration.sysmonShowFill !== false
    readonly property bool showScale: Plasmoid.configuration.sysmonShowScale !== false
    property bool inFlight: false
    property double lastStartMs: 0
    property var history: ({
        cpuPct: [], cpuTemp: [], cpuFreqGhz: [], dlBps: [],
        gpuPct: [], gpuTemp: [], gpuFreqMhz: [], ulBps: [],
        memPct: [], swapPct: [], dlTotalGb: [], diskPct: []
    })
    property int pollTick: 0

    function cycleSpeed() {
        var cur = pollMs;
        if (cur <= 500) overridePollMs = 1000;
        else if (cur <= 1000) overridePollMs = 2000;
        else overridePollMs = 500;
        Plasmoid.configuration.sysmonPollMs = overridePollMs;
    }

    function pushSeries(key, val) {
        var arr = (history[key] || []).slice();
        arr.push(Number(val) || 0);
        if (arr.length > maxSamples) arr = arr.slice(arr.length - maxSamples);
        history[key] = arr;
    }

    function fmtRate(bps) {
        var b = Number(bps) || 0;
        if (b >= 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MiB/sn";
        if (b >= 1024) return (b / 1024).toFixed(1) + " KiB/sn";
        return Math.round(b) + " B/sn";
    }

    function fmtBytes(bytes) {
        var b = Number(bytes) || 0;
        if (b >= 1024 * 1024 * 1024) return (b / (1024 * 1024 * 1024)).toFixed(2) + " GiB";
        if (b >= 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MiB";
        if (b >= 1024) return (b / 1024).toFixed(1) + " KiB";
        return Math.round(b) + " B";
    }

    readonly property var tiles: {
        var d = latest || {};
        var en = hud.uiLang === "en";
        var out = [];
        if (Plasmoid.configuration.sysmonShowCpu !== false) {
            out.push({ k: "cpuPct",     l: en ? "CPU USAGE" : "CPU İŞLEMCİ",   v: "%" + (Number(d.cpuPct || 0)).toFixed(1),       c: "#C026D3", max: 100, top: "%100", bot: "%0" });
            out.push({ k: "cpuTemp",    l: en ? "CPU TEMP" : "CPU SICAKLIK",   v: (Number(d.cpuTemp || 0)).toFixed(1) + " °C",     c: "#F59E0B", max: 95,  top: "95°C", bot: "0°C" });
            out.push({ k: "cpuFreqGhz", l: en ? "CPU FREQ" : "CPU FREKANS",    v: (Number(d.cpuFreqGhz || 0)).toFixed(2) + " GHz", c: "#6366F1", max: 5.5, top: "5.5G", bot: "0" });
        }
        if (Plasmoid.configuration.sysmonShowNet !== false) {
            out.push({ k: "dlBps",      l: en ? "DOWNLOAD" : "İNDİRME",        v: fmtRate(d.dlBps),                                c: "#10B981", max: 0,   top: "auto", bot: "0" });
        }
        if (Plasmoid.configuration.sysmonShowGpu !== false) {
            out.push({ k: "gpuPct",     l: en ? "GPU USAGE" : "GPU EKRAN",     v: "%" + (Number(d.gpuPct || 0)).toFixed(1),        c: "#22C55E", max: 100, top: "%100", bot: "%0" });
            out.push({ k: "gpuTemp",    l: en ? "GPU TEMP" : "GPU SICAKLIK",   v: (Number(d.gpuTemp || 0)).toFixed(0) + " °C",     c: "#D97706", max: 100, top: "100°", bot: "0°" });
            out.push({ k: "gpuFreqMhz", l: en ? "GPU FREQ" : "GPU FREKANS",    v: (Number(d.gpuFreqMhz || 0)) + " MHz",            c: "#818CF8", max: 0,   top: "auto", bot: "0" });
        }
        if (Plasmoid.configuration.sysmonShowNet !== false) {
            out.push({ k: "ulBps",      l: en ? "UPLOAD" : "YÜKLEME",          v: fmtRate(d.ulBps),                                c: "#3B82F6", max: 0,   top: "auto", bot: "0" });
        }
        if (Plasmoid.configuration.sysmonShowMem !== false) {
            out.push({ k: "memPct",     l: en ? "RAM" : "Fiziksel Bellek",     v: "%" + (Number(d.memPct || 0)).toFixed(1),        c: "#4F46E5", max: 100, top: "%100", bot: "%0" });
            out.push({ k: "swapPct",    l: en ? "SWAP" : "Takas Belleği",      v: "%" + (Number(d.swapPct || 0)).toFixed(1),       c: "#7C3AED", max: 100, top: "%100", bot: "%0" });
        }
        if (Plasmoid.configuration.sysmonShowNet !== false) {
            out.push({ k: "dlTotalGb",  l: en ? "TOTAL DL" : "İndirilen",      v: fmtBytes(d.dlTotalBytes),                        c: "#9333EA", max: 0,   top: "auto", bot: "0" });
        }
        if (Plasmoid.configuration.sysmonShowDisk !== false) {
            out.push({ k: "diskPct",    l: en ? "DISK (/)" : "Disk Kullanımı", v: "%" + (Number(d.diskPct || 0)).toFixed(1),       c: "#14B8A6", max: 100, top: "%100", bot: "%0" });
        }
        return out;
    }

    SystemExec {
        id: sysExec
        onFinished: function(cmd, stdout) {
            if (cmd.indexOf("odak-stats.sh") >= 0) {
                sysRoot.inFlight = false;
            }
            if (!stdout || cmd.indexOf("odak-stats.sh") < 0) return;
            try {
                var parsed = JSON.parse(stdout);
                if (!parsed || !parsed.ok) return;
                sysRoot.latest = parsed;
                sysRoot.pushSeries("cpuPct", parsed.cpuPct);
                sysRoot.pushSeries("cpuTemp", parsed.cpuTemp);
                sysRoot.pushSeries("cpuFreqGhz", parsed.cpuFreqGhz);
                sysRoot.pushSeries("dlBps", parsed.dlBps);
                sysRoot.pushSeries("gpuPct", parsed.gpuPct);
                sysRoot.pushSeries("gpuTemp", parsed.gpuTemp);
                sysRoot.pushSeries("gpuFreqMhz", parsed.gpuFreqMhz);
                sysRoot.pushSeries("ulBps", parsed.ulBps);
                sysRoot.pushSeries("memPct", parsed.memPct);
                sysRoot.pushSeries("swapPct", parsed.swapPct);
                sysRoot.pushSeries("dlTotalGb", (Number(parsed.dlTotalBytes || 0)) / (1024 * 1024));
                sysRoot.pushSeries("diskPct", parsed.diskPct);
                sysRoot.pollTick++;
            } catch (e) {}
        }
    }

    Timer {
        interval: sysRoot.pollMs
        repeat: true
        running: sysRoot.visible && sysExec.available
        triggeredOnStart: true
        onTriggered: {
            var now = Date.now();
            if (sysRoot.inFlight && (now - sysRoot.lastStartMs) < 3000) return;
            sysRoot.inFlight = true;
            sysRoot.lastStartMs = now;
            if (!sysExec.runSh()) sysRoot.inFlight = false;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: hud.uiLang === "en" ? "SYSTEM MONITOR" : "SİSTEM MONİTÖRÜ"
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
            }
            Rectangle {
                height: 20
                width: spdTxt.implicitWidth + 12
                radius: 5
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    id: spdTxt
                    anchors.centerIn: parent
                    text: (sysRoot.pollMs / 1000).toFixed(sysRoot.pollMs < 1000 ? 1 : 0) + "s"
                    color: hud.palette.textSecondary
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                    font.family: "monospace"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.cycleSpeed()
                }
            }
            Text {
                text: (hud.uiLang === "en" ? "Open" : "Aç") + " ↗"
                color: hud.palette.accent
                font.pixelSize: hud.fs(11)
                font.bold: true
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysExec.run(["launch", "sysmon"])
                }
            }
        }

        Text {
            visible: sysRoot.tiles.length === 0
            text: hud.uiLang === "en"
                ? "All sensor groups are hidden in Settings → System Monitor."
                : "Tüm sensör grupları Ayarlar → Sistem Monitörü bölümünden gizli."
            color: hud.palette.textMuted
            font.pixelSize: hud.fs(12)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        GridLayout {
            visible: sysRoot.tiles.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: sysRoot.cfgCols > 0 ? sysRoot.cfgCols : (sysRoot.width >= 560 ? 4 : (sysRoot.width >= 360 ? 3 : 2))
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: sysRoot.tiles
                delegate: ColumnLayout {
                    id: tileItem
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: 54
                    spacing: 2

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 5
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: Theme.rgba(hud.palette.cardBorder, 0.7)
                        clip: true

                        Canvas {
                            id: spark
                            anchors.fill: parent
                            anchors.margins: 2
                            property int tickRef: sysRoot.pollTick
                            property bool gridOn: sysRoot.showGrid
                            property bool fillOn: sysRoot.showFill
                            property color lineColor: tileItem.modelData.c
                            onTickRefChanged: requestPaint()
                            onGridOnChanged: requestPaint()
                            onFillOnChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                if (width < 10 || height < 10) return;

                                if (gridOn) {
                                    ctx.strokeStyle = "rgba(255,255,255,0.06)";
                                    ctx.lineWidth = 1;
                                    for (var g = 1; g <= 3; g++) {
                                        var gy = Math.round(height * g / 4) + 0.5;
                                        ctx.beginPath();
                                        ctx.moveTo(0, gy);
                                        ctx.lineTo(width, gy);
                                        ctx.stroke();
                                    }
                                }

                                var pts = sysRoot.history[tileItem.modelData.k] || [];
                                if (pts.length < 2) return;

                                var mx = Number(tileItem.modelData.max) || 0;
                                if (mx <= 0) {
                                    mx = 1;
                                    for (var j = 0; j < pts.length; j++) if (pts[j] > mx) mx = pts[j];
                                    mx *= 1.15;
                                }

                                var stepX = width / Math.max(1, sysRoot.maxSamples - 1);
                                var startX = width - (pts.length - 1) * stepX;

                                ctx.beginPath();
                                for (var i = 0; i < pts.length; i++) {
                                    var x = startX + i * stepX;
                                    var ratio = Math.max(0, Math.min(1, pts[i] / mx));
                                    var y = height - 2 - ratio * (height - 4);
                                    if (i === 0) ctx.moveTo(x, y);
                                    else ctx.lineTo(x, y);
                                }
                                ctx.lineJoin = "round";
                                ctx.lineCap = "round";
                                ctx.strokeStyle = String(lineColor);
                                ctx.lineWidth = 1.7;
                                ctx.stroke();

                                if (fillOn) {
                                    ctx.lineTo(startX + (pts.length - 1) * stepX, height);
                                    ctx.lineTo(startX, height);
                                    ctx.closePath();
                                    ctx.fillStyle = Theme.rgba(lineColor, 0.22);
                                    ctx.fill();
                                }
                            }
                        }

                        Text {
                            visible: sysExec.available && sysRoot.showScale && tileItem.modelData.top !== "auto" && parent.height >= 40
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.leftMargin: 4
                            anchors.topMargin: 2
                            text: tileItem.modelData.top
                            color: Theme.rgba(hud.palette.textMuted, 0.65)
                            font.pixelSize: hud.fs(11)
                            font.family: "monospace"
                        }
                        Text {
                            visible: sysExec.available && sysRoot.showScale && parent.height >= 46
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 4
                            anchors.bottomMargin: 1
                            text: tileItem.modelData.bot
                            color: Theme.rgba(hud.palette.textMuted, 0.50)
                            font.pixelSize: hud.fs(11)
                            font.family: "monospace"
                        }

                        Text {
                            visible: !sysExec.available
                            anchors.centerIn: parent
                            text: "plasma5support"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(11)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Rectangle {
                            width: 6
                            height: 10
                            radius: 2
                            color: tileItem.modelData.c
                        }
                        Text {
                            text: tileItem.modelData.l
                            color: hud.palette.textSecondary
                            font.pixelSize: hud.fs(11)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: tileItem.modelData.v
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                            font.family: "monospace"
                        }
                    }
                }
            }
        }
    }
}
