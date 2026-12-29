// Persistent store for study subjects, per-day per-subject focus seconds, and mock exam scores.
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export interface MockExamEntry {
  id: string;
  name: string;
  date: string; // YYYY-MM-DD
  net: number;
  note: string;
}

export type SubjectDailyLog = Record<string, Record<string, number>>; // dateKey -> subject -> seconds

const SUBJECTS_KEY = 'odak_subjects_v1';
const SUBJECT_LOG_KEY = 'odak_subject_log_v1';
const EXAMS_KEY = 'odak_exams_v1';

export const DEFAULT_SUBJECTS = [
  'Matematik',
  'Fizik',
  'Türkçe',
  'Kimya',
  'Biyoloji',
  'Tarih',
  'Coğrafya',
  'İngilizce',
];

export const SUBJECT_COLORS = [
  '#00E599',
  '#38BDF8',
  '#A78BFA',
  '#F59E0B',
  '#FB7185',
  '#2DD4BF',
  '#F97316',
  '#818CF8',
];

export function getSubjectColor(subject: string, subjects: string[]): string {
  const idx = subjects.indexOf(subject);
  const safeIdx = idx >= 0 ? idx : Math.abs(subject.split('').reduce((a, c) => a + c.charCodeAt(0), 0));
  return SUBJECT_COLORS[safeIdx % SUBJECT_COLORS.length];
}

export function loadSubjects(): string[] {
  try {
    const raw = localStorage.getItem(SUBJECTS_KEY);
    if (!raw) return [...DEFAULT_SUBJECTS];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [...DEFAULT_SUBJECTS];
    const cleaned = parsed
      .filter((s): s is string => typeof s === 'string' && s.trim().length > 0)
      .map((s) => s.trim().slice(0, 32));
    return cleaned.length > 0 ? cleaned : [...DEFAULT_SUBJECTS];
  } catch {
    return [...DEFAULT_SUBJECTS];
  }
}

export function saveSubjects(subjects: string[]): void {
  try {
    const next = JSON.stringify(subjects);
    if (localStorage.getItem(SUBJECTS_KEY) === next) return;
    localStorage.setItem(SUBJECTS_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.SUBJECTS_SAVED);
    }
  } catch {
    // ignore
  }
}

export function loadSubjectLog(): SubjectDailyLog {
  try {
    const raw = localStorage.getItem(SUBJECT_LOG_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

export function saveSubjectLog(log: SubjectDailyLog): void {
  try {
    localStorage.setItem(SUBJECT_LOG_KEY, JSON.stringify(log));
  } catch {
    // ignore
  }
}

export function addSubjectFocusSeconds(
  log: SubjectDailyLog,
  dateKey: string,
  subject: string,
  seconds: number
): SubjectDailyLog {
  if (!subject || seconds <= 0) return log;
  const day = log[dateKey] ? { ...log[dateKey] } : {};
  day[subject] = (Number(day[subject]) || 0) + seconds;
  return { ...log, [dateKey]: day };
}

export function aggregateSubjectTotals(log: SubjectDailyLog, days = 7): { subject: string; seconds: number }[] {
  const totals: Record<string, number> = {};
  const today = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);

  for (let i = 0; i < days; i++) {
    const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
    const key = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
    const entry = log[key];
    if (!entry) continue;
    for (const [subj, sec] of Object.entries(entry)) {
      totals[subj] = (totals[subj] || 0) + (Number(sec) || 0);
    }
  }

  return Object.entries(totals)
    .map(([subject, seconds]) => ({ subject, seconds }))
    .filter((x) => x.seconds > 0)
    .sort((a, b) => b.seconds - a.seconds);
}

export function loadExams(): MockExamEntry[] {
  try {
    const raw = localStorage.getItem(EXAMS_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((e) => e && typeof e.name === 'string' && isFinite(Number(e.net)))
      .map((e) => ({
        id: String(e.id || Date.now().toString(36)),
        name: String(e.name).trim().slice(0, 60),
        date: typeof e.date === 'string' ? e.date.slice(0, 10) : '',
        net: Number(e.net),
        note: typeof e.note === 'string' ? e.note.slice(0, 120) : '',
      }))
      .sort((a, b) => (b.date || '').localeCompare(a.date || ''));
  } catch {
    return [];
  }
}

export function saveExams(exams: MockExamEntry[]): void {
  try {
    const next = JSON.stringify(exams);
    if (localStorage.getItem(EXAMS_KEY) === next) return;
    localStorage.setItem(EXAMS_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.EXAMS_SAVED);
    }
  } catch {
    // ignore
  }
}

export function createExam(name: string, date: string, net: number, note: string): MockExamEntry {
  return {
    id: Date.now().toString(36) + Math.floor(Math.random() * 10000).toString(36),
    name: name.trim().slice(0, 60),
    date: date.slice(0, 10),
    net: Math.round(net * 100) / 100,
    note: note.trim().slice(0, 120),
  };
}
