import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export interface PriorityItem {
  id: string;
  text: string;
  done: boolean;
  pinned?: boolean;
}

export interface DailyIntention {
  date: string; // YYYY-MM-DD
  focus: string;
  priorities: PriorityItem[];
}

const STORAGE_KEY = 'odak_intentions_v1';
export const INTENTIONS_EVENT = 'odak:intentions-updated';

export function todayKey(d = new Date()): string {
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function makeItemId(): string {
  return Date.now().toString(36) + Math.random().toString(36).slice(2, 7);
}

export function createIntentionItem(text: string, pinned = false): PriorityItem {
  return {
    id: makeItemId(),
    text: text.trim().slice(0, 160),
    done: false,
    pinned,
  };
}

export function createEmptyIntention(date = todayKey()): DailyIntention {
  return {
    date,
    focus: '',
    priorities: [],
  };
}

export function loadTodayIntention(): DailyIntention {
  const today = todayKey();
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return createEmptyIntention(today);
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== 'object') return createEmptyIntention(today);

    const rawItems: PriorityItem[] = Array.isArray(parsed.priorities)
      ? parsed.priorities
          .filter((it: Partial<PriorityItem>) => it && typeof it.text === 'string' && it.text.trim().length > 0)
          .map((it: Partial<PriorityItem>, idx: number) => ({
            id: String(it?.id || `p${idx + 1}`),
            text: String(it.text).trim().slice(0, 160),
            done: it?.done === true,
            pinned: it?.pinned === true,
          }))
      : [];

    if (parsed.date !== today) {
      // Carry over unfinished to-dos to the new day, clear completed items & reset daily focus
      const activeCarry = rawItems.filter((it) => !it.done).map((it) => ({ ...it, done: false }));
      const next: DailyIntention = {
        date: today,
        focus: '',
        priorities: activeCarry,
      };
      localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
      return next;
    }

    return {
      date: today,
      focus: typeof parsed.focus === 'string' ? parsed.focus.slice(0, 160) : '',
      priorities: rawItems,
    };
  } catch {
    return createEmptyIntention(today);
  }
}

export function saveIntention(intention: DailyIntention): void {
  try {
    const cleaned: DailyIntention = {
      date: intention.date,
      focus: intention.focus.slice(0, 160),
      priorities: intention.priorities.filter((p) => p.text.trim().length > 0),
    };
    localStorage.setItem(STORAGE_KEY, JSON.stringify(cleaned));
    if (typeof window !== 'undefined') {
      window.dispatchEvent(new CustomEvent(INTENTIONS_EVENT));
      if (!isCloudHydrating()) {
        emitSyncEvent(SYNC_EVENTS.INTENTIONS_SAVED);
      }
    }
  } catch {
    // ignore storage errors
  }
}

export function addIntentionTasks(rawText: string): number {
  const lines = String(rawText || '')
    .replace(/\r\n?/g, '\n')
    .split('\n')
    .map((line) => line.replace(/^\s*(?:[-*•]\s+|\[[ xX]?\]\s*|[-*+]\s+\[[ xX]?\]\s*)/, '').trim())
    .filter((line) => line.length > 0);

  if (lines.length === 0) return 0;

  const current = loadTodayIntention();
  const added = lines.map((text) => createIntentionItem(text, false));
  const next: DailyIntention = {
    ...current,
    priorities: [...current.priorities, ...added],
  };
  saveIntention(next);
  return added.length;
}
