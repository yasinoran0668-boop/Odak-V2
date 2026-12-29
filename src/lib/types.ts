export type ThemeMode = 'obsidian' | 'ocean' | 'system';
export type MenuPosition = 'bottom' | 'left' | 'right' | 'top';
export type DigitStyle = 'flip' | 'plain';
export type LanguageSetting = 'tr' | 'en' | 'auto';
export type TodoRetention = 'never' | '1d' | '7d' | '30d';
export type QuoteArchetype = 'adaptive' | 'stoic' | 'builder' | 'cosmic' | 'intensity' | 'archive';
export type ChimeStyle = 'gentle' | 'bell' | 'chime';

export interface AppConfig {
  targetTimestamp: string;
  startTimestamp: string;
  customTitle: string;
  themeMode: ThemeMode;
  showMilliseconds: boolean;
  translucency: number;
  activeTab: number;
  hourFormat24: boolean;
  accentColor: string;
  showProgress: boolean;
  showQuoteBar: boolean;
  quoteIntervalMinutes: number;
  quoteArchetype: QuoteArchetype;
  quotePersonalFocus: string;
  cachedQuoteText: string;
  cachedQuoteAuthor: string;
  cachedQuoteLang: 'tr' | 'en';
  menuPosition: MenuPosition;
  digitStyle: DigitStyle;
  calendarShowOfficial: boolean;
  calendarShowSpecial: boolean;
  language: LanguageSetting;
  todoRetention: TodoRetention;
  pomodoroEnabled: boolean;
  pomodoroWorkMin: number;
  pomodoroBreakMin: number;
  pomodoroLongBreakMin: number;
  pomodoroSessionsPerSet: number;
  pomodoroNotify: boolean;
  dailyGoalHours: number;
  weeklyGoalHours: number;
  bookUrl: string;
  bookHtmlName: string;
  atmosphericTint: boolean;
  pomoChimeEnabled: boolean;
  chimeStyle: ChimeStyle;
  activeSubject: string;
  dailyQuestionGoal: number;
  examTargetNet: number;
  wakeLockAutoFocus: boolean;
  prayerNotifyEnabled: boolean;
}

export interface PersistedState {
  stopwatchRunning: boolean;
  stopwatchElapsedMs: number;
  stopwatchStartTimestamp: number;
  stopwatchLaps: StopwatchLap[];
  wbWorkMs: number;
  wbBreakMs: number;
  wbActive: 'idle' | 'work' | 'break';
  wbLastTimestamp: number;
  pomoPhaseMs: number;
  pomoCompleted: number;
  pomoBreakIsLong: boolean;
  pomoResumePhase: 'work' | 'break';
  dailyLogsJson: string;
  calendarEventsJson: string;
  todoListsJson: string;
  todoActiveList: string;
}

export interface CountdownData {
  days: string;
  hours: string;
  minutes: string;
  seconds: string;
  milliseconds: string;
  progressRatio: number;
  progressPercent: string;
  isExpired: boolean;
}

export interface ClockData {
  hours: string;
  smallHours: string;
  minutes: string;
  seconds: string;
  weekday: string;
  dateNumeric: string;
  dateWritten: string;
  year: number;
  month: number;
  day: number;
  timeZone: string;
  dayOfYear: number;
  weekOfYear: number;
}

export interface StopwatchLap {
  lapNumber: number;
  splitTime: string;
  totalTime: string;
}

export interface StopwatchData {
  formattedTime: string;
  hours: string;
  minutes: string;
  seconds: string;
  hundredths: string;
  hasHours: boolean;
  running: boolean;
  laps: StopwatchLap[];
}

export interface WorkBreakData {
  workTime: string;
  breakTime: string;
  totalTime: string;
  active: 'idle' | 'work' | 'break';
  pomodoro: boolean;
  phase: 'work' | 'break';
  breakIsLong: boolean;
  phaseRemaining: string;
  phaseProgress: number;
  hasProgress: boolean;
  sessionsDone: number;
  sessionsPerSet: number;
}

export interface TodoTask {
  id: string;
  t: string;
  done: boolean;
  pin: boolean;
  at: number;
  doneAt: number;
  color?: string;
}

export interface TodoList {
  id: string;
  name: string;
  notes: string;
  tasks: TodoTask[];
}

export interface CalendarEvent {
  id: string;
  y: number;
  m: number;
  d: number;
  title: string;
  yearly: boolean;
}

export interface DailyLogEntry {
  workSeconds: number;
  breakSeconds: number;
  sessions: number;
}

export type DailyLogMap = Record<string, DailyLogEntry>;
