import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  BarChart3,
  BookOpen,
  CalendarDays,
  CheckSquare,
  Clock,
  Hourglass,
  LayoutDashboard,
  Settings,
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
  TodoList,
  WorkBreakData,
} from './lib/types';
import { loadConfig, loadState, saveConfig, saveState } from './lib/storage';
import { buildTheme, rgbaFromHex } from './lib/theme';
import * as Strings from './lib/Strings.js';
import * as CalEvents from './lib/CalendarEvents.js';
import * as DailyLog from './lib/DailyLog.js';
import * as Todos from './lib/Todos.js';
import * as QuoteLibrary from './lib/QuoteLibrary.js';
import * as QuoteClient from './lib/QuoteClient.js';
import { CountdownView } from './components/CountdownView';
import { ClockView } from './components/ClockView';
import { StopwatchView } from './components/StopwatchView';
import { WorkBreakView } from './components/WorkBreakView';
import { CalendarView } from './components/CalendarView';
import { TodoView } from './components/TodoView';
import { DashboardView } from './components/DashboardView';
import { ProgressView } from './components/ProgressView';
import { QuoteBar } from './components/QuoteBar';
import { SettingsModal } from './components/SettingsModal';
import { BookModal } from './components/BookModal';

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
  const [mouseXRatio, setMouseXRatio] = useState(0.5);
  const [hoveredCard, setHoveredCard] = useState(false);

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

  // Todos
  const [todoLists, setTodoLists] = useState<TodoList[]>(() => {
    let lists = Todos.parseLists(initialState.todoListsJson);
    if (lists.length === 0) {
      lists = Todos.migrate([], Strings.translate(Strings.resolveLang(config.language, navigator.language), 'Tasks'));
    }
    return Todos.purgeAll(lists, Date.now(), Todos.retentionMs(config.todoRetention));
  });
  const [todoActiveList, setTodoActiveList] = useState<string>(() => {
    const wanted = initialState.todoActiveList;
    return Todos.listById(todoLists, wanted) ? wanted : todoLists[0]?.id || '';
  });
  const [undoLists, setUndoLists] = useState<TodoList[] | null>(null);
  const [undoText, setUndoText] = useState('');
  const undoTimerRef = useRef<number | null>(null);

  // Daily log
  const [dailyLog, setDailyLog] = useState<DailyLogMap>(() =>
    DailyLog.prune(DailyLog.parse(initialState.dailyLogsJson), new Date(), 400)
  );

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
  const todoListsRef = useRef(todoLists);
  todoListsRef.current = todoLists;
  const todoActiveRef = useRef(todoActiveList);
  todoActiveRef.current = todoActiveList;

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
      todoListsJson: Todos.serializeLists(todoListsRef.current),
      todoActiveList: todoActiveRef.current,
    });
  }, []);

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

    const credit = (kind: 'work' | 'break', ms: number) => {
      if (ms <= 0) return;
      if (kind === 'work') wb.workMs += ms;
      else wb.breakMs += ms;
      const key = DailyLog.dayKey(new Date());
      dailyLogRef.current =
        kind === 'work'
          ? DailyLog.addWork(dailyLogRef.current, key, ms / 1000)
          : DailyLog.addBreak(dailyLogRef.current, key, ms / 1000);
    };

    const targetMsForPhase = () => {
      const ph = wb.active === 'idle' ? wb.pomoResumePhase : wb.active;
      if (ph === 'work') return Math.max(1, cfg.pomodoroWorkMin || 25) * 60000;
      return Math.max(1, (wb.pomoBreakIsLong ? cfg.pomodoroLongBreakMin : cfg.pomodoroBreakMin) || 5) * 60000;
    };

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
          if (wb.active === 'work') {
            dailyLogRef.current = DailyLog.addSession(dailyLogRef.current, DailyLog.dayKey(new Date()));
            wb.pomoCompleted += 1;
            wb.pomoBreakIsLong = wb.pomoCompleted % Math.max(2, cfg.pomodoroSessionsPerSet || 4) === 0;
            wb.active = 'break';
          } else {
            wb.active = 'work';
          }
          wb.pomoPhaseMs = 0;
        }
      }
    } else {
      if (delta > 300000) delta = 0;
      credit(wb.active, delta);
    }

    setDailyLog({ ...dailyLogRef.current });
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
    todoListsRef.current = todoLists;
    todoActiveRef.current = todoActiveList;
    dailyLogRef.current = dailyLog;
    persistAllState();
  }, [calendarEvents, todoLists, todoActiveList, dailyLog, persistAllState]);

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
    setWbData(computeWb(configRef.current));
    persistAllState();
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
    setWbData(computeWb(configRef.current));
    persistAllState();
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
  };

  // Calendar handlers
  const handleAddCalEvent = (y: number, m: number, d: number, title: string, yearly: boolean) => {
    setCalendarEvents((prev) => CalEvents.add(prev, { y, m, d, title, yearly }));
  };
  const handleRemoveCalEvent = (id: string) => {
    setCalendarEvents((prev) => CalEvents.remove(prev, id));
  };

  // Todo handlers with Undo
  const showUndo = (prev: TodoList[], label: string) => {
    setUndoLists(prev);
    setUndoText(label);
    if (undoTimerRef.current) window.clearTimeout(undoTimerRef.current);
    undoTimerRef.current = window.setTimeout(() => {
      setUndoLists(null);
      setUndoText('');
    }, 6000);
  };
  const mutateActiveTasks = (fn: (tasks: TodoList['tasks']) => TodoList['tasks']) => {
    setTodoLists((prev) => Todos.updateTasks(prev, todoActiveList, fn));
  };
  const handleTodoAdd = (text: string, pinned: boolean) => mutateActiveTasks((t) => Todos.add(t, text, pinned, Date.now()));
  const handleTodoToggle = (id: string) => mutateActiveTasks((t) => Todos.toggle(t, id, Date.now()));
  const handleTodoPin = (id: string) => mutateActiveTasks((t) => Todos.togglePin(t, id));
  const handleTodoEdit = (id: string, text: string) => mutateActiveTasks((t) => Todos.edit(t, id, text));
  const handleTodoRemove = (id: string) => {
    showUndo(todoLists, tr('Task deleted'));
    mutateActiveTasks((t) => Todos.remove(t, id));
  };
  const handleTodoClearDone = () => {
    showUndo(todoLists, tr('Finished tasks cleared'));
    mutateActiveTasks(Todos.clearDone);
  };
  const handleTodoAddList = (name: string) => {
    const made = Todos.addList(todoLists, name);
    if (made.id) {
      setTodoLists(made.lists);
      setTodoActiveList(made.id);
    }
  };
  const handleTodoRenameList = (id: string, name: string) => setTodoLists((prev) => Todos.renameList(prev, id, name));
  const handleTodoRemoveList = (id: string) => {
    showUndo(todoLists, tr('List deleted'));
    let next = Todos.removeList(todoLists, id);
    if (next.length === 0) {
      next = Todos.addList(next, tr('Tasks')).lists;
    }
    setTodoLists(next);
    if (!Todos.listById(next, todoActiveList)) {
      setTodoActiveList(next[0].id);
    }
  };
  const handleNotesChange = (text: string) => {
    setTodoLists((prev) => Todos.setNotes(prev, todoActiveList, text));
  };
  const handleConvertNotes = (text: string, remaining: string) => {
    const texts = Todos.textToTasks(text);
    if (texts.length === 0) return;
    showUndo(todoLists, tr('%1 tasks added', texts.length));
    setTodoLists((prev) =>
      Todos.setNotes(
        Todos.updateTasks(prev, todoActiveList, (tasks) => Todos.addMany(tasks, texts, Date.now())),
        todoActiveList,
        remaining
      )
    );
  };
  const handleUndo = () => {
    if (undoLists) {
      setTodoLists(undoLists);
      if (!Todos.listById(undoLists, todoActiveList)) {
        setTodoActiveList(undoLists[0]?.id || '');
      }
    }
    setUndoLists(null);
    setUndoText('');
    if (undoTimerRef.current) window.clearTimeout(undoTimerRef.current);
  };

  const tabDefs = [
    { name: tr('COUNTDOWN'), icon: Hourglass },
    { name: tr('CLOCK'), icon: Clock },
    { name: tr('STOPWATCH'), icon: Timer },
    { name: tr('FOCUS'), icon: Target },
    { name: tr('CALENDAR'), icon: CalendarDays },
    { name: tr('NOTES'), icon: CheckSquare },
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
      style={{
        display: 'flex',
        flexDirection: vertical ? 'column' : 'row',
        gap: 4,
        padding: 4,
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        overflowX: vertical ? 'visible' : 'auto',
        flexShrink: 0,
        width: vertical ? 132 : '100%',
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
      style={{
        minHeight: '100vh',
        background: theme.pageBg,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: 16,
      }}
    >
      <div
        onMouseEnter={() => setHoveredCard(true)}
        onMouseLeave={() => setHoveredCard(false)}
        onMouseMove={(e) => {
          const rect = e.currentTarget.getBoundingClientRect();
          setMouseXRatio(Math.max(0.05, Math.min(0.95, (e.clientX - rect.left) / Math.max(1, rect.width))));
        }}
        style={{
          width: '100%',
          maxWidth: wideTab ? 1240 : isSideNav ? 980 : 880,
          minHeight: 540,
          borderRadius: 16,
          background: theme.cardBg,
          border: `1px solid ${hoveredCard ? theme.cardBorderHover : theme.cardBorder}`,
          backdropFilter: 'blur(20px)',
          boxShadow: theme.isSystem
            ? '0 20px 50px rgba(15, 23, 42, 0.14)'
            : '0 24px 64px rgba(0, 0, 0, 0.72)',
          position: 'relative',
          overflow: 'hidden',
          padding: 18,
          display: 'flex',
          flexDirection: isSideNav ? 'row' : 'column',
          gap: 14,
          transition: 'max-width 220ms ease, border-color 180ms ease',
        }}
      >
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
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                padding: '3px 9px',
                borderRadius: 999,
                background: theme.livePillBg,
                border: `1px solid ${theme.livePillBorder}`,
                color: theme.accentColor,
                fontSize: 9.5,
                fontWeight: 700,
                letterSpacing: '0.1em',
                flexShrink: 0,
              }}
            >
              <span
                className="live-dot"
                style={{ width: 5, height: 5, borderRadius: '50%', background: theme.accentColor }}
              />
              {tr('LIVE')}
            </div>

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

            <button
              type="button"
              onClick={() => setBookOpen(true)}
              title={tr('Open Wrong Questions Book')}
              style={{
                height: 28,
                padding: '0 11px',
                borderRadius: 999,
                border: `1px solid ${theme.cardBorder}`,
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
              onClick={() => setSettingsOpen(true)}
              title={tr('Configure Ticking')}
              aria-label={tr('Configure Ticking')}
              style={{
                width: 28,
                height: 28,
                borderRadius: 8,
                border: `1px solid ${theme.cardBorder}`,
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
                theme={theme}
                tr={tr}
                onMode={wbMode}
                onToggle={wbToggle}
                onPause={wbPause}
                onReset={wbReset}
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
              <TodoView
                lists={todoLists}
                activeId={todoActiveList}
                undoVisible={undoLists !== null}
                undoText={undoText}
                theme={theme}
                tr={tr}
                onAdd={handleTodoAdd}
                onToggle={handleTodoToggle}
                onPin={handleTodoPin}
                onEdit={handleTodoEdit}
                onRemove={handleTodoRemove}
                onClearDone={handleTodoClearDone}
                onUndo={handleUndo}
                onSelectList={setTodoActiveList}
                onAddList={handleTodoAddList}
                onRenameList={handleTodoRenameList}
                onRemoveList={handleTodoRemoveList}
                onNotesChange={handleNotesChange}
                onConvert={handleConvertNotes}
              />
            )}
            {activeTab === 6 && (
              <DashboardView
                clockData={clockData}
                countdownData={countdownData}
                wbData={wbData}
                dailyLog={dailyLog}
                dailyGoalHours={config.dailyGoalHours}
                showMilliseconds={config.showMilliseconds}
                showProgress={config.showProgress}
                flipDigits={config.digitStyle !== 'plain'}
                calendarEvents={calendarEvents}
                showOfficial={config.calendarShowOfficial}
                showSpecial={config.calendarShowSpecial}
                todoLists={todoLists}
                todoActiveList={todoActiveList}
                undoVisible={undoLists !== null}
                undoText={undoText}
                lang={uiLang}
                theme={theme}
                tr={tr}
                onAddCalendarEvent={handleAddCalEvent}
                onRemoveCalendarEvent={handleRemoveCalEvent}
                onWbMode={wbMode}
                onWbToggle={wbToggle}
                onWbPause={wbPause}
                onWbReset={wbReset}
                onTodoAdd={handleTodoAdd}
                onTodoToggle={handleTodoToggle}
                onTodoPin={handleTodoPin}
                onTodoEdit={handleTodoEdit}
                onTodoRemove={handleTodoRemove}
                onTodoClearDone={handleTodoClearDone}
                onTodoUndo={handleUndo}
                onSelectList={setTodoActiveList}
                onAddList={handleTodoAddList}
                onRenameList={handleTodoRenameList}
                onRemoveList={handleTodoRemoveList}
                onNotesChange={handleNotesChange}
                onConvertNotes={handleConvertNotes}
              />
            )}
            {activeTab === 7 && (
              <ProgressView
                dailyLog={dailyLog}
                dailyGoalHours={config.dailyGoalHours}
                weeklyGoalHours={config.weeklyGoalHours}
                todoLists={todoLists}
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
        onChange={updateConfig}
        onClose={() => setSettingsOpen(false)}
      />

      <BookModal open={bookOpen} theme={theme} tr={tr} onClose={() => setBookOpen(false)} />
    </div>
  );
}

export default App;
