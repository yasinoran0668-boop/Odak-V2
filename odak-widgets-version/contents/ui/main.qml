import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/QuoteLibrary.js" as QuoteLib

PlasmoidItem {
    id: root

    // Configuration aliases for reactivity
    readonly property string uiLang: Plasmoid.configuration.language === "en" ? "en" : "tr"
    readonly property var palette: Theme.buildPalette(
        Plasmoid.configuration.themeMode,
        Plasmoid.configuration.accentColor,
        Plasmoid.configuration.cardOpacity
    )

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ||
                             Plasmoid.formFactor === PlasmaCore.Types.Vertical
                             ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // Overlays & toast notification banner
    property bool zenOpen: false
    property bool shortcutsOpen: false
    property string toastText: ""
    property bool toastVisible: false
    property string lastPrayerAlertKey: ""

    // Live ticker state
    property var countdown: Format.computeCountdown(
        Plasmoid.configuration.startTimestamp,
        Plasmoid.configuration.targetTimestamp
    )
    property int currentHour: (new Date()).getHours()
    property string clockHours: "00"
    property string clockMinutes: "00"
    property string clockSeconds: "00"
    property string clockSmallHours: "00"
    property string clockWeekday: ""
    property string clockDateStr: ""
    property string clockNumericDate: ""
    property int clockDayOfYear: 1
    property int clockWeekOfYear: 1
    property string clockTimeZone: "UTC+03:00"

    // Stopwatch in-memory state (persisted)
    property bool swRunning: Boolean(Plasmoid.configuration.swRunning)
    property double swElapsedMs: Number(Plasmoid.configuration.swElapsedMs) || 0
    property double swLastTs: swRunning && Plasmoid.configuration.swStartTs > 0
        ? Number(Plasmoid.configuration.swStartTs) : 0
    property string swDisplay: Format.formatSplit(swElapsedMs)
    property var swLaps: Format.safeJsonParse(Plasmoid.configuration.swLapsJson, [])

    // Focus / Pomodoro in-memory state
    property double wbWorkMs: Number(Plasmoid.configuration.wbWorkMs) || 0
    property double wbBreakMs: Number(Plasmoid.configuration.wbBreakMs) || 0
    property string wbActive: Plasmoid.configuration.wbActive || "idle"
    property double wbLastTs: wbActive !== "idle" && Plasmoid.configuration.wbLastTs > 0
        ? Number(Plasmoid.configuration.wbLastTs) : 0
    property double pomoPhaseMs: Number(Plasmoid.configuration.pomoPhaseMs) || 0
    property int pomoCompleted: Number(Plasmoid.configuration.pomoCompleted) || 0
    property bool pomoBreakIsLong: Boolean(Plasmoid.configuration.pomoBreakIsLong)
    property string pomoResumePhase: Plasmoid.configuration.pomoResumePhase === "break" ? "break" : "work"

    // Curated Quote Library (500+ TR archive + stoic/builder/cosmic/intensity/adaptive)
    property var currentQuote: Format.getQuote(uiLang, 0)

    function refreshQuote() {
        var arch = String(Plasmoid.configuration.quoteArchetype || "adaptive");
        var prevTxt = currentQuote ? String(currentQuote.text || "") : "";
        var picked = QuoteLib.getCuratedQuote(arch, countdown.expired ? 1.0 : countdown.ratio, prevTxt, uiLang);
        if (picked && picked.text) {
            currentQuote = picked;
        } else {
            currentQuote = Format.getQuote(uiLang, Math.floor(Math.random() * 6));
        }
    }

    function nextQuote() {
        refreshQuote();
    }

    // Derived Focus / Pomodoro display metrics
    readonly property string wbPhase: wbActive === "idle" ? pomoResumePhase : wbActive
    readonly property double wbTargetMs: wbPhase === "work"
        ? Math.max(1, Number(Plasmoid.configuration.pomodoroWorkMin) || 25) * 60000
        : Math.max(1, (pomoBreakIsLong
            ? Number(Plasmoid.configuration.pomodoroLongBreakMin)
            : Number(Plasmoid.configuration.pomodoroBreakMin)) || 5) * 60000
    readonly property string wbPhaseRemaining: Format.formatCountdownMs(wbTargetMs - pomoPhaseMs)
    readonly property double wbPhaseProgress: Math.max(0, Math.min(1, pomoPhaseMs / Math.max(1, wbTargetMs)))

    // Live subjects, logs & v2.2.0 stores
    property var subjectsList: Format.safeJsonParse(
        Plasmoid.configuration.subjectsJson,
        ["Matematik", "Fizik", "Türkçe", "Kimya", "Biyoloji", "Tarih", "Coğrafya", "İngilizce"]
    )
    property string dailyLogsJsonLive: Plasmoid.configuration.dailyLogsJson || "{}"
    property string subjectLogJsonLive: Plasmoid.configuration.subjectLogJson || "{}"
    property var goalsList: Format.safeJsonParse(Plasmoid.configuration.goalsJson, [])
    property var examsList: Format.safeJsonParse(Plasmoid.configuration.examsJson, [])
    property var eventsList: Format.safeJsonParse(Plasmoid.configuration.eventsJson, [])
    property var intentionsObj: Format.safeJsonParse(
        Plasmoid.configuration.intentionsJson,
        { date: "", focus: "", priorities: [] }
    )
    property var questionLogMap: Format.safeJsonParse(Plasmoid.configuration.questionLogJson, {})
    property var topicsList: Format.safeJsonParse(Plasmoid.configuration.topicsJson, [])

    // Live Weather (Open-Meteo) & Prayer Times (Aladhan Diyanet method 13)
    property var weatherData: Format.safeJsonParse(Plasmoid.configuration.weatherCacheJson, {})
    property bool weatherLoading: false
    property var prayerData: Format.safeJsonParse(Plasmoid.configuration.prayerCacheJson, {})
    property bool prayerLoading: false
    property int prayerTick: 0

    // Toast notification banner (crash-proof on all Plasma 6 installs)
    function showToast(msg) {
        toastText = String(msg || "");
        toastVisible = toastText.length > 0;
        if (toastVisible) toastTimer.restart();
    }

    // Complete 16-widget Dashboard registry matching Odak Web
    readonly property var defaultDashboardLayout: [
        { id: "clock", visible: true, full: false, h: "s" },
        { id: "countdown", visible: true, full: false, h: "s" },
        { id: "today", visible: true, full: false, h: "m" },
        { id: "focus", visible: true, full: false, h: "m" },
        { id: "calendar", visible: false, full: false, h: "m" },
        { id: "tasks", visible: false, full: false, h: "m" },
        { id: "stopwatch", visible: false, full: false, h: "m" },
        { id: "progress", visible: false, full: false, h: "m" },
        { id: "weather", visible: false, full: false, h: "s" },
        { id: "prayer", visible: false, full: false, h: "s" },
        { id: "calculator", visible: false, full: false, h: "l" },
        { id: "goals", visible: false, full: false, h: "m" },
        { id: "intentions", visible: false, full: false, h: "m" },
        { id: "topics", visible: false, full: false, h: "m" },
        { id: "questions", visible: false, full: false, h: "s" },
        { id: "ambient", visible: false, full: false, h: "s" }
    ]

    function buildPreset(ids, overrides) {
        var ov = overrides || {};
        var visMap = {};
        var out = [];
        var i;
        for (i = 0; i < ids.length; i++) {
            var id = ids[i];
            visMap[id] = true;
            var cfg = ov[id] || {};
            out.push({
                id: id,
                visible: true,
                full: Boolean(cfg.full),
                h: cfg.h || defaultHeightFor(id)
            });
        }
        for (i = 0; i < defaultDashboardLayout.length; i++) {
            var def = defaultDashboardLayout[i];
            if (!visMap[def.id]) {
                out.push({ id: def.id, visible: false, full: false, h: def.h });
            }
        }
        return out;
    }

    function defaultHeightFor(id) {
        for (var i = 0; i < defaultDashboardLayout.length; i++) {
            if (defaultDashboardLayout[i].id === id) return defaultDashboardLayout[i].h;
        }
        return "m";
    }

    readonly property var builtinDashboardPresets: [
        { id: "preset_default", name: uiLang === "en" ? "Default" : "Varsayılan", builtin: true, layout: defaultDashboardLayout },
        { id: "preset_library", name: uiLang === "en" ? "Library" : "Kütüphane", builtin: true,
          layout: buildPreset(["focus", "today", "intentions", "questions", "ambient"], { focus: { h: "m" }, today: { h: "m" } }) },
        { id: "preset_exam", name: uiLang === "en" ? "Mock Exam" : "Deneme Sınavı", builtin: true,
          layout: buildPreset(["stopwatch", "calculator", "questions", "topics", "progress"], { calculator: { h: "l" } }) },
        { id: "preset_morning", name: uiLang === "en" ? "Morning" : "Sabah Rutini", builtin: true,
          layout: buildPreset(["clock", "weather", "prayer", "intentions", "goals", "topics"], { clock: { h: "s" }, weather: { h: "s" }, prayer: { h: "s" } }) },
        { id: "preset_weather_prayer", name: uiLang === "en" ? "Weather & Prayer" : "Hava & Ezan", builtin: true,
          layout: buildPreset(["weather", "prayer"], { weather: { h: "m" }, prayer: { h: "m" } }) }
    ]

    property var customDashboardProfiles: Format.safeJsonParse(Plasmoid.configuration.dashboardProfilesJson, [])
    property var dashboardLayout: normalizeDashboardLayout(
        Format.safeJsonParse(Plasmoid.configuration.dashboardLayoutJson, defaultDashboardLayout)
    )

    function normalizeDashboardLayout(raw) {
        var defs = defaultDashboardLayout;
        var out = [];
        var seen = {};
        var i;
        if (Array.isArray(raw)) {
            for (i = 0; i < raw.length; i++) {
                var item = raw[i];
                if (!item || !item.id || seen[item.id]) continue;
                var valid = false;
                var defH = "m";
                for (var j = 0; j < defs.length; j++) {
                    if (defs[j].id === item.id) { valid = true; defH = defs[j].h; break; }
                }
                if (!valid) continue;
                seen[item.id] = true;
                var hh = (item.h === "s" || item.h === "m" || item.h === "l") ? item.h : defH;
                out.push({
                    id: String(item.id),
                    visible: item.visible !== false,
                    full: Boolean(item.full),
                    h: hh
                });
            }
        }
        for (i = 0; i < defs.length; i++) {
            if (!seen[defs[i].id]) {
                out.push({ id: defs[i].id, visible: defs[i].visible, full: false, h: defs[i].h });
            }
        }
        return out;
    }

    function saveDashboardLayout(next) {
        dashboardLayout = next;
        Plasmoid.configuration.dashboardLayoutJson = JSON.stringify(next);
    }

    function setDashboardWidgetVisible(id, vis) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = dashboardLayout[i];
            next.push({ id: w.id, visible: w.id === id ? Boolean(vis) : w.visible, full: w.full, h: w.h });
        }
        saveDashboardLayout(next);
    }

    function toggleDashboardWidgetFull(id) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = dashboardLayout[i];
            next.push({ id: w.id, visible: w.visible, full: w.id === id ? !w.full : w.full, h: w.h });
        }
        saveDashboardLayout(next);
    }

    function cycleDashboardWidgetHeight(id) {
        var order = { s: "m", m: "l", l: "s" };
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = dashboardLayout[i];
            next.push({ id: w.id, visible: w.visible, full: w.full, h: w.id === id ? (order[w.h] || "m") : w.h });
        }
        saveDashboardLayout(next);
    }

    function moveDashboardWidget(id, delta) {
        var visIdx = [];
        var i;
        for (i = 0; i < dashboardLayout.length; i++) {
            if (dashboardLayout[i].visible) visIdx.push(i);
        }
        var targetRaw = -1;
        for (i = 0; i < dashboardLayout.length; i++) {
            if (dashboardLayout[i].id === id) { targetRaw = i; break; }
        }
        var posInVis = visIdx.indexOf(targetRaw);
        if (posInVis < 0) return;
        var swapPos = posInVis + delta;
        if (swapPos < 0 || swapPos >= visIdx.length) return;
        var next = dashboardLayout.slice();
        var a = visIdx[posInVis];
        var b = visIdx[swapPos];
        var tmp = next[a];
        next[a] = next[b];
        next[b] = tmp;
        saveDashboardLayout(next);
    }

    function resetDashboardLayout() {
        saveDashboardLayout(normalizeDashboardLayout(defaultDashboardLayout));
    }

    function applyDashboardProfile(layoutArr) {
        saveDashboardLayout(normalizeDashboardLayout(layoutArr));
    }

    function saveDashboardProfile(name) {
        var clean = String(name || "").trim().slice(0, 28);
        if (!clean) return false;
        var existing = Array.isArray(customDashboardProfiles) ? customDashboardProfiles.slice() : [];
        var next = [{
            id: "cp_" + Date.now().toString(36),
            name: clean,
            builtin: false,
            layout: dashboardLayout.slice()
        }];
        for (var i = 0; i < existing.length && next.length < 6; i++) {
            if (String(existing[i].name || "").toLowerCase() !== clean.toLowerCase()) {
                next.push(existing[i]);
            }
        }
        customDashboardProfiles = next;
        Plasmoid.configuration.dashboardProfilesJson = JSON.stringify(next);
        return true;
    }

    function deleteDashboardProfile(id) {
        var next = [];
        var list = Array.isArray(customDashboardProfiles) ? customDashboardProfiles : [];
        for (var i = 0; i < list.length; i++) {
            if (list[i].id !== id) next.push(list[i]);
        }
        customDashboardProfiles = next;
        Plasmoid.configuration.dashboardProfilesJson = JSON.stringify(next);
    }

    // Helper for translation
    function tr(key) {
        return Format.tr(uiLang, key);
    }

    function openExternal(url) {
        var clean = String(url || "").trim();
        if (!clean) return;
        if (clean.indexOf("https://") === 0 || clean.indexOf("http://") === 0 || clean.indexOf("file://") === 0) {
            Qt.openUrlExternally(clean);
        } else if (clean.indexOf("/") === 0) {
            Qt.openUrlExternally("file://" + clean);
        }
    }

    function refreshClock() {
        var now = new Date();
        var h24 = now.getHours();
        currentHour = h24;
        var h12 = (h24 % 12 === 0) ? 12 : (h24 % 12);
        var use24 = Plasmoid.configuration.hourFormat24 !== false;
        clockHours = Format.pad2(use24 ? h24 : h12);
        clockSmallHours = Format.pad2(use24 ? h12 : h24);
        clockMinutes = Format.pad2(now.getMinutes());
        clockSeconds = Format.pad2(now.getSeconds());
        clockWeekday = Format.weekdayName(uiLang, now.getDay());
        clockDateStr = now.getDate() + " " + Format.monthShort(uiLang, now.getMonth()) + " " + now.getFullYear();
        clockNumericDate = Format.pad2(now.getDate()) + "." + Format.pad2(now.getMonth() + 1) + "." + now.getFullYear();
        clockDayOfYear = Format.dayOfYear(now);
        clockWeekOfYear = Format.weekOfYear(now);
        var offsetMin = -now.getTimezoneOffset();
        var sign = offsetMin >= 0 ? "+" : "-";
        var oH = Math.floor(Math.abs(offsetMin) / 60);
        var oM = Math.abs(offsetMin) % 60;
        clockTimeZone = "UTC" + sign + Format.pad2(oH) + ":" + Format.pad2(oM);
        if (now.getSeconds() === 0) {
            prayerTick += 1;
            checkPrayerAlert(now);
        }
    }

    function checkPrayerAlert(now) {
        if (!Boolean(Plasmoid.configuration.prayerNotifyEnabled)) return;
        if (!prayerData || !prayerData.timings) return;
        var order = [
            { k: "Fajr", l: uiLang === "en" ? "Fajr" : "İmsak" },
            { k: "Dhuhr", l: uiLang === "en" ? "Dhuhr" : "Öğle" },
            { k: "Asr", l: uiLang === "en" ? "Asr" : "İkindi" },
            { k: "Maghrib", l: uiLang === "en" ? "Maghrib" : "Akşam" },
            { k: "Isha", l: uiLang === "en" ? "Isha" : "Yatsı" }
        ];
        var nowMin = now.getHours() * 60 + now.getMinutes();
        var todayK = Format.dayKey(now);
        for (var i = 0; i < order.length; i++) {
            var raw = String(prayerData.timings[order[i].k] || "").slice(0, 5);
            var p = raw.split(":");
            if (p.length !== 2) continue;
            var pm = parseInt(p[0], 10) * 60 + parseInt(p[1], 10);
            var diff = pm - nowMin;
            var alertKey = todayK + "_" + order[i].k;
            if (diff === 5 && lastPrayerAlertKey !== alertKey) {
                lastPrayerAlertKey = alertKey;
                showToast((uiLang === "en" ? "5 min until " : "Ezan vaktine 5 dk: ") + order[i].l + " (" + raw + ")");
            }
        }
    }

    function persistTimers() {
        Plasmoid.configuration.wbWorkMs = wbWorkMs;
        Plasmoid.configuration.wbBreakMs = wbBreakMs;
        Plasmoid.configuration.wbActive = wbActive;
        Plasmoid.configuration.wbLastTs = wbActive === "idle" ? 0 : wbLastTs;
        Plasmoid.configuration.pomoPhaseMs = pomoPhaseMs;
        Plasmoid.configuration.pomoCompleted = pomoCompleted;
        Plasmoid.configuration.pomoBreakIsLong = pomoBreakIsLong;
        Plasmoid.configuration.pomoResumePhase = pomoResumePhase;
        Plasmoid.configuration.swRunning = swRunning;
        Plasmoid.configuration.swElapsedMs = swElapsedMs;
        Plasmoid.configuration.swStartTs = swRunning ? Date.now() : 0;
        Plasmoid.configuration.swLapsJson = JSON.stringify(swLaps);
        Plasmoid.configuration.dailyLogsJson = dailyLogsJsonLive;
        Plasmoid.configuration.subjectLogJson = subjectLogJsonLive;
    }

    function addSubject(name) {
        var clean = String(name || "").trim();
        if (!clean || clean.length > 24) return;
        for (var i = 0; i < subjectsList.length; i++) {
            if (String(subjectsList[i]).toLowerCase() === clean.toLowerCase()) {
                Plasmoid.configuration.activeSubject = subjectsList[i];
                return;
            }
        }
        var next = subjectsList.slice();
        next.push(clean);
        subjectsList = next;
        Plasmoid.configuration.subjectsJson = JSON.stringify(next);
        Plasmoid.configuration.activeSubject = clean;
    }

    function addGoal(title, targetDate) {
        var t = String(title || "").trim();
        var d = String(targetDate || "").trim();
        if (!t || !Format.parseDate(d)) return false;
        var next = goalsList.slice();
        next.push({ id: "g_" + Date.now().toString(36), title: t, date: d });
        goalsList = next;
        Plasmoid.configuration.goalsJson = JSON.stringify(next);
        return true;
    }

    function deleteGoal(id) {
        var next = [];
        for (var i = 0; i < goalsList.length; i++) {
            if (goalsList[i].id !== id) next.push(goalsList[i]);
        }
        goalsList = next;
        Plasmoid.configuration.goalsJson = JSON.stringify(next);
    }

    function addExam(name, netVal, dateStr) {
        var n = String(name || "").trim();
        var net = parseFloat(String(netVal || "").replace(",", "."));
        if (!n || isNaN(net)) return false;
        var d = Format.parseDate(dateStr) ? dateStr : Format.dayKey(new Date());
        var next = [{ id: "ex_" + Date.now().toString(36), name: n, net: Math.round(net * 100) / 100, date: d }];
        for (var i = 0; i < examsList.length && i < 49; i++) next.push(examsList[i]);
        examsList = next;
        Plasmoid.configuration.examsJson = JSON.stringify(next);
        return true;
    }

    function deleteExam(id) {
        var next = [];
        for (var i = 0; i < examsList.length; i++) {
            if (examsList[i].id !== id) next.push(examsList[i]);
        }
        examsList = next;
        Plasmoid.configuration.examsJson = JSON.stringify(next);
    }

    function addEvent(dateKey, title, yearly) {
        var t = String(title || "").trim();
        if (!t || !Format.parseDate(dateKey)) return false;
        var next = eventsList.slice();
        next.push({ id: "ev_" + Date.now().toString(36), date: dateKey, title: t, yearly: Boolean(yearly) });
        eventsList = next;
        Plasmoid.configuration.eventsJson = JSON.stringify(next);
        return true;
    }

    function deleteEvent(id) {
        var next = [];
        for (var i = 0; i < eventsList.length; i++) {
            if (eventsList[i].id !== id) next.push(eventsList[i]);
        }
        eventsList = next;
        Plasmoid.configuration.eventsJson = JSON.stringify(next);
    }

    function ensureTodayIntentions() {
        var todayK = Format.dayKey(new Date());
        if (!intentionsObj || intentionsObj.date !== todayK) {
            return { date: todayK, focus: "", priorities: [] };
        }
        return {
            date: todayK,
            focus: String(intentionsObj.focus || ""),
            priorities: Array.isArray(intentionsObj.priorities) ? intentionsObj.priorities.slice() : []
        };
    }

    function setIntentionFocus(text) {
        var obj = ensureTodayIntentions();
        obj.focus = String(text || "");
        intentionsObj = obj;
        Plasmoid.configuration.intentionsJson = JSON.stringify(obj);
    }

    function addIntentionTask(text) {
        var clean = String(text || "").trim();
        if (!clean) return;
        var obj = ensureTodayIntentions();
        obj.priorities.push({ id: "p_" + Date.now().toString(36), text: clean, done: false });
        intentionsObj = obj;
        Plasmoid.configuration.intentionsJson = JSON.stringify(obj);
    }

    function toggleIntentionTask(id) {
        var obj = ensureTodayIntentions();
        for (var i = 0; i < obj.priorities.length; i++) {
            if (obj.priorities[i].id === id) {
                obj.priorities[i] = { id: obj.priorities[i].id, text: obj.priorities[i].text, done: !obj.priorities[i].done };
            }
        }
        intentionsObj = obj;
        Plasmoid.configuration.intentionsJson = JSON.stringify(obj);
    }

    function deleteIntentionTask(id) {
        var obj = ensureTodayIntentions();
        var next = [];
        for (var i = 0; i < obj.priorities.length; i++) {
            if (obj.priorities[i].id !== id) next.push(obj.priorities[i]);
        }
        obj.priorities = next;
        intentionsObj = obj;
        Plasmoid.configuration.intentionsJson = JSON.stringify(obj);
    }

    function addQuestionDelta(delta) {
        var todayK = Format.dayKey(new Date());
        var copy = {};
        for (var k in questionLogMap) copy[k] = Number(questionLogMap[k]) || 0;
        copy[todayK] = Math.max(0, (copy[todayK] || 0) + (Number(delta) || 0));
        questionLogMap = copy;
        Plasmoid.configuration.questionLogJson = JSON.stringify(copy);
    }

    function addTopic(name, subject) {
        var n = String(name || "").trim();
        if (!n) return false;
        var s = String(subject || Plasmoid.configuration.activeSubject || "Genel").trim();
        var next = [{ id: "t_" + Date.now().toString(36), name: n, subject: s, stage: 0, nextReview: Format.nextReviewDate(0) }];
        for (var i = 0; i < topicsList.length; i++) next.push(topicsList[i]);
        topicsList = next;
        Plasmoid.configuration.topicsJson = JSON.stringify(next);
        return true;
    }

    function markTopicReviewed(id) {
        var next = [];
        for (var i = 0; i < topicsList.length; i++) {
            var item = topicsList[i];
            if (item.id === id) {
                var nextStage = Math.min(4, (Number(item.stage) || 0) + 1);
                next.push({
                    id: item.id, name: item.name, subject: item.subject,
                    stage: nextStage, nextReview: Format.nextReviewDate(nextStage)
                });
            } else {
                next.push(item);
            }
        }
        topicsList = next;
        Plasmoid.configuration.topicsJson = JSON.stringify(next);
    }

    function addTopicToCalendar(topicItem) {
        if (!topicItem || !topicItem.nextReview) return;
        var title = (uiLang === "en" ? "Review: " : "Tekrar: ") + String(topicItem.name || "");
        if (addEvent(topicItem.nextReview, title, false)) {
            showToast((uiLang === "en" ? "Added to Calendar: " : "Takvime eklendi: ") + topicItem.nextReview);
        }
    }

    function deleteTopic(id) {
        var next = [];
        for (var i = 0; i < topicsList.length; i++) {
            if (topicsList[i].id !== id) next.push(topicsList[i]);
        }
        topicsList = next;
        Plasmoid.configuration.topicsJson = JSON.stringify(next);
    }

    // Weather fetch (Open-Meteo, 6h cache)
    function fetchWeather(force) {
        var lat = Number(Plasmoid.configuration.latitude) || 41.0082;
        var lon = Number(Plasmoid.configuration.longitude) || 28.9784;
        var now = Date.now();
        var cached = weatherData || {};
        if (!force && cached.ts && (now - cached.ts) < 21600000 &&
            Math.abs((cached.lat || 0) - lat) < 0.05 && Math.abs((cached.lon || 0) - lon) < 0.05) {
            return;
        }
        weatherLoading = true;
        var url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat.toFixed(4)
            + "&longitude=" + lon.toFixed(4)
            + "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m&timezone=auto";
        var xhr = new XMLHttpRequest();
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                root.weatherLoading = false;
                if (xhr.status === 200) {
                    var parsed = Format.safeJsonParse(xhr.responseText, null);
                    if (parsed && parsed.current) {
                        var data = {
                            ts: Date.now(), lat: lat, lon: lon,
                            city: Plasmoid.configuration.cityName || "İstanbul",
                            temp: Math.round(Number(parsed.current.temperature_2m)),
                            feels: Math.round(Number(parsed.current.apparent_temperature)),
                            code: Number(parsed.current.weather_code) || 0,
                            wind: Math.round(Number(parsed.current.wind_speed_10m) || 0)
                        };
                        root.weatherData = data;
                        Plasmoid.configuration.weatherCacheJson = JSON.stringify(data);
                    }
                }
            }
        };
        xhr.send();
    }

    // Prayer Times fetch (Aladhan Diyanet method 13, daily cache)
    function fetchPrayerTimes(force) {
        var lat = Number(Plasmoid.configuration.latitude) || 41.0082;
        var lon = Number(Plasmoid.configuration.longitude) || 28.9784;
        var today = new Date();
        var todayK = Format.dayKey(today);
        var cached = prayerData || {};
        if (!force && cached.date === todayK && cached.timings &&
            Math.abs((cached.lat || 0) - lat) < 0.05 && Math.abs((cached.lon || 0) - lon) < 0.05) {
            return;
        }
        prayerLoading = true;
        var dStr = Format.pad2(today.getDate()) + "-" + Format.pad2(today.getMonth() + 1) + "-" + today.getFullYear();
        var url = "https://api.aladhan.com/v1/timings/" + dStr
            + "?latitude=" + lat.toFixed(4) + "&longitude=" + lon.toFixed(4) + "&method=13";
        var xhr = new XMLHttpRequest();
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                root.prayerLoading = false;
                if (xhr.status === 200) {
                    var parsed = Format.safeJsonParse(xhr.responseText, null);
                    if (parsed && parsed.data && parsed.data.timings) {
                        var t = parsed.data.timings;
                        var data = {
                            date: todayK, lat: lat, lon: lon,
                            city: Plasmoid.configuration.cityName || "İstanbul",
                            timings: {
                                Fajr: String(t.Fajr || "").slice(0, 5),
                                Sunrise: String(t.Sunrise || "").slice(0, 5),
                                Dhuhr: String(t.Dhuhr || "").slice(0, 5),
                                Asr: String(t.Asr || "").slice(0, 5),
                                Maghrib: String(t.Maghrib || "").slice(0, 5),
                                Isha: String(t.Isha || "").slice(0, 5)
                            }
                        };
                        root.prayerData = data;
                        Plasmoid.configuration.prayerCacheJson = JSON.stringify(data);
                        root.prayerTick += 1;
                    }
                }
            }
        };
        xhr.send();
    }

    function tickFocus() {
        if (wbActive === "idle") return;
        var now = Date.now();
        var delta = Math.max(0, now - (wbLastTs || now));
        wbLastTs = now;
        if (delta > 300000) delta = 0;
        if (delta <= 0) return;

        var key = Format.dayKey(new Date());
        var activeSubj = Plasmoid.configuration.activeSubject || "";
        var isPomo = Boolean(Plasmoid.configuration.pomodoroEnabled);

        if (isPomo) {
            var guard = 0;
            while (delta > 0 && guard < 6) {
                guard++;
                var rem = Math.max(0, wbTargetMs - pomoPhaseMs);
                if (delta < rem) {
                    if (wbActive === "work") {
                        wbWorkMs += delta;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "work", delta / 1000, false);
                        if (activeSubj) subjectLogJsonLive = Format.addSubjectSeconds(subjectLogJsonLive, key, activeSubj, delta / 1000);
                    } else {
                        wbBreakMs += delta;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "break", delta / 1000, false);
                    }
                    pomoPhaseMs += delta;
                    delta = 0;
                } else {
                    if (wbActive === "work") {
                        wbWorkMs += rem;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "work", rem / 1000, true);
                        if (activeSubj) subjectLogJsonLive = Format.addSubjectSeconds(subjectLogJsonLive, key, activeSubj, rem / 1000);
                        pomoCompleted += 1;
                        var perSet = Math.max(2, Number(Plasmoid.configuration.pomodoroSessionsPerSet) || 4);
                        pomoBreakIsLong = (pomoCompleted % perSet === 0);
                        wbActive = "break";
                        if (Boolean(Plasmoid.configuration.pomodoroNotify)) {
                            showToast(uiLang === "en" ? "Work session done — take a break!" : "Çalışma bitti — mola zamanı!");
                        }
                    } else {
                        wbBreakMs += rem;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "break", rem / 1000, false);
                        wbActive = "work";
                        if (Boolean(Plasmoid.configuration.pomodoroNotify)) {
                            showToast(uiLang === "en" ? "Break finished — back to focus!" : "Mola bitti — odağa dön!");
                        }
                    }
                    delta -= rem;
                    pomoPhaseMs = 0;
                }
            }
        } else {
            if (wbActive === "work") {
                wbWorkMs += delta;
                dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "work", delta / 1000, false);
                if (activeSubj) subjectLogJsonLive = Format.addSubjectSeconds(subjectLogJsonLive, key, activeSubj, delta / 1000);
            } else {
                wbBreakMs += delta;
                dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "break", delta / 1000, false);
            }
        }
    }

    function switchFocus(target) {
        tickFocus();
        if (target === "idle") {
            if (wbActive !== "idle") pomoResumePhase = wbActive;
        } else if (wbActive !== "idle" && target !== wbActive) {
            pomoPhaseMs = 0;
            if (target === "break") pomoBreakIsLong = false;
        } else if (wbActive === "idle" && target !== pomoResumePhase) {
            pomoPhaseMs = 0;
            if (target === "break") pomoBreakIsLong = false;
        }
        wbActive = target;
        wbLastTs = target === "idle" ? 0 : Date.now();
        persistTimers();
    }

    function toggleFocus() {
        if (wbActive === "idle") {
            switchFocus(Plasmoid.configuration.pomodoroEnabled ? pomoResumePhase : "work");
        } else {
            switchFocus(wbActive === "work" ? "break" : "work");
        }
    }

    function pauseFocus() { switchFocus("idle"); }

    function resetFocus() {
        wbWorkMs = 0; wbBreakMs = 0; wbActive = "idle"; wbLastTs = 0;
        pomoPhaseMs = 0; pomoCompleted = 0; pomoBreakIsLong = false; pomoResumePhase = "work";
        persistTimers();
    }

    function setPomodoroMode(enabled) {
        if (Boolean(Plasmoid.configuration.pomodoroEnabled) === Boolean(enabled)) return;
        tickFocus();
        pomoPhaseMs = 0;
        if (wbActive === "break" || pomoResumePhase === "break") pomoBreakIsLong = false;
        Plasmoid.configuration.pomodoroEnabled = Boolean(enabled);
        persistTimers();
    }

    function startStopwatch() { swRunning = true; swLastTs = Date.now(); persistTimers(); }

    function pauseStopwatch() {
        if (swRunning) {
            var now = Date.now();
            swElapsedMs += Math.max(0, now - (swLastTs || now));
        }
        swRunning = false; swLastTs = 0; swDisplay = Format.formatSplit(swElapsedMs); persistTimers();
    }

    function resetStopwatch() {
        swRunning = false; swElapsedMs = 0; swLastTs = 0; swLaps = []; swDisplay = Format.formatSplit(0); persistTimers();
    }

    function lapStopwatch() {
        if (!swRunning) return;
        var prevTotal = swLaps.length > 0 ? (Number(swLaps[0].rawTotal) || 0) : 0;
        var split = Math.max(0, swElapsedMs - prevTotal);
        var next = [{ lap: swLaps.length + 1, split: Format.formatSplit(split), total: Format.formatSplit(swElapsedMs), rawTotal: swElapsedMs }];
        for (var i = 0; i < swLaps.length && i < 49; i++) next.push(swLaps[i]);
        swLaps = next;
        persistTimers();
    }

    Component.onCompleted: {
        refreshClock();
        refreshQuote();
        if (swRunning && swLastTs > 0) {
            var swNow = Date.now();
            swElapsedMs += Math.min(86400000, Math.max(0, swNow - swLastTs));
            swLastTs = swNow;
            swDisplay = Format.formatSplit(swElapsedMs);
        }
        if (wbActive !== "idle" && wbLastTs > 0) tickFocus();
        fetchWeather(false);
        fetchPrayerTimes(false);
    }

    Connections {
        target: Plasmoid.configuration
        function onLatitudeChanged() { root.fetchWeather(true); root.fetchPrayerTimes(true); }
        function onLongitudeChanged() { root.fetchWeather(true); root.fetchPrayerTimes(true); }
        function onQuoteArchetypeChanged() { root.refreshQuote(); }
    }

    // 1-second main ticker
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.countdown = Format.computeCountdown(Plasmoid.configuration.startTimestamp, Plasmoid.configuration.targetTimestamp);
            root.refreshClock();
            root.tickFocus();
        }
    }

    // Fast countdown ticker when Salise (milliseconds) enabled
    Timer {
        interval: 60
        running: Boolean(Plasmoid.configuration.showMilliseconds) && !root.countdown.expired
        repeat: true
        onTriggered: {
            root.countdown = Format.computeCountdown(Plasmoid.configuration.startTimestamp, Plasmoid.configuration.targetTimestamp);
        }
    }

    // Fast stopwatch ticker
    Timer {
        interval: 50
        running: root.swRunning
        repeat: true
        onTriggered: {
            var now = Date.now();
            root.swElapsedMs += Math.max(0, now - (root.swLastTs || now));
            root.swLastTs = now;
            root.swDisplay = Format.formatSplit(root.swElapsedMs);
        }
    }

    // Auto quote rotation
    Timer {
        interval: Math.max(60000, (Number(Plasmoid.configuration.quoteIntervalMinutes) || 30) * 60000)
        running: Boolean(Plasmoid.configuration.showQuoteBar)
        repeat: true
        onTriggered: root.refreshQuote()
    }

    // Periodic autosave (every 10 seconds) while active
    Timer {
        interval: 10000
        running: root.wbActive !== "idle" || root.swRunning
        repeat: true
        onTriggered: root.persistTimers()
    }

    // Refresh weather & prayer cache every 30 minutes if expired
    Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: { root.fetchWeather(false); root.fetchPrayerTimes(false); }
    }

    Timer {
        id: toastTimer
        interval: 5000
        repeat: false
        onTriggered: root.toastVisible = false
    }

    compactRepresentation: CompactRepresentation { hud: root }
    fullRepresentation: FullRepresentation { hud: root }
}
