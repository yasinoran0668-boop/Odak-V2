import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: view
    required property var hud

    readonly property var dailyMap: Format.safeJsonParse(hud.dailyLogsJsonLive, {})
    readonly property var subjectMap: Format.safeJsonParse(hud.subjectLogJsonLive, {})
    readonly property string todayK: Format.dayKey(new Date())
    readonly property double todaySec: (dailyMap[todayK] && Number(dailyMap[todayK].workSeconds)) || 0
    readonly property int todaySessions: (dailyMap[todayK] && Number(dailyMap[todayK].sessions)) || 0
    readonly property double dailyGoalSec: Math.max(1, Number(Plasmoid.configuration.dailyGoalHours) || 6) * 3600
    readonly property double dailyRatio: Math.max(0, Math.min(1, todaySec / dailyGoalSec))
    readonly property int streakDays: Format.computeStreak(dailyMap, 60)
    readonly property int todayQ: Number(hud.questionLogMap[todayK]) || 0
    readonly property int qGoal: Math.max(1, Number(Plasmoid.configuration.dailyQuestionGoal) || 120)
    readonly property double targetNet: Number(Plasmoid.configuration.examTargetNet) || 80

    readonly property var last7: {
        var arr = [];
        var today = new Date();
        var maxSec = 1800;
        var weekQ = 0;
        var weekSessions = 0;
        var activeDays = 0;
        for (var i = 6; i >= 0; i--) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var sec = (dailyMap[k] && Number(dailyMap[k].workSeconds)) || 0;
            var sess = (dailyMap[k] && Number(dailyMap[k].sessions)) || 0;
            if (sec >= 60) activeDays += 1;
            weekSessions += sess;
            weekQ += Number(hud.questionLogMap[k]) || 0;
            if (sec > maxSec) maxSec = sec;
            arr.push({
                label: Format.weekdayShort(hud.uiLang, d.getDay()),
                sec: sec,
                isToday: (i === 0)
            });
        }
        return { items: arr, maxSec: maxSec, weekQ: weekQ, weekSessions: weekSessions, activeDays: activeDays };
    }

    readonly property double weekTotalSec: {
        var sum = 0;
        for (var i = 0; i < last7.items.length; i++) sum += last7.items[i].sec;
        return sum;
    }

    readonly property var topSubjects: {
        var totals = {};
        var today = new Date();
        for (var i = 0; i < 7; i++) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var day = subjectMap[k];
            if (!day) continue;
            for (var s in day) {
                totals[s] = (totals[s] || 0) + (Number(day[s]) || 0);
            }
        }
        var list = [];
        for (var name in totals) {
            if (totals[name] > 0) list.push({ subject: name, sec: totals[name] });
        }
        list.sort(function(a, b) { return b.sec - a.sec; });
        return list.slice(0, 5);
    }

    readonly property var yearHeat: Format.buildYearHeatmap(dailyMap, 52)
    property string hoveredHeatInfo: ""

    readonly property var topQuestionSubjects: {
        var totals = {};
        var qMap = hud.questionSubjectLogMap || {};
        var today = new Date();
        for (var i = 0; i < 7; i++) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var day = qMap[k];
            if (!day) continue;
            for (var s in day) {
                totals[s] = (totals[s] || 0) + (Number(day[s]) || 0);
            }
        }
        var list = [];
        for (var name in totals) {
            if (totals[name] > 0) list.push({ subject: name, count: totals[name] });
        }
        list.sort(function(a, b) { return b.count - a.count; });
        return list.slice(0, 6);
    }

    readonly property var examTrendPoints: {
        var src = hud.examsList || [];
        var sliced = src.slice(0, 12);
        sliced.reverse();
        return sliced;
    }

    QQC2.ScrollView {
        anchors.fill: parent
        clip: true
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        ColumnLayout {
            width: view.width - 10
            spacing: 8

            // Top KPI Row (4 cards incl. Solved Questions)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 76
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 10

                        GoalRing {
                            ratio: view.dailyRatio
                            size: 56
                            strokeWidth: 5
                            trackColor: hud.palette.rowAlt
                            fillColor: hud.palette.accent
                            textColor: hud.palette.textPrimary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: hud.tr("TODAY"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true }
                            Text { text: Format.formatDurationShort(view.todaySec, hud.uiLang); color: hud.palette.accent; font.pixelSize: hud.fs(16); font.bold: true }
                            Text { text: hud.tr("GOAL") + " " + Plasmoid.configuration.dailyGoalHours + " sa"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 76
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 3
                        Text { text: hud.tr("WEEK"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true }
                        Text { text: Format.formatDurationShort(view.weekTotalSec, hud.uiLang); color: hud.palette.textPrimary; font.pixelSize: hud.fs(16); font.bold: true }
                        Text { text: hud.tr("GOAL") + " " + Plasmoid.configuration.weeklyGoalHours + " sa"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 76
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 3
                        Text { text: hud.tr("SOLVED"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true }
                        Text { text: view.todayQ + " / " + view.qGoal; color: hud.palette.accent; font.pixelSize: hud.fs(16); font.bold: true }
                        Rectangle {
                            Layout.fillWidth: true; height: 4; radius: 2; color: hud.palette.rowAlt
                            Rectangle {
                                height: parent.height
                                width: parent.width * Math.min(1, view.todayQ / Math.max(1, view.qGoal))
                                radius: 2
                                color: hud.palette.accent
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 105
                    height: 76
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 3
                        Text { text: hud.tr("STREAK"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true }
                        Text { text: view.streakDays + " " + hud.tr("DAYS_UNIT"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(16); font.bold: true }
                    }
                }
            }

            // Middle: 7-day bars + Top Subjects
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 150
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6
                        Text { text: hud.tr("LAST 7 DAYS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            Repeater {
                                model: view.last7.items
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 4
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: Math.max(4, parent.height * (modelData.sec / Math.max(1, view.last7.maxSec)))
                                            radius: 4
                                            color: modelData.isToday ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.40)
                                        }
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.label
                                        color: modelData.isToday ? hud.palette.accent : hud.palette.textMuted
                                        font.pixelSize: hud.fs(12)
                                        font.bold: modelData.isToday
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 210
                    Layout.fillHeight: true
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 5
                        Text { text: hud.tr("BY SUBJECT"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }

                        Repeater {
                            model: view.topSubjects
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.subject; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: Format.formatDurationShort(modelData.sec, hud.uiLang); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.family: "monospace" }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // Weekly Report summary banner + Export buttons
            Rectangle {
                Layout.fillWidth: true
                height: 44
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Text { text: hud.tr("WEEKLY_REPORT"); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
                    Text {
                        text: hud.tr("ACTIVE") + ": " + view.last7.activeDays + "/7"
                            + "  ·  " + hud.tr("SESSIONS") + ": " + view.last7.weekSessions
                            + "  ·  " + hud.tr("SOLVED") + ": " + view.last7.weekQ
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.family: "monospace"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        height: 26; width: mdExpLbl.implicitWidth + 12; radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.16)
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                        Text { id: mdExpLbl; anchors.centerIn: parent; text: "⬇ .md"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var md = Format.buildMarkdownReport(view.dailyMap, view.subjectMap, hud.questionLogMap, hud.examsList, hud.uiLang);
                                hud.exportReportToFile("odak-rapor-" + view.todayK + ".md", md);
                            }
                        }
                    }
                    Rectangle {
                        height: 26; width: csvExpLbl.implicitWidth + 12; radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1; border.color: hud.palette.cardBorder
                        Text { id: csvExpLbl; anchors.centerIn: parent; text: "⬇ .csv"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var csv = Format.buildCsvReport(view.dailyMap, hud.questionLogMap);
                                hud.exportReportToFile("odak-rapor-" + view.todayK + ".csv", csv);
                            }
                        }
                    }
                }
            }

            // Yearly Focus Contribution Heatmap (52 weeks)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 118
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: (hud.uiLang === "en" ? "YEARLY FOCUS HEATMAP" : "YILLIK ODAK ISI HARİTASI") + " · " + view.yearHeat.activeDays + " " + hud.tr("DAYS_UNIT")
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                            font.letterSpacing: 0.8
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: view.hoveredHeatInfo !== ""
                            text: view.hoveredHeatInfo
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                            font.family: "monospace"
                        }
                    }

                    Canvas {
                        id: heatCanvas
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Connections {
                            target: view.hud
                            function onDailyLogsJsonLiveChanged() { heatCanvas.requestPaint(); }
                        }
                        onVisibleChanged: if (visible) requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            var cols = (view.yearHeat && view.yearHeat.weeks) || [];
                            if (cols.length === 0 || width < 60 || height < 20) return;
                            var nCols = cols.length;
                            var gap = 2;
                            var cellW = Math.max(3, Math.floor((width - gap * (nCols - 1)) / nCols));
                            var cellH = Math.max(3, Math.floor((height - gap * 6) / 7));
                            var sz = Math.min(cellW, cellH);
                            var startX = Math.max(0, Math.floor((width - nCols * (sz + gap)) / 2));

                            for (var w = 0; w < nCols; w++) {
                                var col = cols[w];
                                for (var r = 0; r < col.length; r++) {
                                    var cell = col[r];
                                    if (cell.future) continue;
                                    var x = startX + w * (sz + gap);
                                    var y = r * (sz + gap);
                                    if (cell.level === 0) ctx.fillStyle = String(hud.palette.rowAlt);
                                    else if (cell.level === 1) ctx.fillStyle = String(Theme.rgba(hud.palette.accent, 0.30));
                                    else if (cell.level === 2) ctx.fillStyle = String(Theme.rgba(hud.palette.accent, 0.55));
                                    else if (cell.level === 3) ctx.fillStyle = String(Theme.rgba(hud.palette.accent, 0.80));
                                    else ctx.fillStyle = String(hud.palette.accent);
                                    ctx.fillRect(x, y, sz, sz);
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onExited: view.hoveredHeatInfo = ""
                            onPositionChanged: function(mouse) {
                                var cols = (view.yearHeat && view.yearHeat.weeks) || [];
                                if (cols.length === 0) return;
                                var nCols = cols.length;
                                var gap = 2;
                                var cellW = Math.max(3, Math.floor((width - gap * (nCols - 1)) / nCols));
                                var cellH = Math.max(3, Math.floor((height - gap * 6) / 7));
                                var sz = Math.min(cellW, cellH);
                                var startX = Math.max(0, Math.floor((width - nCols * (sz + gap)) / 2));
                                var wi = Math.floor((mouse.x - startX) / (sz + gap));
                                var ri = Math.floor(mouse.y / (sz + gap));
                                if (wi >= 0 && wi < cols.length && ri >= 0 && ri < 7 && !cols[wi][ri].future) {
                                    var c = cols[wi][ri];
                                    view.hoveredHeatInfo = c.date + " · " + Format.formatDurationShort(c.sec, hud.uiLang);
                                } else {
                                    view.hoveredHeatInfo = "";
                                }
                            }
                        }
                    }
                }
            }

            // Subject-based Solved Questions (last 7 days)
            Rectangle {
                visible: view.topQuestionSubjects.length > 0
                Layout.fillWidth: true
                implicitHeight: qSubjCol.implicitHeight + 18
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    id: qSubjCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Text {
                        text: hud.uiLang === "en" ? "QUESTIONS BY SUBJECT (7D)" : "DERS BAZLI ÇÖZÜLEN SORULAR (SON 7 GÜN)"
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                        font.letterSpacing: 0.8
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: view.topQuestionSubjects
                            delegate: Rectangle {
                                required property var modelData
                                height: 26
                                width: qsChipLbl.implicitWidth + 14
                                radius: 6
                                color: hud.palette.rowAlt
                                border.width: 1
                                border.color: hud.palette.cardBorder
                                Text {
                                    id: qsChipLbl
                                    anchors.centerIn: parent
                                    text: modelData.subject + ": " + modelData.count
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }

            // Mock Exam Net Tracker + Trend Chart
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: view.examTrendPoints.length >= 2 ? 258 : 160
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: hud.tr("EXAMS")
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                            font.letterSpacing: 1
                            Layout.fillWidth: true
                        }
                        Text {
                            text: hud.tr("TARGET_NET") + ": " + view.targetNet
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        QQC2.TextField {
                            id: examNameInput
                            Layout.fillWidth: true
                            placeholderText: hud.tr("EXAM_NAME")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }
                        QQC2.TextField {
                            id: examNetInput
                            Layout.preferredWidth: 74
                            placeholderText: hud.tr("NET")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            font.family: "monospace"
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }
                        Rectangle {
                            Layout.preferredWidth: 64
                            height: 26
                            radius: 6
                            color: hud.palette.accent
                            Text { anchors.centerIn: parent; text: hud.tr("ADD"); color: hud.palette.onAccent; font.pixelSize: hud.fs(12); font.bold: true }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (hud.addExam(examNameInput.text, examNetInput.text, view.todayK)) {
                                        examNameInput.text = "";
                                        examNetInput.text = "";
                                    }
                                }
                            }
                        }
                    }

                    // Net Trend Line Chart (when >= 2 exams recorded)
                    Rectangle {
                        visible: view.examTrendPoints.length >= 2
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        radius: 8
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        Canvas {
                            id: examChartCanvas
                            anchors.fill: parent
                            anchors.margins: 8

                            Connections {
                                target: view.hud
                                function onExamsListChanged() { examChartCanvas.requestPaint(); }
                            }
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.reset();
                                var pts = view.examTrendPoints || [];
                                if (pts.length < 2 || width < 30 || height < 20) return;

                                var minV = view.targetNet;
                                var maxV = view.targetNet;
                                var i;
                                for (i = 0; i < pts.length; i++) {
                                    var nv = Number(pts[i].net) || 0;
                                    if (nv < minV) minV = nv;
                                    if (nv > maxV) maxV = nv;
                                }
                                var pad = Math.max(5, (maxV - minV) * 0.2);
                                minV -= pad;
                                maxV += pad;

                                function mapY(v) {
                                    return height - ((v - minV) / Math.max(1, maxV - minV)) * (height - 14) - 7;
                                }

                                // Target dashed line
                                var ty = mapY(view.targetNet);
                                ctx.strokeStyle = String(Theme.rgba("#F59E0B", 0.55));
                                ctx.lineWidth = 1;
                                ctx.beginPath();
                                for (var dx = 0; dx < width; dx += 8) {
                                    ctx.moveTo(dx, ty);
                                    ctx.lineTo(Math.min(width, dx + 4), ty);
                                }
                                ctx.stroke();

                                // Polyline
                                ctx.strokeStyle = String(hud.palette.accent);
                                ctx.lineWidth = 2.2;
                                ctx.beginPath();
                                for (i = 0; i < pts.length; i++) {
                                    var px = (i / (pts.length - 1)) * (width - 16) + 8;
                                    var py = mapY(Number(pts[i].net) || 0);
                                    if (i === 0) ctx.moveTo(px, py);
                                    else ctx.lineTo(px, py);
                                }
                                ctx.stroke();

                                // Dots + values
                                ctx.fillStyle = String(hud.palette.accent);
                                ctx.font = "10px monospace";
                                for (i = 0; i < pts.length; i++) {
                                    var dx2 = (i / (pts.length - 1)) * (width - 16) + 8;
                                    var val2 = Number(pts[i].net) || 0;
                                    var dy2 = mapY(val2);
                                    ctx.beginPath();
                                    ctx.arc(dx2, dy2, 3.2, 0, Math.PI * 2);
                                    ctx.fill();
                                    ctx.fillText(String(val2), Math.max(2, dx2 - 8), Math.max(10, dy2 - 5));
                                }
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: hud.examsList

                        delegate: Rectangle {
                            required property var modelData
                            readonly property double diff: (Number(modelData.net) || 0) - view.targetNet
                            width: ListView.view.width
                            height: 26
                            radius: 6
                            color: hud.palette.rowAlt

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8
                                Text { text: modelData.name; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: modelData.date; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.family: "monospace" }
                                Text {
                                    text: modelData.net + " net (" + (diff >= 0 ? "+" : "") + diff.toFixed(1) + ")"
                                    color: diff >= 0 ? hud.palette.accent : "#F5A623"
                                    font.pixelSize: hud.fs(12)
                                    font.bold: true
                                    font.family: "monospace"
                                }
                                Text {
                                    text: "×"
                                    color: hud.palette.dangerBg
                                    font.pixelSize: hud.fs(14)
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteExam(modelData.id) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
