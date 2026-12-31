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

            // Weekly Report summary banner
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
                    spacing: 16
                    Text { text: hud.tr("WEEKLY_REPORT"); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
                    Text {
                        text: hud.tr("ACTIVE") + ": " + view.last7.activeDays + "/7"
                            + "  ·  " + hud.tr("SESSIONS") + ": " + view.last7.weekSessions
                            + "  ·  " + hud.tr("SOLVED") + ": " + view.last7.weekQ
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.family: "monospace"
                        Layout.fillWidth: true
                    }
                }
            }

            // Mock Exam Net Tracker
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 160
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
