import { AppConfig, PersistedState } from './types';

const CONFIG_KEY = 'odak_ticking_config_v1';
const STATE_KEY = 'odak_ticking_state_v1';

export const DEFAULT_CONFIG: AppConfig = {
  targetTimestamp: '2026-10-25',
  startTimestamp: '2026-01-01',
  customTitle: 'NEW HORIZON',
  themeMode: 'obsidian',
  showMilliseconds: true,
  translucency: 0.88,
  activeTab: 0,
  hourFormat24: true,
  accentColor: '#00E599',
  showProgress: true,
  showQuoteBar: true,
  quoteIntervalMinutes: 180,
  quoteArchetype: 'adaptive',
  quotePersonalFocus: '',
  cachedQuoteText: 'The only reason for time is so that everything does not happen at once.',
  cachedQuoteAuthor: 'Albert Einstein',
  cachedQuoteLang: 'en',
  menuPosition: 'bottom',
  digitStyle: 'flip',
  calendarShowOfficial: true,
  calendarShowSpecial: true,
  language: 'tr',
  todoRetention: '7d',
  pomodoroEnabled: false,
  pomodoroWorkMin: 25,
  pomodoroBreakMin: 5,
  pomodoroLongBreakMin: 15,
  pomodoroSessionsPerSet: 4,
  pomodoroNotify: true,
  dailyGoalHours: 6,
  weeklyGoalHours: 40,
};

export const DEFAULT_STATE: PersistedState = {
  stopwatchRunning: false,
  stopwatchElapsedMs: 0,
  stopwatchStartTimestamp: 0,
  stopwatchLaps: [],
  wbWorkMs: 0,
  wbBreakMs: 0,
  wbActive: 'idle',
  wbLastTimestamp: 0,
  pomoPhaseMs: 0,
  pomoCompleted: 0,
  pomoBreakIsLong: false,
  pomoResumePhase: 'work',
  dailyLogsJson: '{}',
  calendarEventsJson: '[]',
  todoListsJson: '[]',
  todoActiveList: '',
};

export function loadConfig(): AppConfig {
  try {
    const raw = localStorage.getItem(CONFIG_KEY);
    if (!raw) return { ...DEFAULT_CONFIG };
    const parsed = JSON.parse(raw);
    return { ...DEFAULT_CONFIG, ...parsed };
  } catch {
    return { ...DEFAULT_CONFIG };
  }
}

export function saveConfig(cfg: AppConfig): void {
  try {
    localStorage.setItem(CONFIG_KEY, JSON.stringify(cfg));
  } catch {
    // ignore storage errors
  }
}

export function loadState(): PersistedState {
  try {
    const raw = localStorage.getItem(STATE_KEY);
    if (!raw) return { ...DEFAULT_STATE };
    const parsed = JSON.parse(raw);
    return { ...DEFAULT_STATE, ...parsed };
  } catch {
    return { ...DEFAULT_STATE };
  }
}

export function saveState(state: PersistedState): void {
  try {
    localStorage.setItem(STATE_KEY, JSON.stringify(state));
  } catch {
    // ignore storage errors
  }
}
