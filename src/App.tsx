import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  BarChart3,
  BookOpen,
  CalendarDays,
  Clock,
  Cloud,
  CloudOff,
  Hourglass,
  Keyboard,
  LayoutDashboard,
  Maximize2,
  Minimize2,
  Settings,
  Sparkles,
  StickyNote,
  Sun,
  Timer,
  Target,
} from 'lucide-react';
import {
  AppConfig,
  CalendarEvent,
  ClockData,
  CountdownData,
  DailyLogMap,
  StopwatchData,
  StopwatchLap,
  WorkBreakData,
} from './lib/types';
import {
  clearCustomBookHtml,
  getOrCreateDeviceId,
  loadConfig,
  loadCustomBookHtml,
  loadFocusSyncMeta,
  loadState,
  saveConfig,
  saveCustomBookHtml,
  saveState,
} from './lib/storage';
import { buildTheme, rgbaFromHex } from './lib/theme';
import * as Strings from './lib/Strings.js';
import * as CalEvents from './lib/CalendarEvents.js';
import * as DailyLog from './lib/DailyLog.js';
import * as QuoteLibrary from './lib/QuoteLibrary.js';
import * as QuoteClient from './lib/QuoteClient.js';
import { CountdownView } from './components/CountdownView';
import { ClockView } from './components/ClockView';
import { StopwatchView } from './components/StopwatchView';
import { WorkBreakView } from './components/WorkBreakView';
import { CalendarView } from './components/CalendarView';
import { NotyDeck } from './components/NotyDeck';
import { DashboardView } from './components/DashboardView';
import { ProgressView } from './components/ProgressView';
import { QuoteBar } from './components/QuoteBar';
import { SettingsModal } from './components/SettingsModal';
import { BookModal } from './components/BookModal';
import { PWAInstallButton } from './components/PWAInstallButton';
import { OfflineIndicator } from './components/OfflineIndicator';
import { ZenModeOverlay } from './components/ZenModeOverlay';
import { ShortcutsModal } from './components/ShortcutsModal';
import { AccountModal } from './components/AccountModal';
import { GlobalMediaHost } from './components/GlobalMediaHost';
import { ambientAudio } from './lib/ambientAudio';
import { mediaController } from './lib/mediaController';
import { cloudSync } from './lib/cloudSync';
import { SYNC_EVENTS } from './lib/syncEvents';
import { wakeLockManager } from './lib/wakeLock';
import { sendOdakNotification } from './lib/notifications';
import {
  SubjectDailyLog,
  addSubjectFocusSeconds,
  loadSubjectLog,
  loadSubjects,
  saveSubjectLog,
  saveSubjects,
} from './lib/studyStore';

function getTimeOfDayTint(hour: number): string {
  if (hour >= 5 && hour < 10) {
    return 'radial-gradient(ellipse at 50% 0%, rgba(251, 191, 36, 0.18) 0%, rgba(245, 158, 11, 0.05) 45%, transparent 75%)';
  }
  if (hour >= 10 && hour < 17) {
    return 'radial-gradient(ellipse at 50% 0%, rgba(56, 189, 248, 0.14) 0%, rgba(14, 165, 233, 0.04) 45%, transparent 75%)';
  }
  if (hour >= 17 && hour < 21) {
    return 'radial-gradient(ellipse at 50% 0%, rgba(249, 115, 22, 0.18) 0%, rgba(234, 88, 12, 0.05) 45%, transparent 75%)';
  }
  return 'radial-gradient(ellipse at 50% 0%, rgba(129, 140, 248, 0.16) 0%, rgba(79, 70, 229, 0.05) 45%, transparent 78%)';
}

function pad2(n: number): string {
  const num = Math.floor(Math.abs(Number(n)) || 0);
  return num < 10 ? `0${num}` : String(num);
}

function parseHorizonDate(value: string): Date | null {
  const m = String(value || '').trim().match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!m) return null;
  const d = new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10), 0, 0, 0, 0);
  return isNaN(d.getTime()) ? null : d;
}

function isoWeekNumber(dateObj: Date): number {
  const d = new Date(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate());
  d.setHours(0, 0, 0, 0);
  d.setDate(d.getDate() + 3 - ((d.getDay() + 6) % 7));
  const week1 = new Date(d.getFullYear(), 0, 4);
  return 1 + Math.round(((d.getTime() - week1.getTime()) / 86400000 - 3 + ((week1.getDay() + 6) % 7)) / 7);
}

function dayOfYearLocal(dateObj: Date): number {
  const nowUtc = Date.UTC(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate());
  const startUtc = Date.UTC(dateObj.getFullYear(), 0, 1);
  return Math.floor((nowUtc - startUtc) / 86400000) + 1;
}

function formatHms(ms: number): string {
  const totalSec = Math.floor(Math.max(0, ms) / 1000);
  const hrs = Math.floor(totalSec / 3600);
  const min = Math.floor((totalSec % 3600) / 60);
  const sec = totalSec % 60;
  return `${pad2(hrs)}:${pad2(min)}:${pad2(sec)}`;
}

function formatCountdownMs(ms: number): string {
  const totalSec = Math.ceil(Math.max(0, ms) / 1000);
  const hrs = Math.floor(totalSec / 3600);
  const min = Math.floor((totalSec % 3600) / 60);
  const sec = totalSec % 60;
  return `${hrs > 0 ? `${hrs}:${pad2(min)}` : pad2(min)}:${pad2(sec)}`;
}

function formatSplit(t: number): string {
  const s = Math.floor(t / 1000);
  const hrs = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sc = s % 60;
  const hd = Math.floor((t % 1000) / 10);
  return `${hrs > 0 ? `${pad2(hrs)}:` : ''}${pad2(m)}:${pad2(sc)}.${pad2(hd)}`;
}

export function App() {
  const [config, setConfig] = useState<AppConfig>(() => loadConfig());
  const initialState = useMemo(() => loadState(), []);

  const uiLang = Strings.resolveLang(config.language, navigator.language);
  const tr = useCallback(
    (text: string, a?: string | number, b?: string | number) => Strings.translate(uiLang, text, a, b),
    [uiLang]
  );

  const theme = useMemo(
    () => buildTheme(config.themeMode, config.accentColor, config.translucency),
    [config.themeMode, config.accentColor, config.translucency]
  );

  const [activeTab, setActiveTab] = useState<number>(config.activeTab || 0);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [bookOpen, setBookOpen] = useState(false);
  const [zenOpen, setZenOpen] = useState(false);
  const [shortcutsOpen, setShortcutsOpen] = useState(false);
  const [accountOpen, setAccountOpen] = useState(false);
  const [nativeFullscreen, setNativeFullscreen] = useState<boolean>(() =>
    Boolean(typeof document !== 'undefined' && (document.fullscreenElement || (document as unknown as { webkitFullscreenElement?: Element | null }).webkitFullscreenElement))
  );
  const [expandedView, setExpandedView] = useState(false);
  const wasNativeFsRef = useRef(nativeFullscreen);
  const [syncState, setSyncState] = useState(() => cloudSync.getSnapshot());
  const [customBookHtml, setCustomBookHtml] = useState<string>(() => loadCustomBookHtml());
  const [subjects, setSubjects] = useState<string[]>(() => loadSubjects());
  const [subjectLog, setSubjectLog] = useState<SubjectDailyLog>(() => loadSubjectLog());
  const [mouseXRatio, setMouseXRatio] = useState(0.5);
  const [hoveredCard, setHoveredCard] = useState(false);
  const [wakeLockManual, setWakeLockManual] = useState(false);
  const [wakeLockActive, setWakeLockActive] = useState(() => wakeLockManager.isActive());

  const isNormalFullscreen = nativeFullscreen || expandedView;

  useEffect(() => {
    const unsub = wakeLockManager.subscribe(() => {
      setWakeLockActive(wakeLockManager.isActive());
    });
    return unsub;
  }, []);

  useEffect(() => {
    const syncFs = () => {
      const doc = document as unknown as { fullscreenElement?: Element | null; webkitFullscreenElement?: Element | null };
      const active = Boolean(doc.fullscreenElement || doc.webkitFullscreenElement);
      if (wasNativeFsRef.current && !active) {
        setExpandedView(false);
      }
      wasNativeFsRef.current = active;
      setNativeFullscreen(active);
    };
    document.addEventListener('fullscreenchange', syncFs);
    document.addEventListener('webkitfullscreenchange', syncFs);
    return () => {
      document.removeEventListener('fullscreenchange', syncFs);
      document.removeEventListener('webkitfullscreenchange', syncFs);
    };
  }, []);

  useEffect(() => {
    const nav = window.navigator as Navigator & { standalone?: boolean };
    const isStandalone =
      nav.standalone === true ||
      Boolean(window.matchMedia && window.matchMedia('(display-mode: standalone)').matches);
    const ua = nav.userAgent || '';
    const isIPad = /iPad/i.test(ua) || (nav.platform === 'MacIntel' && nav.maxTouchPoints > 1);
    const isIOS = isIPad || /iPhone|iPod/i.test(ua);
    const html = document.documentElement;
    html.classList.toggle('odak-ios-standalone', isStandalone && isIOS);
    html.classList.toggle('odak-ipad-standalone', isStandalone && isIPad);
    return () => {
      html.classList.remove('odak-ios-standalone', 'odak-ipad-standalone');
    };
  }, []);

  useEffect(() => {
    const safeBg = theme.isSystem ? '#e5e7eb' : theme.isOcean ? '#040814' : '#070709';
    document.documentElement.style.setProperty('--odak-safe-bg', safeBg);
    const metaTheme = document.querySelector('meta[name="theme-color"]');
    if (metaTheme) {
      metaTheme.setAttribute('content', safeBg);
    }
  }, [theme.isSystem, theme.isOcean]);

  const toggleNormalFullscreen = useCallback(() => {
    const doc = document as unknown as {
      fullscreenElement?: Element | null;
      webkitFullscreenElement?: Element | null;
      exitFullscreen?: () => Promise<void>;
      webkitExitFullscreen?: () => Promise<void> | void;
    };
    const rootEl = document.documentElement as unknown as {
      requestFullscreen?: (opts?: { navigationUI?: 'auto' | 'hide' | 'show' }) => Promise<void>;
      webkitRequestFullscreen?: () => Promise<void> | void;
    };
    const activeNative = Boolean(doc.fullscreenElement || doc.webkitFullscreenElement);
    if (activeNative || expandedView) {
      setExpandedView(false);
      try {
        if (doc.fullscreenElement && doc.exitFullscreen) {
          void doc.exitFullscreen().catch(() => {});
        } else if (doc.webkitFullscreenElement && doc.webkitExitFullscreen) {
          void doc.webkitExitFullscreen();
        }
      } catch {
        // ignore exit errors
      }
      return;
    }

    setExpandedView(true);
    try {
      if (rootEl.requestFullscreen) {
        void rootEl.requestFullscreen({ navigationUI: 'hide' }).catch(() => {
          try {
            void rootEl.requestFullscreen?.().catch(() => {});
          } catch {
            // keep expandedView active as fallback
          }
        });
      } else if (rootEl.webkitRequestFullscreen) {
        void rootEl.webkitRequestFullscreen();
      }
    } catch {
      // keep expandedView active as fallback
    }
  }, [expandedView]);

  // Quotes
  const [quoteText, setQuoteText] = useState<string>(() => {
    const c = QuoteClient.cleanQuoteText(config.cachedQuoteText);
    return c || QuoteClient.DEFAULT_QUOTE_TEXT;
  });
  const [quoteAuthor, setQuoteAuthor] = useState<string>(() => {
    const c = QuoteClient.cleanQuoteAuthor(config.cachedQuoteAuthor);
    return c || QuoteClient.DEFAULT_QUOTE_AUTHOR;
  });
  const [quoteLoading, setQuoteLoading] = useState(false);

  // Calendar events
  const [calendarEvents, setCalendarEvents] = useState<CalendarEvent[]>(() =>
    CalEvents.parse(initialState.calendarEventsJson)
  );

  // Daily log
  const [dailyLog, setDailyLog] = useState<DailyLogMap>(() =>
    DailyLog.prune(DailyLog.parse(initialState.dailyLogsJson), new Date(), 400)
  );

  // Initialize Cloud Sync & listen for remote cloud updates
  useEffect(() => {
    cloudSync.init();
    setSyncState(cloudSync.getSnapshot());
    const unsub = cloudSync.subscribe(() => {
      setSyncState(cloudSync.getSnapshot());
    });

    const onSettingsHydrated = () => {
      setConfig(loadConfig());
    };
    const onSubjectsHydrated = () => {
      setSubjects(loadSubjects());
    };
    const onDailyLogHydrated = () => {
      const freshState = loadState();
      const parsed = DailyLog.prune(DailyLog.parse(freshState.dailyLogsJson), new Date(), 400);
      dailyLogRef.current = parsed;
      setDailyLog(parsed);
      const freshSubj = loadSubjectLog();
      subjectLogRef.current = freshSubj;
      setSubjectLog(freshSubj);
    };
    const onCalendarHydrated = () => {
      const freshState = loadState();
      const parsed = CalEvents.parse(freshState.calendarEventsJson);
      calendarRef.current = parsed;
      setCalendarEvents(parsed);
    };
    const onFocusStateHydrated = () => {
      const freshState = loadState();
      const freshMeta = loadFocusSyncMeta();
      focusControllerRef.current = freshMeta.controllerId;
      let workMs = Math.max(0, freshState.wbWorkMs);
      let breakMs = Math.max(0, freshState.wbBreakMs);
      let pomoPhaseMs = Math.max(0, freshState.pomoPhaseMs);
      let lastTs = 0;
      const now = Date.now();
      if (freshState.wbActive !== 'idle' && freshState.wbLastTimestamp > 0) {
        const elapsed = Math.min(86400000, Math.max(0, now - freshState.wbLastTimestamp));
        if (freshState.wbActive === 'work') {
          workMs += elapsed;
        } else {
          breakMs += elapsed;
        }
        pomoPhaseMs += elapsed;
        lastTs = now;
      }
      wbRef.current = {
        workMs,
        breakMs,
        active: freshState.wbActive,
        lastTs,
        pomoPhaseMs,
        pomoCompleted: Math.max(0, freshState.pomoCompleted),
        pomoBreakIsLong: freshState.pomoBreakIsLong,
        pomoResumePhase: freshState.pomoResumePhase === 'break' ? 'break' : 'work',
      };
      setWbData(computeWb(configRef.current));
    };

    window.addEventListener(SYNC_EVENTS.SETTINGS_HYDRATED, onSettingsHydrated);
    window.addEventListener(SYNC_EVENTS.SUBJECTS_HYDRATED, onSubjectsHydrated);
    window.addEventListener(SYNC_EVENTS.DAILY_LOG_HYDRATED, onDailyLogHydrated);
    window.addEventListener(SYNC_EVENTS.CALENDAR_HYDRATED, onCalendarHydrated);
    window.addEventListener(SYNC_EVENTS.FOCUS_STATE_HYDRATED, onFocusStateHydrated);

    return () => {
      unsub();
      window.removeEventListener(SYNC_EVENTS.SETTINGS_HYDRATED, onSettingsHydrated);
      window.removeEventListener(SYNC_EVENTS.SUBJECTS_HYDRATED, onSubjectsHydrated);
      window.removeEventListener(SYNC_EVENTS.DAILY_LOG_HYDRATED, onDailyLogHydrated);
      window.removeEventListener(SYNC_EVENTS.CALENDAR_HYDRATED, onCalendarHydrated);
      window.removeEventListener(SYNC_EVENTS.FOCUS_STATE_HYDRATED, onFocusStateHydrated);
    };
  }, []);

  // Stopwatch (refs for smooth ticks without stale closures)
  const swRef = useRef({
    running: initialState.stopwatchRunning,
    elapsedMs:
      initialState.stopwatchRunning && initialState.stopwatchStartTimestamp > 0
        ? initialState.stopwatchElapsedMs + Math.max(0, Date.now() - initialState.stopwatchStartTimestamp)
        : Math.max(0, initialState.stopwatchElapsedMs),
    lastTs: initialState.stopwatchRunning ? Date.now() : 0,
    lastLapMs: initialState.stopwatchLaps.length > 0 ? initialState.stopwatchElapsedMs : 0,
    laps: initialState.stopwatchLaps as StopwatchLap[],
  });
  const [stopwatchData, setStopwatchData] = useState<StopwatchData>(() => {
    const ms = swRef.current.elapsedMs;
    const totalSec = Math.floor(ms / 1000);
    const hrs = Math.floor(totalSec / 3600);
    const min = Math.floor((totalSec % 3600) / 60);
    const sec = totalSec % 60;
    const hd = Math.floor((ms % 1000) / 10);
    return {
      formattedTime: formatSplit(ms),
      hours: pad2(hrs),
      minutes: pad2(min),
      seconds: pad2(sec),
      hundredths: pad2(hd),
      hasHours: hrs > 0,
      running: swRef.current.running,
      laps: swRef.current.laps,
    };
  });

  // Work/Break + Pomodoro
  const myDeviceIdRef = useRef<string>(getOrCreateDeviceId());
  const focusControllerRef = useRef<string>(loadFocusSyncMeta().controllerId);
  const wbRef = useRef({
    workMs: Math.max(0, initialState.wbWorkMs),
    breakMs: Math.max(0, initialState.wbBreakMs),
    active: initialState.wbActive as 'idle' | 'work' | 'break',
    lastTs: initialState.wbActive !== 'idle' && initialState.wbLastTimestamp > 0 ? initialState.wbLastTimestamp : 0,
    pomoPhaseMs: Math.max(0, initialState.pomoPhaseMs),
    pomoCompleted: Math.max(0, initialState.pomoCompleted),
    pomoBreakIsLong: initialState.pomoBreakIsLong,
    pomoResumePhase: (initialState.pomoResumePhase === 'break' ? 'break' : 'work') as 'work' | 'break',
  });

  const configRef = useRef(config);
  configRef.current = config;
  const dailyLogRef = useRef(dailyLog);
  dailyLogRef.current = dailyLog;
  const calendarRef = useRef(calendarEvents);
  calendarRef.current = calendarEvents;
  const subjectLogRef = useRef(subjectLog);
  subjectLogRef.current = subjectLog;

  const persistAllState = useCallback(() => {
    saveState({
      stopwatchRunning: swRef.current.running,
      stopwatchElapsedMs: swRef.current.elapsedMs,
      stopwatchStartTimestamp: swRef.current.running ? Date.now() : 0,
      stopwatchLaps: swRef.current.laps,
      wbWorkMs: wbRef.current.workMs,
      wbBreakMs: wbRef.current.breakMs,
      wbActive: wbRef.current.active,
      wbLastTimestamp: wbRef.current.lastTs,
      pomoPhaseMs: wbRef.current.pomoPhaseMs,
      pomoCompleted: wbRef.current.pomoCompleted,
      pomoBreakIsLong: wbRef.current.pomoBreakIsLong,
      pomoResumePhase: wbRef.current.pomoResumePhase,
      dailyLogsJson: DailyLog.serialize(dailyLogRef.current),
      calendarEventsJson: CalEvents.serialize(calendarRef.current),
      todoListsJson: initialState.todoListsJson || '[]',
      todoActiveList: initialState.todoActiveList || '',
    });
  }, [initialState.todoActiveList, initialState.todoListsJson]);

  const updateConfig = useCallback((patch: Partial<AppConfig>) => {
    setConfig((prev) => {
      const next = { ...prev, ...patch };
      saveConfig(next);
      return next;
    });
  }, []);

  // Countdown & Clock calculation
  const computeCountdown = useCallback((cfg: AppConfig): CountdownData => {
    const nowMs = Date.now();
    const targetMs = (parseHorizonDate(cfg.targetTimestamp) || new Date(2026, 9, 25)).getTime();
    const startMs = (parseHorizonDate(cfg.startTimestamp) || new Date(2026, 0, 1)).getTime();
    const diffMs = targetMs - nowMs;
    const isExpired = diffMs <= 0;

    let d = 0, h = 0, m = 0, s = 0, ms = 0;
    if (!isExpired) {
      d = Math.floor(diffMs / 86400000);
      h = Math.floor((diffMs % 86400000) / 3600000);
      m = Math.floor((diffMs % 3600000) / 60000);
      s = Math.floor((diffMs % 60000) / 1000);
      ms = Math.floor((diffMs % 1000) / 10);
    }

    const totalSpan = targetMs - startMs;
    const elapsedSpan = nowMs - startMs;
    let ratio = 0;
    if (isExpired) ratio = 1;
    else if (nowMs > startMs && totalSpan > 0) ratio = Math.max(0, Math.min(1, elapsedSpan / totalSpan));

    return {
      days: pad2(d),
      hours: pad2(h),
      minutes: pad2(m),
      seconds: pad2(s),
      milliseconds: pad2(ms),
      progressRatio: ratio,
      progressPercent: `${(ratio * 100).toFixed(3)}%`,
      isExpired,
    };
  }, []);

  const computeClock = useCallback((cfg: AppConfig, lang: 'tr' | 'en'): ClockData => {
    const now = new Date();
    const h24 = now.getHours();
    const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
    const big24 = cfg.hourFormat24 !== false;
    const tzOffsetMin = -now.getTimezoneOffset();
    const tzSign = tzOffsetMin >= 0 ? '+' : '-';
    const tzH = Math.floor(Math.abs(tzOffsetMin) / 60);
    const tzM = Math.abs(tzOffsetMin) % 60;

    return {
      hours: pad2(big24 ? h24 : h12),
      smallHours: pad2(big24 ? h12 : h24),
      minutes: pad2(now.getMinutes()),
      seconds: pad2(now.getSeconds()),
      weekday: Strings.weekdayName(lang, now.getDay()),
      dateNumeric: `${pad2(now.getDate())}.${pad2(now.getMonth() + 1)}.${now.getFullYear()}`,
      dateWritten: `${now.getDate()} ${Strings.monthShortName(lang, now.getMonth())} ${now.getFullYear()}`,
      year: now.getFullYear(),
      month: now.getMonth(),
      day: now.getDate(),
      timeZone: `UTC${tzSign}${pad2(tzH)}:${pad2(tzM)}`,
      dayOfYear: dayOfYearLocal(now),
      weekOfYear: isoWeekNumber(now),
    };
  }, []);

  const computeWb = useCallback((cfg: AppConfig): WorkBreakData => {
    const wb = wbRef.current;
    const perSet = Math.max(2, Math.floor(cfg.pomodoroSessionsPerSet || 4));
    const phase = wb.active === 'idle' ? wb.pomoResumePhase : wb.active;
    const target =
      phase === 'work'
        ? Math.max(1, cfg.pomodoroWorkMin || 25) * 60000
        : Math.max(1, (wb.pomoBreakIsLong ? cfg.pomodoroLongBreakMin : cfg.pomodoroBreakMin) || 5) * 60000;
    let done = wb.pomoCompleted % perSet;
    if (done === 0 && wb.pomoCompleted > 0 && wb.pomoBreakIsLong && phase === 'break') {
      done = perSet;
    }

    return {
      workTime: formatHms(wb.workMs),
      breakTime: formatHms(wb.breakMs),
      totalTime: formatHms(wb.workMs + wb.breakMs),
      active: wb.active,
      pomodoro: cfg.pomodoroEnabled,
      phase,
      breakIsLong: wb.pomoBreakIsLong,
      phaseRemaining: formatCountdownMs(target - wb.pomoPhaseMs),
      phaseProgress: Math.max(0, Math.min(1, wb.pomoPhaseMs / target)),
      hasProgress: wb.pomoPhaseMs > 0,
      sessionsDone: done,
      sessionsPerSet: perSet,
    };
  }, []);

  const [countdownData, setCountdownData] = useState<CountdownData>(() => computeCountdown(config));
  const [clockData, setClockData] = useState<ClockData>(() => computeClock(config, uiLang));
  const [wbData, setWbData] = useState<WorkBreakData>(() => computeWb(config));

  const syncStopwatchDisplay = useCallback(() => {
    const ms = swRef.current.elapsedMs;
    const totalSec = Math.floor(ms / 1000);
    const hrs = Math.floor(totalSec / 3600);
    const min = Math.floor((totalSec % 3600) / 60);
    const sec = totalSec % 60;
    const hd = Math.floor((ms % 1000) / 10);
    setStopwatchData({
      formattedTime: formatSplit(ms),
      hours: pad2(hrs),
      minutes: pad2(min),
      seconds: pad2(sec),
      hundredths: pad2(hd),
      hasHours: hrs > 0,
      running: swRef.current.running,
      laps: swRef.current.laps.slice(),
    });
  }, []);

  const tickWorkBreak = useCallback(() => {
    const wb = wbRef.current;
    if (wb.active === 'idle') return;
    const cfg = configRef.current;
    const now = Date.now();
    let delta = Math.max(0, now - (wb.lastTs || now));
    wb.lastTs = now;

    const isPassiveMirror =
      focusControllerRef.current !== '' && focusControllerRef.current !== myDeviceIdRef.current;

    const credit = (kind: 'work' | 'break', ms: number) => {
      if (ms <= 0) return;
      if (kind === 'work') wb.workMs += ms;
      else wb.breakMs += ms;
      if (isPassiveMirror) return;
      const key = DailyLog.dayKey(new Date());
      dailyLogRef.current =
        kind === 'work'
          ? DailyLog.addWork(dailyLogRef.current, key, ms / 1000)
          : DailyLog.addBreak(dailyLogRef.current, key, ms / 1000);
      if (kind === 'work' && cfg.activeSubject) {
        subjectLogRef.current = addSubjectFocusSeconds(subjectLogRef.current, key, cfg.activeSubject, ms / 1000);
      }
    };

    const targetMsForPhase = () => {
      const ph = wb.active === 'idle' ? wb.pomoResumePhase : wb.active;
      if (ph === 'work') return Math.max(1, cfg.pomodoroWorkMin || 25) * 60000;
      return Math.max(1, (wb.pomoBreakIsLong ? cfg.pomodoroLongBreakMin : cfg.pomodoroBreakMin) || 5) * 60000;
    };

    let phaseChanged = false;
    if (cfg.pomodoroEnabled) {
      if (delta > 120000) delta = 0;
      let guard = 0;
      while (delta > 0 && guard < 8) {
        guard++;
        const remaining = Math.max(0, targetMsForPhase() - wb.pomoPhaseMs);
        if (delta < remaining) {
          credit(wb.active, delta);
          wb.pomoPhaseMs += delta;
          delta = 0;
        } else {
          credit(wb.active, remaining);
          delta -= remaining;
          phaseChanged = true;
          if (wb.active === 'work') {
            if (!isPassiveMirror) {
              dailyLogRef.current = DailyLog.addSession(dailyLogRef.current, DailyLog.dayKey(new Date()));
            }
            wb.pomoCompleted += 1;
            wb.pomoBreakIsLong = wb.pomoCompleted % Math.max(2, cfg.pomodoroSessionsPerSet || 4) === 0;
            wb.active = 'break';
            if (cfg.pomoChimeEnabled !== false && !isPassiveMirror) {
              ambientAudio.playChime('work_done', cfg.chimeStyle || 'gentle');
            }
            if (cfg.pomodoroNotify && !isPassiveMirror) {
              const breakMin = wb.pomoBreakIsLong ? cfg.pomodoroLongBreakMin || 15 : cfg.pomodoroBreakMin || 5;
              const lang = Strings.resolveLang(cfg.language, navigator.language);
              const tTitle = Strings.translate(lang, wb.pomoBreakIsLong ? 'Time for a long break' : 'Time for a break');
              const tBody = Strings.translate(lang, 'Work session done. Take %1 minutes.', breakMin);
              sendOdakNotification(tTitle, tBody, `pomo_work_${wb.pomoCompleted}_${Date.now()}`);
            }
          } else {
            wb.active = 'work';
            if (cfg.pomoChimeEnabled !== false && !isPassiveMirror) {
              ambientAudio.playChime('break_done', cfg.chimeStyle || 'gentle');
            }
            if (cfg.pomodoroNotify && !isPassiveMirror) {
              const lang = Strings.resolveLang(cfg.language, navigator.language);
              const tTitle = Strings.translate(lang, 'Back to work');
              const tBody = Strings.translate(lang, 'Break is over. Start the next session.');
              sendOdakNotification(tTitle, tBody, `pomo_break_${wb.pomoCompleted}_${Date.now()}`);
            }
          }
          wb.pomoPhaseMs = 0;
        }
      }
    } else {
      if (delta > 300000) delta = 0;
      credit(wb.active, delta);
    }

    if (!isPassiveMirror) {
      setDailyLog({ ...dailyLogRef.current });
      setSubjectLog({ ...subjectLogRef.current });
      saveSubjectLog(subjectLogRef.current);
      cloudSync.notifyDailyLogsChanged(dailyLogRef.current, subjectLogRef.current, phaseChanged);
      if (phaseChanged) {
        cloudSync.notifyFocusStateChanged({
          active: wb.active,
          workMs: wb.workMs,
          breakMs: wb.breakMs,
          lastTs: wb.lastTs,
          pomoPhaseMs: wb.pomoPhaseMs,
          pomoCompleted: wb.pomoCompleted,
          pomoBreakIsLong: wb.pomoBreakIsLong,
          pomoResumePhase: wb.pomoResumePhase,
          controllerId: myDeviceIdRef.current,
          clientUpdatedAt: Date.now(),
        });
      }
    }
    setWbData(computeWb(cfg));
  }, [computeWb]);

  // Main ticker loop (40ms for running stopwatch, 100ms for countdown ms, 1000ms otherwise)
  useEffect(() => {
    let lastSec = -1;
    let lastSave = Date.now();
    const intervalMs =
      activeTab === 2 && swRef.current.running
        ? 40
        : (activeTab === 0 || activeTab === 6) && config.showMilliseconds
          ? 100
          : 500;

    const timer = window.setInterval(() => {
      const cfg = configRef.current;
      const lang = Strings.resolveLang(cfg.language, navigator.language);
      const nowMs = Date.now();
      const nowSec = Math.floor(nowMs / 1000);

      if (cfg.showMilliseconds && (activeTab === 0 || activeTab === 6)) {
        setCountdownData(computeCountdown(cfg));
      } else if (nowSec !== lastSec) {
        setCountdownData(computeCountdown(cfg));
      }

      if (nowSec !== lastSec) {
        lastSec = nowSec;
        setClockData(computeClock(cfg, lang));
        tickWorkBreak();
      }

      if (swRef.current.running) {
        const delta = Math.max(0, nowMs - swRef.current.lastTs);
        swRef.current.lastTs = nowMs;
        swRef.current.elapsedMs += delta;
        syncStopwatchDisplay();
      }

      if (nowMs - lastSave >= 5000) {
        lastSave = nowMs;
        persistAllState();
      }
    }, intervalMs);

    return () => window.clearInterval(timer);
  }, [activeTab, config.showMilliseconds, stopwatchData.running, computeCountdown, computeClock, tickWorkBreak, syncStopwatchDisplay, persistAllState]);

  // Refresh clock immediately on format/language change
  useEffect(() => {
    setClockData(computeClock(config, uiLang));
    setCountdownData(computeCountdown(config));
    setWbData(computeWb(config));
  }, [config.hourFormat24, config.targetTimestamp, config.startTimestamp, config.pomodoroEnabled, config.pomodoroWorkMin, config.pomodoroBreakMin, config.pomodoroLongBreakMin, config.pomodoroSessionsPerSet, uiLang, computeClock, computeCountdown, computeWb]);

  // Quotes fetcher (always offline curated library + 500+ Turkish archive)
  const fetchNextQuote = useCallback(() => {
    setQuoteLoading(true);
    const next = QuoteLibrary.getCuratedQuote(configRef.current.quoteArchetype, countdownData.progressRatio, quoteText, uiLang);
    const cleanedText = QuoteClient.cleanQuoteText(next.text);
    const cleanedAuthor = QuoteClient.cleanQuoteAuthor(next.author);
    setQuoteText(cleanedText);
    setQuoteAuthor(cleanedAuthor);
    updateConfig({
      cachedQuoteText: cleanedText,
      cachedQuoteAuthor: cleanedAuthor,
      cachedQuoteLang: uiLang,
    });
    setQuoteLoading(false);
  }, [countdownData.progressRatio, quoteText, uiLang, updateConfig]);

  useEffect(() => {
    if (config.cachedQuoteLang !== uiLang) {
      fetchNextQuote();
    }
  }, [uiLang]);

  useEffect(() => {
    if (!config.showQuoteBar) return;
    const ms = Math.max(1, config.quoteIntervalMinutes || 180) * 60 * 1000;
    const t = window.setInterval(fetchNextQuote, ms);
    return () => window.clearInterval(t);
  }, [config.showQuoteBar, config.quoteIntervalMinutes, config.quoteArchetype, fetchNextQuote]);

  // Persist state on changes
  useEffect(() => {
    calendarRef.current = calendarEvents;
    dailyLogRef.current = dailyLog;
    persistAllState();
  }, [calendarEvents, dailyLog, persistAllState]);

  useEffect(() => {
    cloudSync.notifyCalendarEventsChanged(calendarEvents);
  }, [calendarEvents]);

  useEffect(() => {
    saveSubjects(subjects);
  }, [subjects]);

  // Keep screen awake when manual Wake Lock is toggled on or auto-focus is active
  useEffect(() => {
    const shouldKeepAwake =
      wakeLockManual || Boolean(config.wakeLockAutoFocus && (wbData.active !== 'idle' || stopwatchData.running));
    void wakeLockManager.setEnabled(shouldKeepAwake);
  }, [wakeLockManual, config.wakeLockAutoFocus, wbData.active, stopwatchData.running]);

  // 5-minute-before prayer notifications from cached Diyanet schedule
  useEffect(() => {
    if (!config.prayerNotifyEnabled) return;
    const checkPrayerAlerts = () => {
      try {
        const raw = localStorage.getItem('odak_prayer_cache_v1');
        if (!raw) return;
        const parsed = JSON.parse(raw) as {
          schedule?: { dateKey?: string; timings?: Record<string, string> };
        };
        const now = new Date();
        const dk = `${now.getFullYear()}-${pad2(now.getMonth() + 1)}-${pad2(now.getDate())}`;
        if (!parsed?.schedule || parsed.schedule.dateKey !== dk || !parsed.schedule.timings) return;

        const labels: Array<[string, string]> = [
          ['Fajr', 'Fajr'],
          ['Sunrise', 'Sunrise (Prayer)'],
          ['Dhuhr', 'Dhuhr'],
          ['Asr', 'Asr'],
          ['Maghrib', 'Maghrib'],
          ['Isha', 'Isha'],
        ];
        for (const [key, labelKey] of labels) {
          const hhmm = parsed.schedule.timings[key];
          if (!hhmm || !hhmm.includes(':')) continue;
          const [h, m] = hhmm.split(':').map(Number);
          const target = new Date(now.getFullYear(), now.getMonth(), now.getDate(), h || 0, m || 0, 0, 0);
          const diffMs = target.getTime() - now.getTime();
          if (diffMs > 0 && diffMs <= 5 * 60 * 1000) {
            const mins = Math.max(1, Math.ceil(diffMs / 60000));
            const label = tr(labelKey);
            sendOdakNotification(
              tr('PRAYER TIMES'),
              tr('%1 prayer in %2 min', `${label} (${hhmm})`, mins),
              `prayer_${dk}_${key}`,
            );
          }
        }
      } catch {
        // ignore invalid prayer cache
      }
    };
    checkPrayerAlerts();
    const timer = window.setInterval(checkPrayerAlerts, 30_000);
    return () => window.clearInterval(timer);
  }, [config.prayerNotifyEnabled, tr]);

  // Global keyboard shortcuts (?, Z, Escape, 1-8, Space in Focus/Zen)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement | null;
      const tag = target?.tagName;
      const isEditingText =
        tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || target?.isContentEditable;

      if (e.key === 'Escape') {
        if (zenOpen) {
          setZenOpen(false);
          return;
        }
        if (shortcutsOpen) {
          setShortcutsOpen(false);
          return;
        }
        if (settingsOpen) {
          setSettingsOpen(false);
          return;
        }
        if (bookOpen) {
          setBookOpen(false);
          return;
        }
        if (isNormalFullscreen) {
          toggleNormalFullscreen();
          return;
        }
      }

      if (isEditingText || e.ctrlKey || e.metaKey || e.altKey) return;

      if (e.key === '?') {
        e.preventDefault();
        setShortcutsOpen((v) => !v);
      } else if (e.key.toLowerCase() === 'f') {
        e.preventDefault();
        toggleNormalFullscreen();
      } else if (e.key.toLowerCase() === 'z') {
        e.preventDefault();
        setZenOpen((v) => !v);
      } else if (e.key >= '1' && e.key <= '8' && !zenOpen && !settingsOpen && !bookOpen) {
        const idx = parseInt(e.key, 10) - 1;
        setActiveTab(idx);
        updateConfig({ activeTab: idx });
      } else if (e.code === 'Space' && (zenOpen || activeTab === 3) && !settingsOpen && !bookOpen) {
        e.preventDefault();
        if (wbRef.current.active === 'idle') {
          switchWb(configRef.current.pomodoroEnabled ? wbRef.current.pomoResumePhase : 'work');
        } else {
          switchWb('idle');
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [zenOpen, shortcutsOpen, settingsOpen, bookOpen, activeTab, isNormalFullscreen, toggleNormalFullscreen, updateConfig]);

  // Stopwatch handlers
  const startStopwatch = () => {
    swRef.current.running = true;
    swRef.current.lastTs = Date.now();
    syncStopwatchDisplay();
    persistAllState();
  };
  const pauseStopwatch = () => {
    swRef.current.running = false;
    swRef.current.lastTs = 0;
    syncStopwatchDisplay();
    persistAllState();
  };
  const resetStopwatch = () => {
    swRef.current = { running: false, elapsedMs: 0, lastTs: 0, lastLapMs: 0, laps: [] };
    syncStopwatchDisplay();
    persistAllState();
  };
  const lapStopwatch = () => {
    if (!swRef.current.running) return;
    const total = swRef.current.elapsedMs;
    const split = total - swRef.current.lastLapMs;
    swRef.current.lastLapMs = total;
    swRef.current.laps = [
      { lapNumber: swRef.current.laps.length + 1, splitTime: formatSplit(split), totalTime: formatSplit(total) },
      ...swRef.current.laps,
    ];
    syncStopwatchDisplay();
    persistAllState();
  };

  // Work/Break handlers
  const emitLocalFocusState = () => {
    const wb = wbRef.current;
    const now = Date.now();
    focusControllerRef.current = myDeviceIdRef.current;
    cloudSync.notifyFocusStateChanged({
      active: wb.active,
      workMs: wb.workMs,
      breakMs: wb.breakMs,
      lastTs: wb.active === 'idle' ? 0 : wb.lastTs || now,
      pomoPhaseMs: wb.pomoPhaseMs,
      pomoCompleted: wb.pomoCompleted,
      pomoBreakIsLong: wb.pomoBreakIsLong,
      pomoResumePhase: wb.pomoResumePhase,
      controllerId: myDeviceIdRef.current,
      clientUpdatedAt: now,
    });
  };
  const switchWb = (target: 'idle' | 'work' | 'break') => {
    tickWorkBreak();
    const wb = wbRef.current;
    const prev = wb.active;
    if (target === 'idle') {
      if (prev !== 'idle') wb.pomoResumePhase = prev;
    } else if (prev !== 'idle' && target !== prev) {
      wb.pomoPhaseMs = 0;
      if (target === 'break') wb.pomoBreakIsLong = false;
    } else if (prev === 'idle' && target !== wb.pomoResumePhase) {
      wb.pomoPhaseMs = 0;
      if (target === 'break') wb.pomoBreakIsLong = false;
    }
    wb.active = target;
    wb.lastTs = target === 'idle' ? 0 : Date.now();
    focusControllerRef.current = myDeviceIdRef.current;
    // Auto-sync ambient/YouTube/Spotify media with Focus timer if enabled
    mediaController.syncWithFocusPhase(target);
    setWbData(computeWb(configRef.current));
    persistAllState();
    emitLocalFocusState();
    cloudSync.notifyDailyLogsChanged(dailyLogRef.current, subjectLogRef.current, true);
  };
  const wbToggle = () => {
    if (wbRef.current.active === 'idle') {
      switchWb(configRef.current.pomodoroEnabled ? wbRef.current.pomoResumePhase : 'work');
    } else {
      switchWb(wbRef.current.active === 'work' ? 'break' : 'work');
    }
  };
  const wbPause = () => switchWb('idle');
  const wbReset = () => {
    wbRef.current = {
      workMs: 0,
      breakMs: 0,
      active: 'idle',
      lastTs: 0,
      pomoPhaseMs: 0,
      pomoCompleted: 0,
      pomoBreakIsLong: false,
      pomoResumePhase: 'work',
    };
    mediaController.syncWithFocusPhase('idle');
    setWbData(computeWb(configRef.current));
    persistAllState();
    emitLocalFocusState();
    cloudSync.notifyDailyLogsChanged(dailyLogRef.current, subjectLogRef.current, true);
  };
  const wbMode = (pomodoro: boolean) => {
    if (configRef.current.pomodoroEnabled === pomodoro) return;
    tickWorkBreak();
    wbRef.current.pomoPhaseMs = 0;
    if (wbRef.current.active === 'break' || wbRef.current.pomoResumePhase === 'break') {
      wbRef.current.pomoBreakIsLong = false;
    }
    updateConfig({ pomodoroEnabled: pomodoro });
    setWbData(computeWb({ ...configRef.current, pomodoroEnabled: pomodoro }));
    persistAllState();
    emitLocalFocusState();
  };

  // Calendar handlers
  const handleAddCalEvent = (y: number, m: number, d: number, title: string, yearly: boolean) => {
    setCalendarEvents((prev) => CalEvents.add(prev, { y, m, d, title, yearly }));
  };
  const handleRemoveCalEvent = (id: string) => {
    setCalendarEvents((prev) => CalEvents.remove(prev, id));
  };

  const handleAddSubject = (name: string) => {
    const clean = name.trim().slice(0, 32);
    if (!clean) return;
    setSubjects((prev) => (prev.includes(clean) ? prev : [...prev, clean]));
  };

  const tabDefs = [
    { name: tr('COUNTDOWN'), icon: Hourglass },
    { name: tr('CLOCK'), icon: Clock },
    { name: tr('STOPWATCH'), icon: Timer },
    { name: tr('FOCUS'), icon: Target },
    { name: tr('CALENDAR'), icon: CalendarDays },
    { name: tr('NOTES'), icon: StickyNote },
    { name: tr('DASHBOARD'), icon: LayoutDashboard },
    { name: tr('PROGRESS'), icon: BarChart3 },
  ];

  const selectTab = (idx: number) => {
    setActiveTab(idx);
    updateConfig({ activeTab: idx });
  };

  const milestoneTitle =
    config.customTitle && config.customTitle.trim() && config.customTitle !== 'NEW HORIZON'
      ? config.customTitle.trim()
      : tr('NEW HORIZON');

  const isSideNav = config.menuPosition === 'left' || config.menuPosition === 'right';
  const wideTab = activeTab === 6 || activeTab === 7;

  const renderNav = (vertical: boolean) => (
    <nav
      className={vertical ? 'odak-nav-vertical' : 'odak-nav-horizontal'}
      style={{
        display: 'flex',
        gap: 4,
        padding: 4,
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        flexShrink: 0,
      }}
    >
      {tabDefs.map((tab, idx) => {
        const Icon = tab.icon;
        const active = idx === activeTab;
        return (
          <button
            key={tab.name}
            type="button"
            onClick={() => selectTab(idx)}
            style={{
              flex: vertical ? 'none' : '1 0 auto',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: vertical ? 'flex-start' : 'center',
              gap: 6,
              padding: vertical ? '9px 10px' : '7px 10px',
              borderRadius: 7,
              border: `1px solid ${active ? rgbaFromHex(theme.accentColor, 0.35) : 'transparent'}`,
              background: active ? rgbaFromHex(theme.accentColor, 0.14) : 'transparent',
              color: active ? theme.accentColor : theme.textSecondary,
              fontSize: 10,
              fontWeight: 700,
              letterSpacing: '0.08em',
              cursor: 'pointer',
              whiteSpace: 'nowrap',
              transition: 'all 140ms ease',
            }}
          >
            <Icon size={13} />
            <span>{tab.name}</span>
          </button>
        );
      })}
    </nav>
  );

  return (
    <div
      className={isNormalFullscreen ? 'odak-outer odak-fullscreen' : 'odak-outer'}
      style={{
        background: theme.pageBg,
      }}
    >
      <div
        className="odak-shell"
        onMouseEnter={() => setHoveredCard(true)}
        onMouseLeave={() => setHoveredCard(false)}
        onMouseMove={(e) => {
          const rect = e.currentTarget.getBoundingClientRect();
          setMouseXRatio(Math.max(0.05, Math.min(0.95, (e.clientX - rect.left) / Math.max(1, rect.width))));
        }}
        style={{
          width: '100%',
          maxWidth: wideTab ? 1240 : isSideNav ? 980 : 880,
          background: theme.cardBg,
          border: `1px solid ${hoveredCard ? theme.cardBorderHover : theme.cardBorder}`,
          backdropFilter: 'blur(20px)',
          boxShadow: theme.isSystem
            ? '0 20px 50px rgba(15, 23, 42, 0.14)'
            : '0 24px 64px rgba(0, 0, 0, 0.72)',
          position: 'relative',
          overflow: 'hidden',
          display: 'flex',
          flexDirection: isSideNav ? 'row' : 'column',
          transition: 'max-width 220ms ease, border-color 180ms ease',
        }}
      >
        {/* Time-of-day atmospheric tint */}
        {config.atmosphericTint !== false && (
          <div
            style={{
              position: 'absolute',
              inset: 0,
              pointerEvents: 'none',
              background: getTimeOfDayTint(new Date().getHours()),
              transition: 'background 800ms ease',
            }}
          />
        )}

        {/* Ocean ambient glow */}
        {theme.isOcean && (
          <div
            style={{
              position: 'absolute',
              inset: 0,
              pointerEvents: 'none',
              background:
                'linear-gradient(180deg, rgba(51, 115, 242, 0.08) 0%, rgba(0,0,0,0) 55%, rgba(13, 140, 166, 0.25) 100%)',
            }}
          />
        )}

        {/* Specular top beam */}
        <div
          style={{
            position: 'absolute',
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            pointerEvents: 'none',
            background: `linear-gradient(90deg, rgba(255,255,255,0.03) 0%, ${theme.specularGlint} ${Math.round(mouseXRatio * 100)}%, rgba(255,255,255,0.03) 100%)`,
          }}
        />

        {config.menuPosition === 'left' && renderNav(true)}

        <div style={{ flex: 1, minWidth: 0, display: 'flex', flexDirection: 'column', gap: 12, position: 'relative' }}>
          {/* Header */}
          <header style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <div
              style={{
                flex: 1,
                minWidth: 0,
                color: theme.textPrimary,
                fontSize: 12,
                fontWeight: 700,
                letterSpacing: '0.14em',
                textTransform: 'uppercase',
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
              }}
            >
              {milestoneTitle}
            </div>

            <PWAInstallButton theme={theme} tr={tr} compact />

            {wakeLockManager.isSupported() && (
              <button
                type="button"
                onClick={() => setWakeLockManual((v) => !v)}
                title={tr('Keep screen awake')}
                aria-label={tr('Keep screen awake')}
                style={{
                  width: 28,
                  height: 28,
                  borderRadius: 8,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: wakeLockManual || wakeLockActive ? rgbaFromHex(theme.accentColor, 0.5) : theme.cardBorder,
                  background: wakeLockManual || wakeLockActive ? rgbaFromHex(theme.accentColor, 0.14) : theme.buttonBg,
                  color: wakeLockManual || wakeLockActive ? theme.accentColor : theme.textSecondary,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                <Sun size={13} />
              </button>
            )}

            <button
              type="button"
              onClick={() => setZenOpen(true)}
              title={`${tr('Zen Mode')} (Z)`}
              aria-label={tr('Zen Mode')}
              style={{
                width: 28,
                height: 28,
                borderRadius: 8,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: zenOpen ? rgbaFromHex(theme.accentColor, 0.5) : theme.cardBorder,
                background: zenOpen ? rgbaFromHex(theme.accentColor, 0.14) : theme.buttonBg,
                color: zenOpen ? theme.accentColor : theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <Sparkles size={13} />
            </button>

            <button
              type="button"
              onClick={toggleNormalFullscreen}
              title={`${isNormalFullscreen ? tr('Exit fullscreen') : tr('Fullscreen')} (F)`}
              aria-label={isNormalFullscreen ? tr('Exit fullscreen') : tr('Fullscreen')}
              style={{
                width: 28,
                height: 28,
                borderRadius: 8,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: isNormalFullscreen ? rgbaFromHex(theme.accentColor, 0.5) : theme.cardBorder,
                background: isNormalFullscreen ? rgbaFromHex(theme.accentColor, 0.14) : theme.buttonBg,
                color: isNormalFullscreen ? theme.accentColor : theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              {isNormalFullscreen ? <Minimize2 size={13} /> : <Maximize2 size={13} />}
            </button>

            <button
              type="button"
              onClick={() => setShortcutsOpen(true)}
              title={`${tr('Keyboard Shortcuts')} (?)`}
              aria-label={tr('Keyboard Shortcuts')}
              style={{
                width: 28,
                height: 28,
                borderRadius: 8,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <Keyboard size={14} />
            </button>

            <button
              type="button"
              onClick={() => setBookOpen(true)}
              title={tr('Open Wrong Questions Book')}
              style={{
                height: 28,
                padding: '0 11px',
                borderRadius: 999,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textPrimary,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 6,
                fontSize: 10,
                fontWeight: 700,
                letterSpacing: '0.09em',
                cursor: 'pointer',
              }}
            >
              <BookOpen size={12} color={theme.accentColor} />
              <span>{tr('BOOK')}</span>
            </button>

            <button
              type="button"
              onClick={() => setAccountOpen(true)}
              title={tr('Cloud Sync')}
              aria-label={tr('Cloud Sync')}
              style={{
                height: 28,
                padding: syncState.user ? '0 8px' : '0 9px',
                borderRadius: 999,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: syncState.user
                  ? syncState.status === 'error'
                    ? 'rgba(239, 68, 68, 0.5)'
                    : syncState.status === 'offline'
                      ? 'rgba(245, 158, 11, 0.5)'
                      : rgbaFromHex(theme.accentColor, 0.45)
                  : theme.cardBorder,
                background: syncState.user ? rgbaFromHex(theme.accentColor, 0.14) : theme.buttonBg,
                color: syncState.user
                  ? syncState.status === 'error'
                    ? '#f87171'
                    : syncState.status === 'offline'
                      ? '#fbbf24'
                      : theme.accentColor
                  : theme.textSecondary,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                fontSize: 10,
                fontWeight: 700,
                cursor: 'pointer',
                flexShrink: 0,
              }}
            >
              {syncState.status === 'offline' ? <CloudOff size={12} /> : <Cloud size={12} />}
              {syncState.user ? (
                <span>
                  {(syncState.user.displayName || syncState.user.email || 'O').trim().charAt(0).toUpperCase()}
                </span>
              ) : (
                <span>{tr('Sign in')}</span>
              )}
            </button>

            <button
              type="button"
              onClick={() => setSettingsOpen(true)}
              title={tr('Configure Ticking')}
              aria-label={tr('Configure Ticking')}
              style={{
                width: 28,
                height: 28,
                borderRadius: 8,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <Settings size={14} />
            </button>
          </header>

          {config.menuPosition === 'top' && renderNav(false)}

          {/* Active View */}
          <main style={{ flex: 1, display: 'flex', flexDirection: 'column', minHeight: 330 }}>
            {activeTab === 0 && (
              <CountdownView
                timeData={countdownData}
                showMilliseconds={config.showMilliseconds}
                showProgress={config.showProgress}
                flipDigits={config.digitStyle !== 'plain'}
                theme={theme}
                tr={tr}
              />
            )}
            {activeTab === 1 && (
              <ClockView
                clockData={clockData}
                flipDigits={config.digitStyle !== 'plain'}
                theme={theme}
                tr={tr}
              />
            )}
            {activeTab === 2 && (
              <StopwatchView
                stopwatchData={stopwatchData}
                theme={theme}
                tr={tr}
                onStart={startStopwatch}
                onPause={pauseStopwatch}
                onReset={resetStopwatch}
                onLap={lapStopwatch}
              />
            )}
            {activeTab === 3 && (
              <WorkBreakView
                wbData={wbData}
                flipDigits={config.digitStyle !== 'plain'}
                subjects={subjects}
                activeSubject={config.activeSubject || subjects[0] || ''}
                theme={theme}
                tr={tr}
                onMode={wbMode}
                onToggle={wbToggle}
                onPause={wbPause}
                onReset={wbReset}
                onSelectSubject={(subj) => updateConfig({ activeSubject: subj })}
                onAddSubject={handleAddSubject}
              />
            )}
            {activeTab === 4 && (
              <CalendarView
                clockData={clockData}
                events={calendarEvents}
                showOfficial={config.calendarShowOfficial}
                showSpecial={config.calendarShowSpecial}
                lang={uiLang}
                theme={theme}
                tr={tr}
                onAdd={handleAddCalEvent}
                onRemove={handleRemoveCalEvent}
              />
            )}
            {activeTab === 5 && (
              <div
                style={{
                  flex: 1,
                  borderRadius: 10,
                  background: theme.subCardBg,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  padding: 12,
                  display: 'flex',
                  flexDirection: 'column',
                  minHeight: 340,
                }}
              >
                <NotyDeck lang={uiLang} theme={theme} tr={tr} />
              </div>
            )}
            {activeTab === 6 && (
              <DashboardView
                clockData={clockData}
                countdownData={countdownData}
                wbData={wbData}
                stopwatchData={stopwatchData}
                dailyLog={dailyLog}
                dailyGoalHours={config.dailyGoalHours}
                weeklyGoalHours={config.weeklyGoalHours}
                dailyQuestionGoal={config.dailyQuestionGoal ?? 120}
                subjects={subjects}
                activeSubject={config.activeSubject || subjects[0] || ''}
                showMilliseconds={config.showMilliseconds}
                showProgress={config.showProgress}
                flipDigits={config.digitStyle !== 'plain'}
                calendarEvents={calendarEvents}
                showOfficial={config.calendarShowOfficial}
                showSpecial={config.calendarShowSpecial}
                lang={uiLang}
                theme={theme}
                tr={tr}
                onAddCalendarEvent={handleAddCalEvent}
                onRemoveCalendarEvent={handleRemoveCalEvent}
                onChangeDailyQuestionGoal={(dailyQuestionGoal) => updateConfig({ dailyQuestionGoal })}
                onWbMode={wbMode}
                onWbToggle={wbToggle}
                onWbPause={wbPause}
                onWbReset={wbReset}
                onStopwatchStart={startStopwatch}
                onStopwatchPause={pauseStopwatch}
                onStopwatchReset={resetStopwatch}
                onStopwatchLap={lapStopwatch}
              />
            )}
            {activeTab === 7 && (
              <ProgressView
                dailyLog={dailyLog}
                dailyGoalHours={config.dailyGoalHours}
                weeklyGoalHours={config.weeklyGoalHours}
                subjects={subjects}
                subjectLog={subjectLog}
                examTargetNet={config.examTargetNet ?? 80}
                onChangeTargetNet={(examTargetNet) => updateConfig({ examTargetNet })}
                lang={uiLang}
                theme={theme}
                tr={tr}
              />
            )}
          </main>

          {config.menuPosition === 'bottom' && renderNav(false)}

          {config.showQuoteBar && (
            <QuoteBar
              text={quoteText}
              author={quoteAuthor}
              isLoading={quoteLoading}
              theme={theme}
              tr={tr}
              onRefresh={fetchNextQuote}
            />
          )}
        </div>

        {config.menuPosition === 'right' && renderNav(true)}
      </div>

      <SettingsModal
        open={settingsOpen}
        config={config}
        theme={theme}
        tr={tr}
        syncAccountLabel={syncState.user?.email || syncState.user?.displayName || null}
        onOpenAccount={() => setAccountOpen(true)}
        onChange={(patch) => {
          if ('bookUrl' in patch && customBookHtml) {
            clearCustomBookHtml();
            setCustomBookHtml('');
          }
          updateConfig(patch);
        }}
        onUploadBookHtml={(name, html) => {
          if (saveCustomBookHtml(html)) {
            setCustomBookHtml(html);
            updateConfig({ bookHtmlName: name });
          }
        }}
        onResetBookHtml={() => {
          clearCustomBookHtml();
          setCustomBookHtml('');
          updateConfig({ bookUrl: '/book/index.html', bookHtmlName: '' });
        }}
        onClose={() => setSettingsOpen(false)}
      />

      <AccountModal
        open={accountOpen}
        syncState={syncState}
        theme={theme}
        tr={tr}
        onClose={() => setAccountOpen(false)}
      />

      <BookModal
        open={bookOpen}
        bookUrl={config.bookUrl}
        customHtml={customBookHtml}
        customHtmlName={config.bookHtmlName}
        subjects={subjects}
        activeSubject={config.activeSubject || subjects[0] || ''}
        theme={theme}
        tr={tr}
        onResetBookHtml={() => {
          clearCustomBookHtml();
          setCustomBookHtml('');
          updateConfig({ bookUrl: '/book/index.html', bookHtmlName: '' });
        }}
        onClose={() => setBookOpen(false)}
      />

      <ZenModeOverlay
        open={zenOpen}
        wbData={wbData}
        activeSubject={config.activeSubject || ''}
        flipDigits={config.digitStyle !== 'plain'}
        theme={theme}
        tr={tr}
        onToggle={wbToggle}
        onPause={wbPause}
        onClose={() => setZenOpen(false)}
      />

      <ShortcutsModal
        open={shortcutsOpen}
        theme={theme}
        tr={tr}
        onClose={() => setShortcutsOpen(false)}
      />

      <OfflineIndicator tr={tr} />
      <GlobalMediaHost />
    </div>
  );
}

export default App;
