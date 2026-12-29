// Subject syllabus topic tracker with 1-3-7-14 day spaced repetition scheduling.
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export interface TopicItem {
  id: string;
  subject: string;
  title: string;
  completed: boolean;
  reviewStage: number; // 0: not yet reviewed -> +1d, 1: +3d, 2: +7d, 3: +14d, 4: mastered
  nextReviewDate: string; // YYYY-MM-DD or ''
  lastReviewedAt: string; // YYYY-MM-DD or ''
}

export const REVIEW_INTERVALS_DAYS = [1, 3, 7, 14] as const;

const TOPICS_KEY = 'odak_topics_v1';

export function todayDateKey(offsetDays = 0): string {
  const d = new Date();
  d.setDate(d.getDate() + offsetDays);
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function addDaysToDateKey(dateKey: string, days: number): string {
  const m = dateKey.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  const base = m
    ? new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10))
    : new Date();
  base.setDate(base.getDate() + days);
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${base.getFullYear()}-${p(base.getMonth() + 1)}-${p(base.getDate())}`;
}

export function loadTopics(): TopicItem[] {
  try {
    const raw = localStorage.getItem(TOPICS_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((t) => t && typeof t.title === 'string' && t.title.trim())
      .map((t) => ({
        id: String(t.id || Date.now().toString(36)),
        subject: String(t.subject || 'Matematik').trim().slice(0, 32),
        title: String(t.title).trim().slice(0, 120),
        completed: t.completed === true,
        reviewStage: Math.max(0, Math.min(10, Math.floor(Number(t.reviewStage) || 0))),
        nextReviewDate: typeof t.nextReviewDate === 'string' ? t.nextReviewDate.slice(0, 10) : '',
        lastReviewedAt: typeof t.lastReviewedAt === 'string' ? t.lastReviewedAt.slice(0, 10) : '',
      }));
  } catch {
    return [];
  }
}

export function saveTopics(topics: TopicItem[]): void {
  try {
    const next = JSON.stringify(topics);
    if (localStorage.getItem(TOPICS_KEY) === next) return;
    localStorage.setItem(TOPICS_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.TOPICS_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function createTopic(subject: string, title: string): TopicItem {
  return {
    id: `tp_${Date.now().toString(36)}_${Math.floor(Math.random() * 10000).toString(36)}`,
    subject: subject.trim().slice(0, 32) || 'Matematik',
    title: title.trim().slice(0, 120),
    completed: false,
    reviewStage: 0,
    nextReviewDate: '',
    lastReviewedAt: '',
  };
}

export function completeTopicAndSchedule(topic: TopicItem): TopicItem {
  const today = todayDateKey(0);
  if (topic.completed) {
    return {
      ...topic,
      completed: false,
      reviewStage: 0,
      nextReviewDate: '',
    };
  }
  return {
    ...topic,
    completed: true,
    reviewStage: 0,
    lastReviewedAt: today,
    nextReviewDate: addDaysToDateKey(today, REVIEW_INTERVALS_DAYS[0]),
  };
}

export function advanceTopicReview(topic: TopicItem): TopicItem {
  const today = todayDateKey(0);
  const nextStage = topic.reviewStage + 1;
  if (nextStage >= REVIEW_INTERVALS_DAYS.length) {
    return {
      ...topic,
      completed: true,
      reviewStage: REVIEW_INTERVALS_DAYS.length,
      lastReviewedAt: today,
      nextReviewDate: '',
    };
  }
  return {
    ...topic,
    completed: true,
    reviewStage: nextStage,
    lastReviewedAt: today,
    nextReviewDate: addDaysToDateKey(today, REVIEW_INTERVALS_DAYS[nextStage]),
  };
}

export function isTopicDueToday(topic: TopicItem, today = todayDateKey(0)): boolean {
  return Boolean(topic.completed && topic.nextReviewDate && topic.nextReviewDate <= today);
}
