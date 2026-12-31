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

    // Drag-to-reorder & corner/edge drag-to-resize state
    property string draggingId: ""
    property string dragOverId: ""
    property string resizingId: ""
    property string resizeMode: "se"
    property real resizePct: 50
    property int resizePx: 270
    property real resizeStartX: 0
    property real resizeStartY: 0
    property real resizeStartW: 300
    property real resizeStartH: 270

    onEditingChanged: if (!editing) cancelInteractions()
    onVisibleChanged: if (!visible) cancelInteractions()

    function cancelInteractions() {
        draggingId = "";
        dragOverId = "";
        resizingId = "";
    }

    function finishResize() {
        if (!resizingId) return;
        var id = resizingId;
        var pct = resizePct;
        var px = resizePx;
        resizingId = "";
        Qt.callLater(function() {
            hud.setDashboardWidgetSize(id, pct, px);
        });
    }

    function finishDrag() {
        if (!draggingId) return;
        var fromId = draggingId;
        var toId = dragOverId;
        draggingId = "";
        dragOverId = "";
        if (toId && toId !== fromId) {
            Qt.callLater(function() {
                hud.moveDashboardWidgetTo(fromId, toId);
            });
        }
    }

    function startResize(id, mode, viewX, viewY, startW, startH, curPct, curPx) {
        draggingId = "";
        dragOverId = "";
        resizingId = String(id);
        resizeMode = mode || "se";
        resizeStartX = viewX;
        resizeStartY = viewY;
        resizeStartW = startW;
        resizeStartH = startH;
        resizePct = Number(curPct) || 50;
        resizePx = Number(curPx) || 270;
    }

    function updateResize(viewX, viewY) {
        if (!resizingId) return;
        var dx = viewX - resizeStartX;
        var dy = viewY - resizeStartY;
        if (resizeMode === "e" || resizeMode === "se") {
            var rawPct = ((resizeStartW + dx) / Math.max(200, cardsFlow.width)) * 100;
            var snaps = [25, 33.33, 50, 66.67, 75, 100];
            var snapped = Math.max(20, Math.min(100, Math.round(rawPct)));
            for (var s = 0; s < snaps.length; s++) {
                if (Math.abs(rawPct - snaps[s]) < 2.2) {
                    snapped = snaps[s];
                    break;
                }
            }
            resizePct = snapped;
        }
        if (resizeMode === "s" || resizeMode === "se") {
            resizePx = Math.max(130, Math.min(820, Math.round(resizeStartH + dy)));
        }
    }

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

    readonly property var activeNotes: {
        var src = hud.notesList || [];
        var pinned = [];
        var rest = [];
        for (var i = 0; i < src.length; i++) {
            var n = src[i];
            if (!n || n.archived) continue;
            if (n.pinned) pinned.push(n);
            else rest.push(n);
        }
        return pinned.concat(rest);
    }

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
        if (id === "sysmon") return hud.uiLang === "en" ? "SYSTEM MONITOR" : "SİSTEM MONİTÖRÜ";
        if (id === "media") return hud.uiLang === "en" ? "MEDIA" : "ORTAM DENETLEYİCİSİ";
        if (id === "audio") return hud.uiLang === "en" ? "AUDIO VOLUME" : "SES DÜZEYİ";
        if (id === "brightness") return hud.uiLang === "en" ? "BRIGHTNESS & COLOR" : "PARLAKLIK & RENK";
        if (id === "kdeconnect") return "KDE CONNECT";
        return id;
    }

    function cardWidthFor(wPct, containerW, gap) {
        var fw = Math.max(200, Number(containerW) || 600);
        var pct = Math.max(20, Math.min(100, Number(wPct) || 50));
        if (fw < 460 || pct >= 99) return fw;
        // Snap common preset percentages to exact rational fractions so rows pack 100% edge-to-edge
        var frac = pct / 100;
        if (Math.abs(pct - 25) < 0.8) frac = 1 / 4;
        else if (Math.abs(pct - 33.33) < 0.8) frac = 1 / 3;
        else if (Math.abs(pct - 50) < 0.8) frac = 1 / 2;
        else if (Math.abs(pct - 66.67) < 0.8) frac = 2 / 3;
        else if (Math.abs(pct - 75) < 0.8) frac = 3 / 4;
        var w = Math.floor((fw + gap) * frac - gap);
        return Math.max(150, Math.min(fw, w));
    }

    function nearPct(a, b) {
        return Math.abs(Number(a) - Number(b)) < 1.2;
    }

    function findDropTarget(viewX, viewY) {
        for (var i = 0; i < cardsRepeater.count; i++) {
            var it = cardsRepeater.itemAt(i);
            if (!it) continue;
            var local = it.mapFromItem(view, viewX, viewY);
            if (local.x >= 0 && local.x <= it.width && local.y >= 0 && local.y <= it.height) {
                return String(it.widgetId || "");
            }
        }
        return "";
    }

    function moveVertical(id, dir) {
        // Find real visual card above (dir < 0) or below (dir > 0) based on Flow coordinates
        var cur = null;
        for (var i = 0; i < cardsRepeater.count; i++) {
            var it = cardsRepeater.itemAt(i);
            if (it && String(it.widgetId) === String(id)) { cur = it; break; }
        }
        if (!cur) {
            hud.moveDashboardWidget(id, dir < 0 ? -2 : 2);
            return;
        }
        var cx = cur.x + cur.width / 2;
        var bestId = "";
        var bestScore = 1e9;
        for (var j = 0; j < cardsRepeater.count; j++) {
            var other = cardsRepeater.itemAt(j);
            if (!other || String(other.widgetId) === String(id)) continue;
            var dy = other.y - cur.y;
            if (dir < 0 && dy >= -10) continue;
            if (dir > 0 && dy <= 10) continue;
            var ox = other.x + other.width / 2;
            var score = Math.abs(dy) * 1.6 + Math.abs(ox - cx);
            if (score < bestScore) {
                bestScore = score;
                bestId = String(other.widgetId);
            }
        }
        if (bestId) hud.moveDashboardWidgetTo(id, bestId);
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
        if (id === "sysmon") return compSysMon;
        if (id === "media") return compMedia;
        if (id === "audio") return compAudio;
        if (id === "brightness") return compBrightness;
        if (id === "kdeconnect") return compKdeConnect;
        return null;
    }

    function evalCalc() {
        var res = MathEval.evaluate(calcExpr);
        calcResult = res.ok ? res.value : res.error;
    }

    function appendCalc(tok) {
        if (tok === "AC") {
            calcExpr = "";
            calcResult = "0";
            calcHistory = [];
        } else if (tok === "C") {
            calcExpr = "";
            calcResult = "0";
        } else if (tok === "⌫") {
            calcExpr = calcExpr.slice(0, Math.max(0, calcExpr.length - 1));
            evalCalc();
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
        spacing: 8

        // Top presets & customization bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                clip: true
                QQC2.ScrollBar.vertical.policy: QQC2.ScrollBar.AlwaysOff
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                RowLayout {
                    spacing: 5

                    Repeater {
                        model: view.allProfiles
                        delegate: Rectangle {
                            required property var modelData
                            height: 28
                            width: profRow.implicitWidth + 16
                            radius: 7
                            color: profMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                            border.width: 1
                            border.color: profMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder

                            RowLayout {
                                id: profRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: modelData.name
                                    color: hud.palette.textSecondary
                                    font.pixelSize: hud.fs(12)
                                    font.bold: true
                                }
                                Text {
                                    visible: !modelData.builtin && view.editing
                                    text: "×"
                                    color: "#F87171"
                                    font.pixelSize: hud.fs(13)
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
                        height: 28
                        width: saveProfTxt.implicitWidth + 16
                        radius: 7
                        color: "transparent"
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            id: saveProfTxt
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? "+ Save profile" : "+ Profil kaydet"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(12)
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
                        Layout.preferredWidth: 140
                        height: 28
                        placeholderText: hud.uiLang === "en" ? "Profile name" : "Profil adı"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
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
                        height: 28; width: 58; radius: 6; color: hud.palette.accent
                        Text { anchors.centerIn: parent; text: hud.uiLang === "en" ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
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
                        height: 28; width: 26; radius: 6; color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.savingProfile = false }
                    }
                }
            }

            Rectangle {
                visible: view.editing
                height: 28
                width: resetTxt.implicitWidth + 16
                radius: 7
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text { id: resetTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Reset" : "Sıfırla"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
            }

            Rectangle {
                height: 28
                width: editTxt.implicitWidth + 20
                radius: 7
                color: view.editing ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: view.editing ? hud.palette.accent : hud.palette.cardBorder
                Text {
                    id: editTxt
                    anchors.centerIn: parent
                    text: view.editing
                        ? (hud.uiLang === "en" ? "Done" : "Bitti")
                        : (hud.uiLang === "en"
                            ? "Customize (" + view.visibleWidgets.length + "/" + hud.dashboardLayout.length + ")"
                            : "Özelleştir (" + view.visibleWidgets.length + "/" + hud.dashboardLayout.length + ")")
                    color: view.editing ? hud.palette.onAccent : hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.editing = !view.editing }
            }
        }

        // Add Widget Tray (Customize mode)
        Rectangle {
            visible: view.editing
            Layout.fillWidth: true
            Layout.preferredHeight: hiddenFlow.implicitHeight + 16
            radius: 10
            color: Theme.rgba(hud.palette.accent, 0.08)
            border.width: 1
            border.color: Theme.rgba(hud.palette.accent, 0.35)

            Flow {
                id: hiddenFlow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                Text {
                    visible: view.hiddenWidgets.length === 0
                    text: hud.uiLang === "en"
                        ? "All 16 widgets are visible. Drag ⋮⋮ to reorder or the bottom-right corner to resize."
                        : "Tüm 16 widget görünür. Sıralamak için ⋮⋮ tutamacını sürükleyin, boyutlandırmak için sağ alt köşeden çekin."
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                }

                Repeater {
                    model: view.hiddenWidgets
                    delegate: Rectangle {
                        required property var modelData
                        height: 28
                        width: addLbl.implicitWidth + 18
                        radius: 6
                        color: hud.palette.subCardBg
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        Text {
                            id: addLbl
                            anchors.centerIn: parent
                            text: "+ " + view.widgetTitle(modelData.id)
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(12)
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
            radius: 11
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 10
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.uiLang === "en" ? "All dashboard widgets are hidden" : "Tüm pano kartları gizli"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(15)
                    font.bold: true
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 32; width: restoreTxt.implicitWidth + 24; radius: 7; color: hud.palette.accent
                    Text { id: restoreTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Restore defaults" : "Varsayılana dön"; color: hud.palette.onAccent; font.pixelSize: hud.fs(13); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
                }
            }
        }

        // Scrollable flexible Flow grid matching Odak Web sizing (1/4, 1/3, 1/2, 2/3, 3/4, Tam, ↕, drag & drop, corner resize)
        QQC2.ScrollView {
            id: dashScroll
            visible: view.visibleWidgets.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            Flow {
                id: cardsFlow
                width: Math.max(200, dashScroll.availableWidth)
                spacing: Math.max(4, Math.min(16, Number(Plasmoid.configuration.dashGapPx) || 8))

                Repeater {
                    id: cardsRepeater
                    model: view.visibleWidgets
                    delegate: Item {
                        id: cardWrap
                        required property int index
                        required property var modelData
                        readonly property string widgetId: String(modelData.id)
                        readonly property bool isResizing: view.editing && view.resizingId === widgetId
                        readonly property real activeWPct: isResizing ? view.resizePct : Number(modelData.wPct || 50)
                        readonly property int activeHPx: isResizing ? view.resizePx : Number(modelData.hPx || 270)
                        readonly property bool isDragSource: view.editing && view.draggingId === widgetId
                        readonly property bool isDropTarget: view.editing && view.draggingId !== "" && view.draggingId !== widgetId && view.dragOverId === widgetId

                        width: view.cardWidthFor(activeWPct, cardsFlow.width, cardsFlow.spacing)
                        height: (view.editing ? editBar.height + 4 : 0) + activeHPx
                        opacity: isDragSource ? 0.55 : 1.0
                        z: isDragSource || isResizing ? 20 : 1

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 4

                            // Web-parity edit bar (drag handle, title, %·px badge, ← → ↑ ↓, 1/4 1/3 1/2 2/3 3/4 1/1 − +, height 1x/2x/3x ↕−/↕+, ×)
                            Rectangle {
                                id: editBar
                                visible: view.editing
                                Layout.fillWidth: true
                                implicitHeight: editBarFlow.implicitHeight + 10
                                height: implicitHeight
                                radius: 7
                                color: Theme.rgba(hud.palette.accent, 0.14)
                                border.width: 1
                                border.color: Theme.rgba(hud.palette.accent, 0.42)

                                Flow {
                                    id: editBarFlow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    spacing: 4

                                    // Drag handle (press & drag onto another card to reorder)
                                    Rectangle {
                                        height: 22
                                        width: dragGripRow.implicitWidth + 10
                                        radius: 5
                                        color: dragHandleArea.pressed ? hud.palette.accent : hud.palette.buttonBg
                                        border.width: 1
                                        border.color: Theme.rgba(hud.palette.accent, 0.45)

                                        RowLayout {
                                            id: dragGripRow
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Text {
                                                text: "⋮⋮"
                                                color: dragHandleArea.pressed ? hud.palette.onAccent : hud.palette.accent
                                                font.pixelSize: hud.fs(12)
                                                font.bold: true
                                            }
                                            Text {
                                                text: view.widgetTitle(cardWrap.widgetId)
                                                color: dragHandleArea.pressed ? hud.palette.onAccent : hud.palette.textPrimary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: dragHandleArea
                                            anchors.fill: parent
                                            preventStealing: true
                                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                            onPressed: {
                                                view.resizingId = "";
                                                view.draggingId = cardWrap.widgetId;
                                                view.dragOverId = cardWrap.widgetId;
                                            }
                                            onPositionChanged: function(mouse) {
                                                if (view.draggingId !== cardWrap.widgetId) return;
                                                if (!(mouse.buttons & Qt.LeftButton)) {
                                                    view.finishDrag();
                                                    return;
                                                }
                                                var pt = dragHandleArea.mapToItem(view, mouse.x, mouse.y);
                                                var target = view.findDropTarget(pt.x, pt.y);
                                                if (target) view.dragOverId = target;
                                            }
                                            onReleased: view.finishDrag()
                                            onCanceled: view.cancelInteractions()
                                        }
                                    }

                                    // Live dimension badge
                                    Rectangle {
                                        height: 22
                                        width: dimLbl.implicitWidth + 10
                                        radius: 5
                                        color: Theme.rgba(hud.palette.accent, 0.12)
                                        Text {
                                            id: dimLbl
                                            anchors.centerIn: parent
                                            text: Math.round(cardWrap.activeWPct) + "% · " + cardWrap.activeHPx + "px"
                                            color: hud.palette.accent
                                            font.pixelSize: hud.fs(11)
                                            font.bold: true
                                            font.family: "monospace"
                                        }
                                    }

                                    // Width presets (1/4, 1/3, 1/2, 2/3, 3/4, Tam)
                                    Repeater {
                                        model: [
                                            { label: "1/4", pct: 25 },
                                            { label: "1/3", pct: 33.33 },
                                            { label: "1/2", pct: 50 },
                                            { label: "2/3", pct: 66.67 },
                                            { label: "3/4", pct: 75 },
                                            { label: hud.uiLang === "en" ? "Full" : "Tam", pct: 100 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: view.nearPct(cardWrap.activeWPct, modelData.pct)
                                            height: 22
                                            width: wBtnLbl.implicitWidth + 10
                                            radius: 4
                                            color: active ? hud.palette.accent : hud.palette.buttonBg
                                            Text {
                                                id: wBtnLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: active ? hud.palette.onAccent : hud.palette.textSecondary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetWidth(cardWrap.widgetId, modelData.pct); } }
                                        }
                                    }

                                    // Fine width − / +
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "−"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetWidth(cardWrap.widgetId, -5); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "+"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetWidth(cardWrap.widgetId, 5); } }
                                    }

                                    // Height presets: 1x (K=180), 2x (O=280), 3x (U=390) + fine ↕− / ↕+
                                    Repeater {
                                        model: [
                                            { label: "1x", px: 180, match: cardWrap.activeHPx <= 220 },
                                            { label: "2x", px: 280, match: cardWrap.activeHPx > 220 && cardWrap.activeHPx <= 330 },
                                            { label: "3x", px: 390, match: cardWrap.activeHPx > 330 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            height: 22
                                            width: hBtnLbl.implicitWidth + 10
                                            radius: 4
                                            color: modelData.match ? hud.palette.accent : hud.palette.buttonBg
                                            Text {
                                                id: hBtnLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: modelData.match ? hud.palette.onAccent : hud.palette.textSecondary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetHeightPx(cardWrap.widgetId, modelData.px); } }
                                        }
                                    }
                                    Rectangle {
                                        height: 22; width: 28; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "↕−"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetHeight(cardWrap.widgetId, -25); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 28; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "↕+"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetHeight(cardWrap.widgetId, 25); } }
                                    }

                                    // Reorder ← / → / ↑ / ↓
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index > 0 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "←"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index > 0; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.moveDashboardWidget(cardWrap.widgetId, -1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index < view.visibleWidgets.length - 1 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "→"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index < view.visibleWidgets.length - 1; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.moveDashboardWidget(cardWrap.widgetId, 1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index > 0 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "↑"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index > 0; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); view.moveVertical(cardWrap.widgetId, -1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index < view.visibleWidgets.length - 1 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "↓"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index < view.visibleWidgets.length - 1; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); view.moveVertical(cardWrap.widgetId, 1); } }
                                    }

                                    // Hide button
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: Qt.rgba(0.9, 0.25, 0.25, 0.22)
                                        Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(13); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetVisible(cardWrap.widgetId, false); } }
                                    }
                                }
                            }

                            // Card container
                            Rectangle {
                                id: cardBody
                                Layout.fillWidth: true
                                Layout.preferredHeight: cardWrap.activeHPx
                                radius: 12
                                color: hud.palette.subCardBg
                                border.width: cardWrap.isDropTarget || cardWrap.isResizing ? 2 : 1
                                border.color: cardWrap.isDropTarget || cardWrap.isResizing
                                    ? hud.palette.accent
                                    : (view.editing ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder)
                                clip: true

                                Loader {
                                    anchors.fill: parent
                                    sourceComponent: view.componentForId(cardWrap.widgetId)
                                }

                                // Live resize HUD badge (ONLY visible while actively resizing in Customize mode)
                                Rectangle {
                                    visible: cardWrap.isResizing
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 8
                                    height: 26
                                    width: hudBadgeTxt.implicitWidth + 18
                                    radius: 7
                                    color: hud.palette.accent
                                    z: 40
                                    Text {
                                        id: hudBadgeTxt
                                        anchors.centerIn: parent
                                        text: Math.round(view.resizePct) + "% · " + view.resizePx + "px"
                                        color: hud.palette.onAccent
                                        font.pixelSize: hud.fs(12)
                                        font.bold: true
                                        font.family: "monospace"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: view.cancelInteractions()
                                    }
                                }

                                // Right-edge drag-to-resize width handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 24
                                    width: 7
                                    color: resizeRightArea.pressed || resizeRightArea.containsMouse ? Theme.rgba(hud.palette.accent, 0.35) : "transparent"
                                    z: 34

                                    MouseArea {
                                        id: resizeRightArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeHorCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeRightArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "e", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeRightArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }

                                // Bottom-edge drag-to-resize height handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.rightMargin: 24
                                    anchors.bottom: parent.bottom
                                    height: 7
                                    color: resizeBottomArea.pressed || resizeBottomArea.containsMouse ? Theme.rgba(hud.palette.accent, 0.35) : "transparent"
                                    z: 34

                                    MouseArea {
                                        id: resizeBottomArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeVerCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeBottomArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "s", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeBottomArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }

                                // Bottom-right diagonal corner drag-to-resize handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: Theme.rgba(hud.palette.accent, resizeCornerArea.pressed ? 0.50 : 0.24)
                                    border.width: 1
                                    border.color: hud.palette.accent
                                    z: 35

                                    Text {
                                        anchors.centerIn: parent
                                        text: "◢"
                                        color: hud.palette.accent
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: resizeCornerArea
                                        anchors.fill: parent
                                        preventStealing: true
                                        cursorShape: Qt.SizeFDiagCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeCornerArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "se", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeCornerArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }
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
            id: clockCardRoot
            anchors.fill: parent
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property int digitSz: Math.max(32, Math.min(64, Math.round(Math.min(width / 8.8, height / 2.5))))
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 6
                FlipTimeRow {
                    Layout.alignment: Qt.AlignHCenter
                    hud: view.hud
                    parts: [hud.clockHours, hud.clockMinutes, hud.clockSeconds]
                    highlightIndex: 2
                    useFlip: clockCardRoot.useFlip
                    targetCardSize: clockCardRoot.digitSz
                    availableWidth: Math.max(160, clockCardRoot.width - 24)
                    showColons: true
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.clockWeekday + " · " + hud.clockDateStr + " · " + hud.clockTimeZone
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }
            }
        }
    }

    // 2. COUNTDOWN
    Component {
        id: compCountdown
        Item {
            id: cdCardRoot
            anchors.fill: parent
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property bool showMs: Boolean(Plasmoid.configuration.showMilliseconds)
            readonly property var cdParts: {
                var arr = [hud.countdown.days, hud.countdown.hours, hud.countdown.minutes, hud.countdown.seconds];
                if (showMs) arr.push(hud.countdown.centis);
                return arr;
            }
            readonly property var cdLabels: {
                var arr = [hud.tr("DAYS"), hud.tr("HOURS"), hud.tr("MINUTES"), hud.tr("SECONDS")];
                if (showMs) arr.push(hud.uiLang === "en" ? "MS" : "SAL");
                return arr;
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 24
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (Plasmoid.configuration.customTitle || "YKS").toUpperCase()
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1.4
                }

                FlipTimeRow {
                    Layout.alignment: Qt.AlignHCenter
                    hud: view.hud
                    parts: cdCardRoot.cdParts
                    labels: cdCardRoot.cdLabels
                    highlightIndex: cdCardRoot.cdParts.length - 1
                    fastFromIndex: cdCardRoot.showMs ? 4 : -1
                    useFlip: cdCardRoot.useFlip
                    showColons: false
                    targetCardSize: Math.max(24, Math.min(54, Math.round(cdCardRoot.height / 3.4)))
                    availableWidth: Math.max(160, cdCardRoot.width - 24)
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6; radius: 3; color: hud.palette.rowAlt
                    Rectangle { height: parent.height; width: Math.max(4, parent.width * hud.countdown.ratio); radius: 3; color: hud.palette.accent }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.countdown.percent
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.family: "monospace"
                }
            }
        }
    }

    // 3. TODAY (Circular GoalRing)
    Component {
        id: compToday
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Text { text: hud.tr("TODAY"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1.4 }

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
                    spacing: 4
                    Text { text: Format.formatDurationShort(view.todaySec, hud.uiLang); color: hud.palette.textPrimary; font.pixelSize: hud.fs(20); font.bold: true }
                    Text { text: hud.tr("GOAL") + " " + Plasmoid.configuration.dailyGoalHours + " sa · " + view.todayQ + "/" + view.qGoal + " soru"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                    Text { text: view.streakDays + " " + hud.tr("DAYS_UNIT") + " " + hud.tr("STREAK").toLowerCase(); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Repeater {
                    model: (view.todayIntent.priorities || []).filter(function(p) { return !p.done; }).slice(0, 3)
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

    // 4. FOCUS / POMODORO mini card
    Component {
        id: compFocus
        ColumnLayout {
            id: focusCardRoot
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property string rawTime: Plasmoid.configuration.pomodoroEnabled
                ? hud.wbPhaseRemaining
                : Format.formatHms(hud.wbActive === "break" ? hud.wbBreakMs : hud.wbWorkMs)
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("FOCUS") + " · " + (Plasmoid.configuration.activeSubject || "-"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Rectangle {
                    height: 24; width: pModeTxt.implicitWidth + 14; radius: 6
                    color: Theme.rgba(hud.palette.accent, 0.14)
                    Text {
                        id: pModeTxt; anchors.centerIn: parent
                        text: Plasmoid.configuration.pomodoroEnabled ? "POMO" : hud.tr("FREE")
                        color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.setPomodoroMode(!Plasmoid.configuration.pomodoroEnabled) }
                }
            }

            FlipTimeRow {
                visible: focusCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                hud: view.hud
                parts: String(focusCardRoot.rawTime || "00:00").split(":")
                highlightIndex: String(focusCardRoot.rawTime || "00:00").split(":").length - 1
                accentAll: hud.wbActive === "work"
                useFlip: true
                targetCardSize: Math.max(28, Math.min(54, Math.round(focusCardRoot.height / 4.5)))
                availableWidth: Math.max(150, focusCardRoot.width - 24)
                showColons: true
            }

            Text {
                visible: !focusCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                text: focusCardRoot.rawTime
                color: hud.wbActive === "work" ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: hud.fs(42)
                font.bold: true
                font.family: "monospace"
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: hud.wbActive === "idle" ? hud.tr("READY") : (hud.wbActive === "work" ? hud.tr("WORK") : hud.tr("BREAK"))
                color: hud.wbActive === "work" ? hud.palette.accent : hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1.2
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 34; radius: 8
                    color: hud.wbActive === "work" ? hud.palette.dangerBg : hud.palette.accent
                    Text {
                        anchors.centerIn: parent
                        text: hud.wbActive === "idle" ? hud.tr("START WORK") : (hud.wbActive === "work" ? hud.tr("TAKE BREAK") : hud.tr("BACK TO WORK"))
                        color: hud.wbActive === "work" ? hud.palette.onDanger : hud.palette.onAccent
                        font.pixelSize: hud.fs(12); font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleFocus() }
                }
                Rectangle {
                    width: 82; height: 34; radius: 8; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    opacity: hud.wbActive === "idle" ? 0.45 : 1.0
                    Text { anchors.centerIn: parent; text: hud.tr("PAUSE"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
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
                var totalCells = Math.ceil((startCol + dim) / 7) * 7;
                for (var i = 0; i < totalCells; i++) {
                    var dayNum = i - startCol + 1;
                    var valid = dayNum >= 1 && dayNum <= dim;
                    var hol = valid ? Holidays.forDate(cYear, cMonth + 1, dayNum, hud.uiLang, true, true) : { official: [], special: [] };
                    cells.push({ d: valid ? dayNum : 0, isToday: valid && dayNum === nowDt.getDate(), off: hol.official.length > 0, sp: hol.special.length > 0 });
                }
                return cells;
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Format.monthFull(hud.uiLang, cMonth).toUpperCase() + " " + cYear
                    color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1
                    Layout.fillWidth: true
                }
                Text {
                    text: "↗"; color: hud.palette.textMuted; font.pixelSize: hud.fs(13); font.bold: true
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTab(4) }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: Format.weekdayShortMon(hud.uiLang)
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 7; rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: miniCells
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 1
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        radius: 4
                        color: modelData.isToday ? Theme.rgba(hud.palette.accent, 0.25) : (modelData.d > 0 ? hud.palette.rowAlt : "transparent")
                        border.width: modelData.isToday ? 1 : 0; border.color: hud.palette.accent
                        Text {
                            anchors.centerIn: parent
                            text: modelData.d > 0 ? String(modelData.d) : ""
                            color: modelData.off ? "#F87171" : (modelData.isToday ? hud.palette.accent : hud.palette.textPrimary)
                            font.pixelSize: hud.fs(11); font.bold: modelData.isToday || modelData.off
                        }
                    }
                }
            }
        }
    }

    // 6. NOTES interactive mini card (add note inline, pin, delete, click to open in Notes tab!)
    Component {
        id: compNotes
        ColumnLayout {
            id: notesCard
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            property bool adding: false

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: hud.tr("NOTES") + " (" + view.activeNotes.length + ")"
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 24
                    width: addNoteTxt.implicitWidth + 14
                    radius: 6
                    color: notesCard.adding ? hud.palette.buttonBg : Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1
                    border.color: hud.palette.accent
                    Text {
                        id: addNoteTxt
                        anchors.centerIn: parent
                        text: notesCard.adding
                            ? (hud.uiLang === "en" ? "Cancel" : "Vazgeç")
                            : (hud.uiLang === "en" ? "+ Note" : "+ Not")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            notesCard.adding = !notesCard.adding;
                            if (notesCard.adding) miniNoteTitle.forceActiveFocus();
                        }
                    }
                }
                Rectangle {
                    width: 24; height: 24; radius: 6
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↗"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTab(5) }
                }
            }

            // Inline quick-add note form
            ColumnLayout {
                visible: notesCard.adding
                Layout.fillWidth: true
                spacing: 4

                QQC2.TextField {
                    id: miniNoteTitle
                    Layout.fillWidth: true
                    placeholderText: hud.uiLang === "en" ? "Note title" : "Not başlığı"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                    onAccepted: {
                        if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                            miniNoteTitle.text = "";
                            miniNoteBody.text = "";
                            notesCard.adding = false;
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    QQC2.TextField {
                        id: miniNoteBody
                        Layout.fillWidth: true
                        placeholderText: hud.uiLang === "en" ? "Write a quick note..." : "Kısa not yazın..."
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        onAccepted: {
                            if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                                miniNoteTitle.text = "";
                                miniNoteBody.text = "";
                                notesCard.adding = false;
                            }
                        }
                    }
                    Rectangle {
                        width: 56; height: 28; radius: 6; color: hud.palette.accent
                        Text { anchors.centerIn: parent; text: hud.tr("ADD"); color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                                    miniNoteTitle.text = "";
                                    miniNoteBody.text = "";
                                    notesCard.adding = false;
                                }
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
                model: view.activeNotes
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 44
                    radius: 7
                    color: noteRowHover.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                    border.width: noteRowHover.containsMouse ? 1 : 0
                    border.color: Theme.rgba(hud.palette.accent, 0.45)

                    MouseArea {
                        id: noteRowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.openNoteInTab(modelData.id)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: (modelData.pinned ? "📌 " : "") + (modelData.title || hud.tr("TITLE"))
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: String(modelData.body || "").replace(/\n/g, " ")
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            text: "📌"
                            opacity: modelData.pinned ? 1.0 : 0.45
                            font.pixelSize: hud.fs(12)
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.updateNoteField(modelData.id, "pinned", !modelData.pinned)
                            }
                        }

                        Text {
                            text: "×"
                            color: hud.palette.dangerBg
                            font.pixelSize: hud.fs(15)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.deleteNoteById(modelData.id)
                            }
                        }
                    }
                }
            }

            Text {
                visible: view.activeNotes.length === 0 && !notesCard.adding
                text: hud.uiLang === "en" ? "No notes yet — click '+ Note' above." : "Henüz not yok — yukarıdan '+ Not' düğmesine bas."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // 7. STOPWATCH mini card
    Component {
        id: compStopwatch
        ColumnLayout {
            id: swCardRoot
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property var swParts: String(hud.swDisplay || "00:00.00").split(".")[0].split(":")
            readonly property string swCentis: {
                var arr = String(hud.swDisplay || "00:00.00").split(".");
                return arr.length > 1 ? arr[1] : "00";
            }
            Text { text: hud.tr("STOPWATCH"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            RowLayout {
                visible: swCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                FlipTimeRow {
                    id: swMiniFlip
                    hud: view.hud
                    parts: swCardRoot.swParts
                    highlightIndex: swCardRoot.swParts.length - 1
                    accentAll: hud.swRunning
                    useFlip: true
                    targetCardSize: Math.max(26, Math.min(46, Math.round(swCardRoot.height / 5.0)))
                    availableWidth: Math.max(120, swCardRoot.width - 78)
                    showColons: true
                }
                Text {
                    text: "."
                    color: hud.palette.accent
                    font.pixelSize: Math.max(14, Math.round(swMiniFlip.effectiveSize * 0.48))
                    font.bold: true
                    Layout.alignment: Qt.AlignBottom
                }
                FlipDigit {
                    digit: swCardRoot.swCentis[0] || "0"
                    cardSize: Math.max(20, Math.round(swMiniFlip.effectiveSize * 0.65))
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                    fastMode: true
                }
                FlipDigit {
                    digit: swCardRoot.swCentis[1] || "0"
                    cardSize: Math.max(20, Math.round(swMiniFlip.effectiveSize * 0.65))
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                    fastMode: true
                }
            }
            Text {
                visible: !swCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                text: hud.swDisplay
                color: hud.swRunning ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: hud.fs(34); font.bold: true; font.family: "monospace"
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 32; radius: 7; color: hud.swRunning ? hud.palette.dangerBg : hud.palette.accent
                    Text { anchors.centerIn: parent; text: hud.swRunning ? hud.tr("PAUSE") : hud.tr("START"); color: hud.swRunning ? hud.palette.onDanger : hud.palette.onAccent; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.swRunning ? hud.pauseStopwatch() : hud.startStopwatch() }
                }
                Rectangle {
                    width: 62; height: 32; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    opacity: hud.swRunning ? 1.0 : 0.45
                    Text { anchors.centerIn: parent; text: hud.tr("LAP"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: hud.swRunning; cursorShape: Qt.PointingHandCursor; onClicked: hud.lapStopwatch() }
                }
                Rectangle {
                    width: 44; height: 32; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↺"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetStopwatch() }
                }
            }
            Repeater {
                model: hud.swLaps.slice(0, 2)
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Text { text: "#" + modelData.lap; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); Layout.fillWidth: true }
                    Text { text: modelData.total; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.family: "monospace" }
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
                Text { text: hud.tr("LAST 7 DAYS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true }
                Text { text: Format.formatDurationShort(view.weekBars.total, hud.uiLang); color: hud.palette.accent; font.pixelSize: hud.fs(13); font.bold: true }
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
                        Text { Layout.alignment: Qt.AlignHCenter; text: modelData.label; color: modelData.isToday ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(11); font.bold: modelData.isToday }
                    }
                }
            }
        }
    }

    // 9. WEATHER
    Component {
        id: compWeather
        ColumnLayout {
            id: weatherRoot
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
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
                spacing: weatherRoot.width < 260 ? 10 : 16
                Text { text: view.wDesc.icon; font.pixelSize: weatherRoot.width < 260 ? 32 : 44; color: hud.palette.textPrimary }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text {
                        text: (hud.weatherData && hud.weatherData.temp !== undefined) ? (hud.weatherData.temp + "°C") : "--°C"
                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(weatherRoot.width < 260 ? 24 : 32); font.bold: true
                    }
                    Text {
                        text: view.wDesc.label + ((hud.weatherData && hud.weatherData.feels !== undefined) ? ("  ·  " + (hud.uiLang === "en" ? "Feels " : "Hissedilen ") + hud.weatherData.feels + "°C  ·  " + hud.weatherData.wind + " km/s") : "")
                        color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 10. PRAYER TIMES
    Component {
        id: compPrayer
        ColumnLayout {
            id: prayerRoot
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: hud.tr("PRAYER") + " · " + (Plasmoid.configuration.cityName || "İstanbul"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Text {
                    text: view.nextPrayer ? (hud.tr("NEXT_PRAYER") + ": " + view.nextPrayer.name + " (" + view.nextPrayer.remain + ")") : ""
                    color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true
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
                columns: prayerRoot.width >= 340 ? 3 : 2; columnSpacing: 6; rowSpacing: 6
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
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 30; radius: 7
                        color: isNext ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.rowAlt
                        border.width: isNext ? 1 : 0; border.color: hud.palette.accent
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            Text { text: modelData.l; color: isNext ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(12); Layout.fillWidth: true }
                            Text {
                                text: (hud.prayerData && hud.prayerData.timings && hud.prayerData.timings[modelData.k]) ? hud.prayerData.timings[modelData.k] : "--:--"
                                color: isNext ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: hud.fs(13); font.bold: true; font.family: "monospace"
                            }
                        }
                    }
                }
            }
        }
    }

    // 11. CALCULATOR (KDE Plasma layout with C, ÷, ×, AC, ⌫, tall =, wide 0, comma & history)
    Component {
        id: compCalculator
        ColumnLayout {
            id: calcRoot
            anchors.fill: parent
            anchors.margins: height < 230 ? 8 : 10
            spacing: height < 230 ? 4 : 5
            Text { text: hud.tr("CALC"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            Rectangle {
                Layout.fillWidth: true; height: calcRoot.height < 230 ? 34 : 44; radius: 7; color: hud.palette.rowAlt
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                    Text { text: view.calcExpr || " "; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.family: "monospace"; elide: Text.ElideLeft; Layout.fillWidth: true }
                    Text { text: view.calcResult; color: hud.palette.accent; font.pixelSize: hud.fs(calcRoot.height < 230 ? 16 : 20); font.bold: true; font.family: "monospace" }
                    Rectangle {
                        width: 26; height: 24; radius: 5
                        color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "⌫"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.appendCalc("⌫") }
                    }
                }
            }
            RowLayout {
                visible: Plasmoid.configuration.calcShowHistory !== false && view.calcHistory.length > 0 && calcRoot.height >= 250
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: view.calcHistory
                    delegate: Text { required property string modelData; text: modelData; color: hud.palette.textMuted; font.pixelSize: hud.fs(11); font.family: "monospace" }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 4; columnSpacing: 4; rowSpacing: 4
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
                        Layout.minimumHeight: 20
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
                            font.pixelSize: hud.fs(calcRoot.height < 230 ? 13 : 16)
                            font.bold: true
                            font.family: "monospace"
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.appendCalc(modelData.t) }
                    }
                }
            }
        }
    }

    // 12. MULTI-GOALS interactive mini card (add goal inline, delete, jump to Countdown tab!)
    Component {
        id: compGoals
        ColumnLayout {
            id: goalsCard
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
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
                    height: 24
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
                    width: 24; height: 24; radius: 6
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↗"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTab(0) }
                }
            }

            // Inline add goal form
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
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: hud.goalsList
                delegate: Rectangle {
                    required property var modelData
                    readonly property int dLeft: Format.daysUntilDate(modelData.date)
                    width: ListView.view.width; height: 34; radius: 7; color: hud.palette.rowAlt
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

    // 13. DAILY INTENTIONS
    Component {
        id: compIntentions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            Text { text: hud.tr("DAILY_INTENTION"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            QQC2.TextField {
                Layout.fillWidth: true
                text: view.todayIntent.focus || ""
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
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: view.todayIntent.priorities || []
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

    // 14. TOPICS & SPACED REPETITION (+ Calendar button!)
    Component {
        id: compTopics
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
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
                    readonly property bool due: String(modelData.nextReview || "") <= view.todayK
                    width: ListView.view.width; height: 30; radius: 6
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

    // 15. QUESTIONS COUNTER
    Component {
        id: compQuestions
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("QUESTIONS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1; Layout.fillWidth: true }
                Text { text: view.todayQ + " / " + view.qGoal; color: hud.palette.accent; font.pixelSize: hud.fs(18); font.bold: true; font.family: "monospace" }
            }
            Rectangle {
                Layout.fillWidth: true; height: 7; radius: 4; color: hud.palette.rowAlt
                Rectangle { height: parent.height; width: parent.width * Math.min(1, view.todayQ / Math.max(1, view.qGoal)); radius: 4; color: hud.palette.accent }
            }
            RowLayout {
                visible: Plasmoid.configuration.questionsShowQuickButtons !== false
                Layout.fillWidth: true; spacing: 5
                Repeater {
                    model: [-1, 1, 5, 10, 20]
                    delegate: Rectangle {
                        required property int modelData
                        Layout.fillWidth: true; height: 34; radius: 7
                        color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.buttonBg
                        border.width: 1; border.color: modelData > 0 ? Theme.rgba(hud.palette.accent, 0.40) : hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: modelData > 0 ? ("+" + modelData) : String(modelData); color: modelData > 0 ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(13); font.bold: true; font.family: "monospace" }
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
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: [
                        { l: hud.uiLang === "en" ? "Odak Audio" : "Ortam Sesleri", u: Plasmoid.configuration.webAppUrl },
                        { l: "YouTube", u: "https://music.youtube.com" },
                        { l: "Spotify", u: "https://open.spotify.com" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; height: 34; radius: 7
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

    // 17. SYSTEM MONITOR (KDE Plasma 6 sparkline grid)
    Component {
        id: compSysMon
        SysMonCard {
            anchors.fill: parent
            hud: view.hud
        }
    }

    // 18. MEDIA CONTROLLER (MPRIS)
    Component {
        id: compMedia
        MediaCard {
            anchors.fill: parent
            hud: view.hud
        }
    }

    // 19. AUDIO VOLUME (PipeWire / PulseAudio)
    Component {
        id: compAudio
        AudioCard {
            anchors.fill: parent
            hud: view.hud
        }
    }

    // 20. BRIGHTNESS, NIGHT LIGHT & THEME
    Component {
        id: compBrightness
        BrightnessCard {
            anchors.fill: parent
            hud: view.hud
        }
    }

    // 21. KDE CONNECT
    Component {
        id: compKdeConnect
        KdeConnectCard {
            anchors.fill: parent
            hud: view.hud
        }
    }
}
