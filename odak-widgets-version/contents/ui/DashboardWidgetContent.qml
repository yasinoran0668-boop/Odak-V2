import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: widgetHost
    required property var hud
    property string widgetId: ""

    readonly property string todayK: Format.dayKey(new Date())
    readonly property var dailyMap: Format.safeJsonParse(hud.dailyLogsJsonLive, {})
    readonly property double todaySec: (dailyMap[todayK] && Number(dailyMap[todayK].workSeconds)) || 0
    readonly property double dailyGoalSec: Math.max(1, Number(Plasmoid.configuration.dailyGoalHours) || 6) * 3600
    readonly property double goalRatio: Math.max(0, Math.min(1, todaySec / dailyGoalSec))
    readonly property int streakDays: Format.computeStreak(dailyMap, 60)
    readonly property int todayQ: Number(hud.questionLogMap[todayK]) || 0
    readonly property int qGoal: Math.max(1, Number(Plasmoid.configuration.dailyQuestionGoal) || 120)
    readonly property var todayIntent: (hud.intentionsObj && hud.intentionsObj.date === todayK)
        ? hud.intentionsObj : { date: todayK, focus: "", priorities: [] }
    readonly property var nextPrayer: {
        var _t = hud.prayerTick;
        return hud.prayerData && hud.prayerData.timings
            ? Format.computeNextPrayer(hud.prayerData.timings, hud.uiLang)
            : null;
    }
    readonly property var wDesc: Format.weatherDesc(hud.weatherData ? hud.weatherData.code : -1, hud.uiLang)

    function componentForId(id) {
        if (id === "today") return compToday;
        if (id === "weather") return compWeather;
        if (id === "prayer") return compPrayer;
        if (id === "calculator") return compCalculator;
        if (id === "goals") return compGoals;
        if (id === "intentions") return compIntentions;
        if (id === "topics") return compTopics;
        if (id === "questions") return compQuestions;
        if (id === "ambient") return compAmbient;
        if (id === "sysmon") return compSysMon;
        if (id === "media") return compMedia;
        if (id === "audio") return compAudio;
        if (id === "brightness") return compBrightness;
        if (id === "kdeconnect") return compKdeConnect;
        return null;
    }

    Loader {
        anchors.fill: parent
        active: widgetHost.widgetId.length > 0 && widgetHost.componentForId(widgetHost.widgetId) !== null
        sourceComponent: widgetHost.componentForId(widgetHost.widgetId)
    }

    // 1. TODAY (Circular GoalRing)
    Component {
        id: compToday
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            Text { text: hud.tr("TODAY"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1.4 }

            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                GoalRing {
                    ratio: widgetHost.goalRatio
                    size: Math.max(76, Math.min(110, Math.round(widgetHost.height * 0.28)))
                    strokeWidth: 7
                    trackColor: hud.palette.rowAlt
                    fillColor: hud.palette.accent
                    textColor: hud.palette.textPrimary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: Format.formatDurationShort(widgetHost.todaySec, hud.uiLang); color: hud.palette.textPrimary; font.pixelSize: hud.fs(22); font.bold: true }
                    Text { text: hud.tr("GOAL") + " " + Plasmoid.configuration.dailyGoalHours + " sa · " + widgetHost.todayQ + "/" + widgetHost.qGoal + " soru"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                    Text { text: widgetHost.streakDays + " " + hud.tr("DAYS_UNIT") + " " + hud.tr("STREAK").toLowerCase(); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: (widgetHost.todayIntent.priorities || []).filter(function(p) { return !p.done; }).slice(0, 5)
                    delegate: Text {
                        required property var modelData
                        text: "• " + modelData.text
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 2. WEATHER
    Component {
        id: compWeather
        ColumnLayout {
            id: weatherRoot
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("WEATHER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Text {
                    text: hud.weatherLoading ? "..." : hud.tr("REFRESH")
                    color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchWeather(true) }
                }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                spacing: weatherRoot.width < 260 ? 10 : 18
                Text { text: widgetHost.wDesc.icon; font.pixelSize: weatherRoot.width < 260 ? 34 : 52; color: hud.palette.textPrimary }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    Text {
                        text: (hud.weatherData && hud.weatherData.temp !== undefined) ? (hud.weatherData.temp + "°C") : "--°C"
                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(weatherRoot.width < 260 ? 24 : 36); font.bold: true
                    }
                    Text {
                        text: widgetHost.wDesc.label + ((hud.weatherData && hud.weatherData.feels !== undefined) ? ("  ·  " + (hud.uiLang === "en" ? "Feels " : "Hissedilen ") + hud.weatherData.feels + "°C  ·  " + hud.weatherData.wind + " km/s") : "")
                        color: hud.palette.textSecondary; font.pixelSize: hud.fs(13); wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 3. PRAYER TIMES
    Component {
        id: compPrayer
        ColumnLayout {
            id: prayerRoot
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: hud.tr("PRAYER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Text {
                    text: widgetHost.nextPrayer ? (hud.tr("NEXT_PRAYER") + ": " + widgetHost.nextPrayer.name + " (" + widgetHost.nextPrayer.remain + ")") : ""
                    color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true
                    elide: Text.ElideRight
                    Layout.maximumWidth: prayerRoot.width * 0.50
                }
                Text {
                    text: hud.prayerLoading ? "..." : "↻"
                    color: hud.palette.textSecondary; font.pixelSize: hud.fs(15)
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchPrayerTimes(true) }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: prayerRoot.width >= 340 ? 3 : 2; columnSpacing: 8; rowSpacing: 8
                Repeater {
                    model: [
                        { k: "Fajr", l: hud.uiLang === "en" ? "Fajr" : "İmsak" },
                        { k: "Sunrise", l: hud.uiLang === "en" ? "Sunrise" : "Güneş" },
                        { k: "Dhuhr", l: hud.uiLang === "en" ? "Dhuhr" : "Öğle" },
                        { k: "Asr", l: hud.uiLang === "en" ? "Asr" : "İkindi" },
                        { k: "Maghrib", l: hud.uiLang === "en" ? "Maghrib" : "Akşam" },
                        { k: "Isha", l: hud.uiLang === "en" ? "Isha" : "Yatsı" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isNext: widgetHost.nextPrayer && widgetHost.nextPrayer.key === modelData.k
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 34; radius: 8
                        color: isNext ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.rowAlt
                        border.width: isNext ? 1 : 0; border.color: hud.palette.accent
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            Text { text: modelData.l; color: isNext ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(13); Layout.fillWidth: true }
                            Text {
                                text: (hud.prayerData && hud.prayerData.timings && hud.prayerData.timings[modelData.k]) ? hud.prayerData.timings[modelData.k] : "--:--"
                                color: isNext ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: hud.fs(14); font.bold: true; font.family: "monospace"
                            }
                        }
                    }
                }
            }
        }
    }

    // 4. CALCULATOR
    Component {
        id: compCalculator
        ColumnLayout {
            id: calcRoot
            anchors.fill: parent
            anchors.margins: height < 230 ? 8 : 12
            spacing: height < 230 ? 4 : 6
            Text { text: hud.tr("CALC"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            Rectangle {
                Layout.fillWidth: true; height: calcRoot.height < 230 ? 34 : 46; radius: 8; color: hud.palette.rowAlt
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                    Text { text: hud.calcExpr || " "; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.family: "monospace"; elide: Text.ElideLeft; Layout.fillWidth: true }
                    Text { text: hud.calcResult; color: hud.palette.accent; font.pixelSize: hud.fs(calcRoot.height < 230 ? 16 : 22); font.bold: true; font.family: "monospace" }
                    Rectangle {
                        width: 28; height: 26; radius: 5
                        color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "⌫"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.appendCalc("⌫") }
                    }
                }
            }
            RowLayout {
                visible: Plasmoid.configuration.calcShowHistory !== false && hud.calcHistory.length > 0 && calcRoot.height >= 250
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: hud.calcHistory
                    delegate: Text { required property string modelData; text: modelData; color: hud.palette.textMuted; font.pixelSize: hud.fs(11); font.family: "monospace" }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 4; columnSpacing: 5; rowSpacing: 5
                Repeater {
                    model: [
                        { t: "C",  k: "clr" }, { t: "÷", k: "op" }, { t: "×", k: "op" }, { t: "AC", k: "clr" },
                        { t: "7",  k: "num" }, { t: "8", k: "num" }, { t: "9", k: "num" }, { t: "−",  k: "op" },
                        { t: "4",  k: "num" }, { t: "5", k: "num" }, { t: "6", k: "num" }, { t: "+",  k: "op" },
                        { t: "1",  k: "num" }, { t: "2", k: "num" }, { t: "3", k: "num" }, { t: "=",  k: "eq", rs: 2 },
                        { t: "0",  k: "num", cs: 2 }, { t: ",", k: "num" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: modelData.cs || 1
                        Layout.preferredHeight: modelData.rs || 1
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 22
                        Layout.columnSpan: modelData.cs || 1
                        Layout.rowSpan: modelData.rs || 1
                        radius: 6
                        color: modelData.k === "eq" ? hud.palette.accent
                             : modelData.k === "clr" ? Qt.rgba(0.9, 0.25, 0.25, 0.22)
                             : modelData.k === "op" ? Theme.rgba(hud.palette.accent, 0.14)
                             : hud.palette.buttonBg
                        border.width: modelData.k === "op" ? 1 : 0
                        border.color: Theme.rgba(hud.palette.accent, 0.30)
                        Text {
                            anchors.centerIn: parent
                            text: modelData.t
                            color: modelData.k === "eq" ? hud.palette.onAccent
                                 : modelData.k === "op" ? hud.palette.accent
                                 : hud.palette.textPrimary
                            font.pixelSize: hud.fs(calcRoot.height < 230 ? 13 : 17)
                            font.bold: true
                            font.family: "monospace"
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.appendCalc(modelData.t) }
                    }
                }
            }
        }
    }

    // 5. MULTI-GOALS
    Component {
        id: compGoals
        ColumnLayout {
            id: goalsCard
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            property bool adding: false

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: hud.tr("MULTI_GOALS") + " (" + hud.goalsList.length + ")"
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 26
                    width: addGoalMiniTxt.implicitWidth + 14
                    radius: 6
                    color: goalsCard.adding ? hud.palette.buttonBg : Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1
                    border.color: hud.palette.accent
                    Text {
                        id: addGoalMiniTxt
                        anchors.centerIn: parent
                        text: goalsCard.adding
                            ? (hud.uiLang === "en" ? "Cancel" : "Vazgeç")
                            : (hud.uiLang === "en" ? "+ Goal" : "+ Hedef")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            goalsCard.adding = !goalsCard.adding;
                            if (goalsCard.adding) miniGoalName.forceActiveFocus();
                        }
                    }
                }
                Rectangle {
                    width: 26; height: 26; radius: 6
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↗"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTabById("countdown") }
                }
            }

            RowLayout {
                visible: goalsCard.adding
                Layout.fillWidth: true
                spacing: 5
                QQC2.TextField {
                    id: miniGoalName
                    Layout.fillWidth: true
                    placeholderText: hud.tr("GOAL_NAME")
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                    onAccepted: {
                        if (hud.addGoal(miniGoalName.text, miniGoalDate.text)) {
                            miniGoalName.text = "";
                            goalsCard.adding = false;
                        }
                    }
                }
                QQC2.TextField {
                    id: miniGoalDate
                    Layout.preferredWidth: 108
                    placeholderText: "2027-06-20"
                    text: "2027-06-20"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    font.family: "monospace"
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                }
                Rectangle {
                    width: 56; height: 28; radius: 6; color: hud.palette.accent
                    Text { anchors.centerIn: parent; text: hud.tr("ADD"); color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (hud.addGoal(miniGoalName.text, miniGoalDate.text)) {
                                miniGoalName.text = "";
                                goalsCard.adding = false;
                            }
                        }
                    }
                }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5
                model: hud.goalsList
                delegate: Rectangle {
                    required property var modelData
                    readonly property int dLeft: Format.daysUntilDate(modelData.date)
                    width: ListView.view.width; height: 36; radius: 7; color: hud.palette.rowAlt
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                        Text { text: modelData.title; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: modelData.date; color: hud.palette.textMuted; font.pixelSize: hud.fs(11); font.family: "monospace" }
                        Text { text: dLeft >= 0 ? (dLeft + "g") : "✓"; color: hud.palette.accent; font.pixelSize: hud.fs(13); font.bold: true; font.family: "monospace" }
                        Text {
                            text: "×"; color: hud.palette.dangerBg; font.pixelSize: hud.fs(15); font.bold: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteGoal(modelData.id) }
                        }
                    }
                }
            }
            Text {
                visible: hud.goalsList.length === 0 && !goalsCard.adding
                text: hud.uiLang === "en" ? "No goals yet — click '+ Goal' above." : "Henüz hedef yok — yukarıdan '+ Hedef' düğmesine bas."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // 6. DAILY INTENTIONS
    Component {
        id: compIntentions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            Text { text: hud.tr("DAILY_INTENTION"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            QQC2.TextField {
                Layout.fillWidth: true
                text: widgetHost.todayIntent.focus || ""
                placeholderText: hud.tr("FOCUS_PLACEHOLDER")
                color: hud.palette.textPrimary; font.pixelSize: hud.fs(12)
                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                onTextEdited: hud.setIntentionFocus(text)
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                QQC2.TextField {
                    id: taskInput; Layout.fillWidth: true; placeholderText: hud.tr("TASK_PLACEHOLDER"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onAccepted: { hud.addIntentionTask(text); text = ""; }
                }
                Rectangle {
                    width: 30; height: 28; radius: 6; color: hud.palette.accent
                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(15); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.addIntentionTask(taskInput.text); taskInput.text = ""; } }
                }
            }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5
                model: widgetHost.todayIntent.priorities || []
                delegate: RowLayout {
                    required property var modelData
                    width: ListView.view.width; spacing: 6
                    Text {
                        text: modelData.done ? "☑" : "☐"; color: modelData.done ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(15)
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleIntentionTask(modelData.id) }
                    }
                    Text { text: modelData.text; color: modelData.done ? hud.palette.textMuted : hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.strikeout: Boolean(modelData.done); elide: Text.ElideRight; Layout.fillWidth: true }
                    Text { text: "×"; color: hud.palette.dangerBg; font.pixelSize: hud.fs(15); MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteIntentionTask(modelData.id) } }
                }
            }
        }
    }

    // 7. TOPICS & SPACED REPETITION
    Component {
        id: compTopics
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            Text { text: hud.tr("TOPICS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                QQC2.TextField {
                    id: topicInput; Layout.fillWidth: true; placeholderText: hud.tr("TOPIC_NAME"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onAccepted: { if (hud.addTopic(text, Plasmoid.configuration.activeSubject)) text = ""; }
                }
                Rectangle {
                    width: 30; height: 28; radius: 6; color: hud.palette.accent
                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(15); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (hud.addTopic(topicInput.text, Plasmoid.configuration.activeSubject)) topicInput.text = ""; } }
                }
            }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: hud.topicsList
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool due: String(modelData.nextReview || "") <= widgetHost.todayK
                    width: ListView.view.width; height: 32; radius: 6
                    color: due ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                        Text { text: modelData.name; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: modelData.nextReview; color: due ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(11); font.family: "monospace" }
                        Text {
                            text: "📅"; font.pixelSize: hud.fs(12)
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.addTopicToCalendar(modelData) }
                        }
                        Text {
                            text: "✓"; color: hud.palette.accent; font.pixelSize: hud.fs(13); font.bold: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.markTopicReviewed(modelData.id) }
                        }
                        Text {
                            text: "×"; color: hud.palette.dangerBg; font.pixelSize: hud.fs(15)
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteTopic(modelData.id) }
                        }
                    }
                }
            }
        }
    }

    // 8. QUESTIONS COUNTER
    Component {
        id: compQuestions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("QUESTIONS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1; Layout.fillWidth: true }
                Text { text: widgetHost.todayQ + " / " + widgetHost.qGoal; color: hud.palette.accent; font.pixelSize: hud.fs(20); font.bold: true; font.family: "monospace" }
            }
            Rectangle {
                Layout.fillWidth: true; height: 8; radius: 4; color: hud.palette.rowAlt
                Rectangle { height: parent.height; width: parent.width * Math.min(1, widgetHost.todayQ / Math.max(1, widgetHost.qGoal)); radius: 4; color: hud.palette.accent }
            }
            RowLayout {
                visible: Plasmoid.configuration.questionsShowQuickButtons !== false
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: [-1, 1, 5, 10, 20]
                    delegate: Rectangle {
                        required property int modelData
                        Layout.fillWidth: true; height: 38; radius: 8
                        color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.buttonBg
                        border.width: 1; border.color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: modelData > 0 ? ("+" + modelData) : String(modelData); color: modelData > 0 ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.addQuestionDelta(modelData) }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 9. AMBIENT SOUNDS & MEDIA
    Component {
        id: compAmbient
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            Text { text: hud.uiLang === "en" ? "AMBIENT & MEDIA (WEB)" : "ORTAM SESLERİ & MEDYA (WEB)"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            Text {
                text: hud.uiLang === "en"
                    ? "Rain, Ocean, Fireplace, YouTube & Spotify run in the browser window:"
                    : "Yağmur, Okyanus, Şömine, YouTube ve Spotify tarayıcıda açılır:"
                color: hud.palette.textSecondary
                font.pixelSize: hud.fs(12)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: [
                        { l: hud.uiLang === "en" ? "Odak Audio" : "Ortam Sesleri", u: Plasmoid.configuration.webAppUrl },
                        { l: "YouTube", u: "https://music.youtube.com" },
                        { l: "Spotify", u: "https://open.spotify.com" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; height: 38; radius: 8
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.40)
                        Text { anchors.centerIn: parent; text: modelData.l; color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openExternal(modelData.u) }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 10. SYSTEM MONITOR
    Component {
        id: compSysMon
        SysMonCard {
            anchors.fill: parent
            hud: widgetHost.hud
        }
    }

    // 11. MEDIA CONTROLLER
    Component {
        id: compMedia
        MediaCard {
            anchors.fill: parent
            hud: widgetHost.hud
        }
    }

    // 12. AUDIO VOLUME
    Component {
        id: compAudio
        AudioCard {
            anchors.fill: parent
            hud: widgetHost.hud
        }
    }

    // 13. BRIGHTNESS, NIGHT LIGHT & THEME
    Component {
        id: compBrightness
        BrightnessCard {
            anchors.fill: parent
            hud: widgetHost.hud
        }
    }

    // 14. KDE CONNECT
    Component {
        id: compKdeConnect
        KdeConnectCard {
            anchors.fill: parent
            hud: widgetHost.hud
        }
    }
}
