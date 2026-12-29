import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export interface GoalCountdown {
  id: string;
  title: string;
  targetDate: string; // YYYY-MM-DD
  color: string;
}

const STORAGE_KEY = 'odak_goals_v1';

export const GOAL_COLORS = ['#00E599', '#38BDF8', '#A78BFA', '#F59E0B', '#FB7185', '#34D399'];

function makeId(): string {
  return Date.now().toString(36) + Math.floor(Math.random() * 100000).toString(36);
}

export function loadGoals(): GoalCountdown[] {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((g) => g && typeof g.title === 'string' && typeof g.targetDate === 'string')
      .map((g) => ({
        id: String(g.id || makeId()),
        title: String(g.title).trim().slice(0, 48),
        targetDate: String(g.targetDate).slice(0, 10),
        color: typeof g.color === 'string' && g.color ? g.color : GOAL_COLORS[0],
      }));
  } catch {
    return [];
  }
}

export function saveGoals(goals: GoalCountdown[]): void {
  try {
    const next = JSON.stringify(goals);
    if (localStorage.getItem(STORAGE_KEY) === next) return;
    localStorage.setItem(STORAGE_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.GOALS_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function createGoal(title: string, targetDate: string, color: string): GoalCountdown {
  return {
    id: makeId(),
    title: title.trim().slice(0, 48),
    targetDate: targetDate.slice(0, 10),
    color: color || GOAL_COLORS[0],
  };
}

export function computeGoalRemaining(targetDate: string, nowMs = Date.now()) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(targetDate);
  if (!m) return { days: 0, hours: 0, minutes: 0, seconds: 0, expired: true };
  const targetMs = new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10), 0, 0, 0, 0).getTime();
  const diff = targetMs - nowMs;
  if (diff <= 0) return { days: 0, hours: 0, minutes: 0, seconds: 0, expired: true };
  const days = Math.floor(diff / 86400000);
  const hours = Math.floor((diff % 86400000) / 3600000);
  const minutes = Math.floor((diff % 3600000) / 60000);
  const seconds = Math.floor((diff % 60000) / 1000);
  return { days, hours, minutes, seconds, expired: false };
}
