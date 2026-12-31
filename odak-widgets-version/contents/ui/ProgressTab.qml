import QtQuick
import QtQuick.Layouts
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
    readonly property double dailyGoalSec: Math.max(1, Number(Plasmoid.configuration.dailyGoalHours) || 6) * 3600
    readonly property double dailyRatio: Math.max(0, Math.min(1, todaySec / dailyGoalSec))
    readonly property int streakDays: Format.computeStreak(dailyMap, 60)

    readonly property var last7: {
        var arr = [];
        var today = new Date();
        var maxSec = 1800;
        for (var i = 6; i >= 0; i--) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var sec = (dailyMap[k] && Number(dailyMap[k].workSeconds)) || 0;
            if (sec > maxSec) maxSec = sec;
            arr.push({
                label: Format.weekdayName(hud.uiLang, d.getDay()).slice(0, 3),
                sec: sec,
                isToday: (i === 0)
            });
        }
        return { items: arr, maxSec: maxSec };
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

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Top KPI Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                height: 66
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3
                    Text {
                        text: hud.tr("TODAY")
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1
                    }
                    Text {
                        text: Format.formatDurationShort(view.todaySec, hud.uiLang)
                        color: hud.palette.accent
                        font.pixelSize: 16
                        font.bold: true
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: hud.palette.rowAlt
                        Rectangle {
                            height: parent.height
                            width: parent.width * view.dailyRatio
                            radius: 2
                            color: hud.palette.accent
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 66
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3
                    Text {
                        text: hud.tr("WEEK")
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1
                    }
                    Text {
                        text: Format.formatDurationShort(view.weekTotalSec, hud.uiLang)
                        color: hud.palette.textPrimary
                        font.pixelSize: 16
                        font.bold: true
                    }
                    Text {
                        text: hud.tr("GOAL") + " " + Plasmoid.configuration.weeklyGoalHours + " sa"
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 110
                height: 66
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3
                    Text {
                        text: hud.tr("STREAK")
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1
                    }
                    Text {
                        text: view.streakDays + " " + hud.tr("DAYS_UNIT")
                        color: hud.palette.textPrimary
                        font.pixelSize: 16
                        font.bold: true
                    }
                }
            }
        }

        // Bottom 7-day bars + Top Subjects
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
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

                    Text {
                        text: hud.tr("LAST 7 DAYS")
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1
                    }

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
                                    font.pixelSize: 9.5
                                    font.bold: modelData.isToday
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 190
                Layout.fillHeight: true
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5

                    Text {
                        text: hud.tr("BY SUBJECT")
                        color: hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1
                    }

                    Repeater {
                        model: view.topSubjects
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: modelData.subject
                                color: hud.palette.textPrimary
                                font.pixelSize: 10.5
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: Format.formatDurationShort(modelData.sec, hud.uiLang)
                                color: hud.palette.accent
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "monospace"
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
