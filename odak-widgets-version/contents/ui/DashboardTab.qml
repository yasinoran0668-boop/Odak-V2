import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/MathEval.js" as MathEval

Item {
    id: view
    required property var hud

    property string calcExpr: ""
    property string calcResult: "0"

    readonly property string todayK: Format.dayKey(new Date())
    readonly property var dailyMap: Format.safeJsonParse(hud.dailyLogsJsonLive, {})
    readonly property double todaySec: (dailyMap[todayK] && Number(dailyMap[todayK].workSeconds)) || 0
    readonly property int todaySessions: (dailyMap[todayK] && Number(dailyMap[todayK].sessions)) || 0
    readonly property int streakDays: Format.computeStreak(dailyMap, 60)
    readonly property int todayQ: Number(hud.questionLogMap[todayK]) || 0
    readonly property int qGoal: Math.max(1, Number(Plasmoid.configuration.dailyQuestionGoal) || 120)
    readonly property var todayIntent: (hud.intentionsObj && hud.intentionsObj.date === todayK)
        ? hud.intentionsObj : { date: todayK, focus: "", priorities: [] }
    readonly property var nextPrayer: {
        var _t = hud.prayerTick; // reactive minute ticker
        return hud.prayerData && hud.prayerData.timings
            ? Format.computeNextPrayer(hud.prayerData.timings, hud.uiLang)
            : null;
    }
    readonly property var wDesc: Format.weatherDesc(hud.weatherData ? hud.weatherData.code : -1, hud.uiLang)

    function evalCalc() {
        var res = MathEval.evaluate(calcExpr);
        calcResult = res.ok ? res.value : res.error;
    }

    function appendCalc(tok) {
        if (tok === "C") {
            calcExpr = "";
            calcResult = "0";
        } else if (tok === "⌫") {
            calcExpr = calcExpr.slice(0, -1);
            evalCalc();
        } else if (tok === "=") {
            evalCalc();
            if (calcResult !== "ERR") calcExpr = calcResult;
        } else {
            calcExpr += tok;
            evalCalc();
        }
    }

    QQC2.ScrollView {
        anchors.fill: parent
        clip: true
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        GridLayout {
            width: view.width - 12
            columns: view.width >= 600 ? 2 : 1
            columnSpacing: 8
            rowSpacing: 8

            // 1. Bugün Özeti
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 112
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6
                    Text { text: hud.tr("TODAY_SUMMARY"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 4
                        columnSpacing: 8
                        Text { text: hud.tr("WORK") + ": " + Format.formatDurationShort(view.todaySec, hud.uiLang); color: hud.palette.accent; font.pixelSize: 11; font.bold: true; Layout.fillWidth: true }
                        Text { text: hud.tr("STREAK") + ": " + view.streakDays + " " + hud.tr("DAYS_UNIT"); color: hud.palette.textPrimary; font.pixelSize: 11; font.bold: true; Layout.fillWidth: true }
                        Text { text: hud.tr("SESSIONS") + ": " + view.todaySessions; color: hud.palette.textSecondary; font.pixelSize: 11; Layout.fillWidth: true }
                        Text { text: hud.tr("SOLVED") + ": " + view.todayQ + "/" + view.qGoal; color: hud.palette.textSecondary; font.pixelSize: 11; Layout.fillWidth: true }
                    }
                    Text {
                        text: hud.tr("SUBJECT") + ": " + (Plasmoid.configuration.activeSubject || "-")
                        color: hud.palette.textMuted
                        font.pixelSize: 10
                    }
                }
            }

            // 2. Soru Sayacı
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 112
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
                        Text { text: hud.tr("QUESTIONS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1; Layout.fillWidth: true }
                        Text { text: view.todayQ + " / " + view.qGoal; color: hud.palette.accent; font.pixelSize: 14; font.bold: true; font.family: "monospace" }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 5; radius: 3; color: hud.palette.rowAlt
                        Rectangle {
                            height: parent.height
                            width: parent.width * Math.min(1, view.todayQ / Math.max(1, view.qGoal))
                            radius: 3
                            color: hud.palette.accent
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: [-1, 1, 5, 10, 20]
                            delegate: Rectangle {
                                required property int modelData
                                Layout.fillWidth: true
                                height: 28
                                radius: 6
                                color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.buttonBg
                                border.width: 1
                                border.color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData > 0 ? ("+" + modelData) : String(modelData)
                                    color: modelData > 0 ? hud.palette.accent : hud.palette.textSecondary
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.family: "monospace"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.addQuestionDelta(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // 3. Canlı Hava Durumu (Open-Meteo)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 116
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: hud.tr("WEATHER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                        Text {
                            text: hud.weatherLoading ? "..." : hud.tr("REFRESH")
                            color: hud.palette.accent
                            font.pixelSize: 10
                            font.bold: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchWeather(true) }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text { text: view.wDesc.icon; font.pixelSize: 28; color: hud.palette.textPrimary }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: (hud.weatherData && hud.weatherData.temp !== undefined) ? (hud.weatherData.temp + "°C") : "--°C"
                                color: hud.palette.textPrimary
                                font.pixelSize: 20
                                font.bold: true
                            }
                            Text {
                                text: view.wDesc.label + ((hud.weatherData && hud.weatherData.feels !== undefined) ? (" · " + hud.weatherData.feels + "°C · " + hud.weatherData.wind + " km/s") : "")
                                color: hud.palette.textSecondary
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            // 4. Canlı Ezan Vakitleri (Aladhan Diyanet 13)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 116
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: hud.tr("PRAYER"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true }
                        Text {
                            text: view.nextPrayer ? (hud.tr("NEXT_PRAYER") + ": " + view.nextPrayer.name + " " + view.nextPrayer.remain) : ""
                            color: hud.palette.accent
                            font.pixelSize: 10
                            font.bold: true
                        }
                        Text {
                            text: hud.prayerLoading ? "..." : "↻"
                            color: hud.palette.textSecondary
                            font.pixelSize: 12
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchPrayerTimes(true) }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 4
                        rowSpacing: 4
                        Repeater {
                            model: [
                                { k: "Fajr", l: hud.uiLang === "en" ? "Fajr" : "İmsak" },
                                { k: "Sunrise", l: hud.uiLang === "en" ? "Sun" : "Güneş" },
                                { k: "Dhuhr", l: hud.uiLang === "en" ? "Dhuhr" : "Öğle" },
                                { k: "Asr", l: hud.uiLang === "en" ? "Asr" : "İkindi" },
                                { k: "Maghrib", l: hud.uiLang === "en" ? "Magh." : "Akşam" },
                                { k: "Isha", l: hud.uiLang === "en" ? "Isha" : "Yatsı" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isNext: view.nextPrayer && view.nextPrayer.key === modelData.k
                                Layout.fillWidth: true
                                height: 28
                                radius: 5
                                color: isNext ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.rowAlt
                                border.width: isNext ? 1 : 0
                                border.color: hud.palette.accent
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 5
                                    anchors.rightMargin: 5
                                    Text { text: modelData.l; color: isNext ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: 9; Layout.fillWidth: true }
                                    Text {
                                        text: (hud.prayerData && hud.prayerData.timings && hud.prayerData.timings[modelData.k]) ? hud.prayerData.timings[modelData.k] : "--:--"
                                        color: isNext ? hud.palette.accent : hud.palette.textPrimary
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.family: "monospace"
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 5. Günlük Niyet & Öncelikler
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 168
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Text { text: hud.tr("DAILY_INTENTION"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }

                    QQC2.TextField {
                        Layout.fillWidth: true
                        text: view.todayIntent.focus || ""
                        placeholderText: hud.tr("FOCUS_PLACEHOLDER")
                        color: hud.palette.textPrimary
                        font.pixelSize: 11
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        onTextEdited: hud.setIntentionFocus(text)
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        QQC2.TextField {
                            id: taskInput
                            Layout.fillWidth: true
                            placeholderText: hud.tr("TASK_PLACEHOLDER")
                            color: hud.palette.textPrimary
                            font.pixelSize: 10
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                            onAccepted: { hud.addIntentionTask(text); text = ""; }
                        }
                        Rectangle {
                            width: 28; height: 24; radius: 6; color: hud.palette.accent
                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: 13; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.addIntentionTask(taskInput.text); taskInput.text = ""; } }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: view.todayIntent.priorities || []
                        delegate: RowLayout {
                            required property var modelData
                            width: ListView.view.width
                            spacing: 6
                            Text {
                                text: modelData.done ? "☑" : "☐"
                                color: modelData.done ? hud.palette.accent : hud.palette.textSecondary
                                font.pixelSize: 13
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleIntentionTask(modelData.id) }
                            }
                            Text {
                                text: modelData.text
                                color: modelData.done ? hud.palette.textMuted : hud.palette.textPrimary
                                font.pixelSize: 10
                                font.strikeout: Boolean(modelData.done)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "×"
                                color: hud.palette.dangerBg
                                font.pixelSize: 12
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteIntentionTask(modelData.id) }
                            }
                        }
                    }
                }
            }

            // 6. Güvenli Hesap Makinesi (MathEval.js — zero eval)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 168
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    Text { text: hud.tr("CALC"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 6
                        color: hud.palette.rowAlt
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            Text { text: view.calcExpr || " "; color: hud.palette.textMuted; font.pixelSize: 10; font.family: "monospace"; elide: Text.ElideLeft; Layout.fillWidth: true }
                            Text { text: view.calcResult; color: hud.palette.accent; font.pixelSize: 13; font.bold: true; font.family: "monospace" }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 4
                        columnSpacing: 3
                        rowSpacing: 3
                        Repeater {
                            model: ["7","8","9","/", "4","5","6","*", "1","2","3","-", "C","0","=","+"]
                            delegate: Rectangle {
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 5
                                color: modelData === "=" ? hud.palette.accent
                                     : (modelData === "C" ? Qt.rgba(0.9, 0.25, 0.25, 0.20) : hud.palette.buttonBg)
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: modelData === "=" ? hud.palette.onAccent : hud.palette.textPrimary
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.family: "monospace"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: view.appendCalc(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // 7. Konu Takibi & Aralıklı Tekrar (1-3-7-14-30g)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 158
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Text { text: hud.tr("TOPICS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        QQC2.TextField {
                            id: topicInput
                            Layout.fillWidth: true
                            placeholderText: hud.tr("TOPIC_NAME")
                            color: hud.palette.textPrimary
                            font.pixelSize: 10
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                            onAccepted: { if (hud.addTopic(text, Plasmoid.configuration.activeSubject)) text = ""; }
                        }
                        Rectangle {
                            width: 28; height: 24; radius: 6; color: hud.palette.accent
                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (hud.addTopic(topicInput.text, Plasmoid.configuration.activeSubject)) topicInput.text = ""; }
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: hud.topicsList
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool due: String(modelData.nextReview || "") <= view.todayK
                            width: ListView.view.width
                            height: 24
                            radius: 5
                            color: due ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 5
                                Text { text: modelData.name; color: hud.palette.textPrimary; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: modelData.nextReview; color: due ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: 9; font.family: "monospace" }
                                Text {
                                    text: "✓"
                                    color: hud.palette.accent
                                    font.pixelSize: 11
                                    font.bold: true
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.markTopicReviewed(modelData.id) }
                                }
                                Text {
                                    text: "×"
                                    color: hud.palette.dangerBg
                                    font.pixelSize: 12
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteTopic(modelData.id) }
                                }
                            }
                        }
                    }
                }
            }

            // 8. Çoklu Hedefler Özeti
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 158
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Text { text: hud.tr("MULTI_GOALS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: hud.goalsList
                        delegate: Rectangle {
                            required property var modelData
                            readonly property int dLeft: Format.daysUntilDate(modelData.date)
                            width: ListView.view.width
                            height: 26
                            radius: 6
                            color: hud.palette.rowAlt
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                Text { text: modelData.title; color: hud.palette.textPrimary; font.pixelSize: 10; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: modelData.date; color: hud.palette.textMuted; font.pixelSize: 9; font.family: "monospace" }
                                Text { text: dLeft >= 0 ? (dLeft + "g") : "✓"; color: hud.palette.accent; font.pixelSize: 11; font.bold: true; font.family: "monospace" }
                            }
                        }
                    }

                    Text {
                        visible: hud.goalsList.length === 0
                        text: hud.tr("NO_DATA")
                        color: hud.palette.textMuted
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
