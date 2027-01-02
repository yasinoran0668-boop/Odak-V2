import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/QuoteLibrary.js" as QuoteLib
import "../code/MathEval.js" as MathEval

PlasmoidItem {
    id: root

    // Configuration aliases for reactivity
    readonly property string uiLang: Plasmoid.configuration.language === "en" ? "en" : "tr"
    readonly property real uiFontScale: {
        var s = Number(Plasmoid.configuration.uiFontScale);
        if (isNaN(s) || s < 0.80) return 1.0;
        return Math.min(1.50, s);
    }
    function fs(basePx) {
        return Math.max(10, Math.round(Number(basePx) * uiFontScale));
    }
    readonly property int quoteFontPx: {
        var q = Number(Plasmoid.configuration.quoteFontSize);
        if (isNaN(q) || q < 10) return 16;
        return Math.max(12, Math.min(36, Math.round(q)));
    }
    readonly property var palette: Theme.buildPalette(
        Plasmoid.configuration.themeMode,
        Plasmoid.configuration.accentColor,
        Plasmoid.configuration.cardOpacity
    )

    readonly property var coreTabIds: ["countdown", "clock", "stopwatch", "focus", "calendar", "notes", "dashboard", "progress"]
    readonly property var menuCatalog: [
        { id: "countdown",   key: "COUNTDOWN",       core: true,  legacyIdx: 0 },
        { id: "clock",       key: "CLOCK",           core: true,  legacyIdx: 1 },
        { id: "stopwatch",   key: "STOPWATCH",       core: true,  legacyIdx: 2 },
        { id: "focus",       key: "FOCUS",           core: true,  legacyIdx: 3 },
        { id: "calendar",    key: "CALENDAR",        core: true,  legacyIdx: 4 },
        { id: "notes",       key: "NOTES",           core: true,  legacyIdx: 5 },
        { id: "book",        key: "BOOK",            core: false, legacyIdx: -1 },
        { id: "mindmap",     key: "MINDMAP",         core: false, legacyIdx: -1 },
        { id: "dashboard",   key: "DASHBOARD",       core: true,  legacyIdx: 6 },
        { id: "progress",    key: "PROGRESS",        core: true,  legacyIdx: 7 },
        { id: "streamdeck",  key: "STREAMDECK",      core: false, legacyIdx: -1 },
        { id: "sysmon",      key: "SYSMON",          core: false, legacyIdx: -1 },
        { id: "powernet",    key: "POWERNET",        core: false, legacyIdx: -1 },
        { id: "brightness",  key: "BRIGHTNESS",      core: false, legacyIdx: -1 },
        { id: "audio",       key: "AUDIO",           core: false, legacyIdx: -1 },
        { id: "media",       key: "MEDIA",           core: false, legacyIdx: -1 },
        { id: "mixer",       key: "MIXER",           core: false, legacyIdx: -1 },
        { id: "clipboard",   key: "CLIPBOARD",       core: false, legacyIdx: -1 },
        { id: "kdeconnect",  key: "KDECONNECT",      core: false, legacyIdx: -1 },
        { id: "examtimer",   key: "EXAMTIMER",       core: false, legacyIdx: -1 },
        { id: "habits",      key: "HABITS",          core: false, legacyIdx: -1 },
        { id: "questions",   key: "QUESTIONS",       core: false, legacyIdx: -1 },
        { id: "calculator",  key: "CALC",            core: false, legacyIdx: -1 },
        { id: "weather",     key: "WEATHER",         core: false, legacyIdx: -1 },
        { id: "prayer",      key: "PRAYER",          core: false, legacyIdx: -1 },
        { id: "today",       key: "TODAY_SUMMARY",   core: false, legacyIdx: -1 },
        { id: "goals",       key: "MULTI_GOALS",     core: false, legacyIdx: -1 },
        { id: "intentions",  key: "DAILY_INTENTION", core: false, legacyIdx: -1 },
        { id: "topics",      key: "TOPICS",          core: false, legacyIdx: -1 },
        { id: "ambient",     key: "AMBIENT",         core: false, legacyIdx: -1 }
    ]

    function menuMetaFor(id) {
        var s = String(id || "");
        for (var i = 0; i < menuCatalog.length; i++) {
            if (menuCatalog[i].id === s) return menuCatalog[i];
        }
        return null;
    }

    function menuLabelFor(id) {
        var m = menuMetaFor(id);
        return m ? tr(m.key) : String(id || "").toUpperCase();
    }

    function normalizeMenuItems(raw) {
        var out = [];
        var seen = {};
        var i;
        if (Array.isArray(raw)) {
            for (i = 0; i < raw.length; i++) {
                var item = raw[i];
                if (!item || !item.id) continue;
                var id = String(item.id);
                if (seen[id] || !menuMetaFor(id)) continue;
                seen[id] = true;
                out.push({ id: id, visible: item.visible !== false });
            }
        }
        for (i = 0; i < menuCatalog.length; i++) {
            var catId = menuCatalog[i].id;
            if (!seen[catId]) {
                out.push({ id: catId, visible: true });
            }
        }
        var anyVis = false;
        for (i = 0; i < out.length; i++) {
            if (out[i].visible) { anyVis = true; break; }
        }
        if (!anyVis && out.length > 0) out[0].visible = true;
        return out;
    }

    property var menuItems: normalizeMenuItems(Format.safeJsonParse(Plasmoid.configuration.menuItemsJson, []))
    readonly property var visibleMenuItems: {
        var out = [];
        var list = menuItems || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i].visible) {
                var meta = menuMetaFor(list[i].id);
                if (meta) out.push(meta);
            }
        }
        return out;
    }

    function saveMenuItems(next) {
        var clean = normalizeMenuItems(next);
        menuItems = clean;
        Plasmoid.configuration.menuItemsJson = JSON.stringify(clean);
    }

    function setMenuItemVisible(id, vis) {
        var visCount = 0;
        var i;
        for (i = 0; i < menuItems.length; i++) {
            if (menuItems[i].visible) visCount++;
        }
        if (!vis && visCount <= 1) return;
        var next = [];
        for (i = 0; i < menuItems.length; i++) {
            var it = menuItems[i];
            next.push({ id: it.id, visible: it.id === id ? Boolean(vis) : Boolean(it.visible) });
        }
        saveMenuItems(next);
    }

    function moveMenuItem(id, delta) {
        var idx = -1;
        for (var i = 0; i < menuItems.length; i++) {
            if (menuItems[i].id === id) { idx = i; break; }
        }
        if (idx < 0) return;
        var target = Math.max(0, Math.min(menuItems.length - 1, idx + Number(delta)));
        if (target === idx) return;
        var next = menuItems.slice();
        var moved = next.splice(idx, 1)[0];
        next.splice(target, 0, moved);
        saveMenuItems(next);
    }

    function moveMenuItemToFront(id) {
        var idx = -1;
        for (var i = 0; i < menuItems.length; i++) {
            if (menuItems[i].id === id) { idx = i; break; }
        }
        if (idx <= 0) return;
        var next = menuItems.slice();
        var moved = next.splice(idx, 1)[0];
        next.unshift(moved);
        saveMenuItems(next);
    }

    function applyMenuPreset(mode) {
        var next = [];
        var i;
        if (mode === "core8") {
            for (i = 0; i < menuCatalog.length; i++) {
                next.push({ id: menuCatalog[i].id, visible: Boolean(menuCatalog[i].core) });
            }
        } else if (mode === "system") {
            var sysSet = { dashboard: 1, focus: 1, clock: 1, streamdeck: 1, sysmon: 1, powernet: 1, brightness: 1, audio: 1, media: 1, clipboard: 1, kdeconnect: 1, calculator: 1 };
            for (i = 0; i < menuCatalog.length; i++) {
                next.push({ id: menuCatalog[i].id, visible: Boolean(sysSet[menuCatalog[i].id]) });
            }
        } else if (mode === "study") {
            var stSet = { countdown: 1, clock: 1, stopwatch: 1, focus: 1, calendar: 1, notes: 1, book: 1, mindmap: 1, dashboard: 1, progress: 1, examtimer: 1, habits: 1, questions: 1, calculator: 1, goals: 1, intentions: 1, topics: 1, mixer: 1 };
            for (i = 0; i < menuCatalog.length; i++) {
                next.push({ id: menuCatalog[i].id, visible: Boolean(stSet[menuCatalog[i].id]) });
            }
        } else {
            for (i = 0; i < menuCatalog.length; i++) {
                next.push({ id: menuCatalog[i].id, visible: true });
            }
        }
        saveMenuItems(next);
    }

    signal requestedTab(int idx)
    signal requestedTabId(string tabId)
    function openTabById(tabId) {
        var meta = menuMetaFor(tabId);
        var cleanId = meta ? meta.id : "countdown";
        Plasmoid.configuration.activeTabId = cleanId;
        if (meta && meta.legacyIdx >= 0) {
            Plasmoid.configuration.activeTab = meta.legacyIdx;
            requestedTab(meta.legacyIdx);
        }
        requestedTabId(cleanId);
    }
    function openTab(idx) {
        var clamped = Math.max(0, Math.min(7, Number(idx) || 0));
        openTabById(coreTabIds[clamped]);
    }

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ||
                             Plasmoid.formFactor === PlasmaCore.Types.Vertical
                             ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // Overlays & toast notification banner
    property bool zenOpen: false
    property bool shortcutsOpen: false
    property bool menuCustomizerOpen: false
    property bool commandPaletteOpen: false
    property string toastText: ""
    property bool toastVisible: false
    property string lastPrayerAlertKey: ""

    // Shared Calculator state (libqalculate/qalc + instant MathEval fallback + Plot/Bases)
    property string calcExpr: ""
    property string calcResult: "0"
    property string calcError: ""
    property string calcWarning: ""
    property var calcHistory: []
    property bool qalcAvailable: false
    property string qalcVersion: ""
    property bool qalcRatesUpdating: false
    property bool calcBusy: false
    property string calcDispatchedExpr: ""
    property bool calcCommitAfterResult: false
    property int calcPendingReeval: 0
    property var calcPlotData: ({ ok: false, expr: "", points: [], xmin: -10, xmax: 10, ymin: -1, ymax: 1, error: "" })
    property bool calcPlotBusy: false
    property var calcBasesData: ({ ok: false, dec: "0", hex: "0x0", bin: "0b0", oct: "0o0" })

    readonly property bool calcUseQalc: Plasmoid.configuration.calcUseQalculate !== false
    readonly property string calcAngleUnit: String(Plasmoid.configuration.calcAngleUnit || "degrees")
    readonly property string calcApproxMode: String(Plasmoid.configuration.calcApproxMode || "auto")
    readonly property string calcFractionMode: String(Plasmoid.configuration.calcFractionMode || "auto")

    function pushCalcHistory(exprStr, resStr) {
        var e = String(exprStr || "").trim();
        var r = String(resStr || "").trim();
        if (!e || !r || r === "ERR") return;
        if (calcHistory.length > 0 && calcHistory[0].expr === e && calcHistory[0].result === r) return;
        var next = [{ expr: e, result: r }];
        for (var i = 0; i < calcHistory.length && i < 14; i++) {
            next.push(calcHistory[i]);
        }
        calcHistory = next;
    }

    function runQalcNow(commitHistory) {
        var trimmed = String(calcExpr || "").trim();
        if (!trimmed) {
            calcBusy = false;
            calcResult = "0";
            calcError = "";
            calcWarning = "";
            calcCommitAfterResult = false;
            return;
        }
        if (!(calcUseQalc && qalcAvailable && calcExec.available)) {
            var localRes = MathEval.evaluate(trimmed);
            calcBusy = false;
            calcWarning = "";
            if (localRes.ok) {
                calcResult = localRes.value;
                calcError = "";
                if (commitHistory) pushCalcHistory(trimmed, calcResult);
            } else {
                calcResult = "ERR";
                calcError = uiLang === "en" ? "Install libqalculate (qalc) for symbolic math & units" : "Sembolik işlem ve birimler için qalc (libqalculate) gerekli";
            }
            return;
        }
        calcDispatchedExpr = trimmed;
        calcCommitAfterResult = Boolean(commitHistory);
        calcBusy = true;
        calcExec.run(["qalc", trimmed, calcAngleUnit, calcApproxMode, calcFractionMode]);
    }

    function evalCalc(immediate, commitHistory) {
        var trimmed = String(calcExpr || "").trim();
        if (!trimmed) {
            calcDebounceTimer.stop();
            calcBusy = false;
            calcResult = "0";
            calcError = "";
            calcWarning = "";
            calcCommitAfterResult = false;
            return;
        }
        // Instant zero-latency local preview when expression is pure arithmetic
        var quick = MathEval.evaluate(trimmed);
        if (quick.ok && !immediate && calcFractionMode === "auto" && calcApproxMode === "auto") {
            calcResult = quick.value;
            calcError = "";
        }
        if (immediate || commitHistory) {
            calcDebounceTimer.stop();
            runQalcNow(Boolean(commitHistory));
        } else if (calcUseQalc && qalcAvailable && calcExec.available) {
            calcDebounceTimer.restart();
        } else if (!quick.ok) {
            calcResult = "…";
        }
    }

    function setCalcExpr(exprText, immediateEval, commitHistory) {
        calcExpr = String(exprText || "");
        evalCalc(Boolean(immediateEval), Boolean(commitHistory));
    }

    function setCalcAngle(val) {
        Plasmoid.configuration.calcAngleUnit = String(val || "degrees");
        if (String(calcExpr || "").trim().length > 0) evalCalc(true, false);
    }

    function setCalcApprox(val) {
        Plasmoid.configuration.calcApproxMode = String(val || "auto");
        if (String(calcExpr || "").trim().length > 0) evalCalc(true, false);
    }

    function setCalcFraction(val) {
        Plasmoid.configuration.calcFractionMode = String(val || "auto");
        if (String(calcExpr || "").trim().length > 0) evalCalc(true, false);
    }

    function updateCalcRates() {
        if (!calcExec.available || qalcRatesUpdating) return;
        qalcRatesUpdating = true;
        calcExec.run(["qalc-rates"]);
    }

    function plotCalcExpr(exprText, xminVal, xmaxVal) {
        var e = String(exprText || calcExpr || "").trim();
        if (!e || !calcExec.available) return;
        calcPlotBusy = true;
        calcExec.run(["qalc-plot", e, String(xminVal !== undefined ? xminVal : -10), String(xmaxVal !== undefined ? xmaxVal : 10), "65"]);
    }

    function evalCalcBases(exprText) {
        var e = String(exprText || calcResult || calcExpr || "").trim();
        if (!e || e === "ERR" || e === "…") {
            calcBasesData = { ok: false, dec: "0", hex: "0x0", bin: "0b0", oct: "0o0" };
            return;
        }
        if (calcExec.available) {
            calcExec.run(["qalc-bases", e.split("≈")[0].trim()]);
        }
    }

    function copyToClipboard(textVal, silent) {
        var clean = String(textVal || "");
        if (!clean || !sysBridgeExec.available) return;
        sysBridgeExec.run(["clipboard-set", clean]);
        if (!silent) showToast(uiLang === "en" ? "Copied to clipboard" : "Panoya kopyalandı");
    }

    function appendCalc(tok) {
        if (tok === "AC") {
            calcDebounceTimer.stop();
            calcExpr = "";
            calcResult = "0";
            calcError = "";
            calcWarning = "";
            calcHistory = [];
        } else if (tok === "C") {
            calcDebounceTimer.stop();
            calcExpr = "";
            calcResult = "0";
            calcError = "";
            calcWarning = "";
        } else if (tok === "⌫") {
            calcExpr = calcExpr.slice(0, Math.max(0, calcExpr.length - 1));
            evalCalc(false, false);
        } else if (tok === "Ans") {
            if (calcResult && calcResult !== "ERR" && calcResult !== "…") {
                var cleanAns = String(calcResult).split("≈")[0].trim();
                calcExpr += cleanAns;
                evalCalc(false, false);
            }
        } else if (tok === "±") {
            var cur = String(calcExpr || "").trim();
            if (!cur) {
                calcExpr = "-";
            } else if (cur.indexOf("-") === 0) {
                calcExpr = cur.slice(1);
            } else if (/[+\-*/^ ]/.test(cur)) {
                calcExpr = "-(" + cur + ")";
            } else {
                calcExpr = "-" + cur;
            }
            evalCalc(false, false);
        } else if (tok === "=") {
            evalCalc(true, true);
        } else {
            calcExpr += tok;
            evalCalc(false, false);
        }
    }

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
    property var questionSubjectLogMap: Format.safeJsonParse(Plasmoid.configuration.questionSubjectLogJson, {})
    property var topicsList: Format.safeJsonParse(Plasmoid.configuration.topicsJson, [])
    property var notesList: Format.safeJsonParse(Plasmoid.configuration.notesJson, [])
    property string activeNoteId: notesList.length > 0 ? String(notesList[0].id || "") : ""
    property var mindMapList: Format.safeJsonParse(Plasmoid.configuration.mindMapJson, [])
    property var clipboardHistory: []
    property var clipboardPins: Format.safeJsonParse(Plasmoid.configuration.clipboardPinsJson, [])
    property var examStages: Format.safeJsonParse(Plasmoid.configuration.examStagesJson, [
        { id: "st_1", name: "Türkçe", minutes: 40 },
        { id: "st_2", name: "Sosyal", minutes: 20 },
        { id: "st_3", name: "Matematik", minutes: 70 },
        { id: "st_4", name: "Fen", minutes: 35 }
    ])
    property int examStageIndex: 0
    property bool examRunning: false
    property double examStageElapsedMs: 0
    property double examLastTs: 0
    property var habitsList: Format.safeJsonParse(Plasmoid.configuration.habitsJson, [])
    property string pendingCaptureNoteId: ""
    property string lastAutoThemePeriod: ""
    property int preBreakBrightness: -1
    property string preBreakDisplayId: ""
    property string compactExtraText: ""
    property var zenMediaState: ({ title: "", artist: "", status: "Stopped", canControl: false })
    property string activeDeckProfileId: String(Plasmoid.configuration.activeDeckProfileId || "deck_focus")
    property var deckAmbientVols: ({ rain: 0, cafe: 0, fireplace: 0, white: 0, brown: 0 })
    readonly property var defaultDeckProfiles: [
        {
            id: "deck_focus",
            name: uiLang === "en" ? "Focus & HUD" : "Odak & HUD",
            keys: [
                { id: "dk1", label: "Odak",      sub: "Başlat/Geç", icon: "▶",  color: "#1ED760", action: "focus_toggle",   param: "" },
                { id: "dk2", label: "Duraklat",  sub: "Ara Ver",    icon: "⏸",  color: "#F97316", action: "focus_pause",    param: "" },
                { id: "dk3", label: "Zen Modu",  sub: "Tam Odak",   icon: "☽",  color: "#38BDF8", action: "zen_mode",       param: "" },
                { id: "dk4", label: "DND",       sub: "Rahatsız Etme", icon: "🔕", color: "#A855F7", action: "dnd_toggle",  param: "" },
                { id: "dk5", label: "Yakala",    sub: "Ekran→Not",  icon: "📷", color: "#EC4899", action: "capture_screen", param: "" },
                { id: "dk6", label: "Günlük",    sub: "Not Aç",     icon: "📝", color: "#D4AF37", action: "daily_note",     param: "" },
                { id: "dk7", label: "Komut",     sub: "Ctrl+K",     icon: "⌘",  color: "#00C8FF", action: "cmd_palette",    param: "" },
                { id: "dk8", label: "RGB Işık",  sub: "Çerçeve",    icon: "✨", color: "#818CF8", action: "ambient_cycle",  param: "" }
            ]
        },
        {
            id: "deck_kde",
            name: uiLang === "en" ? "KDE & Apps" : "KDE & Uygulama",
            keys: [
                { id: "kk1", label: "Terminal",  sub: "Konsole",    icon: "⚡", color: "#4ADE80", action: "custom_cmd",     param: "konsole" },
                { id: "kk2", label: "Dosyalar",  sub: "Dolphin",    icon: "🚀", color: "#38BDF8", action: "custom_cmd",     param: "dolphin" },
                { id: "kk3", label: "Hesap",     sub: "qalc CAS",   icon: "🧮", color: "#EE962E", action: "tab_calculator", param: "" },
                { id: "kk4", label: "Zihin",     sub: "Harita",     icon: "🧠", color: "#A855F7", action: "tab_mindmap",    param: "" },
                { id: "kk5", label: "Sistem",    sub: "Monitör",    icon: "🖥", color: "#10B981", action: "launch_sysmon",  param: "" },
                { id: "kk6", label: "Gece Işığı",sub: "KWin",       icon: "✨", color: "#F59E0B", action: "night_light",    param: "" },
                { id: "kk7", label: "Tema Ayar", sub: "KDE Görünüm",icon: "⚙",  color: "#93C5FD", action: "launch_theme",   param: "" },
                { id: "kk8", label: "Kilitle",   sub: "Oturum",     icon: "🔒", color: "#EF4444", action: "lock_screen",    param: "" }
            ]
        },
        {
            id: "deck_audio",
            name: uiLang === "en" ? "Sound & Media" : "Ses & Ortam",
            keys: [
                { id: "ak1", label: "Yağmur",    sub: "Ortam Sesi", icon: "🌧", color: "#38BDF8", action: "amb_rain",       param: "" },
                { id: "ak2", label: "Kafe",      sub: "Ortam Sesi", icon: "☕", color: "#D4AF37", action: "amb_cafe",       param: "" },
                { id: "ak3", label: "Şömine",    sub: "Ortam Sesi", icon: "🔥", color: "#FB923C", action: "amb_fireplace",  param: "" },
                { id: "ak4", label: "Brown",     sub: "Derin Odak", icon: "🌊", color: "#1ED760", action: "amb_brown",      param: "" },
                { id: "ak5", label: "Sustur",    sub: "Ortam Kapat",icon: "🔇", color: "#64748B", action: "amb_stop",       param: "" },
                { id: "ak6", label: "Oynat/Dur", sub: "MPRIS",      icon: "🎵", color: "#EC4899", action: "media_playpause",param: "" },
                { id: "ak7", label: "Sonraki",   sub: "Parça",      icon: "⏭", color: "#A855F7", action: "media_next",     param: "" },
                { id: "ak8", label: "Ses Mute",  sub: "Sistem Sesi",icon: "🔇", color: "#EF4444", action: "vol_mute",       param: "" }
            ]
        }
    ]
    property var streamDeckProfiles: loadInitialDeckProfiles()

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

    // Complete 27-widget Dashboard registry with web-parity wPct (width %) and hPx (height px)
    readonly property var defaultDashboardLayout: [
        { id: "clock", visible: true, wPct: 50, hPx: 190 },
        { id: "countdown", visible: true, wPct: 50, hPx: 190 },
        { id: "today", visible: true, wPct: 33.33, hPx: 270 },
        { id: "focus", visible: true, wPct: 66.67, hPx: 270 },
        { id: "calendar", visible: false, wPct: 50, hPx: 270 },
        { id: "tasks", visible: false, wPct: 50, hPx: 270 },
        { id: "stopwatch", visible: false, wPct: 50, hPx: 270 },
        { id: "progress", visible: false, wPct: 50, hPx: 270 },
        { id: "weather", visible: false, wPct: 50, hPx: 220 },
        { id: "prayer", visible: false, wPct: 50, hPx: 220 },
        { id: "calculator", visible: false, wPct: 25, hPx: 320 },
        { id: "goals", visible: false, wPct: 50, hPx: 270 },
        { id: "intentions", visible: false, wPct: 50, hPx: 270 },
        { id: "topics", visible: false, wPct: 50, hPx: 270 },
        { id: "questions", visible: false, wPct: 50, hPx: 190 },
        { id: "ambient", visible: false, wPct: 50, hPx: 190 },
        { id: "sysmon", visible: false, wPct: 50, hPx: 320 },
        { id: "media", visible: false, wPct: 25, hPx: 320 },
        { id: "audio", visible: false, wPct: 25, hPx: 320 },
        { id: "brightness", visible: false, wPct: 25, hPx: 320 },
        { id: "kdeconnect", visible: false, wPct: 25, hPx: 240 },
        { id: "mindmap", visible: false, wPct: 100, hPx: 380 },
        { id: "clipboard", visible: false, wPct: 50, hPx: 290 },
        { id: "powernet", visible: false, wPct: 50, hPx: 290 },
        { id: "mixer", visible: false, wPct: 50, hPx: 280 },
        { id: "examtimer", visible: false, wPct: 50, hPx: 300 },
        { id: "habits", visible: false, wPct: 50, hPx: 270 },
        { id: "streamdeck", visible: false, wPct: 50, hPx: 290 },
        { id: "book", visible: false, wPct: 100, hPx: 420 }
    ]

    function legacyHeightToPx(hKey) {
        if (hKey === "s") return 190;
        if (hKey === "l") return 380;
        return 270;
    }

    function heightPxToLegacy(px) {
        var n = Number(px) || 270;
        if (n <= 215) return "s";
        if (n >= 340) return "l";
        return "m";
    }

    function defaultMetaFor(id) {
        for (var i = 0; i < defaultDashboardLayout.length; i++) {
            if (defaultDashboardLayout[i].id === id) return defaultDashboardLayout[i];
        }
        return { id: id, visible: false, wPct: 50, hPx: 270 };
    }

    function clampWPct(v) {
        var n = Number(v);
        if (isNaN(n)) return 50;
        return Math.max(20, Math.min(100, Math.round(n * 100) / 100));
    }

    function clampHPx(v) {
        var n = Number(v);
        if (isNaN(n)) return 270;
        return Math.max(130, Math.min(820, Math.round(n)));
    }

    function cloneDashItem(w) {
        return {
            id: String(w.id),
            visible: Boolean(w.visible),
            wPct: clampWPct(w.wPct),
            hPx: clampHPx(w.hPx)
        };
    }

    function buildPreset(ids, overrides) {
        var ov = overrides || {};
        var visMap = {};
        var out = [];
        var i;
        for (i = 0; i < ids.length; i++) {
            var id = ids[i];
            visMap[id] = true;
            var def = defaultMetaFor(id);
            var cfg = ov[id] || {};
            var wPct = cfg.wPct !== undefined ? cfg.wPct : (cfg.full ? 100 : def.wPct);
            var hPx = cfg.hPx !== undefined ? cfg.hPx : (cfg.h ? legacyHeightToPx(cfg.h) : def.hPx);
            out.push({
                id: id,
                visible: true,
                wPct: clampWPct(wPct),
                hPx: clampHPx(hPx)
            });
        }
        for (i = 0; i < defaultDashboardLayout.length; i++) {
            var d = defaultDashboardLayout[i];
            if (!visMap[d.id]) {
                out.push({ id: d.id, visible: false, wPct: d.wPct, hPx: d.hPx });
            }
        }
        return out;
    }

    readonly property var builtinDashboardPresets: [
        { id: "preset_default", name: uiLang === "en" ? "Default" : "Varsayılan", builtin: true, layout: defaultDashboardLayout },
        { id: "preset_library", name: uiLang === "en" ? "Library" : "Kütüphane", builtin: true,
          layout: buildPreset(["focus", "today", "intentions", "questions", "ambient"], {
              focus: { wPct: 66.67, hPx: 270 }, today: { wPct: 33.33, hPx: 270 },
              intentions: { wPct: 33.33, hPx: 270 }, questions: { wPct: 33.33, hPx: 270 }, ambient: { wPct: 33.33, hPx: 270 }
          }) },
        { id: "preset_exam", name: uiLang === "en" ? "Mock Exam" : "Deneme Sınavı", builtin: true,
          layout: buildPreset(["stopwatch", "calculator", "questions", "topics", "progress"], {
              stopwatch: { wPct: 50, hPx: 320 }, calculator: { wPct: 50, hPx: 320 },
              questions: { wPct: 33.33, hPx: 260 }, topics: { wPct: 33.33, hPx: 260 }, progress: { wPct: 33.33, hPx: 260 }
          }) },
        { id: "preset_morning", name: uiLang === "en" ? "Morning" : "Sabah Rutini", builtin: true,
          layout: buildPreset(["clock", "weather", "prayer", "intentions", "goals", "topics"], {
              clock: { wPct: 50, hPx: 210 }, weather: { wPct: 50, hPx: 210 },
              prayer: { wPct: 50, hPx: 250 }, intentions: { wPct: 50, hPx: 250 },
              goals: { wPct: 50, hPx: 260 }, topics: { wPct: 50, hPx: 260 }
          }) },
        { id: "preset_weather_prayer", name: uiLang === "en" ? "Weather & Prayer" : "Hava & Ezan", builtin: true,
          layout: buildPreset(["weather", "prayer"], { weather: { wPct: 50, hPx: 260 }, prayer: { wPct: 50, hPx: 260 } }) },
        { id: "preset_system", name: uiLang === "en" ? "System Deck" : "Sistem", builtin: true,
          layout: buildPreset(["calculator", "sysmon", "media", "audio", "brightness", "kdeconnect"], {
              calculator: { wPct: 25, hPx: 330 },
              sysmon: { wPct: 50, hPx: 330 },
              media: { wPct: 25, hPx: 330 },
              audio: { wPct: 33.33, hPx: 290 },
              brightness: { wPct: 33.33, hPx: 290 },
              kdeconnect: { wPct: 33.33, hPx: 290 }
          }) }
    ]

    property string activeDashboardProfileId: String(Plasmoid.configuration.activeDashboardProfileId || "preset_default")
    property bool dashboardProfileDirty: false
    property var dashboardProfiles: loadInitialDashboardProfiles()
    property var dashboardLayout: normalizeDashboardLayout(
        Format.safeJsonParse(Plasmoid.configuration.dashboardLayoutJson, defaultDashboardLayout)
    )

    function cloneProfileEntry(p) {
        var clonedLayout = [];
        var src = p && p.layout;
        if (src && typeof src === "object" && typeof src.length === "number") {
            for (var i = 0; i < src.length; i++) {
                if (src[i] && src[i].id) clonedLayout.push(cloneDashItem(src[i]));
            }
        }
        return {
            id: String((p && p.id) || ("cp_" + Date.now().toString(36))),
            name: String((p && p.name) || "Profil").trim().slice(0, 28) || "Profil",
            layout: normalizeDashboardLayout(clonedLayout)
        };
    }

    function buildSeedDashboardProfiles() {
        var out = [];
        for (var i = 0; i < builtinDashboardPresets.length; i++) {
            out.push(cloneProfileEntry(builtinDashboardPresets[i]));
        }
        return out;
    }

    function sanitizeProfilesList(raw) {
        var out = [];
        var seen = {};
        if (raw && typeof raw === "object" && typeof raw.length === "number") {
            for (var i = 0; i < raw.length && out.length < 24; i++) {
                var item = raw[i];
                if (!item || !item.name) continue;
                var cloned = cloneProfileEntry(item);
                if (seen[cloned.id]) continue;
                seen[cloned.id] = true;
                out.push(cloned);
            }
        }
        return out;
    }

    function loadInitialDashboardProfiles() {
        var parsed = sanitizeProfilesList(Format.safeJsonParse(Plasmoid.configuration.dashboardProfilesJson, []));
        if (Boolean(Plasmoid.configuration.dashboardProfilesSeeded)) {
            return parsed;
        }
        // First migration: seed all default presets and preserve any previously saved custom profiles
        var merged = buildSeedDashboardProfiles();
        var seen = {};
        var i;
        for (i = 0; i < merged.length; i++) seen[merged[i].id] = true;
        for (i = 0; i < parsed.length && merged.length < 24; i++) {
            if (!seen[parsed[i].id]) {
                seen[parsed[i].id] = true;
                merged.push(parsed[i]);
            }
        }
        return merged;
    }

    function persistDashboardProfiles(nextList) {
        var clean = sanitizeProfilesList(nextList);
        dashboardProfiles = clean;
        Plasmoid.configuration.dashboardProfilesJson = JSON.stringify(clean);
        Plasmoid.configuration.dashboardProfilesSeeded = true;
    }

    function setActiveProfileState(profId, dirty) {
        activeDashboardProfileId = String(profId || "");
        dashboardProfileDirty = Boolean(dirty);
        Plasmoid.configuration.activeDashboardProfileId = activeDashboardProfileId;
    }

    function normalizeDashboardLayout(raw) {
        var defs = defaultDashboardLayout;
        var out = [];
        var seen = {};
        var i;
        var isArrayLike = Boolean(raw && typeof raw === "object" && typeof raw.length === "number");
        if (isArrayLike) {
            for (i = 0; i < raw.length; i++) {
                var item = raw[i];
                if (!item || !item.id || seen[item.id]) continue;
                var def = null;
                for (var j = 0; j < defs.length; j++) {
                    if (defs[j].id === item.id) { def = defs[j]; break; }
                }
                if (!def) continue;
                seen[item.id] = true;
                var wPct = item.wPct !== undefined ? item.wPct
                         : item.customWidthPct !== undefined ? item.customWidthPct
                         : (item.full !== undefined ? (item.full ? 100 : 50) : def.wPct);
                var hPx = item.hPx !== undefined ? item.hPx
                        : item.customHeightPx !== undefined ? item.customHeightPx
                        : (item.h ? legacyHeightToPx(item.h) : def.hPx);
                out.push({
                    id: String(item.id),
                    visible: item.visible !== false,
                    wPct: clampWPct(wPct),
                    hPx: clampHPx(hPx)
                });
            }
        }
        for (i = 0; i < defs.length; i++) {
            if (!seen[defs[i].id]) {
                out.push({ id: defs[i].id, visible: defs[i].visible, wPct: defs[i].wPct, hPx: defs[i].hPx });
            }
        }
        return out;
    }

    function saveDashboardLayout(next, keepClean) {
        if (!keepClean && activeDashboardProfileId) {
            dashboardProfileDirty = true;
        }
        dashboardLayout = next;
        Plasmoid.configuration.dashboardLayoutJson = JSON.stringify(next);
    }

    function setDashboardWidgetVisible(id, vis) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) w.visible = Boolean(vis);
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function setDashboardWidgetWidth(id, pct) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) w.wPct = clampWPct(pct);
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function setDashboardWidgetHeightPx(id, px) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) w.hPx = clampHPx(px);
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function setDashboardWidgetSize(id, pct, px) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) {
                w.wPct = clampWPct(pct);
                w.hPx = clampHPx(px);
            }
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function adjustDashboardWidgetWidth(id, deltaPct) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) w.wPct = clampWPct(w.wPct + Number(deltaPct));
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function adjustDashboardWidgetHeight(id, deltaPx) {
        var next = [];
        for (var i = 0; i < dashboardLayout.length; i++) {
            var w = cloneDashItem(dashboardLayout[i]);
            if (w.id === id) w.hPx = clampHPx(w.hPx + Number(deltaPx));
            next.push(w);
        }
        saveDashboardLayout(next);
    }

    function moveDashboardWidgetTo(fromId, toId) {
        if (!fromId || !toId || fromId === toId) return;
        var fromIdx = -1, toIdx = -1;
        for (var i = 0; i < dashboardLayout.length; i++) {
            if (dashboardLayout[i].id === fromId) fromIdx = i;
            if (dashboardLayout[i].id === toId) toIdx = i;
        }
        if (fromIdx < 0 || toIdx < 0) return;
        var next = dashboardLayout.slice();
        var moved = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, moved);
        saveDashboardLayout(next);
    }

    function moveDashboardWidget(id, delta) {
        var visIds = [];
        var i;
        for (i = 0; i < dashboardLayout.length; i++) {
            if (dashboardLayout[i].visible) visIds.push(dashboardLayout[i].id);
        }
        var posInVis = visIds.indexOf(id);
        if (posInVis < 0) return;
        var targetPos = Math.max(0, Math.min(visIds.length - 1, posInVis + delta));
        if (targetPos === posInVis) return;
        moveDashboardWidgetTo(id, visIds[targetPos]);
    }

    function resetDashboardLayout() {
        setActiveProfileState("preset_default", false);
        saveDashboardLayout(normalizeDashboardLayout(defaultDashboardLayout), true);
    }

    function applyDashboardProfile(layoutArr, profileId, profileName) {
        var copy = [];
        if (layoutArr && typeof layoutArr === "object" && typeof layoutArr.length === "number") {
            for (var i = 0; i < layoutArr.length; i++) {
                if (layoutArr[i] && layoutArr[i].id) copy.push(cloneDashItem(layoutArr[i]));
            }
        }
        setActiveProfileState(String(profileId || ""), false);
        saveDashboardLayout(normalizeDashboardLayout(copy), true);
        if (profileName) {
            showToast((uiLang === "en" ? "Profile applied: " : "Pano profili uygulandı: ") + String(profileName));
        }
    }

    function applyDashboardProfileById(profileId) {
        var targetId = String(profileId || "");
        var list = dashboardProfiles || [];
        for (var i = 0; i < list.length; i++) {
            if (String(list[i].id) === targetId) {
                applyDashboardProfile(list[i].layout, list[i].id, list[i].name);
                return;
            }
        }
    }

    function saveDashboardProfile(name) {
        var clean = String(name || "").trim().slice(0, 28);
        if (!clean) return false;
        var existing = Array.isArray(dashboardProfiles) ? dashboardProfiles.slice() : [];
        var clonedLayout = [];
        for (var k = 0; k < dashboardLayout.length; k++) {
            clonedLayout.push(cloneDashItem(dashboardLayout[k]));
        }
        // If a profile with the exact same name exists, update it; otherwise append new profile
        var updatedExistingId = "";
        var next = [];
        for (var i = 0; i < existing.length; i++) {
            var p = cloneProfileEntry(existing[i]);
            if (!updatedExistingId && p.name.toLowerCase() === clean.toLowerCase()) {
                p.name = clean;
                p.layout = normalizeDashboardLayout(clonedLayout);
                updatedExistingId = p.id;
            }
            next.push(p);
        }
        var activeId = updatedExistingId;
        if (!updatedExistingId) {
            var newId = "cp_" + Date.now().toString(36);
            next.push({
                id: newId,
                name: clean,
                layout: normalizeDashboardLayout(clonedLayout)
            });
            activeId = newId;
        }
        persistDashboardProfiles(next);
        setActiveProfileState(activeId, false);
        showToast((uiLang === "en" ? "Profile saved: " : "Profil kaydedildi: ") + clean);
        return true;
    }

    function updateDashboardProfile(profileId, newName, saveCurrentLayout) {
        var targetId = String(profileId || "");
        var cleanName = String(newName || "").trim().slice(0, 28);
        var list = Array.isArray(dashboardProfiles) ? dashboardProfiles : [];
        var found = false;
        var resultName = "";
        var next = [];
        for (var i = 0; i < list.length; i++) {
            var p = cloneProfileEntry(list[i]);
            if (p.id === targetId) {
                found = true;
                if (cleanName) p.name = cleanName;
                if (saveCurrentLayout) {
                    var clonedLayout = [];
                    for (var k = 0; k < dashboardLayout.length; k++) {
                        clonedLayout.push(cloneDashItem(dashboardLayout[k]));
                    }
                    p.layout = normalizeDashboardLayout(clonedLayout);
                }
                resultName = p.name;
            }
            next.push(p);
        }
        if (!found) return false;
        persistDashboardProfiles(next);
        if (saveCurrentLayout) {
            setActiveProfileState(targetId, false);
        }
        showToast((uiLang === "en" ? "Profile updated: " : "Profil güncellendi: ") + resultName);
        return true;
    }

    function moveDashboardProfile(profileId, delta) {
        var targetId = String(profileId || "");
        var list = Array.isArray(dashboardProfiles) ? dashboardProfiles.slice() : [];
        var idx = -1;
        for (var i = 0; i < list.length; i++) {
            if (String(list[i].id) === targetId) { idx = i; break; }
        }
        if (idx < 0) return;
        var toIdx = Math.max(0, Math.min(list.length - 1, idx + Number(delta)));
        if (toIdx === idx) return;
        var moved = list.splice(idx, 1)[0];
        list.splice(toIdx, 0, moved);
        persistDashboardProfiles(list);
    }

    function deleteDashboardProfile(id) {
        var targetId = String(id || "");
        var list = Array.isArray(dashboardProfiles) ? dashboardProfiles : [];
        var next = [];
        var removedName = "";
        for (var i = 0; i < list.length; i++) {
            if (String(list[i].id) === targetId) {
                removedName = String(list[i].name || "");
            } else {
                next.push(cloneProfileEntry(list[i]));
            }
        }
        persistDashboardProfiles(next);
        if (activeDashboardProfileId === targetId) {
            setActiveProfileState("", false);
        }
        if (removedName) {
            showToast((uiLang === "en" ? "Profile deleted: " : "Profil silindi: ") + removedName);
        }
    }

    function restoreDefaultDashboardProfiles() {
        var seeds = buildSeedDashboardProfiles();
        var seedIds = {};
        var i;
        for (i = 0; i < seeds.length; i++) seedIds[seeds[i].id] = true;
        var next = seeds;
        var existing = Array.isArray(dashboardProfiles) ? dashboardProfiles : [];
        for (i = 0; i < existing.length && next.length < 24; i++) {
            if (!seedIds[String(existing[i].id)]) {
                next.push(cloneProfileEntry(existing[i]));
            }
        }
        persistDashboardProfiles(next);
        showToast(uiLang === "en" ? "Default profiles restored" : "Varsayılan profiller geri yüklendi");
    }

    // Shared Notes CRUD (synced live between DashboardTab & NotesTab)
    function saveNotesList(arr) {
        notesList = arr;
        Plasmoid.configuration.notesJson = JSON.stringify(arr);
    }

    function addNote(title, body) {
        var t = String(title || "").trim();
        var b = String(body || "").trim();
        if (!t && !b) return "";
        var id = "n_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 100);
        var next = [{
            id: id,
            title: t || (uiLang === "en" ? "New Note" : "Yeni Not"),
            body: b,
            color: 0,
            pinned: false,
            archived: false
        }];
        var cur = Array.isArray(notesList) ? notesList : [];
        for (var i = 0; i < cur.length; i++) next.push(cur[i]);
        activeNoteId = id;
        saveNotesList(next);
        return id;
    }

    function updateNoteField(id, field, value) {
        var cur = Array.isArray(notesList) ? notesList : [];
        var next = [];
        for (var i = 0; i < cur.length; i++) {
            var item = Object.assign({}, cur[i]);
            if (String(item.id) === String(id)) item[field] = value;
            next.push(item);
        }
        saveNotesList(next);
    }

    function deleteNoteById(id) {
        var cur = Array.isArray(notesList) ? notesList : [];
        var next = [];
        for (var i = 0; i < cur.length; i++) {
            if (String(cur[i].id) !== String(id)) next.push(cur[i]);
        }
        if (String(activeNoteId) === String(id)) {
            activeNoteId = next.length > 0 ? String(next[0].id || "") : "";
        }
        saveNotesList(next);
    }

    function openNoteInTab(id) {
        if (id) activeNoteId = String(id);
        openTab(5);
    }

    function openNoteByTitle(titleStr) {
        var clean = String(titleStr || "").trim();
        if (!clean) return;
        var cur = Array.isArray(notesList) ? notesList : [];
        for (var i = 0; i < cur.length; i++) {
            if (cur[i] && String(cur[i].title || "").trim().toLowerCase() === clean.toLowerCase()) {
                activeNoteId = String(cur[i].id);
                openTab(5);
                return;
            }
        }
        var nid = addNote(clean, "# " + clean + "\n\n");
        if (nid) openTab(5);
    }

    function openOrCreateDailyNote() {
        var t = "📅 " + Format.dayKey(new Date());
        var cur = Array.isArray(notesList) ? notesList : [];
        for (var i = 0; i < cur.length; i++) {
            if (cur[i] && String(cur[i].title || "").trim() === t) {
                activeNoteId = String(cur[i].id);
                openTab(5);
                return;
            }
        }
        var tpl = (uiLang === "en"
            ? "# Daily Note (" + Format.dayKey(new Date()) + ")\n\n## Today's Focus\n- [ ] \n\n## Study Notes\n\n## Connected\n[[Odak HUD'a Hoş Geldin]]\n#daily"
            : "# Günlük Not (" + Format.dayKey(new Date()) + ")\n\n## Bugünkü Odağım\n- [ ] \n\n## Çalışma Notları\n\n## Bağlantılar\n[[Odak HUD'a Hoş Geldin]]\n#günlük");
        var nid = addNote(t, tpl);
        if (nid) openTab(5);
    }

    function applyNoteTemplate(tplKey) {
        var k = String(tplKey || "cornell");
        var d = Format.dayKey(new Date());
        var title = "";
        var body = "";
        if (k === "daily") {
            openOrCreateDailyNote();
            return;
        } else if (k === "mistake") {
            title = (uiLang === "en" ? "Wrong Question · " : "Yanlış Soru · ") + (Plasmoid.configuration.activeSubject || "");
            body = "## " + title + "\n- **Tarih:** " + d + "\n- **Konu:** [[]]\n- **Hata Sebebi:** \n- **Doğru Çözüm:** \n\n#yanlış_soru";
        } else if (k === "exam") {
            title = (uiLang === "en" ? "Exam Analysis · " : "Deneme Analizi · ") + d;
            body = "# " + title + "\n\n## Güçlü Alanlar\n- \n\n## Eksik Konular\n- [ ] [[]]\n\n#deneme";
        } else {
            title = (uiLang === "en" ? "Study Note · " : "Ders Notu · ") + (Plasmoid.configuration.activeSubject || "");
            body = "# " + title + "\n\n## Anahtar Kavramlar\n- **Kavram:** \n\n## Özet\n\n## Sorular\n- \n#ders";
        }
        var nid = addNote(title, body);
        if (nid) openTab(5);
    }

    function findNoteBacklinks(noteTitle) {
        var t = String(noteTitle || "").trim().toLowerCase();
        if (!t) return [];
        var out = [];
        var cur = Array.isArray(notesList) ? notesList : [];
        for (var i = 0; i < cur.length; i++) {
            var n = cur[i];
            if (!n || String(n.title || "").trim().toLowerCase() === t) continue;
            var body = String(n.body || "").toLowerCase();
            if (body.indexOf("[[" + t + "]]") >= 0) {
                out.push(n);
            }
        }
        return out;
    }

    function captureNoteScreenshot(noteId) {
        if (!sysBridgeExec.available) return;
        pendingCaptureNoteId = String(noteId || activeNoteId || "");
        showToast(uiLang === "en" ? "Select area with Spectacle..." : "Spectacle ile ekran alanı seçin...");
        sysBridgeExec.run(["capture-screen"]);
    }

    // Mind Map CRUD (Freeplane-inspired)
    function saveMindMap(list) {
        mindMapList = list;
        Plasmoid.configuration.mindMapJson = JSON.stringify(list);
    }

    function addMindMapNode(parentId, titleStr, statusStr) {
        var t = String(titleStr || "").trim();
        if (!t) return "";
        var id = "mm_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 100);
        var next = (Array.isArray(mindMapList) ? mindMapList.slice() : []);
        next.push({
            id: id,
            parentId: String(parentId || ""),
            title: t,
            status: String(statusStr || "learning"),
            collapsed: false,
            noteTitle: ""
        });
        saveMindMap(next);
        return id;
    }

    function updateMindMapNode(id, patch) {
        var next = [];
        var cur = Array.isArray(mindMapList) ? mindMapList : [];
        for (var i = 0; i < cur.length; i++) {
            var item = Object.assign({}, cur[i]);
            if (String(item.id) === String(id)) {
                for (var pk in patch) item[pk] = patch[pk];
            }
            next.push(item);
        }
        saveMindMap(next);
    }

    function deleteMindMapNode(id) {
        var target = String(id || "");
        var cur = Array.isArray(mindMapList) ? mindMapList : [];
        var toDel = {};
        toDel[target] = true;
        var changed = true;
        while (changed) {
            changed = false;
            for (var i = 0; i < cur.length; i++) {
                var cid = String(cur[i].id || "");
                var pid = String(cur[i].parentId || "");
                if (!toDel[cid] && toDel[pid]) {
                    toDel[cid] = true;
                    changed = true;
                }
            }
        }
        var next = [];
        for (var j = 0; j < cur.length; j++) {
            if (!toDel[String(cur[j].id)]) next.push(cur[j]);
        }
        saveMindMap(next);
    }

    function toggleMindMapCollapse(id) {
        var cur = Array.isArray(mindMapList) ? mindMapList : [];
        for (var i = 0; i < cur.length; i++) {
            if (String(cur[i].id) === String(id)) {
                updateMindMapNode(id, { collapsed: !Boolean(cur[i].collapsed) });
                return;
            }
        }
    }

    function linkMindMapNodeToNote(node) {
        if (!node) return;
        var targetTitle = String(node.noteTitle || node.title || "").trim();
        if (!targetTitle) return;
        updateMindMapNode(node.id, { noteTitle: targetTitle });
        openNoteByTitle(targetTitle);
    }

    function sendMindMapNodeToTopics(node) {
        if (!node || !node.title) return;
        if (addTopic(node.title, Plasmoid.configuration.activeSubject)) {
            showToast((uiLang === "en" ? "Added to Spaced Review: " : "Aralıklı tekrara eklendi: ") + node.title);
        }
    }

    // Clipboard History & Pins
    function refreshClipboard() {
        if (sysBridgeExec.available) sysBridgeExec.run(["clipboard"]);
    }

    function togglePinClipboard(txt) {
        var s = String(txt || "").trim();
        if (!s) return;
        var cur = Array.isArray(clipboardPins) ? clipboardPins.slice() : [];
        var idx = cur.indexOf(s);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.unshift(s);
        if (cur.length > 20) cur = cur.slice(0, 20);
        clipboardPins = cur;
        Plasmoid.configuration.clipboardPinsJson = JSON.stringify(cur);
    }

    // Staged Exam Timer (Aşamalı Deneme Sınavı)
    function saveExamStages(list) {
        examStages = list;
        Plasmoid.configuration.examStagesJson = JSON.stringify(list);
    }

    function addExamStage(name, mins) {
        var n = String(name || "").trim();
        var m = Math.max(1, Math.min(240, parseInt(mins, 10) || 20));
        if (!n) return false;
        var next = (Array.isArray(examStages) ? examStages.slice() : []);
        next.push({ id: "st_" + Date.now().toString(36), name: n, minutes: m });
        saveExamStages(next);
        return true;
    }

    function deleteExamStage(id) {
        var cur = Array.isArray(examStages) ? examStages : [];
        if (cur.length <= 1) return;
        var next = [];
        for (var i = 0; i < cur.length; i++) if (cur[i].id !== id) next.push(cur[i]);
        if (examStageIndex >= next.length) examStageIndex = next.length - 1;
        saveExamStages(next);
    }

    function startExamTimer() {
        if (!examStages || examStages.length === 0) return;
        examRunning = true;
        examLastTs = Date.now();
    }

    function pauseExamTimer() {
        tickExamTimer();
        examRunning = false;
        examLastTs = 0;
    }

    function nextExamStage() {
        if (!examStages || examStages.length === 0) return;
        examStageElapsedMs = 0;
        if (examStageIndex + 1 < examStages.length) {
            examStageIndex += 1;
            examLastTs = examRunning ? Date.now() : 0;
            showToast((uiLang === "en" ? "Next stage: " : "Sonraki ders: ") + examStages[examStageIndex].name);
        } else {
            examRunning = false;
            examLastTs = 0;
            showToast(uiLang === "en" ? "Mock exam completed!" : "Aşamalı deneme tamamlandı!");
        }
    }

    function resetExamTimer() {
        examRunning = false;
        examStageIndex = 0;
        examStageElapsedMs = 0;
        examLastTs = 0;
    }

    function tickExamTimer() {
        if (!examRunning || !examStages || examStages.length === 0) return;
        var now = Date.now();
        var delta = Math.max(0, now - (examLastTs || now));
        examLastTs = now;
        if (delta > 300000) delta = 0;
        var st = examStages[Math.min(examStageIndex, examStages.length - 1)];
        var targetMs = Math.max(60000, (Number(st.minutes) || 20) * 60000);
        examStageElapsedMs += delta;
        if (examStageElapsedMs >= targetMs) {
            if (Boolean(Plasmoid.configuration.autoFocusSound) && sysBridgeExec.available) {
                sysBridgeExec.run(["notify", "Odak HUD", st.name + (uiLang === "en" ? " time finished!" : " süresi doldu!"), "1"]);
            }
            nextExamStage();
        }
    }

    // Daily Habits ("Zinciri Kırma")
    function saveHabits(list) {
        habitsList = list;
        Plasmoid.configuration.habitsJson = JSON.stringify(list);
    }

    function addHabit(name) {
        var n = String(name || "").trim();
        if (!n) return false;
        var next = (Array.isArray(habitsList) ? habitsList.slice() : []);
        next.push({ id: "hb_" + Date.now().toString(36), name: n, days: {} });
        saveHabits(next);
        return true;
    }

    function toggleHabitDay(id, dateKey) {
        var dk = String(dateKey || Format.dayKey(new Date()));
        var next = [];
        var cur = Array.isArray(habitsList) ? habitsList : [];
        for (var i = 0; i < cur.length; i++) {
            var h = Object.assign({}, cur[i]);
            var dmap = Object.assign({}, h.days || {});
            if (String(h.id) === String(id)) {
                if (dmap[dk]) delete dmap[dk];
                else dmap[dk] = true;
                h.days = dmap;
            }
            next.push(h);
        }
        saveHabits(next);
    }

    function deleteHabit(id) {
        var next = [];
        var cur = Array.isArray(habitsList) ? habitsList : [];
        for (var i = 0; i < cur.length; i++) if (cur[i].id !== id) next.push(cur[i]);
        saveHabits(next);
    }

    function exportReportToFile(filename, content) {
        if (!sysBridgeExec.available) return;
        sysBridgeExec.run(["export-report", filename, content]);
    }

    function compactWheelStep(deltaSign) {
        if (!sysBridgeExec.available) return;
        var act = String(Plasmoid.configuration.compactWheelAction || "volume");
        if (act === "none") return;
        sysBridgeExec.run(["compact-step", act, String(deltaSign > 0 ? 5 : -5)]);
    }

    // Xenon RGB Frame Glow quick cycler
    function cycleAmbientGlowMode() {
        var cur = String(Plasmoid.configuration.ambientGlowMode || "off");
        var next = cur === "off" ? "theme" : (cur === "theme" ? "custom" : "off");
        Plasmoid.configuration.ambientGlowMode = next;
        var label = next === "off"
            ? (uiLang === "en" ? "Off" : "Kapalı")
            : (next === "theme" ? (uiLang === "en" ? "Theme Sync" : "Tema Rengi") : (uiLang === "en" ? "Custom RGB" : "Özel Renk"));
        showToast((uiLang === "en" ? "RGB Frame Glow: " : "Çerçeve Işığı: ") + label);
    }

    function applyThemePreset(themeId) {
        var clean = String(themeId || "obsidian");
        Plasmoid.configuration.themeMode = clean;
        Plasmoid.configuration.accentColor = Theme.defaultAccentForTheme(clean);
        showToast((uiLang === "en" ? "Theme: " : "Tema: ") + clean);
    }

    // Stream Deck Macro Board CRUD & Dispatcher
    function loadInitialDeckProfiles() {
        var parsed = Format.safeJsonParse(Plasmoid.configuration.streamDeckJson, null);
        if (Array.isArray(parsed) && parsed.length > 0) return parsed;
        return defaultDeckProfiles;
    }

    function persistDeckProfiles(list) {
        streamDeckProfiles = list;
        Plasmoid.configuration.streamDeckJson = JSON.stringify(list);
    }

    function selectDeckProfile(pid) {
        var clean = String(pid || "deck_focus");
        activeDeckProfileId = clean;
        Plasmoid.configuration.activeDeckProfileId = clean;
    }

    function updateDeckKey(profileId, keyId, patch) {
        var cur = Array.isArray(streamDeckProfiles) ? streamDeckProfiles : [];
        var next = [];
        for (var i = 0; i < cur.length; i++) {
            var prof = Object.assign({}, cur[i]);
            if (String(prof.id) === String(profileId) && Array.isArray(prof.keys)) {
                var kNext = [];
                for (var j = 0; j < prof.keys.length; j++) {
                    var kObj = Object.assign({}, prof.keys[j]);
                    if (String(kObj.id) === String(keyId)) {
                        for (var pk in patch) kObj[pk] = patch[pk];
                    }
                    kNext.push(kObj);
                }
                prof.keys = kNext;
            }
            next.push(prof);
        }
        persistDeckProfiles(next);
    }

    function addDeckKey(profileId) {
        var newId = "dk_" + Date.now().toString(36);
        var cur = Array.isArray(streamDeckProfiles) ? streamDeckProfiles : [];
        var next = [];
        for (var i = 0; i < cur.length; i++) {
            var prof = Object.assign({}, cur[i]);
            if (String(prof.id) === String(profileId)) {
                var ks = Array.isArray(prof.keys) ? prof.keys.slice() : [];
                ks.push({
                    id: newId,
                    label: uiLang === "en" ? "New Key" : "Yeni Tuş",
                    sub: uiLang === "en" ? "Action" : "Aksiyon",
                    icon: "⚡",
                    color: String(palette.accent || "#38BDF8"),
                    action: "focus_toggle",
                    param: ""
                });
                prof.keys = ks;
            }
            next.push(prof);
        }
        persistDeckProfiles(next);
        return newId;
    }

    function deleteDeckKey(profileId, keyId) {
        var cur = Array.isArray(streamDeckProfiles) ? streamDeckProfiles : [];
        var next = [];
        for (var i = 0; i < cur.length; i++) {
            var prof = Object.assign({}, cur[i]);
            if (String(prof.id) === String(profileId) && Array.isArray(prof.keys)) {
                var ks = [];
                for (var j = 0; j < prof.keys.length; j++) {
                    if (String(prof.keys[j].id) !== String(keyId)) ks.push(prof.keys[j]);
                }
                prof.keys = ks;
            }
            next.push(prof);
        }
        persistDeckProfiles(next);
    }

    function resetStreamDeckProfiles() {
        persistDeckProfiles(defaultDeckProfiles);
        selectDeckProfile("deck_focus");
        showToast(uiLang === "en" ? "Control Deck reset to defaults" : "Kontrol Deck varsayılana döndürüldü");
    }

    function toggleAmbientChannelQuick(ch) {
        if (!sysBridgeExec.available) return;
        var nextVols = Object.assign({}, deckAmbientVols || { rain: 0, cafe: 0, fireplace: 0, white: 0, brown: 0 });
        var cur = Number(nextVols[ch]) || 0;
        nextVols[ch] = cur > 0 ? 0 : 55;
        deckAmbientVols = nextVols;
        sysBridgeExec.run(["ambient-set", JSON.stringify(nextVols)]);
        showToast(ch.toUpperCase() + (nextVols[ch] > 0 ? " ✓" : " (Kapalı)"));
    }

    function dispatchDeckAction(keyObj) {
        if (!keyObj) return;
        var act = String(keyObj.action || "");
        var param = String(keyObj.param || "").trim();
        if (act === "focus_toggle") { toggleFocus(); return; }
        if (act === "focus_pause") { pauseFocus(); return; }
        if (act === "zen_mode") { zenOpen = !zenOpen; return; }
        if (act === "cmd_palette") { commandPaletteOpen = !commandPaletteOpen; return; }
        if (act === "daily_note") { openOrCreateDailyNote(); return; }
        if (act === "capture_screen") { captureNoteScreenshot(activeNoteId); return; }
        if (act === "ambient_cycle") { cycleAmbientGlowMode(); return; }
        if (act === "sw_toggle") { if (swRunning) pauseStopwatch(); else startStopwatch(); return; }
        if (act === "tab_calculator") { openTabById("calculator"); return; }
        if (act === "tab_mindmap") { openTabById("mindmap"); return; }
        if (act === "tab_notes") { openTabById("notes"); return; }
        if (act === "tab_progress") { openTabById("progress"); return; }
        if (act === "open_url" && param) { openExternal(param); return; }
        if (!sysBridgeExec.available) return;
        if (act === "dnd_toggle") { sysBridgeExec.run(["dnd", "toggle"]); return; }
        if (act === "night_light") { sysBridgeExec.run(["power-night"]); return; }
        if (act === "media_playpause") { sysBridgeExec.run(["media-cmd", "playpause"]); return; }
        if (act === "media_next") { sysBridgeExec.run(["media-cmd", "next"]); return; }
        if (act === "media_prev") { sysBridgeExec.run(["media-cmd", "previous"]); return; }
        if (act === "vol_mute") { sysBridgeExec.run(["audio-toggle-default"]); return; }
        if (act === "amb_rain") { toggleAmbientChannelQuick("rain"); return; }
        if (act === "amb_cafe") { toggleAmbientChannelQuick("cafe"); return; }
        if (act === "amb_fireplace") { toggleAmbientChannelQuick("fireplace"); return; }
        if (act === "amb_brown") { toggleAmbientChannelQuick("brown"); return; }
        if (act === "amb_stop") {
            var zero = { rain: 0, cafe: 0, fireplace: 0, white: 0, brown: 0 };
            deckAmbientVols = zero;
            sysBridgeExec.run(["ambient-set", JSON.stringify(zero)]);
            showToast(uiLang === "en" ? "Ambient sounds muted" : "Ortam sesleri kapatıldı");
            return;
        }
        if (act === "launch_sysmon") { sysBridgeExec.run(["launch", "sysmon"]); return; }
        if (act === "launch_theme") { sysBridgeExec.run(["launch", "theme"]); return; }
        if (act === "lock_screen") { sysBridgeExec.run(["lock-screen"]); return; }
        if (act === "custom_cmd" && param) { sysBridgeExec.run(["deck-launch", param]); return; }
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
            checkAutoDayNightTheme(h24);
        }
    }

    function checkAutoDayNightTheme(h24) {
        if (!Boolean(Plasmoid.configuration.autoDayNightTheme)) return;
        var dayStart = Math.max(4, Math.min(12, Number(Plasmoid.configuration.autoDayStartHour) || 7));
        var nightStart = Math.max(16, Math.min(23, Number(Plasmoid.configuration.autoNightStartHour) || 20));
        var isDay = (h24 >= dayStart && h24 < nightStart);
        var period = isDay ? "day" : "night";
        if (lastAutoThemePeriod === period) return;
        lastAutoThemePeriod = period;
        var targetTheme = isDay
            ? String(Plasmoid.configuration.autoDayThemePreset || "system")
            : String(Plasmoid.configuration.autoNightThemePreset || "obsidian");
        if (Plasmoid.configuration.themeMode !== targetTheme) {
            Plasmoid.configuration.themeMode = targetTheme;
            Plasmoid.configuration.accentColor = Theme.defaultAccentForTheme(targetTheme);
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
        var dVal = Number(delta) || 0;
        var copy = {};
        for (var k in questionLogMap) copy[k] = Number(questionLogMap[k]) || 0;
        copy[todayK] = Math.max(0, (copy[todayK] || 0) + dVal);
        questionLogMap = copy;
        Plasmoid.configuration.questionLogJson = JSON.stringify(copy);

        var subj = String(Plasmoid.configuration.activeSubject || "Genel").trim() || "Genel";
        var sCopy = {};
        for (var dk in questionSubjectLogMap) {
            sCopy[dk] = Object.assign({}, questionSubjectLogMap[dk] || {});
        }
        var daySubj = sCopy[todayK] || {};
        daySubj[subj] = Math.max(0, (Number(daySubj[subj]) || 0) + dVal);
        sCopy[todayK] = daySubj;
        questionSubjectLogMap = sCopy;
        Plasmoid.configuration.questionSubjectLogJson = JSON.stringify(sCopy);
    }

    function addTopic(name, subject) {
        var n = String(name || "").trim();
        if (!n) return false;
        var s = String(subject || Plasmoid.configuration.activeSubject || "Genel").trim();
        var next = [{ id: "t_" + Date.now().toString(36), name: n, subject: s, stage: 0, reps: 0, lapses: 0, stability: 1.0, difficulty: 5.0, nextReview: Format.nextReviewDate(0) }];
        for (var i = 0; i < topicsList.length; i++) next.push(topicsList[i]);
        topicsList = next;
        Plasmoid.configuration.topicsJson = JSON.stringify(next);
        return true;
    }

    function markTopicReviewed(id) {
        rateTopicFsrs(id, 3);
    }

    function rateTopicFsrs(id, rating) {
        var next = [];
        var infoDays = 1;
        for (var i = 0; i < topicsList.length; i++) {
            var item = topicsList[i];
            if (item.id === id) {
                var f = Format.computeFsrsNext(item, rating);
                infoDays = f.intervalDays;
                next.push({
                    id: item.id, name: item.name, subject: item.subject,
                    stage: f.stage, stability: f.stability, difficulty: f.difficulty,
                    reps: f.reps, lapses: f.lapses, nextReview: f.nextReview
                });
            } else {
                next.push(item);
            }
        }
        topicsList = next;
        Plasmoid.configuration.topicsJson = JSON.stringify(next);
        showToast(uiLang === "en"
            ? ("FSRS scheduled in " + infoDays + " day(s)")
            : (infoDays === 0 ? "Bugün tekrar edilecek" : ("Sonraki tekrar: " + infoDays + " gün sonra")));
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
                        applyFocusAutomation("break", "work", true);
                    } else {
                        wbBreakMs += rem;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "break", rem / 1000, false);
                        wbActive = "work";
                        if (Boolean(Plasmoid.configuration.pomodoroNotify)) {
                            showToast(uiLang === "en" ? "Break finished — back to focus!" : "Mola bitti — odağa dön!");
                        }
                        applyFocusAutomation("work", "break", true);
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

    function applyFocusAutomation(newState, oldState, phaseCompleted) {
        if (!sysBridgeExec.available || newState === oldState) return;
        if (Boolean(Plasmoid.configuration.autoDndOnFocus)) {
            sysBridgeExec.run(["dnd", newState === "work" ? "on" : "off"]);
        }
        if (phaseCompleted && Boolean(Plasmoid.configuration.autoFocusSound)) {
            var msg = newState === "break"
                ? (uiLang === "en" ? "Work done — Break started" : "Çalışma bitti — Mola başladı")
                : (uiLang === "en" ? "Break ended — Back to Focus" : "Mola bitti — Odak zamanı");
            sysBridgeExec.run(["notify", "Odak HUD", msg, "1"]);
        }
        if (Boolean(Plasmoid.configuration.autoBreakDimEnabled)) {
            if (newState === "break") {
                sysBridgeExec.run(["power"]);
            } else if (oldState === "break" && preBreakDisplayId && preBreakBrightness >= 5) {
                sysBridgeExec.run(["power-bright", preBreakDisplayId, String(preBreakBrightness), "1"]);
                preBreakBrightness = -1;
            }
        }
    }

    function switchFocus(target) {
        var prevState = wbActive;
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
        applyFocusAutomation(target, prevState, false);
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
        var prev = wbActive;
        wbWorkMs = 0; wbBreakMs = 0; wbActive = "idle"; wbLastTs = 0;
        pomoPhaseMs = 0; pomoCompleted = 0; pomoBreakIsLong = false; pomoResumePhase = "work";
        persistTimers();
        applyFocusAutomation("idle", prev, false);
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
        if (!Boolean(Plasmoid.configuration.dashboardProfilesSeeded)) {
            persistDashboardProfiles(dashboardProfiles);
        }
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
        function onNotesJsonChanged() {
            var parsed = Format.safeJsonParse(Plasmoid.configuration.notesJson, []);
            if (JSON.stringify(parsed) !== JSON.stringify(root.notesList)) {
                root.notesList = parsed;
            }
        }
        function onDashboardLayoutJsonChanged() {
            var parsed = root.normalizeDashboardLayout(Format.safeJsonParse(Plasmoid.configuration.dashboardLayoutJson, root.defaultDashboardLayout));
            if (JSON.stringify(parsed) !== JSON.stringify(root.dashboardLayout)) {
                root.dashboardLayout = parsed;
            }
        }
        function onDashboardProfilesJsonChanged() {
            var parsed = root.sanitizeProfilesList(Format.safeJsonParse(Plasmoid.configuration.dashboardProfilesJson, []));
            if (JSON.stringify(parsed) !== JSON.stringify(root.dashboardProfiles)) {
                root.dashboardProfiles = parsed;
            }
        }
        function onMenuItemsJsonChanged() {
            var parsed = root.normalizeMenuItems(Format.safeJsonParse(Plasmoid.configuration.menuItemsJson, []));
            if (JSON.stringify(parsed) !== JSON.stringify(root.menuItems)) {
                root.menuItems = parsed;
            }
        }
        function onStreamDeckJsonChanged() {
            var parsed = Format.safeJsonParse(Plasmoid.configuration.streamDeckJson, null);
            if (Array.isArray(parsed) && parsed.length > 0 && JSON.stringify(parsed) !== JSON.stringify(root.streamDeckProfiles)) {
                root.streamDeckProfiles = parsed;
            }
        }
        function onActiveDeckProfileIdChanged() {
            root.activeDeckProfileId = String(Plasmoid.configuration.activeDeckProfileId || "deck_focus");
        }
        function onCalcAngleUnitChanged() { if (root.calcExpr.trim().length > 0) root.evalCalc(true, false); }
        function onCalcApproxModeChanged() { if (root.calcExpr.trim().length > 0) root.evalCalc(true, false); }
        function onCalcFractionModeChanged() { if (root.calcExpr.trim().length > 0) root.evalCalc(true, false); }
        function onCalcUseQalculateChanged() { if (root.calcExpr.trim().length > 0) root.evalCalc(true, false); }
    }

    SystemExec {
        id: calcExec
        onAvailableChanged: {
            if (available) calcExec.run(["qalc-info"]);
        }
        onFinished: function(cmd, stdout) {
            var isQalcEval = cmd.indexOf("'qalc'") >= 0;
            if (!stdout) {
                if (cmd.indexOf("qalc-rates") >= 0) root.qalcRatesUpdating = false;
                if (isQalcEval) root.calcBusy = false;
                return;
            }
            var d = Format.safeJsonParse(stdout, null);
            if (!d) {
                if (isQalcEval) root.calcBusy = false;
                return;
            }
            if (cmd.indexOf("qalc-info") >= 0) {
                root.qalcAvailable = Boolean(d.available);
                root.qalcVersion = String(d.version || "");
                return;
            }
            if (cmd.indexOf("qalc-rates") >= 0) {
                root.qalcRatesUpdating = false;
                if (d.ok) {
                    var info = "1 USD = " + (d.usdTry || "?") + (d.eurTry ? (" · 1 EUR = " + d.eurTry) : "");
                    root.showToast((root.uiLang === "en" ? "Exchange rates updated: " : "Döviz kurları güncellendi: ") + info);
                    if (root.calcExpr.trim().length > 0) root.evalCalc(true, false);
                } else {
                    root.showToast(root.uiLang === "en" ? "Failed to update rates" : "Kurlar güncellenemedi");
                }
                return;
            }
            if (cmd.indexOf("qalc-plot") >= 0) {
                root.calcPlotBusy = false;
                root.calcPlotData = d;
                return;
            }
            if (cmd.indexOf("qalc-bases") >= 0) {
                if (d.ok) root.calcBasesData = d;
                return;
            }
            if (isQalcEval) {
                if (root.calcDispatchedExpr && cmd.indexOf(calcExec.shellQuote(root.calcDispatchedExpr)) < 0) {
                    return;
                }
                root.calcBusy = false;
                if (d.ok) {
                    root.calcResult = String(d.result || "0");
                    root.calcError = "";
                    root.calcWarning = (d.warnings && d.warnings.length > 0) ? String(d.warnings[0]) : "";
                    root.evalCalcBases(root.calcResult);
                    if (root.calcCommitAfterResult) {
                        root.pushCalcHistory(root.calcDispatchedExpr, root.calcResult);
                        root.calcCommitAfterResult = false;
                    }
                } else {
                    root.calcCommitAfterResult = false;
                    var fb = MathEval.evaluate(root.calcDispatchedExpr);
                    if (fb.ok) {
                        root.calcResult = fb.value;
                        root.calcError = "";
                        root.evalCalcBases(root.calcResult);
                    } else {
                        root.calcError = String(d.error || "Hata");
                    }
                }
            }
        }
    }

    SystemExec {
        id: sysBridgeExec
        onFinished: function(cmd, stdout) {
            if (!stdout) return;
            var d = Format.safeJsonParse(stdout, null);
            if (!d) return;
            if (cmd.indexOf("'clipboard'") >= 0) {
                if (d.ok && Array.isArray(d.items)) root.clipboardHistory = d.items;
                return;
            }
            if (cmd.indexOf("capture-screen") >= 0) {
                if (d.ok && d.fileUrl) {
                    var targetId = root.pendingCaptureNoteId || root.activeNoteId;
                    var notes = Array.isArray(root.notesList) ? root.notesList : [];
                    var found = null;
                    for (var i = 0; i < notes.length; i++) {
                        if (String(notes[i].id) === String(targetId)) { found = notes[i]; break; }
                    }
                    var imgMd = "\n![Ekran Görüntüsü](" + d.fileUrl + ")\n";
                    if (found) {
                        root.updateNoteField(found.id, "body", String(found.body || "") + imgMd);
                    } else {
                        root.addNote("📷 Ekran Görüntüsü", imgMd);
                    }
                    root.openTab(5);
                    root.showToast(root.uiLang === "en" ? "Screenshot inserted into Note" : "Ekran görüntüsü nota eklendi");
                } else {
                    root.showToast(String(d.error || "Ekran görüntüsü alınamadı"));
                }
                return;
            }
            if (cmd.indexOf("export-report") >= 0) {
                if (d.ok && d.path) {
                    root.showToast((root.uiLang === "en" ? "Saved: " : "Rapor kaydedildi: ") + d.path);
                } else {
                    root.showToast(String(d.error || "Rapor kaydedilemedi"));
                }
                return;
            }
            if (cmd.indexOf("'power'") >= 0) {
                if (d.ok && Array.isArray(d.displays) && d.displays.length > 0 && root.wbActive === "break" && Boolean(Plasmoid.configuration.autoBreakDimEnabled)) {
                    var disp = d.displays[0];
                    if (root.preBreakBrightness < 0) root.preBreakBrightness = Number(disp.percent) || 70;
                    root.preBreakDisplayId = String(disp.id || "");
                    var dimPct = Math.max(10, Math.min(80, Number(Plasmoid.configuration.autoBreakDimPct) || 25));
                    if (disp.id && Number(disp.percent) > dimPct) {
                        sysBridgeExec.run(["power-bright", disp.id, String(dimPct), "1"]);
                    }
                }
                return;
            }
            if (cmd.indexOf("'media'") >= 0) {
                if (d.ok) {
                    var tracks = Array.isArray(d.players) ? d.players : [];
                    var firstTrack = tracks.length > 0 ? tracks[0] : null;
                    var mTitle = String(d.title || (firstTrack && firstTrack.title) || "");
                    var mArtist = String(d.artist || "");
                    var mStatus = String(d.status || (firstTrack && firstTrack.status) || "Stopped");
                    var mId = String(d.selectedId || (firstTrack && firstTrack.id) || "");
                    if (d.active || mTitle || mId) {
                        root.zenMediaState = {
                            id: mId,
                            title: mTitle,
                            artist: mArtist,
                            status: mStatus,
                            canControl: (mId !== "" || mTitle !== "")
                        };
                        if (String(Plasmoid.configuration.compactExtraInfo) === "media" && mTitle) {
                            root.compactExtraText = "♪ " + mTitle.slice(0, 18);
                        } else if (String(Plasmoid.configuration.compactExtraInfo) === "media") {
                            root.compactExtraText = "";
                        }
                    } else {
                        root.zenMediaState = { id: "", title: "", artist: "", status: "Stopped", canControl: false };
                        if (String(Plasmoid.configuration.compactExtraInfo) === "media") root.compactExtraText = "";
                    }
                }
                return;
            }
            if (cmd.indexOf("'stats'") >= 0) {
                if (d.ok && String(Plasmoid.configuration.compactExtraInfo) === "sys") {
                    var c = Math.round(Number(d.cpu && d.cpu.percent) || 0);
                    var r = Math.round(Number(d.memory && d.memory.percent) || 0);
                    root.compactExtraText = "CPU " + c + "% · RAM " + r + "%";
                }
                return;
            }
            if (cmd.indexOf("'dnd'") >= 0) {
                if (d.ok) {
                    root.showToast(d.inhibited
                        ? (root.uiLang === "en" ? "Do Not Disturb: ON" : "Rahatsız Etme: AÇIK")
                        : (root.uiLang === "en" ? "Do Not Disturb: OFF" : "Rahatsız Etme: KAPALI"));
                }
                return;
            }
            if (cmd.indexOf("ambient-set") >= 0 && d.ok && d.volumes) {
                root.deckAmbientVols = d.volumes;
                return;
            }
            if (cmd.indexOf("deck-launch") >= 0) {
                if (!d.ok && d.error) root.showToast(String(d.error));
                return;
            }
        }
    }

    Timer {
        id: calcDebounceTimer
        interval: 180
        repeat: false
        onTriggered: root.runQalcNow(false)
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
            root.tickExamTimer();
        }
    }

    // Compact / Zen lightweight telemetry poller
    Timer {
        interval: 3000
        running: sysBridgeExec.available && (root.zenOpen || String(Plasmoid.configuration.compactExtraInfo || "none") !== "none")
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var extra = String(Plasmoid.configuration.compactExtraInfo || "none");
            if (root.zenOpen || extra === "media") sysBridgeExec.run(["media"]);
            if (extra === "sys") sysBridgeExec.run(["stats"]);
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

    // Refresh weather & prayer cache according to user interval setting
    Timer {
        interval: Math.max(10, Number(Plasmoid.configuration.weatherRefreshMin) || 15) * 60000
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
