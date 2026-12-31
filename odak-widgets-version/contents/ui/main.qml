import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

PlasmoidItem {
    id: root

    // Configuration aliases for reactivity
    readonly property string uiLang: Plasmoid.configuration.language === "en" ? "en" : "tr"
    readonly property var palette: Theme.buildPalette(
        Plasmoid.configuration.themeMode,
        Plasmoid.configuration.accentColor,
        Plasmoid.configuration.cardOpacity
    )

    // Preferred sizing (desktop floating HUD vs panel popup)
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ||
                             Plasmoid.formFactor === PlasmaCore.Types.Vertical
                             ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // Live ticker state
    property var countdown: Format.computeCountdown(
        Plasmoid.configuration.startTimestamp,
        Plasmoid.configuration.targetTimestamp
    )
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

    // Stopwatch in-memory state (persisted to Plasmoid.configuration)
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

    // Quote rotation
    property int quoteIdx: 0
    readonly property var currentQuote: Format.getQuote(uiLang, quoteIdx)

    // Derived Focus / Pomodoro display metrics
    readonly property string wbPhase: wbActive === "idle" ? pomoResumePhase : wbActive
    readonly property double wbTargetMs: wbPhase === "work"
        ? Math.max(1, Number(Plasmoid.configuration.pomodoroWorkMin) || 25) * 60000
        : Math.max(1, (pomoBreakIsLong
            ? Number(Plasmoid.configuration.pomodoroLongBreakMin)
            : Number(Plasmoid.configuration.pomodoroBreakMin)) || 5) * 60000
    readonly property string wbPhaseRemaining: Format.formatCountdownMs(wbTargetMs - pomoPhaseMs)
    readonly property double wbPhaseProgress: Math.max(0, Math.min(1, pomoPhaseMs / Math.max(1, wbTargetMs)))

    // Live subjects & logs parsed on change
    property var subjectsList: Format.safeJsonParse(
        Plasmoid.configuration.subjectsJson,
        ["Matematik", "Fizik", "Türkçe", "Kimya", "Biyoloji", "Tarih", "Coğrafya", "İngilizce"]
    )
    property string dailyLogsJsonLive: Plasmoid.configuration.dailyLogsJson || "{}"
    property string subjectLogJsonLive: Plasmoid.configuration.subjectLogJson || "{}"

    // Helper for translation
    function tr(key) {
        return Format.tr(uiLang, key);
    }

    function refreshClock() {
        var now = new Date();
        var h24 = now.getHours();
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
                    } else {
                        wbBreakMs += rem;
                        dailyLogsJsonLive = Format.addDailySeconds(dailyLogsJsonLive, key, "break", rem / 1000, false);
                        wbActive = "work";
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

    function pauseFocus() {
        switchFocus("idle");
    }

    function resetFocus() {
        wbWorkMs = 0;
        wbBreakMs = 0;
        wbActive = "idle";
        wbLastTs = 0;
        pomoPhaseMs = 0;
        pomoCompleted = 0;
        pomoBreakIsLong = false;
        pomoResumePhase = "work";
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

    function startStopwatch() {
        swRunning = true;
        swLastTs = Date.now();
        persistTimers();
    }

    function pauseStopwatch() {
        if (swRunning) {
            var now = Date.now();
            swElapsedMs += Math.max(0, now - (swLastTs || now));
        }
        swRunning = false;
        swLastTs = 0;
        swDisplay = Format.formatSplit(swElapsedMs);
        persistTimers();
    }

    function resetStopwatch() {
        swRunning = false;
        swElapsedMs = 0;
        swLastTs = 0;
        swLaps = [];
        swDisplay = Format.formatSplit(0);
        persistTimers();
    }

    function lapStopwatch() {
        if (!swRunning) return;
        var prevTotal = swLaps.length > 0 ? (Number(swLaps[0].rawTotal) || 0) : 0;
        var split = Math.max(0, swElapsedMs - prevTotal);
        var next = [{
            lap: swLaps.length + 1,
            split: Format.formatSplit(split),
            total: Format.formatSplit(swElapsedMs),
            rawTotal: swElapsedMs
        }];
        for (var i = 0; i < swLaps.length && i < 49; i++) {
            next.push(swLaps[i]);
        }
        swLaps = next;
        persistTimers();
    }

    function nextQuote() {
        quoteIdx += 1;
    }

    Component.onCompleted: {
        refreshClock();
        // Catch up running timers across restarts
        if (swRunning && swLastTs > 0) {
            var swNow = Date.now();
            swElapsedMs += Math.min(86400000, Math.max(0, swNow - swLastTs));
            swLastTs = swNow;
            swDisplay = Format.formatSplit(swElapsedMs);
        }
        if (wbActive !== "idle" && wbLastTs > 0) {
            tickFocus();
        }
    }

    // 1-second main ticker
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.countdown = Format.computeCountdown(
                Plasmoid.configuration.startTimestamp,
                Plasmoid.configuration.targetTimestamp
            );
            root.refreshClock();
            root.tickFocus();
        }
    }

    // Fast stopwatch ticker when running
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

    // Periodic autosave (every 10 seconds) while active
    Timer {
        interval: 10000
        running: root.wbActive !== "idle" || root.swRunning
        repeat: true
        onTriggered: root.persistTimers()
    }

    compactRepresentation: CompactRepresentation {
        hud: root
    }

    fullRepresentation: FullRepresentation {
        hud: root
    }
}
