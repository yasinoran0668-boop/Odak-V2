import { AppConfig, PersistedState } from './types';
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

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
  bookUrl: '/book/index.html',
  bookHtmlName: '',
  atmosphericTint: true,
  pomoChimeEnabled: true,
  chimeStyle: 'gentle',
  activeSubject: 'Matematik',
  dailyQuestionGoal: 120,
  examTargetNet: 80,
  wakeLockAutoFocus: false,
  prayerNotifyEnabled: false,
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
    const next = JSON.stringify(cfg);
    if (localStorage.getItem(CONFIG_KEY) === next) return;
    localStorage.setItem(CONFIG_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.CONFIG_SAVED);
    }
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

const BOOK_HTML_KEY = 'odak_ticking_book_html_v1';

export function loadCustomBookHtml(): string {
  try {
    return localStorage.getItem(BOOK_HTML_KEY) || '';
  } catch {
    return '';
  }
}

export function saveCustomBookHtml(html: string): boolean {
  try {
    localStorage.setItem(BOOK_HTML_KEY, html);
    return true;
  } catch {
    return false;
  }
}

export function clearCustomBookHtml(): void {
  try {
    localStorage.removeItem(BOOK_HTML_KEY);
  } catch {
    // ignore
  }
}

export function isValidBookUrl(raw: string): boolean {
  const trimmed = String(raw || '').trim();
  if (!trimmed) return false;
  if (trimmed.startsWith('/')) return !trimmed.startsWith('//');
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:';
  } catch {
    return false;
  }
}

export function sanitizeBookUrl(raw: string): string {
  const trimmed = String(raw || '').trim();
  return isValidBookUrl(trimmed) ? trimmed : '/book/index.html';
}

const DEVICE_ID_KEY = 'odak_device_id_v1';
const FOCUS_META_KEY = 'odak_focus_sync_meta_v1';

export interface FocusSyncMeta {
  controllerId: string;
  clientUpdatedAt: number;
}

export function getOrCreateDeviceId(): string {
  try {
    const existing = localStorage.getItem(DEVICE_ID_KEY);
    if (existing && /^[a-zA-Z0-9_-]{4,80}$/.test(existing)) return existing;
    const next = `dev_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    localStorage.setItem(DEVICE_ID_KEY, next);
    return next;
  } catch {
    return `dev_${Date.now().toString(36)}`;
  }
}

export function loadFocusSyncMeta(): FocusSyncMeta {
  try {
    const raw = localStorage.getItem(FOCUS_META_KEY);
    if (!raw) return { controllerId: '', clientUpdatedAt: 0 };
    const parsed = JSON.parse(raw) as Partial<FocusSyncMeta>;
    return {
      controllerId: typeof parsed.controllerId === 'string' ? parsed.controllerId.slice(0, 128) : '',
      clientUpdatedAt: Math.max(0, Number(parsed.clientUpdatedAt) || 0),
    };
  } catch {
    return { controllerId: '', clientUpdatedAt: 0 };
  }
}

export function saveFocusSyncMeta(meta: FocusSyncMeta): void {
  try {
    localStorage.setItem(FOCUS_META_KEY, JSON.stringify(meta));
  } catch {
    // ignore storage errors
  }
}

