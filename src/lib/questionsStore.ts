// Daily per-subject solved question counter store.
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export type QuestionDailyLog = Record<string, Record<string, number>>; // dateKey -> subject -> count

const QUESTIONS_KEY = 'odak_question_log_v1';

export function todayQuestionDateKey(): string {
  const d = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function loadQuestionLog(): QuestionDailyLog {
  try {
    const raw = localStorage.getItem(QUESTIONS_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? (parsed as QuestionDailyLog) : {};
  } catch {
    return {};
  }
}

export function saveQuestionLog(log: QuestionDailyLog): void {
  try {
    const next = JSON.stringify(log);
    if (localStorage.getItem(QUESTIONS_KEY) === next) return;
    localStorage.setItem(QUESTIONS_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.QUESTIONS_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function addQuestionDelta(
  log: QuestionDailyLog,
  dateKey: string,
  subject: string,
  delta: number
): QuestionDailyLog {
  if (!subject || !delta) return log;
  const day = log[dateKey] ? { ...log[dateKey] } : {};
  const nextVal = Math.max(0, Math.min(5000, Math.floor((Number(day[subject]) || 0) + delta)));
  if (nextVal === 0) {
    delete day[subject];
  } else {
    day[subject] = nextVal;
  }
  return { ...log, [dateKey]: day };
}

export function getDayTotalQuestions(log: QuestionDailyLog, dateKey: string): number {
  const day = log[dateKey];
  if (!day) return 0;
  return Object.values(day).reduce((sum, v) => sum + (Number(v) || 0), 0);
}

export function getWeekTotalQuestions(log: QuestionDailyLog, days = 7): number {
  let total = 0;
  const today = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  for (let i = 0; i < days; i++) {
    const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
    const key = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
    total += getDayTotalQuestions(log, key);
  }
  return total;
}
