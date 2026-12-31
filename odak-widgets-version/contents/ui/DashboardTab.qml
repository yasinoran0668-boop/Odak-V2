import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/Holidays.js" as Holidays
import "../code/MathEval.js" as MathEval

Item {
    id: view
    required property var hud

    property bool editing: false
    property bool savingProfile: false
    property string calcExpr: ""
    property string calcResult: "0"
    property var calcHistory: []

    readonly property string todayK: Format.dayKey(new Date())
    readonly property var dailyMap: Format.safeJsonParse(hud.dailyLogsJsonLive, {})
    readonly property double todaySec: (dailyMap[todayK] && Number(dailyMap[todayK].workSeconds)) || 0
    readonly property double dailyGoalSec: Math.max(1, Number(Plasmoid.configuration.dailyGoalHours) || 6) * 3600
    readonly property double goalRatio: Math.max(0, Math.min(1, todaySec / dailyGoalSec))
    readonly property int todaySessions: (dailyMap[todayK] && Number(dailyMap[todayK].sessions)) || 0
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
    readonly property var allNotes: Format.safeJsonParse(Plasmoid.configuration.notesJson, [])

    readonly property var weekBars: {
        var arr = [];
        var today = new Date();
        var maxSec = 1800;
        var total = 0;
        for (var i = 6; i >= 0; i--) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var sec = (dailyMap[k] && Number(dailyMap[k].workSeconds)) || 0;
            total += sec;
            if (sec > maxSec) maxSec = sec;
            arr.push({ label: Format.weekdayShort(hud.uiLang, d.getDay()), sec: sec, isToday: i === 0 });
        }
        return { items: arr, maxSec: maxSec, total: total };
    }

    readonly property var visibleWidgets: {
        var out = [];
        var list = hud.dashboardLayout || [];
        for (var i = 0; i < list.length; i++) if (list[i].visible) out.push(list[i]);
        return out;
    }

    readonly property var hiddenWidgets: {
        var out = [];
        var list = hud.dashboardLayout || [];
        for (var i = 0; i < list.length; i++) if (!list[i].visible) out.push(list[i]);
        return out;
    }

    readonly property var allProfiles: {
        var out = [];
        var i;
        var b = hud.builtinDashboardPresets || [];
        var c = hud.customDashboardProfiles || [];
        for (i = 0; i < b.length; i++) out.push(b[i]);
        for (i = 0; i < c.length; i++) out.push(c[i]);
        return out;
    }

    function widgetTitle(id) {
        if (id === "clock") return hud.tr("CLOCK");
        if (id === "countdown") return hud.tr("COUNTDOWN");
        if (id === "today") return hud.tr("TODAY");
        if (id === "focus") return hud.tr("FOCUS");
        if (id === "calendar") return hud.tr("CALENDAR");
        if (id === "tasks") return hud.tr("NOTES");
        if (id === "stopwatch") return hud.tr("STOPWATCH");
        if (id === "progress") return hud.tr("PROGRESS");
        if (id === "weather") return hud.tr("WEATHER");
        if (id === "prayer") return hud.tr("PRAYER");
        if (id === "calculator") return hud.tr("CALC");
        if (id === "goals") return hud.tr("MULTI_GOALS");
        if (id === "intentions") return hud.tr("DAILY_INTENTION");
        if (id === "topics") return hud.tr("TOPICS");
        if (id === "questions") return hud.tr("QUESTIONS");
        if (id === "ambient") return hud.uiLang === "en" ? "AMBIENT & MEDIA" : "ORTAM & MEDYA";
        return id;
    }

    function heightPxFor(hKey) {
        if (hKey === "s") return 156;
        if (hKey === "l") return 300;
        return 222;
    }

    function heightLabel(hKey) {
        if (hKey === "s") return hud.uiLang === "en" ? "S" : "K";
        if (hKey === "l") return hud.uiLang === "en" ? "L" : "U";
        return hud.uiLang === "en" ? "M" : "O";
    }

    function componentForId(id) {
        if (id === "clock") return compClock;
        if (id === "countdown") return compCountdown;
        if (id === "today") return compToday;
        if (id === "focus") return compFocus;
        if (id === "calendar") return compCalendar;
        if (id === "tasks") return compNotes;
        if (id === "stopwatch") return compStopwatch;
        if (id === "progress") return compProgress;
        if (id === "weather") return compWeather;
        if (id === "prayer") return compPrayer;
        if (id === "calculator") return compCalculator;
        if (id === "goals") return compGoals;
        if (id === "intentions") return compIntentions;
        if (id === "topics") return compTopics;
        if (id === "questions") return compQuestions;
        if (id === "ambient") return compAmbient;
        return null;
    }

    function evalCalc() {
        var res = MathEval.evaluate(calcExpr);
        calcResult = res.ok ? res.value : res.error;
    }

    function appendCalc(tok) {
        if (tok === "C") {
            calcExpr = "";
            calcResult = "0";
        } else if (tok === "=") {
            evalCalc();
            if (calcResult !== "ERR" && calcExpr.length > 0) {
                var next = [calcExpr + " = " + calcResult];
                for (var i = 0; i < calcHistory.length && i < 3; i++) next.push(calcHistory[i]);
                calcHistory = next;
                calcExpr = calcResult;
            }
        } else {
            calcExpr += tok;
            evalCalc();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // Top presets & customization bar (matching Odak Web!)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                clip: true
                QQC2.ScrollBar.vertical.policy: QQC2.ScrollBar.AlwaysOff
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                RowLayout {
                    spacing: 4

                    Repeater {
                        model: view.allProfiles
                        delegate: Rectangle {
                            required property var modelData
                            height: 24
                            width: profRow.implicitWidth + 14
                            radius: 6
                            color: profMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                            border.width: 1
                            border.color: profMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder

                            RowLayout {
                                id: profRow
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    text: modelData.name
                                    color: hud.palette.textSecondary
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Text {
                                    visible: !modelData.builtin && view.editing
                                    text: "×"
                                    color: "#F87171"
                                    font.pixelSize: 11
                                    font.bold: true
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hud.deleteDashboardProfile(modelData.id)
                                    }
                                }
                            }
                            MouseArea {
                                id: profMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.applyDashboardProfile(modelData.layout)
                            }
                        }
                    }

                    // Save profile trigger / form
                    Rectangle {
                        visible: !view.savingProfile
                        height: 24
                        width: saveProfTxt.implicitWidth + 14
                        radius: 6
                        color: "transparent"
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            id: saveProfTxt
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? "+ Save profile" : "+ Profil kaydet"
                            color: hud.palette.textMuted
                            font.pixelSize: 10
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                view.savingProfile = true;
                                profNameInput.forceActiveFocus();
                            }
                        }
                    }

                    QQC2.TextField {
                        id: profNameInput
                        visible: view.savingProfile
                        Layout.preferredWidth: 120
                        height: 24
                        placeholderText: hud.uiLang === "en" ? "Profile name" : "Profil adı"
                        color: hud.palette.textPrimary
                        font.pixelSize: 10
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                        onAccepted: {
                            if (hud.saveDashboardProfile(text)) {
                                text = "";
                                view.savingProfile = false;
                            }
                        }
                    }
                    Rectangle {
                        visible: view.savingProfile
                        height: 24; width: 46; radius: 6; color: hud.palette.accent
                        Text { anchors.centerIn: parent; text: hud.uiLang === "en" ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: 9; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.saveDashboardProfile(profNameInput.text)) {
                                    profNameInput.text = "";
                                    view.savingProfile = false;
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: view.savingProfile
                        height: 24; width: 22; radius: 6; color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.savingProfile = false }
                    }
                }
            }

            Rectangle {
                visible: view.editing
                height: 24
                width: resetTxt.implicitWidth + 14
                radius: 6
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text { id: resetTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Reset" : "Sıfırla"; color: hud.palette.textSecondary; font.pixelSize: 10; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
            }

            Rectangle {
                height: 24
                width: editTxt.implicitWidth + 18
                radius: 6
                color: view.editing ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: view.editing ? hud.palette.accent : hud.palette.cardBorder
                Text {
                    id: editTxt
                    anchors.centerIn: parent
                    text: view.editing
                        ? (hud.uiLang === "en" ? "Done" : "Bitti")
                        : (hud.uiLang === "en" ? "Customize (" + view.visibleWidgets.length + "/16)" : "Özelleştir (" + view.visibleWidgets.length + "/16)")
                    color: view.editing ? hud.palette.onAccent : hud.palette.textPrimary
                    font.pixelSize: 10
                    font.bold: true
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.editing = !view.editing }
            }
        }

        // Add Widget Tray (Customize mode)
        Rectangle {
            visible: view.editing
            Layout.fillWidth: true
            Layout.preferredHeight: hiddenFlow.implicitHeight + 14
            radius: 9
            color: Theme.rgba(hud.palette.accent, 0.08)
            border.width: 1
            border.color: Theme.rgba(hud.palette.accent, 0.35)

            Flow {
                id: hiddenFlow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 5

                Text {
                    visible: view.hiddenWidgets.length === 0
                    text: hud.uiLang === "en" ? "All 16 widgets are visible." : "Tüm 16 widget görünür durumda."
                    color: hud.palette.textMuted
                    font.pixelSize: 10
                }

                Repeater {
                    model: view.hiddenWidgets
                    delegate: Rectangle {
                        required property var modelData
                        height: 24
                        width: addLbl.implicitWidth + 16
                        radius: 6
                        color: hud.palette.subCardBg
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        Text {
                            id: addLbl
                            anchors.centerIn: parent
                            text: "+ " + view.widgetTitle(modelData.id)
                            color: hud.palette.accent
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.setDashboardWidgetVisible(modelData.id, true)
                        }
                    }
                }
            }
        }

        // Empty state
        Rectangle {
            visible: view.visibleWidgets.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.uiLang === "en" ? "All dashboard widgets are hidden" : "Tüm pano kartları gizli"
                    color: hud.palette.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 28; width: restoreTxt.implicitWidth + 20; radius: 7; color: hud.palette.accent
                    Text { id: restoreTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Restore defaults" : "Varsayılana dön"; color: hud.palette.onAccent; font.pixelSize: 11; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
                }
            }
        }

        // Scrollable 2-column grid of active widgets
        QQC2.ScrollView {
            visible: view.visibleWidgets.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            GridLayout {
                width: view.width - 12
                columns: view.width >= 600 ? 2 : 1
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: view.visibleWidgets
                    delegate: ColumnLayout {
                        required property int index
                        required property var modelData
                        readonly property int cols: view.width >= 600 ? 2 : 1
                        readonly property bool isFull: Boolean(modelData.full) && cols === 2

                        Layout.fillWidth: true
                        Layout.columnSpan: isFull ? 2 : 1
                        spacing: 3

                        // Edit strip above card
                        Rectangle {
                            visible: view.editing
                            Layout.fillWidth: true
                            height: 22
                            radius: 6
                            color: Theme.rgba(hud.palette.accent, 0.14)
                            border.width: 1
                            border.color: Theme.rgba(hud.palette.accent, 0.40)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 4
                                spacing: 4

                                Text {
                                    text: view.widgetTitle(modelData.id)
                                    color: hud.palette.textPrimary
                                    font.pixelSize: 10
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Move ←
                                Rectangle {
                                    width: 18; height: 16; radius: 4; color: hud.palette.buttonBg
                                    opacity: index > 0 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "←"; color: hud.palette.textPrimary; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; enabled: index > 0; cursorShape: Qt.PointingHandCursor; onClicked: hud.moveDashboardWidget(modelData.id, -1) }
                                }
                                // Move →
                                Rectangle {
                                    width: 18; height: 16; radius: 4; color: hud.palette.buttonBg
                                    opacity: index < view.visibleWidgets.length - 1 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "→"; color: hud.palette.textPrimary; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; enabled: index < view.visibleWidgets.length - 1; cursorShape: Qt.PointingHandCursor; onClicked: hud.moveDashboardWidget(modelData.id, 1) }
                                }
                                // Height K/O/U
                                Rectangle {
                                    width: 22; height: 16; radius: 4; color: hud.palette.buttonBg
                                    Text { anchors.centerIn: parent; text: view.heightLabel(modelData.h); color: hud.palette.accent; font.pixelSize: 9; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.cycleDashboardWidgetHeight(modelData.id) }
                                }
                                // Width 1/2 <-> Full
                                Rectangle {
                                    visible: cols === 2
                                    height: 16; width: spanTxt.implicitWidth + 8; radius: 4
                                    color: modelData.full ? hud.palette.accent : hud.palette.buttonBg
                                    Text { id: spanTxt; anchors.centerIn: parent; text: modelData.full ? "Tam" : "1/2"; color: modelData.full ? hud.palette.onAccent : hud.palette.textSecondary; font.pixelSize: 9; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleDashboardWidgetFull(modelData.id) }
                                }
                                // Hide
                                Rectangle {
                                    width: 18; height: 16; radius: 4; color: Qt.rgba(0.9, 0.25, 0.25, 0.22)
                                    Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.setDashboardWidgetVisible(modelData.id, false) }
                                }
                            }
                        }

                        // Card container
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: view.heightPxFor(modelData.h)
                            radius: 11
                            color: hud.palette.subCardBg
                            border.width: 1
                            border.color: view.editing ? Theme.rgba(hud.palette.accent, 0.45) : hud.palette.cardBorder
                            clip: true

                            Loader {
                                anchors.fill: parent
                                sourceComponent: view.componentForId(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // 1. CLOCK
    Component {
        id: compClock
        Item {
            anchors.fill: parent
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 4
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4
                    FlipDigit { digit: hud.clockHours[0]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                    FlipDigit { digit: hud.clockHours[1]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                    Text { text: ":"; color: hud.palette.textMuted; font.pixelSize: 32; font.bold: true }
                    FlipDigit { digit: hud.clockMinutes[0]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                    FlipDigit { digit: hud.clockMinutes[1]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                    Text { text: ":"; color: hud.palette.textMuted; font.pixelSize: 32; font.bold: true }
                    FlipDigit { digit: hud.clockSeconds[0]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.accent; accentBorder: Theme.rgba(hud.palette.accent, 0.45) }
                    FlipDigit { digit: hud.clockSeconds[1]; cardSize: 54; cardBg: hud.palette.flipBg; textColor: hud.palette.accent; accentBorder: Theme.rgba(hud.palette.accent, 0.45) }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.clockWeekday + " · " + hud.clockDateStr + " · " + hud.clockTimeZone
                    color: hud.palette.textMuted
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }
    }

    // 2. COUNTDOWN
    Component {
        id: compCountdown
        Item {
            anchors.fill: parent
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 28
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (Plasmoid.configuration.customTitle || "YKS").toUpperCase()
                    color: hud.palette.textMuted
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.4
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Repeater {
                        model: [
                            { l: hud.tr("DAYS"), v: hud.countdown.days, hi: false },
                            { l: hud.tr("HOURS"), v: hud.countdown.hours, hi: false },
                            { l: hud.tr("MINUTES"), v: hud.countdown.minutes, hi: false },
                            { l: hud.tr("SECONDS"), v: hud.countdown.seconds, hi: true }
                        ]
                        delegate: ColumnLayout {
                            required property var modelData
                            spacing: 2
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.v
                                color: modelData.hi ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: 28
                                font.bold: true
                                font.family: "monospace"
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.l
                                color: modelData.hi ? hud.palette.accent : hud.palette.textMuted
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }
                    ColumnLayout {
                        visible: Boolean(Plasmoid.configuration.showMilliseconds)
                        spacing: 2
                        Text { Layout.alignment: Qt.AlignHCenter; text: hud.countdown.centis; color: hud.palette.accent; font.pixelSize: 22; font.bold: true; font.family: "monospace" }
                        Text { Layout.alignment: Qt.AlignHCenter; text: hud.uiLang === "en" ? "MS" : "SAL"; color: hud.palette.textMuted; font.pixelSize: 9 }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 5; radius: 3; color: hud.palette.rowAlt
                    Rectangle { height: parent.height; width: Math.max(4, parent.width * hud.countdown.ratio); radius: 3; color: hud.palette.accent }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.countdown.percent
                    color: hud.palette.accent
                    font.pixelSize: 10
                    font.bold: true
                    font.family: "monospace"
                }
            }
        }
    }

    // 3. TODAY (Circular GoalRing matching Odak Web!)
    Component {
        id: compToday
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Text { text: hud.tr("TODAY"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.4 }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                GoalRing {
                    ratio: view.goalRatio
                    size: 76
                    strokeWidth: 7
                    trackColor: hud.palette.rowAlt
                    fillColor: hud.palette.accent
                    textColor: hud.palette.textPrimary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text { text: Format.formatDurationShort(view.todaySec, hud.uiLang); color: hud.palette.textPrimary; font.pixelSize: 18; font.bold: true }
                    Text { text: hud.tr("GOAL") + " " + Plasmoid.configuration.dailyGoalHours + " sa · " + view.todayQ + "/" + view.qGoal + " soru"; color: hud.palette.textMuted; font.pixelSize: 10 }
                    Text { text: view.streakDays + " " + hud.tr("DAYS_UNIT") + " " + hud.tr("STREAK").toLowerCase(); color: hud.palette.accent; font.pixelSize: 11; font.bold: true }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: (view.todayIntent.priorities || []).filter(function(p) { return !p.done; }).slice(0, 2)
                    delegate: Text {
                        required property var modelData
                        text: "• " + modelData.text
                        color: hud.palette.textSecondary
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 4. FOCUS / POMODORO mini card
    Component {
        id: compFocus
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("FOCUS") + " · " + (Plasmoid.configuration.activeSubject || "-"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Rectangle {
                    height: 20; width: pModeTxt.implicitWidth + 10; radius: 5
                    color: Theme.rgba(hud.palette.accent, 0.14)
                    Text {
                        id: pModeTxt; anchors.centerIn: parent
                        text: Plasmoid.configuration.pomodoroEnabled ? "POMO" : hud.tr("FREE")
                        color: hud.palette.accent; font.pixelSize: 9; font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.setPomodoroMode(!Plasmoid.configuration.pomodoroEnabled) }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Plasmoid.configuration.pomodoroEnabled ? hud.wbPhaseRemaining : Format.formatHms(hud.wbActive === "break" ? hud.wbBreakMs : hud.wbWorkMs)
                color: hud.wbActive === "work" ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: 40
                font.bold: true
                font.family: "monospace"
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: hud.wbActive === "idle" ? hud.tr("READY") : (hud.wbActive === "work" ? hud.tr("WORK") : hud.tr("BREAK"))
                color: hud.wbActive === "work" ? hud.palette.accent : hud.palette.textMuted
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.2
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 30; radius: 7
                    color: hud.wbActive === "work" ? hud.palette.dangerBg : hud.palette.accent
                    Text {
                        anchors.centerIn: parent
                        text: hud.wbActive === "idle" ? hud.tr("START WORK") : (hud.wbActive === "work" ? hud.tr("TAKE BREAK") : hud.tr("BACK TO WORK"))
                        color: hud.wbActive === "work" ? hud.palette.onDanger : hud.palette.onAccent
                        font.pixelSize: 10; font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleFocus() }
                }
                Rectangle {
                    width: 68; height: 30; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    opacity: hud.wbActive === "idle" ? 0.45 : 1.0
                    Text { anchors.centerIn: parent; text: hud.tr("PAUSE"); color: hud.palette.textPrimary; font.pixelSize: 10; font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: hud.wbActive !== "idle"; cursorShape: Qt.PointingHandCursor; onClicked: hud.pauseFocus() }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 5. CALENDAR mini card
    Component {
        id: compCalendar
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4
            readonly property date nowDt: new Date()
            readonly property int cYear: nowDt.getFullYear()
            readonly property int cMonth: nowDt.getMonth()
            readonly property var miniCells: {
                var cells = [];
                var first = new Date(cYear, cMonth, 1);
                var startCol = (first.getDay() + 6) % 7;
                var dim = new Date(cYear, cMonth + 1, 0).getDate();
                for (var i = 0; i < 35; i++) {
                    var dayNum = i - startCol + 1;
                    var valid = dayNum >= 1 && dayNum <= dim;
                    var hol = valid ? Holidays.forDate(cYear, cMonth + 1, dayNum, hud.uiLang, true, true) : { official: [], special: [] };
                    cells.push({ d: valid ? dayNum : 0, isToday: valid && dayNum === nowDt.getDate(), off: hol.official.length > 0, sp: hol.special.length > 0 });
                }
                return cells;
            }
            Text {
                text: Format.monthFull(hud.uiLang, cMonth).toUpperCase() + " " + cYear
                color: hud.palette.accent; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1
            }
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: Format.weekdayShortMon(hud.uiLang)
                    delegate: Text { required property string modelData; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: modelData; color: hud.palette.textMuted; font.pixelSize: 9; font.bold: true }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 7; rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: miniCells
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 4
                        color: modelData.isToday ? Theme.rgba(hud.palette.accent, 0.25) : (modelData.d > 0 ? hud.palette.rowAlt : "transparent")
                        border.width: modelData.isToday ? 1 : 0; border.color: hud.palette.accent
                        Text {
                            anchors.centerIn: parent
                            text: modelData.d > 0 ? String(modelData.d) : ""
                            color: modelData.off ? "#F87171" : (modelData.isToday ? hud.palette.accent : hud.palette.textPrimary)
                            font.pixelSize: 10; font.bold: modelData.isToday || modelData.off
                        }
                    }
                }
            }
        }
    }

    // 6. NOTES mini card
    Component {
        id: compNotes
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5
            Text { text: hud.tr("NOTES"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: view.allNotes.filter(function(n) { return !n.archived; }).slice(0, 6)
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 34; radius: 6; color: hud.palette.rowAlt
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 5; spacing: 1
                        Text { text: (modelData.pinned ? "📌 " : "") + (modelData.title || ""); color: hud.palette.textPrimary; font.pixelSize: 10; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: String(modelData.body || "").replace(/\n/g, " "); color: hud.palette.textMuted; font.pixelSize: 9; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                }
            }
        }
    }

    // 7. STOPWATCH mini card
    Component {
        id: compStopwatch
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            Text { text: hud.tr("STOPWATCH"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: hud.swDisplay
                color: hud.swRunning ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: 32; font.bold: true; font.family: "monospace"
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 6; color: hud.swRunning ? hud.palette.dangerBg : hud.palette.accent
                    Text { anchors.centerIn: parent; text: hud.swRunning ? hud.tr("PAUSE") : hud.tr("START"); color: hud.swRunning ? hud.palette.onDanger : hud.palette.onAccent; font.pixelSize: 10; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.swRunning ? hud.pauseStopwatch() : hud.startStopwatch() }
                }
                Rectangle {
                    width: 56; height: 28; radius: 6; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    opacity: hud.swRunning ? 1.0 : 0.45
                    Text { anchors.centerIn: parent; text: hud.tr("LAP"); color: hud.palette.textPrimary; font.pixelSize: 10; font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: hud.swRunning; cursorShape: Qt.PointingHandCursor; onClicked: hud.lapStopwatch() }
                }
                Rectangle {
                    width: 56; height: 28; radius: 6; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↺"; color: hud.palette.textSecondary; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetStopwatch() }
                }
            }
            Repeater {
                model: hud.swLaps.slice(0, 2)
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Text { text: "#" + modelData.lap; color: hud.palette.textMuted; font.pixelSize: 10; Layout.fillWidth: true }
                    Text { text: modelData.total; color: hud.palette.textPrimary; font.pixelSize: 10; font.family: "monospace" }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 8. PROGRESS mini card
    Component {
        id: compProgress
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("LAST 7 DAYS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true }
                Text { text: Format.formatDurationShort(view.weekBars.total, hud.uiLang); color: hud.palette.accent; font.pixelSize: 11; font.bold: true }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                Repeater {
                    model: view.weekBars.items
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 3
                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            Rectangle {
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                height: Math.max(4, parent.height * (modelData.sec / Math.max(1, view.weekBars.maxSec)))
                                radius: 4
                                color: modelData.isToday ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.42)
                            }
                        }
                        Text { Layout.alignment: Qt.AlignHCenter; text: modelData.label; color: modelData.isToday ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: 9; font.bold: modelData.isToday }
                    }
                }
            }
        }
    }

    // 9. WEATHER (Enhanced spacious layout!)
    Component {
        id: compWeather
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("WEATHER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: 11; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Text {
                    text: hud.weatherLoading ? "..." : hud.tr("REFRESH")
                    color: hud.palette.accent; font.pixelSize: 10; font.bold: true
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchWeather(true) }
                }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                Text { text: view.wDesc.icon; font.pixelSize: 44; color: hud.palette.textPrimary }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text {
                        text: (hud.weatherData && hud.weatherData.temp !== undefined) ? (hud.weatherData.temp + "°C") : "--°C"
                        color: hud.palette.textPrimary; font.pixelSize: 32; font.bold: true
                    }
                    Text {
                        text: view.wDesc.label + ((hud.weatherData && hud.weatherData.feels !== undefined) ? ("  ·  " + (hud.uiLang === "en" ? "Feels " : "Hissedilen ") + hud.weatherData.feels + "°C  ·  " + hud.weatherData.wind + " km/s") : "")
                        color: hud.palette.textSecondary; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 10. PRAYER TIMES (Enhanced spacious layout!)
    Component {
        id: compPrayer
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("PRAYER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: 11; font.bold: true; Layout.fillWidth: true }
                Text {
                    text: view.nextPrayer ? (hud.tr("NEXT_PRAYER") + ": " + view.nextPrayer.name + " (" + view.nextPrayer.remain + ")") : ""
                    color: hud.palette.accent; font.pixelSize: 11; font.bold: true
                }
                Text {
                    text: hud.prayerLoading ? "..." : "↻"
                    color: hud.palette.textSecondary; font.pixelSize: 13
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.fetchPrayerTimes(true) }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 3; columnSpacing: 6; rowSpacing: 6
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
                        readonly property bool isNext: view.nextPrayer && view.nextPrayer.key === modelData.k
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 34; radius: 7
                        color: isNext ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.rowAlt
                        border.width: isNext ? 1 : 0; border.color: hud.palette.accent
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            Text { text: modelData.l; color: isNext ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                            Text {
                                text: (hud.prayerData && hud.prayerData.timings && hud.prayerData.timings[modelData.k]) ? hud.prayerData.timings[modelData.k] : "--:--"
                                color: isNext ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: 12; font.bold: true; font.family: "monospace"
                            }
                        }
                    }
                }
            }
        }
    }

    // 11. CALCULATOR (with history)
    Component {
        id: compCalculator
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5
            Text { text: hud.tr("CALC"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            Rectangle {
                Layout.fillWidth: true; height: 36; radius: 6; color: hud.palette.rowAlt
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                    Text { text: view.calcExpr || " "; color: hud.palette.textMuted; font.pixelSize: 11; font.family: "monospace"; elide: Text.ElideLeft; Layout.fillWidth: true }
                    Text { text: view.calcResult; color: hud.palette.accent; font.pixelSize: 16; font.bold: true; font.family: "monospace" }
                }
            }
            RowLayout {
                visible: view.calcHistory.length > 0
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: view.calcHistory
                    delegate: Text { required property string modelData; text: modelData; color: hud.palette.textMuted; font.pixelSize: 9; font.family: "monospace" }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 4; columnSpacing: 4; rowSpacing: 4
                Repeater {
                    model: ["7","8","9","/", "4","5","6","*", "1","2","3","-", "C","0","=","+"]
                    delegate: Rectangle {
                        required property string modelData
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                        color: modelData === "=" ? hud.palette.accent : (modelData === "C" ? Qt.rgba(0.9, 0.25, 0.25, 0.22) : hud.palette.buttonBg)
                        Text { anchors.centerIn: parent; text: modelData; color: modelData === "=" ? hud.palette.onAccent : hud.palette.textPrimary; font.pixelSize: 13; font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.appendCalc(modelData) }
                    }
                }
            }
        }
    }

    // 12. GOALS
    Component {
        id: compGoals
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5
            Text { text: hud.tr("MULTI_GOALS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: hud.goalsList
                delegate: Rectangle {
                    required property var modelData
                    readonly property int dLeft: Format.daysUntilDate(modelData.date)
                    width: ListView.view.width; height: 28; radius: 6; color: hud.palette.rowAlt
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                        Text { text: modelData.title; color: hud.palette.textPrimary; font.pixelSize: 11; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: modelData.date; color: hud.palette.textMuted; font.pixelSize: 9; font.family: "monospace" }
                        Text { text: dLeft >= 0 ? (dLeft + "g") : "✓"; color: hud.palette.accent; font.pixelSize: 12; font.bold: true; font.family: "monospace" }
                    }
                }
            }
            Text { visible: hud.goalsList.length === 0; text: hud.tr("NO_DATA"); color: hud.palette.textMuted; font.pixelSize: 10 }
        }
    }

    // 13. DAILY INTENTIONS
    Component {
        id: compIntentions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5
            Text { text: hud.tr("DAILY_INTENTION"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            QQC2.TextField {
                Layout.fillWidth: true
                text: view.todayIntent.focus || ""
                placeholderText: hud.tr("FOCUS_PLACEHOLDER")
                color: hud.palette.textPrimary; font.pixelSize: 11
                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                onTextEdited: hud.setIntentionFocus(text)
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                QQC2.TextField {
                    id: taskInput; Layout.fillWidth: true; placeholderText: hud.tr("TASK_PLACEHOLDER"); color: hud.palette.textPrimary; font.pixelSize: 10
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
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 3
                model: view.todayIntent.priorities || []
                delegate: RowLayout {
                    required property var modelData
                    width: ListView.view.width; spacing: 6
                    Text {
                        text: modelData.done ? "☑" : "☐"; color: modelData.done ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: 13
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleIntentionTask(modelData.id) }
                    }
                    Text { text: modelData.text; color: modelData.done ? hud.palette.textMuted : hud.palette.textPrimary; font.pixelSize: 10; font.strikeout: Boolean(modelData.done); elide: Text.ElideRight; Layout.fillWidth: true }
                    Text { text: "×"; color: hud.palette.dangerBg; font.pixelSize: 12; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteIntentionTask(modelData.id) } }
                }
            }
        }
    }

    // 14. TOPICS & SPACED REPETITION (+ Calendar button!)
    Component {
        id: compTopics
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5
            Text { text: hud.tr("TOPICS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                QQC2.TextField {
                    id: topicInput; Layout.fillWidth: true; placeholderText: hud.tr("TOPIC_NAME"); color: hud.palette.textPrimary; font.pixelSize: 10
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onAccepted: { if (hud.addTopic(text, Plasmoid.configuration.activeSubject)) text = ""; }
                }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: hud.palette.accent
                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: 13; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (hud.addTopic(topicInput.text, Plasmoid.configuration.activeSubject)) topicInput.text = ""; } }
                }
            }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 3
                model: hud.topicsList
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool due: String(modelData.nextReview || "") <= view.todayK
                    width: ListView.view.width; height: 24; radius: 5
                    color: due ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; spacing: 5
                        Text { text: modelData.name; color: hud.palette.textPrimary; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: modelData.nextReview; color: due ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: 9; font.family: "monospace" }
                        Text {
                            text: "📅"; font.pixelSize: 10
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.addTopicToCalendar(modelData) }
                        }
                        Text {
                            text: "✓"; color: hud.palette.accent; font.pixelSize: 11; font.bold: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.markTopicReviewed(modelData.id) }
                        }
                        Text {
                            text: "×"; color: hud.palette.dangerBg; font.pixelSize: 12
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.deleteTopic(modelData.id) }
                        }
                    }
                }
            }
        }
    }

    // 15. QUESTIONS COUNTER
    Component {
        id: compQuestions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("QUESTIONS"); color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1; Layout.fillWidth: true }
                Text { text: view.todayQ + " / " + view.qGoal; color: hud.palette.accent; font.pixelSize: 16; font.bold: true; font.family: "monospace" }
            }
            Rectangle {
                Layout.fillWidth: true; height: 6; radius: 3; color: hud.palette.rowAlt
                Rectangle { height: parent.height; width: parent.width * Math.min(1, view.todayQ / Math.max(1, view.qGoal)); radius: 3; color: hud.palette.accent }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                Repeater {
                    model: [-1, 1, 5, 10, 20]
                    delegate: Rectangle {
                        required property int modelData
                        Layout.fillWidth: true; height: 32; radius: 7
                        color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.buttonBg
                        border.width: 1; border.color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: modelData > 0 ? ("+" + modelData) : String(modelData); color: modelData > 0 ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: 12; font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.addQuestionDelta(modelData) }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 16. AMBIENT SOUNDS & MEDIA quick launcher (Web/Browser)
    Component {
        id: compAmbient
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Text { text: hud.uiLang === "en" ? "AMBIENT & MEDIA (WEB)" : "ORTAM SESLERİ & MEDYA (WEB)"; color: hud.palette.textMuted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
            Text {
                text: hud.uiLang === "en"
                    ? "Rain, Ocean, Fireplace, YouTube & Spotify run in the browser window:"
                    : "Yağmur, Okyanus, Şömine, YouTube ve Spotify tarayıcıda açılır:"
                color: hud.palette.textSecondary
                font.pixelSize: 10
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: [
                        { l: hud.uiLang === "en" ? "Odak Audio" : "Ortam Sesleri", u: Plasmoid.configuration.webAppUrl },
                        { l: "YouTube", u: "https://music.youtube.com" },
                        { l: "Spotify", u: "https://open.spotify.com" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; height: 32; radius: 7
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.40)
                        Text { anchors.centerIn: parent; text: modelData.l; color: hud.palette.accent; font.pixelSize: 10; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openExternal(modelData.u) }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
