export const SYNC_EVENTS = {
  CONFIG_SAVED: 'odak:local-config-saved',
  SETTINGS_HYDRATED: 'odak:cloud-settings-hydrated',
  NOTES_SAVED: 'odak:local-notes-saved',
  NOTES_HYDRATED: 'odak:cloud-notes-hydrated',
  INTENTIONS_SAVED: 'odak:local-intentions-saved',
  GOALS_SAVED: 'odak:local-goals-saved',
  GOALS_HYDRATED: 'odak:cloud-goals-hydrated',
  EXAMS_SAVED: 'odak:local-exams-saved',
  EXAMS_HYDRATED: 'odak:cloud-exams-hydrated',
  LAYOUT_SAVED: 'odak:local-layout-saved',
  LAYOUT_HYDRATED: 'odak:cloud-layout-hydrated',
  AMBIENT_SAVED: 'odak:local-ambient-saved',
  AMBIENT_HYDRATED: 'odak:cloud-ambient-hydrated',
  SUBJECTS_SAVED: 'odak:local-subjects-saved',
  SUBJECTS_HYDRATED: 'odak:cloud-subjects-hydrated',
  DAILY_LOG_HYDRATED: 'odak:cloud-daily-log-hydrated',
  CALENDAR_HYDRATED: 'odak:cloud-calendar-hydrated',
  TOPICS_SAVED: 'odak:local-topics-saved',
  TOPICS_HYDRATED: 'odak:cloud-topics-hydrated',
  QUESTIONS_SAVED: 'odak:local-questions-saved',
  QUESTIONS_HYDRATED: 'odak:cloud-questions-hydrated',
  WRONG_QUESTIONS_SAVED: 'odak:local-wrong-questions-saved',
  WRONG_QUESTIONS_HYDRATED: 'odak:cloud-wrong-questions-hydrated',
  FOCUS_STATE_HYDRATED: 'odak:cloud-focus-state-hydrated',
} as const;

let hydratingDepth = 0;

export function isCloudHydrating(): boolean {
  return hydratingDepth > 0;
}

export function runWithCloudHydration(fn: () => void): void {
  hydratingDepth += 1;
  try {
    fn();
  } finally {
    hydratingDepth = Math.max(0, hydratingDepth - 1);
  }
}

export function emitSyncEvent(name: string): void {
  if (typeof window === 'undefined') return;
  window.dispatchEvent(new CustomEvent(name));
}
