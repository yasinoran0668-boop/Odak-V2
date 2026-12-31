import { User, onAuthStateChanged, signInWithPopup, signOut } from 'firebase/auth';
import {
  Unsubscribe,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import { OperationType, auth, db, googleProvider, handleFirestoreError } from './firebase';
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating, runWithCloudHydration } from './syncEvents';
import { AppConfig, CalendarEvent, DailyLogMap } from './types';
import {
  DEFAULT_CONFIG,
  getOrCreateDeviceId,
  loadConfig,
  loadFocusSyncMeta,
  loadState,
  saveConfig,
  saveFocusSyncMeta,
  saveState,
} from './storage';
import {
  ArchiveRetention,
  NotyNote,
  loadNotyNotes,
  loadNotyRetention,
  saveNotyNotes,
  saveNotyRetention,
} from './NoteStore';
import {
  DailyIntention,
  INTENTIONS_EVENT,
  PriorityItem,
  loadTodayIntention,
  saveIntention,
  todayKey,
} from './intentionsStore';
import { GoalCountdown, loadGoals, saveGoals } from './goalsStore';
import {
  DEFAULT_SUBJECTS,
  MockExamEntry,
  SubjectDailyLog,
  loadExams,
  loadSubjectLog,
  loadSubjects,
  saveExams,
  saveSubjectLog,
  saveSubjects,
} from './studyStore';
import {
  DashboardWidgetConfig,
  loadDashboardLayout,
  saveDashboardLayout,
} from './dashboardLayout';
import { AmbientPrefs, loadAmbientPrefs, sanitizeMixLevels, sanitizeMixPresets, sanitizeYoutubeItems, saveAmbientPrefs } from './ambientAudio';
import { TopicItem, loadTopics, saveTopics } from './topicsStore';
import { QuestionDailyLog, loadQuestionLog, saveQuestionLog } from './questionsStore';
import { WrongQuestionEntry, loadWrongQuestions, saveWrongQuestions } from './wrongQuestionsStore';
import * as CalEvents from './CalendarEvents.js';
import * as DailyLog from './DailyLog.js';

export type CloudSyncState = 'signed_out' | 'connecting' | 'synced' | 'syncing' | 'offline' | 'error';

export interface CloudSyncSnapshot {
  authReady: boolean;
  user: User | null;
  status: CloudSyncState;
  lastSyncedAt: number | null;
  errorMessage: string | null;
  pendingWrites: number;
}

const VALID_RETENTIONS: ArchiveRetention[] = ['never', '30m', '1d', '7d', '30d'];
const DATE_KEY_RE = /^\d{4}-\d{2}-\d{2}$/;

function toSafeDocId(raw: string): string {
  const cleaned = String(raw || '')
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, '_')
    .slice(0, 120);
  return cleaned || `id_${Date.now().toString(36)}`;
}

function isOfflineOrNetworkError(err: unknown): boolean {
  const msg = err instanceof Error ? err.message.toLowerCase() : String(err).toLowerCase();
  const code = (err as { code?: string })?.code || '';
  if (msg.includes('index')) return false;
  return (
    code === 'unavailable' ||
    code === 'failed-precondition' ||
    msg.includes('offline') ||
    msg.includes('network') ||
    msg.includes('unavailable')
  );
}

export interface FocusStateSnapshot {
  active: 'idle' | 'work' | 'break';
  workMs: number;
  breakMs: number;
  lastTs: number;
  pomoPhaseMs: number;
  pomoCompleted: number;
  pomoBreakIsLong: boolean;
  pomoResumePhase: 'work' | 'break';
  controllerId: string;
  clientUpdatedAt: number;
}

function sanitizeFocusStateForCloud(st: FocusStateSnapshot) {
  const active: 'idle' | 'work' | 'break' =
    st.active === 'work' ? 'work' : st.active === 'break' ? 'break' : 'idle';
  const pomoResumePhase: 'work' | 'break' = st.pomoResumePhase === 'break' ? 'break' : 'work';
  return {
    active,
    workMs: Math.min(864000000, Math.max(0, Math.round(Number(st.workMs) || 0))),
    breakMs: Math.min(864000000, Math.max(0, Math.round(Number(st.breakMs) || 0))),
    lastTs: active === 'idle' ? 0 : Math.min(9999999999999, Math.max(0, Math.round(Number(st.lastTs) || 0))),
    pomoPhaseMs: Math.min(86400000, Math.max(0, Math.round(Number(st.pomoPhaseMs) || 0))),
    pomoCompleted: Math.min(5000, Math.max(0, Math.floor(Number(st.pomoCompleted) || 0))),
    pomoBreakIsLong: Boolean(st.pomoBreakIsLong),
    pomoResumePhase,
    controllerId: toSafeDocId(st.controllerId || getOrCreateDeviceId()),
    clientUpdatedAt: Math.min(9999999999999, Math.max(0, Math.round(Number(st.clientUpdatedAt) || Date.now()))),
  };
}

function roundSubjectsMap(subjects: Record<string, number>): Record<string, number> {
  const cleanSubj: Record<string, number> = {};
  Object.entries(subjects)
    .slice(0, 40)
    .forEach(([k, v]) => {
      const cleanKey = k.trim().slice(0, 32);
      if (cleanKey && Number(v) > 0) cleanSubj[cleanKey] = Math.round(Number(v) * 10) / 10;
    });
  return cleanSubj;
}

function dailyLogSignature(
  entry: { workSeconds: number; breakSeconds: number; sessions: number },
  subjects: Record<string, number>
): string {
  const cleanSubj = roundSubjectsMap(subjects);
  const sortedEntries = Object.entries(cleanSubj).sort(([a], [b]) => a.localeCompare(b));
  return JSON.stringify([
    Math.round(Math.max(0, entry.workSeconds) * 10) / 10,
    Math.round(Math.max(0, entry.breakSeconds) * 10) / 10,
    Math.max(0, Math.floor(entry.sessions)),
    sortedEntries,
  ]);
}

function sanitizeConfigForCloud(cfg: AppConfig): Record<string, string | number | boolean> {
  return {
    targetTimestamp: String(cfg.targetTimestamp || DEFAULT_CONFIG.targetTimestamp).slice(0, 16),
    startTimestamp: String(cfg.startTimestamp || DEFAULT_CONFIG.startTimestamp).slice(0, 16),
    customTitle: String(cfg.customTitle || DEFAULT_CONFIG.customTitle).slice(0, 60),
    themeMode: cfg.themeMode,
    showMilliseconds: Boolean(cfg.showMilliseconds),
    translucency: Number(cfg.translucency) || 0.88,
    hourFormat24: Boolean(cfg.hourFormat24),
    accentColor: String(cfg.accentColor || '#00E599').slice(0, 20),
    showProgress: Boolean(cfg.showProgress),
    showQuoteBar: Boolean(cfg.showQuoteBar),
    quoteIntervalMinutes: Math.max(1, Number(cfg.quoteIntervalMinutes) || 180),
    quoteArchetype: cfg.quoteArchetype,
    quotePersonalFocus: String(cfg.quotePersonalFocus || '').slice(0, 120),
    menuPosition: cfg.menuPosition,
    digitStyle: cfg.digitStyle,
    calendarShowOfficial: Boolean(cfg.calendarShowOfficial),
    calendarShowSpecial: Boolean(cfg.calendarShowSpecial),
    language: cfg.language,
    pomodoroEnabled: Boolean(cfg.pomodoroEnabled),
    pomodoroWorkMin: Math.max(1, Number(cfg.pomodoroWorkMin) || 25),
    pomodoroBreakMin: Math.max(1, Number(cfg.pomodoroBreakMin) || 5),
    pomodoroLongBreakMin: Math.max(1, Number(cfg.pomodoroLongBreakMin) || 15),
    pomodoroSessionsPerSet: Math.max(2, Number(cfg.pomodoroSessionsPerSet) || 4),
    pomodoroNotify: Boolean(cfg.pomodoroNotify),
    dailyGoalHours: Math.max(1, Number(cfg.dailyGoalHours) || 6),
    weeklyGoalHours: Math.max(1, Number(cfg.weeklyGoalHours) || 40),
    atmosphericTint: cfg.atmosphericTint !== false,
    pomoChimeEnabled: cfg.pomoChimeEnabled !== false,
    chimeStyle: cfg.chimeStyle || 'gentle',
    dailyQuestionGoal: Math.max(10, Math.min(2000, Number(cfg.dailyQuestionGoal) || 120)),
    examTargetNet: Math.max(0, Math.min(1000, Number(cfg.examTargetNet) || 80)),
    wakeLockAutoFocus: Boolean(cfg.wakeLockAutoFocus),
    prayerNotifyEnabled: Boolean(cfg.prayerNotifyEnabled),
    activeSubject: String(cfg.activeSubject || 'Matematik').slice(0, 32),
  };
}

function serializeAmbientForCloud(amb: AmbientPrefs) {
  return {
    sound: amb.sound,
    volume: amb.volume,
    syncWithFocus: Boolean(amb.syncWithFocus),
    activeSource: amb.activeSource,
    youtubeItems: amb.youtubeItems,
    activeYoutubeId: amb.activeYoutubeId,
    mixLevels: sanitizeMixLevels(amb.mixLevels),
    mixPresets: sanitizeMixPresets(amb.mixPresets),
  };
}

function sanitizeNoteForCloud(n: NotyNote, sortOrder: number, uid: string) {
  const noteId = toSafeDocId(n.id);
  return {
    ownerId: uid,
    noteId,
    title: String(n.title || '').slice(0, 100),
    body: String(n.body || '').slice(0, 49500),
    color: Math.max(0, Math.min(20, Math.floor(Number(n.color) || 0))),
    pinned: Boolean(n.pinned),
    archived: Boolean(n.archived),
    archivedAt: n.archivedAt ? String(n.archivedAt).slice(0, 40) : null,
    ruled: Boolean(n.ruled),
    sortOrder: Math.max(0, Math.min(100000, Math.floor(sortOrder))),
  };
}

function sanitizePriorities(items: PriorityItem[]): PriorityItem[] {
  return items
    .filter((p) => p && typeof p.text === 'string' && p.text.trim().length > 0)
    .slice(0, 100)
    .map((p, idx) => ({
      id: toSafeDocId(p.id || `p_${idx}`),
      text: String(p.text).trim().slice(0, 160),
      done: p.done === true,
      pinned: p.pinned === true,
    }));
}

function noteSignature(n: NotyNote, sortOrder: number): string {
  return JSON.stringify([n.title, n.body, n.color, n.pinned, n.archived, n.archivedAt, n.ruled, sortOrder]);
}

class CloudSyncManager {
  private authReady = false;
  private user: User | null = null;
  private status: CloudSyncState = 'signed_out';
  private lastSyncedAt: number | null = null;
  private errorMessage: string | null = null;
  private pendingWrites = 0;

  private listeners = new Set<() => void>();
  private unsubs: Unsubscribe[] = [];
  private timers = new Map<string, number>();

  // Tracked cloud state for minimal diff writes
  private knownNoteIds = new Set<string>();
  private syncedNoteSigs = new Map<string, string>();
  private knownDailyLogKeys = new Set<string>();
  private syncedDailyLogSigs = new Map<string, string>();
  private knownIntentionKeys = new Set<string>();
  private knownGoalIds = new Set<string>();
  private syncedGoalSigs = new Map<string, string>();
  private knownExamIds = new Set<string>();
  private syncedExamSigs = new Map<string, string>();
  private knownEventIds = new Set<string>();
  private syncedEventSigs = new Map<string, string>();
  private knownTopicIds = new Set<string>();
  private syncedTopicSigs = new Map<string, string>();
  private knownQuestionKeys = new Set<string>();
  private syncedQuestionSigs = new Map<string, string>();
  private knownWrongIds = new Set<string>();
  private syncedWrongSigs = new Map<string, string>();
  private hasCloudSettingsDoc = false;
  private hasCloudFocusStateDoc = false;
  private syncedSettingsSig = '';
  private syncedIntentionSig = '';
  private syncedFocusStateSig = '';
  private settingsReady = false;
  private focusStateReady = false;
  private initialMergeDone = false;
  private isPushingDailyLogs = false;
  private dailyLogsPushQueued = false;

  // Latest in-memory daily/subject/calendar/focus refs pushed from App.tsx
  private pendingDailyLogMap: DailyLogMap | null = null;
  private pendingSubjectLogMap: SubjectDailyLog | null = null;
  private pendingCalendarEvents: CalendarEvent[] | null = null;
  private pendingFocusState: FocusStateSnapshot | null = null;

  private initialized = false;

  init() {
    if (this.initialized || typeof window === 'undefined') return;
    this.initialized = true;

    window.addEventListener('online', () => {
      if (this.user && this.status === 'offline') {
        this.setStatus('syncing');
        void this.flushAllPending();
      }
    });

    window.addEventListener('offline', () => {
      if (this.user) {
        this.setStatus('offline');
      }
    });

    const flushOnBackground = () => {
      if (this.user) {
        void this.flushAllPending();
      }
    };
    window.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') flushOnBackground();
    });
    window.addEventListener('pagehide', flushOnBackground);

    // Local store mutation listeners -> debounce push to Firestore
    const onSettingsChanged = () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('settings', 1200, () => this.pushSettings());
    };
    window.addEventListener(SYNC_EVENTS.CONFIG_SAVED, onSettingsChanged);
    window.addEventListener(SYNC_EVENTS.SUBJECTS_SAVED, onSettingsChanged);
    window.addEventListener(SYNC_EVENTS.LAYOUT_SAVED, onSettingsChanged);
    window.addEventListener(SYNC_EVENTS.AMBIENT_SAVED, onSettingsChanged);

    window.addEventListener(SYNC_EVENTS.NOTES_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('notes', 1200, () => this.pushNotes());
    });

    window.addEventListener(SYNC_EVENTS.INTENTIONS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('intentions', 800, () => this.pushTodayIntention());
    });

    window.addEventListener(SYNC_EVENTS.GOALS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('goals', 500, () => this.pushGoals());
    });

    window.addEventListener(SYNC_EVENTS.EXAMS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('exams', 500, () => this.pushExams());
    });

    window.addEventListener(SYNC_EVENTS.TOPICS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('topics', 600, () => this.pushTopics());
    });

    window.addEventListener(SYNC_EVENTS.QUESTIONS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('questions', 800, () => this.pushQuestionLogs());
    });

    window.addEventListener(SYNC_EVENTS.WRONG_QUESTIONS_SAVED, () => {
      if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
      this.scheduleTask('wrongQuestions', 700, () => this.pushWrongQuestions());
    });

    onAuthStateChanged(auth, (user) => {
      this.authReady = true;
      void this.handleAuthChange(user);
    });
  }

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  getSnapshot(): CloudSyncSnapshot {
    return {
      authReady: this.authReady,
      user: this.user,
      status: this.status,
      lastSyncedAt: this.lastSyncedAt,
      errorMessage: this.errorMessage,
      pendingWrites: this.pendingWrites,
    };
  }

  private notify() {
    this.listeners.forEach((fn) => fn());
  }

  private setStatus(status: CloudSyncState, errorMessage: string | null = null) {
    this.status = status;
    this.errorMessage = errorMessage;
    if (status === 'synced') {
      this.lastSyncedAt = Date.now();
    }
    this.notify();
  }

  async signInWithGoogle(): Promise<void> {
    this.errorMessage = null;
    this.notify();
    await signInWithPopup(auth, googleProvider);
  }

  async signOutUser(): Promise<void> {
    await this.flushAllPending();
    this.teardownSession();
    await signOut(auth);
  }

  notifyDailyLogsChanged(dailyLog: DailyLogMap, subjectLog: SubjectDailyLog, immediate = false) {
    this.pendingDailyLogMap = dailyLog;
    this.pendingSubjectLogMap = subjectLog;
    if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
    if (immediate) {
      this.clearTask('dailyLogs');
      void this.pushDailyLogs();
    } else {
      this.scheduleTask('dailyLogs', 12000, () => this.pushDailyLogs());
    }
  }

  notifyFocusStateChanged(snapshot: FocusStateSnapshot) {
    const clean = sanitizeFocusStateForCloud(snapshot);
    this.pendingFocusState = clean;
    saveFocusSyncMeta({ controllerId: clean.controllerId, clientUpdatedAt: clean.clientUpdatedAt });
    if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
    this.clearTask('focusState');
    void this.pushFocusState(clean);
  }

  notifyCalendarEventsChanged(events: CalendarEvent[]) {
    this.pendingCalendarEvents = events;
    if (isCloudHydrating() || !this.user || !this.initialMergeDone) return;
    this.scheduleTask('calendar', 500, () => this.pushCalendarEvents());
  }

  async syncNow(): Promise<void> {
    if (!this.user) return;
    await this.flushAllPending();
  }

  private scheduleTask(key: string, delayMs: number, fn: () => Promise<void>) {
    this.clearTask(key);
    this.pendingWrites += 1;
    this.notify();
    const id = window.setTimeout(() => {
      this.timers.delete(key);
      this.pendingWrites = Math.max(0, this.pendingWrites - 1);
      void fn();
    }, delayMs);
    this.timers.set(key, id);
  }

  private clearTask(key: string) {
    const existing = this.timers.get(key);
    if (existing !== undefined) {
      window.clearTimeout(existing);
      this.timers.delete(key);
      this.pendingWrites = Math.max(0, this.pendingWrites - 1);
    }
  }

  private async flushAllPending() {
    if (!this.user || !this.initialMergeDone) return;
    const keys = Array.from(this.timers.keys());
    keys.forEach((k) => this.clearTask(k));
    await Promise.allSettled([
      this.pushSettings(),
      this.pushNotes(),
      this.pushTodayIntention(),
      this.pushDailyLogs(),
      this.pendingFocusState ? this.pushFocusState(this.pendingFocusState) : Promise.resolve(),
      this.pushGoals(),
      this.pushExams(),
      this.pushCalendarEvents(),
      this.pushTopics(),
      this.pushQuestionLogs(),
      this.pushWrongQuestions(),
    ]);
  }

  private teardownSession() {
    this.unsubs.forEach((u) => u());
    this.unsubs = [];
    this.timers.forEach((id) => window.clearTimeout(id));
    this.timers.clear();
    this.pendingWrites = 0;
    this.knownNoteIds.clear();
    this.syncedNoteSigs.clear();
    this.knownDailyLogKeys.clear();
    this.syncedDailyLogSigs.clear();
    this.knownIntentionKeys.clear();
    this.knownGoalIds.clear();
    this.syncedGoalSigs.clear();
    this.knownExamIds.clear();
    this.syncedExamSigs.clear();
    this.knownEventIds.clear();
    this.syncedEventSigs.clear();
    this.knownTopicIds.clear();
    this.syncedTopicSigs.clear();
    this.knownQuestionKeys.clear();
    this.syncedQuestionSigs.clear();
    this.knownWrongIds.clear();
    this.syncedWrongSigs.clear();
    this.hasCloudSettingsDoc = false;
    this.hasCloudFocusStateDoc = false;
    this.syncedSettingsSig = '';
    this.syncedIntentionSig = '';
    this.syncedFocusStateSig = '';
    this.settingsReady = false;
    this.focusStateReady = false;
    this.initialMergeDone = false;
    this.isPushingDailyLogs = false;
    this.dailyLogsPushQueued = false;
  }

  private async handleAuthChange(user: User | null) {
    this.teardownSession();
    this.user = user;
    if (!user) {
      this.setStatus('signed_out');
      return;
    }

    this.setStatus(navigator.onLine ? 'connecting' : 'offline');

    try {
      await this.ensureUserRootDoc(user);
      await this.performInitialMerge(user.uid);
      this.initialMergeDone = true;
      this.attachLiveListeners(user.uid);
      this.setStatus(navigator.onLine ? 'synced' : 'offline');
    } catch (err) {
      if (isOfflineOrNetworkError(err)) {
        this.initialMergeDone = true;
        this.attachLiveListeners(user.uid);
        this.setStatus('offline');
      } else {
        const msg = err instanceof Error ? err.message : String(err);
        this.setStatus('error', msg);
      }
    }
  }

  private async ensureUserRootDoc(user: User) {
    const path = `users/${user.uid}`;
    const ref = doc(db, 'users', user.uid);
    try {
      const snap = await getDoc(ref);
      const email = String(user.email || '').slice(0, 200);
      const displayName = String(user.displayName || '').slice(0, 100);
      if (!snap.exists()) {
        await setDoc(ref, {
          ownerId: user.uid,
          email,
          displayName,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      } else {
        const d = snap.data();
        if (d.email !== email || d.displayName !== displayName) {
          await updateDoc(ref, {
            email,
            displayName,
            updatedAt: serverTimestamp(),
          });
        }
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async performInitialMerge(uid: string) {
    // 1. Settings
    await this.mergeInitialSettings(uid);
    // 2. Daily logs + Subject logs
    await this.mergeInitialDailyLogs(uid);
    // 2b. Live Focus/Odak timer state
    await this.mergeInitialFocusState(uid);
    // 3. Today's Intention
    await this.mergeInitialIntention(uid);
    // 4. Notes
    await this.mergeInitialNotes(uid);
    // 5. Goals
    await this.mergeInitialGoals(uid);
    // 6. Exams
    await this.mergeInitialExams(uid);
    // 7. Calendar events
    await this.mergeInitialCalendarEvents(uid);
    // 8. Topics, Question logs, Wrong questions
    await this.mergeInitialTopics(uid);
    await this.mergeInitialQuestionLogs(uid);
    await this.mergeInitialWrongQuestions(uid);
  }

  private async mergeInitialSettings(uid: string) {
    const path = `users/${uid}/settings/main`;
    const ref = doc(db, 'users', uid, 'settings', 'main');
    try {
      const snap = await getDoc(ref);
      const localCfg = loadConfig();
      const localSubjects = loadSubjects();
      const localLayout = loadDashboardLayout();
      const localAmbient = loadAmbientPrefs();
      const localRetention = loadNotyRetention();

      if (snap.exists()) {
        this.hasCloudSettingsDoc = true;
        const data = snap.data();
        const cloudCfg = (data.config && typeof data.config === 'object' ? data.config : {}) as Partial<AppConfig>;
        const cloudSubjects = Array.isArray(data.subjects) ? (data.subjects as string[]) : DEFAULT_SUBJECTS;
        const mergedSubjects = Array.from(
          new Set([...cloudSubjects, ...localSubjects].map((s) => String(s).trim().slice(0, 32)).filter(Boolean))
        ).slice(0, 40);

        const nextCfg: AppConfig = {
          ...localCfg,
          ...cloudCfg,
          activeTab: localCfg.activeTab,
          bookUrl: localCfg.bookUrl,
          bookHtmlName: localCfg.bookHtmlName,
        };

        const cloudLayout = Array.isArray(data.dashboardLayout) ? (data.dashboardLayout as DashboardWidgetConfig[]) : localLayout;
        const cloudAmbientRaw =
          data.ambientPrefs && typeof data.ambientPrefs === 'object' ? (data.ambientPrefs as Partial<AmbientPrefs>) : {};
        const mergedYt = sanitizeYoutubeItems([
          ...(Array.isArray(cloudAmbientRaw.youtubeItems) ? cloudAmbientRaw.youtubeItems : []),
          ...localAmbient.youtubeItems,
        ]);
        const cloudAmbient: AmbientPrefs = {
          ...localAmbient,
          ...cloudAmbientRaw,
          youtubeItems: mergedYt,
          mixLevels: sanitizeMixLevels(cloudAmbientRaw.mixLevels ?? localAmbient.mixLevels),
          mixPresets: sanitizeMixPresets(cloudAmbientRaw.mixPresets ?? localAmbient.mixPresets),
        };
        const cloudRet = VALID_RETENTIONS.includes(data.notyRetention)
          ? (data.notyRetention as ArchiveRetention)
          : localRetention;

        runWithCloudHydration(() => {
          saveConfig(nextCfg);
          saveSubjects(mergedSubjects);
          saveDashboardLayout(cloudLayout);
          saveAmbientPrefs(cloudAmbient);
          saveNotyRetention(cloudRet);
        });

        emitSyncEvent(SYNC_EVENTS.SETTINGS_HYDRATED);
        emitSyncEvent(SYNC_EVENTS.SUBJECTS_HYDRATED);
        emitSyncEvent(SYNC_EVENTS.LAYOUT_HYDRATED);
        emitSyncEvent(SYNC_EVENTS.AMBIENT_HYDRATED);

        if (mergedSubjects.length > cloudSubjects.length) {
          await updateDoc(ref, {
            subjects: mergedSubjects,
            updatedAt: serverTimestamp(),
          });
        }
        this.syncedSettingsSig = JSON.stringify({
          config: sanitizeConfigForCloud(nextCfg),
          subjects: mergedSubjects,
          dashboardLayout: cloudLayout.slice(0, 30),
          ambientPrefs: serializeAmbientForCloud(cloudAmbient),
          notyRetention: cloudRet,
        });
      } else {
        const initBody = {
          config: sanitizeConfigForCloud(localCfg),
          subjects: localSubjects.slice(0, 40),
          dashboardLayout: localLayout.slice(0, 30),
          ambientPrefs: serializeAmbientForCloud(localAmbient),
          notyRetention: localRetention,
        };
        await setDoc(ref, {
          ownerId: uid,
          ...initBody,
          updatedAt: serverTimestamp(),
        });
        this.hasCloudSettingsDoc = true;
        this.syncedSettingsSig = JSON.stringify(initBody);
      }
      this.settingsReady = true;
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.GET, path);
      }
    }
  }

  private async mergeInitialDailyLogs(uid: string) {
    const colPath = `users/${uid}/dailyLogs`;
    try {
      const q = query(
        collection(db, colPath),
        where('ownerId', '==', uid),
        limit(450)
      );
      const snap = await getDocs(q);
      const localState = loadState();
      const localDaily: DailyLogMap = DailyLog.parse(localState.dailyLogsJson);
      const localSubj: SubjectDailyLog = loadSubjectLog();

      const mergedDaily: DailyLogMap = { ...localDaily };
      const mergedSubj: SubjectDailyLog = { ...localSubj };
      const cloudDocs = new Map<string, { workSeconds: number; breakSeconds: number; sessions: number; subjects: Record<string, number> }>();

      snap.forEach((d) => {
        const data = d.data();
        const key = String(data.date || d.id);
        if (!DATE_KEY_RE.test(key)) return;
        this.knownDailyLogKeys.add(key);
        const entry = {
          workSeconds: Math.max(0, Number(data.workSeconds) || 0),
          breakSeconds: Math.max(0, Number(data.breakSeconds) || 0),
          sessions: Math.max(0, Math.floor(Number(data.sessions) || 0)),
          subjects: (data.subjects && typeof data.subjects === 'object' ? data.subjects : {}) as Record<string, number>,
        };
        cloudDocs.set(key, entry);

        const loc = localDaily[key] || { workSeconds: 0, breakSeconds: 0, sessions: 0 };
        mergedDaily[key] = {
          workSeconds: Math.max(loc.workSeconds, entry.workSeconds),
          breakSeconds: Math.max(loc.breakSeconds, entry.breakSeconds),
          sessions: Math.max(loc.sessions, entry.sessions),
        };

        const locSub = localSubj[key] || {};
        const nextSub: Record<string, number> = { ...locSub };
        for (const [subj, sec] of Object.entries(entry.subjects)) {
          nextSub[subj] = Math.max(Number(nextSub[subj]) || 0, Number(sec) || 0);
        }
        if (Object.keys(nextSub).length > 0) {
          mergedSubj[key] = nextSub;
        }
      });

      runWithCloudHydration(() => {
        const st = loadState();
        saveState({ ...st, dailyLogsJson: DailyLog.serialize(mergedDaily) });
        saveSubjectLog(mergedSubj);
      });
      this.pendingDailyLogMap = mergedDaily;
      this.pendingSubjectLogMap = mergedSubj;
      emitSyncEvent(SYNC_EVENTS.DAILY_LOG_HYDRATED);

      // Push any local days that are ahead of cloud
      const allKeys = new Set([...Object.keys(mergedDaily), ...Object.keys(mergedSubj)]);
      for (const key of allKeys) {
        if (!DATE_KEY_RE.test(key)) continue;
        const m = mergedDaily[key] || { workSeconds: 0, breakSeconds: 0, sessions: 0 };
        const s = mergedSubj[key] || {};
        const c = cloudDocs.get(key);
        const sig = dailyLogSignature(m, s);
        this.syncedDailyLogSigs.set(key, sig);

        const needsPush =
          !c ||
          m.workSeconds > c.workSeconds + 0.5 ||
          m.breakSeconds > c.breakSeconds + 0.5 ||
          m.sessions > c.sessions ||
          Object.keys(s).some((k) => (s[k] || 0) > (c.subjects[k] || 0) + 0.5);

        if (needsPush && (m.workSeconds > 0 || m.breakSeconds > 0 || m.sessions > 0 || Object.keys(s).length > 0)) {
          await this.upsertDailyLogDoc(uid, key, m, s);
        }
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.LIST, colPath);
      }
    }
  }

  private async mergeInitialFocusState(uid: string) {
    const path = `users/${uid}/focusState/main`;
    const ref = doc(db, 'users', uid, 'focusState', 'main');
    try {
      const snap = await getDoc(ref);
      const localSt = loadState();
      const localMeta = loadFocusSyncMeta();
      const localHasProgress =
        localSt.wbWorkMs > 0 || localSt.wbBreakMs > 0 || localSt.wbActive !== 'idle' || localSt.pomoPhaseMs > 0;
      const localPayload = sanitizeFocusStateForCloud({
        active: localSt.wbActive,
        workMs: localSt.wbWorkMs,
        breakMs: localSt.wbBreakMs,
        lastTs: localSt.wbLastTimestamp,
        pomoPhaseMs: localSt.pomoPhaseMs,
        pomoCompleted: localSt.pomoCompleted,
        pomoBreakIsLong: localSt.pomoBreakIsLong,
        pomoResumePhase: localSt.pomoResumePhase,
        controllerId: localMeta.controllerId || getOrCreateDeviceId(),
        clientUpdatedAt: localMeta.clientUpdatedAt || 0,
      });

      if (snap.exists()) {
        this.hasCloudFocusStateDoc = true;
        const data = snap.data();
        const cloudPayload = sanitizeFocusStateForCloud({
          active: data.active,
          workMs: data.workMs,
          breakMs: data.breakMs,
          lastTs: data.lastTs,
          pomoPhaseMs: data.pomoPhaseMs,
          pomoCompleted: data.pomoCompleted,
          pomoBreakIsLong: data.pomoBreakIsLong,
          pomoResumePhase: data.pomoResumePhase,
          controllerId: data.controllerId,
          clientUpdatedAt: data.clientUpdatedAt,
        });
        this.syncedFocusStateSig = JSON.stringify(cloudPayload);

        const cloudIsNewer =
          cloudPayload.clientUpdatedAt > localMeta.clientUpdatedAt ||
          (!localHasProgress &&
            (cloudPayload.workMs > 0 || cloudPayload.breakMs > 0 || cloudPayload.active !== 'idle' || cloudPayload.pomoPhaseMs > 0));

        if (cloudIsNewer) {
          this.pendingFocusState = cloudPayload;
          runWithCloudHydration(() => {
            const st = loadState();
            saveState({
              ...st,
              wbActive: cloudPayload.active,
              wbWorkMs: cloudPayload.workMs,
              wbBreakMs: cloudPayload.breakMs,
              wbLastTimestamp: cloudPayload.lastTs,
              pomoPhaseMs: cloudPayload.pomoPhaseMs,
              pomoCompleted: cloudPayload.pomoCompleted,
              pomoBreakIsLong: cloudPayload.pomoBreakIsLong,
              pomoResumePhase: cloudPayload.pomoResumePhase,
            });
            saveFocusSyncMeta({
              controllerId: cloudPayload.controllerId,
              clientUpdatedAt: cloudPayload.clientUpdatedAt,
            });
          });
          emitSyncEvent(SYNC_EVENTS.FOCUS_STATE_HYDRATED);
        } else if (localMeta.clientUpdatedAt > cloudPayload.clientUpdatedAt && localHasProgress) {
          this.focusStateReady = true;
          await this.pushFocusState(localPayload);
        }
      } else if (localHasProgress) {
        this.focusStateReady = true;
        const initPayload = sanitizeFocusStateForCloud({
          ...localPayload,
          controllerId: getOrCreateDeviceId(),
          clientUpdatedAt: localMeta.clientUpdatedAt || Date.now(),
        });
        await this.pushFocusState(initPayload);
      }
      this.focusStateReady = true;
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.GET, path);
      }
      this.focusStateReady = true;
    }
  }

  private async pushFocusState(snapshot: FocusStateSnapshot) {
    const uid = this.user?.uid;
    if (!uid || !this.focusStateReady) return;
    const clean = sanitizeFocusStateForCloud(snapshot);
    const sig = JSON.stringify(clean);
    if (this.hasCloudFocusStateDoc && sig === this.syncedFocusStateSig) return;

    const path = `users/${uid}/focusState/main`;
    const ref = doc(db, 'users', uid, 'focusState', 'main');
    const payload = {
      ...clean,
      updatedAt: serverTimestamp(),
    };
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    try {
      if (this.hasCloudFocusStateDoc) {
        await updateDoc(ref, payload);
      } else {
        const existingSnap = await getDoc(ref);
        if (existingSnap.exists()) {
          this.hasCloudFocusStateDoc = true;
          await updateDoc(ref, payload);
        } else {
          await setDoc(ref, { ownerId: uid, ...payload });
          this.hasCloudFocusStateDoc = true;
        }
      }
      this.syncedFocusStateSig = sig;
      this.setStatus(navigator.onLine ? 'synced' : 'offline');
    } catch (err) {
      if (isOfflineOrNetworkError(err)) {
        this.setStatus('offline');
      } else {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async upsertDailyLogDoc(
    uid: string,
    dateKey: string,
    entry: { workSeconds: number; breakSeconds: number; sessions: number },
    subjects: Record<string, number>
  ) {
    const path = `users/${uid}/dailyLogs/${dateKey}`;
    const ref = doc(db, 'users', uid, 'dailyLogs', dateKey);
    const cleanSubj = roundSubjectsMap(subjects);
    const payload = {
      workSeconds: Math.min(864000, Math.max(0, Math.round(entry.workSeconds * 10) / 10)),
      breakSeconds: Math.min(864000, Math.max(0, Math.round(entry.breakSeconds * 10) / 10)),
      sessions: Math.min(5000, Math.max(0, Math.floor(entry.sessions))),
      subjects: cleanSubj,
      updatedAt: serverTimestamp(),
    };
    try {
      if (this.knownDailyLogKeys.has(dateKey)) {
        await updateDoc(ref, payload);
      } else {
        const existingSnap = await getDoc(ref);
        if (existingSnap.exists()) {
          this.knownDailyLogKeys.add(dateKey);
          await updateDoc(ref, payload);
        } else {
          await setDoc(ref, {
            ownerId: uid,
            date: dateKey,
            ...payload,
          });
          this.knownDailyLogKeys.add(dateKey);
        }
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async mergeInitialIntention(uid: string) {
    const dk = todayKey();
    const path = `users/${uid}/intentions/${dk}`;
    const ref = doc(db, 'users', uid, 'intentions', dk);
    try {
      const snap = await getDoc(ref);
      const local = loadTodayIntention();
      if (snap.exists()) {
        this.knownIntentionKeys.add(dk);
        const data = snap.data();
        const cloudItems: PriorityItem[] = Array.isArray(data.priorities) ? sanitizePriorities(data.priorities) : [];
        const cloudIds = new Set(cloudItems.map((i) => i.id));
        const localOnly = local.priorities.filter((i) => !cloudIds.has(toSafeDocId(i.id)));
        const mergedItems = sanitizePriorities([...cloudItems, ...localOnly]);
        const merged: DailyIntention = {
          date: dk,
          focus: String(data.focus || local.focus || '').slice(0, 160),
          priorities: mergedItems,
        };
        runWithCloudHydration(() => saveIntention(merged));
        emitSyncEvent(INTENTIONS_EVENT);
        this.syncedIntentionSig = JSON.stringify({ focus: merged.focus, priorities: merged.priorities });
        if (localOnly.length > 0 || (!data.focus && local.focus)) {
          await updateDoc(ref, {
            focus: merged.focus,
            priorities: merged.priorities,
            updatedAt: serverTimestamp(),
          });
        }
      } else if (local.focus || local.priorities.length > 0) {
        const initFocus = local.focus.slice(0, 160);
        const initPriorities = sanitizePriorities(local.priorities);
        await setDoc(ref, {
          ownerId: uid,
          date: dk,
          focus: initFocus,
          priorities: initPriorities,
          updatedAt: serverTimestamp(),
        });
        this.knownIntentionKeys.add(dk);
        this.syncedIntentionSig = JSON.stringify({ focus: initFocus, priorities: initPriorities });
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.GET, path);
      }
    }
  }

  private async mergeInitialNotes(uid: string) {
    const colPath = `users/${uid}/notes`;
    try {
      const q = query(collection(db, colPath), where('ownerId', '==', uid), limit(200));
      const snap = await getDocs(q);
      const lang = loadConfig().language === 'en' ? 'en' : 'tr';
      const localNotes = loadNotyNotes(lang);

      const cloudNotes: Array<NotyNote & { sortOrder: number }> = [];
      snap.forEach((d) => {
        const data = d.data();
        const id = String(data.noteId || d.id);
        this.knownNoteIds.add(id);
        const note: NotyNote & { sortOrder: number } = {
          id,
          title: String(data.title || ''),
          body: String(data.body || ''),
          color: Number(data.color) || 0,
          pinned: data.pinned === true,
          archived: data.archived === true,
          archivedAt: typeof data.archivedAt === 'string' ? data.archivedAt : null,
          ruled: data.ruled === true,
          sortOrder: Number(data.sortOrder) || 0,
        };
        cloudNotes.push(note);
        this.syncedNoteSigs.set(id, noteSignature(note, note.sortOrder));
      });

      cloudNotes.sort((a, b) => a.sortOrder - b.sortOrder);
      const cloudIds = new Set(cloudNotes.map((n) => n.id));
      const isDefaultWelcomeOnly =
        localNotes.length === 1 &&
        (localNotes[0].title === "Noty'ye Hoş Geldin" || localNotes[0].title === 'Welcome to Noty');

      const mergedNotes: NotyNote[] = cloudNotes.map(({ sortOrder: _s, ...n }) => n);
      const toUpload: Array<{ note: NotyNote; order: number }> = [];

      localNotes.forEach((ln, idx) => {
        const safeId = toSafeDocId(ln.id);
        if (!cloudIds.has(safeId) && !(cloudNotes.length > 0 && isDefaultWelcomeOnly)) {
          const normalized = { ...ln, id: safeId };
          mergedNotes.push(normalized);
          toUpload.push({ note: normalized, order: mergedNotes.length - 1 || idx });
        }
      });

      if (mergedNotes.length > 0) {
        runWithCloudHydration(() => saveNotyNotes(mergedNotes));
        emitSyncEvent(SYNC_EVENTS.NOTES_HYDRATED);
      }

      for (const item of toUpload) {
        await this.upsertNoteDoc(uid, item.note, item.order);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.LIST, colPath);
      }
    }
  }

  private async upsertNoteDoc(uid: string, note: NotyNote, sortOrder: number) {
    const safeId = toSafeDocId(note.id);
    const path = `users/${uid}/notes/${safeId}`;
    const ref = doc(db, 'users', uid, 'notes', safeId);
    const clean = sanitizeNoteForCloud({ ...note, id: safeId }, sortOrder, uid);
    try {
      if (this.knownNoteIds.has(safeId)) {
        await updateDoc(ref, {
          title: clean.title,
          body: clean.body,
          color: clean.color,
          pinned: clean.pinned,
          archived: clean.archived,
          archivedAt: clean.archivedAt,
          ruled: clean.ruled,
          sortOrder: clean.sortOrder,
          updatedAt: serverTimestamp(),
        });
      } else {
        await setDoc(ref, {
          ...clean,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
        this.knownNoteIds.add(safeId);
      }
      this.syncedNoteSigs.set(safeId, noteSignature(note, sortOrder));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async mergeInitialGoals(uid: string) {
    const colPath = `users/${uid}/goals`;
    try {
      const q = query(collection(db, colPath), where('ownerId', '==', uid), limit(50));
      const snap = await getDocs(q);
      const localGoals = loadGoals();
      const cloudGoals: GoalCountdown[] = [];
      snap.forEach((d) => {
        const data = d.data();
        const g: GoalCountdown = {
          id: d.id,
          title: String(data.title || '').slice(0, 48),
          targetDate: String(data.targetDate || '').slice(0, 10),
          color: String(data.color || '#00E599').slice(0, 20),
        };
        cloudGoals.push(g);
        this.knownGoalIds.add(g.id);
        this.syncedGoalSigs.set(g.id, JSON.stringify(g));
      });
      const cloudIds = new Set(cloudGoals.map((g) => g.id));
      const merged = [...cloudGoals];
      const toUpload: GoalCountdown[] = [];
      localGoals.forEach((lg) => {
        const safeId = toSafeDocId(lg.id);
        if (!cloudIds.has(safeId)) {
          const item = { ...lg, id: safeId };
          merged.push(item);
          toUpload.push(item);
        }
      });
      runWithCloudHydration(() => saveGoals(merged));
      emitSyncEvent(SYNC_EVENTS.GOALS_HYDRATED);
      for (const g of toUpload) {
        await this.upsertGoalDoc(uid, g);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.LIST, colPath);
      }
    }
  }

  private async upsertGoalDoc(uid: string, g: GoalCountdown) {
    const safeId = toSafeDocId(g.id);
    const path = `users/${uid}/goals/${safeId}`;
    const ref = doc(db, 'users', uid, 'goals', safeId);
    const clean = {
      title: String(g.title || 'Hedef').trim().slice(0, 60) || 'Hedef',
      targetDate: DATE_KEY_RE.test(g.targetDate) ? g.targetDate : todayKey(),
      color: String(g.color || '#00E599').slice(0, 20),
    };
    try {
      if (this.knownGoalIds.has(safeId)) {
        await updateDoc(ref, { ...clean, updatedAt: serverTimestamp() });
      } else {
        await setDoc(ref, { ownerId: uid, ...clean, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
        this.knownGoalIds.add(safeId);
      }
      this.syncedGoalSigs.set(safeId, JSON.stringify(g));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async mergeInitialExams(uid: string) {
    const colPath = `users/${uid}/exams`;
    try {
      const q = query(collection(db, colPath), where('ownerId', '==', uid), limit(100));
      const snap = await getDocs(q);
      const localExams = loadExams();
      const cloudExams: MockExamEntry[] = [];
      snap.forEach((d) => {
        const data = d.data();
        const e: MockExamEntry = {
          id: d.id,
          name: String(data.name || '').slice(0, 60),
          date: String(data.date || '').slice(0, 10),
          net: Number(data.net) || 0,
          note: String(data.note || '').slice(0, 120),
        };
        cloudExams.push(e);
        this.knownExamIds.add(e.id);
        this.syncedExamSigs.set(e.id, JSON.stringify(e));
      });
      const cloudIds = new Set(cloudExams.map((e) => e.id));
      const merged = [...cloudExams];
      const toUpload: MockExamEntry[] = [];
      localExams.forEach((le) => {
        const safeId = toSafeDocId(le.id);
        if (!cloudIds.has(safeId)) {
          const item = { ...le, id: safeId };
          merged.push(item);
          toUpload.push(item);
        }
      });
      merged.sort((a, b) => (b.date || '').localeCompare(a.date || ''));
      runWithCloudHydration(() => saveExams(merged));
      emitSyncEvent(SYNC_EVENTS.EXAMS_HYDRATED);
      for (const e of toUpload) {
        await this.upsertExamDoc(uid, e);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.LIST, colPath);
      }
    }
  }

  private async upsertExamDoc(uid: string, e: MockExamEntry) {
    const safeId = toSafeDocId(e.id);
    const path = `users/${uid}/exams/${safeId}`;
    const ref = doc(db, 'users', uid, 'exams', safeId);
    const clean = {
      name: String(e.name || 'Deneme').trim().slice(0, 80) || 'Deneme',
      date: DATE_KEY_RE.test(e.date) ? e.date : '',
      net: Math.max(-200, Math.min(1000, Number(e.net) || 0)),
      note: String(e.note || '').slice(0, 200),
    };
    try {
      if (this.knownExamIds.has(safeId)) {
        await updateDoc(ref, { ...clean, updatedAt: serverTimestamp() });
      } else {
        await setDoc(ref, { ownerId: uid, ...clean, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
        this.knownExamIds.add(safeId);
      }
      this.syncedExamSigs.set(safeId, JSON.stringify(e));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async mergeInitialCalendarEvents(uid: string) {
    const colPath = `users/${uid}/calendarEvents`;
    try {
      const q = query(collection(db, colPath), where('ownerId', '==', uid), limit(200));
      const snap = await getDocs(q);
      const localEvents = CalEvents.parse(loadState().calendarEventsJson) as CalendarEvent[];
      const cloudEvents: CalendarEvent[] = [];
      snap.forEach((d) => {
        const data = d.data();
        const ev: CalendarEvent = {
          id: d.id,
          y: Number(data.y) || 0,
          m: Number(data.m) || 1,
          d: Number(data.d) || 1,
          title: String(data.title || '').slice(0, 120),
          yearly: data.yearly === true,
        };
        cloudEvents.push(ev);
        this.knownEventIds.add(ev.id);
        this.syncedEventSigs.set(ev.id, JSON.stringify(ev));
      });
      const cloudIds = new Set(cloudEvents.map((e) => e.id));
      const merged = [...cloudEvents];
      const toUpload: CalendarEvent[] = [];
      localEvents.forEach((le) => {
        const safeId = toSafeDocId(le.id);
        if (!cloudIds.has(safeId)) {
          const item = { ...le, id: safeId };
          merged.push(item);
          toUpload.push(item);
        }
      });
      runWithCloudHydration(() => {
        const st = loadState();
        saveState({ ...st, calendarEventsJson: CalEvents.serialize(merged) });
      });
      this.pendingCalendarEvents = merged;
      emitSyncEvent(SYNC_EVENTS.CALENDAR_HYDRATED);
      for (const ev of toUpload) {
        await this.upsertCalendarEventDoc(uid, ev);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.LIST, colPath);
      }
    }
  }

  private async upsertCalendarEventDoc(uid: string, ev: CalendarEvent) {
    const safeId = toSafeDocId(ev.id);
    const path = `users/${uid}/calendarEvents/${safeId}`;
    const ref = doc(db, 'users', uid, 'calendarEvents', safeId);
    const clean = {
      y: Math.max(0, Math.min(2200, Math.floor(Number(ev.y) || 0))),
      m: Math.max(1, Math.min(12, Math.floor(Number(ev.m) || 1))),
      d: Math.max(1, Math.min(31, Math.floor(Number(ev.d) || 1))),
      title: String(ev.title || 'Etkinlik').trim().slice(0, 120) || 'Etkinlik',
      yearly: ev.yearly === true,
    };
    try {
      if (this.knownEventIds.has(safeId)) {
        await updateDoc(ref, { ...clean, updatedAt: serverTimestamp() });
      } else {
        await setDoc(ref, { ownerId: uid, ...clean, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
        this.knownEventIds.add(safeId);
      }
      this.syncedEventSigs.set(safeId, JSON.stringify(ev));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private attachLiveListeners(uid: string) {
    // 1. Settings listener
    const settingsPath = `users/${uid}/settings/main`;
    this.unsubs.push(
      onSnapshot(
        doc(db, 'users', uid, 'settings', 'main'),
        (snap) => {
          if (!snap.exists() || snap.metadata.hasPendingWrites) return;
          const data = snap.data();
          const localCfg = loadConfig();
          const cloudCfg = (data.config && typeof data.config === 'object' ? data.config : {}) as Partial<AppConfig>;
          const nextCfg: AppConfig = {
            ...localCfg,
            ...cloudCfg,
            activeTab: localCfg.activeTab,
            bookUrl: localCfg.bookUrl,
            bookHtmlName: localCfg.bookHtmlName,
          };
          const nextSubjects = Array.isArray(data.subjects) ? (data.subjects as string[]) : loadSubjects();
          const nextLayout = Array.isArray(data.dashboardLayout)
            ? (data.dashboardLayout as DashboardWidgetConfig[])
            : loadDashboardLayout();
          const localAmb = loadAmbientPrefs();
          const cloudAmbRaw =
            data.ambientPrefs && typeof data.ambientPrefs === 'object' ? (data.ambientPrefs as Partial<AmbientPrefs>) : {};
          const nextAmbient: AmbientPrefs = {
            ...localAmb,
            ...cloudAmbRaw,
            youtubeItems: Array.isArray(cloudAmbRaw.youtubeItems)
              ? sanitizeYoutubeItems(cloudAmbRaw.youtubeItems)
              : localAmb.youtubeItems,
            mixLevels: cloudAmbRaw.mixLevels !== undefined
              ? sanitizeMixLevels(cloudAmbRaw.mixLevels)
              : localAmb.mixLevels,
            mixPresets: cloudAmbRaw.mixPresets !== undefined
              ? sanitizeMixPresets(cloudAmbRaw.mixPresets)
              : localAmb.mixPresets,
          };
          const nextRet = VALID_RETENTIONS.includes(data.notyRetention)
            ? (data.notyRetention as ArchiveRetention)
            : loadNotyRetention();

          runWithCloudHydration(() => {
            saveConfig(nextCfg);
            saveSubjects(nextSubjects);
            saveDashboardLayout(nextLayout);
            saveAmbientPrefs(nextAmbient);
            saveNotyRetention(nextRet);
          });
          this.syncedSettingsSig = JSON.stringify({
            config: sanitizeConfigForCloud(nextCfg),
            subjects: nextSubjects.slice(0, 40),
            dashboardLayout: nextLayout.slice(0, 30),
            ambientPrefs: serializeAmbientForCloud(nextAmbient),
            notyRetention: nextRet,
          });
          emitSyncEvent(SYNC_EVENTS.SETTINGS_HYDRATED);
          emitSyncEvent(SYNC_EVENTS.SUBJECTS_HYDRATED);
          emitSyncEvent(SYNC_EVENTS.LAYOUT_HYDRATED);
          emitSyncEvent(SYNC_EVENTS.AMBIENT_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.GET, settingsPath);
          }
        }
      )
    );

    // 2. Today's Intention listener
    const dk = todayKey();
    const intPath = `users/${uid}/intentions/${dk}`;
    this.unsubs.push(
      onSnapshot(
        doc(db, 'users', uid, 'intentions', dk),
        (snap) => {
          if (!snap.exists() || snap.metadata.hasPendingWrites) return;
          this.knownIntentionKeys.add(dk);
          const data = snap.data();
          const next: DailyIntention = {
            date: dk,
            focus: String(data.focus || '').slice(0, 160),
            priorities: Array.isArray(data.priorities) ? sanitizePriorities(data.priorities) : [],
          };
          runWithCloudHydration(() => saveIntention(next));
          this.syncedIntentionSig = JSON.stringify({ focus: next.focus, priorities: next.priorities });
          emitSyncEvent(INTENTIONS_EVENT);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.GET, intPath);
          }
        }
      )
    );

    // 3. Notes live listener
    const notesCol = `users/${uid}/notes`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, notesCol), where('ownerId', '==', uid), limit(200)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: Array<NotyNote & { sortOrder: number }> = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const id = String(data.noteId || d.id);
            nextIds.add(id);
            const note: NotyNote & { sortOrder: number } = {
              id,
              title: String(data.title || ''),
              body: String(data.body || ''),
              color: Number(data.color) || 0,
              pinned: data.pinned === true,
              archived: data.archived === true,
              archivedAt: typeof data.archivedAt === 'string' ? data.archivedAt : null,
              ruled: data.ruled === true,
              sortOrder: Number(data.sortOrder) || 0,
            };
            items.push(note);
            this.syncedNoteSigs.set(id, noteSignature(note, note.sortOrder));
          });
          this.knownNoteIds = nextIds;
          items.sort((a, b) => a.sortOrder - b.sortOrder);
          const cleanNotes: NotyNote[] = items.map(({ sortOrder: _s, ...n }) => n);
          if (cleanNotes.length > 0 || snap.docs.length === 0) {
            runWithCloudHydration(() => saveNotyNotes(cleanNotes));
            emitSyncEvent(SYNC_EVENTS.NOTES_HYDRATED);
          }
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.LIST, notesCol);
          }
        }
      )
    );

    // 4. Daily logs live listener (no composite index required)
    const logsCol = `users/${uid}/dailyLogs`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, logsCol), where('ownerId', '==', uid), limit(450)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const st = loadState();
          const currentDaily: DailyLogMap = DailyLog.parse(st.dailyLogsJson);
          const currentSubj: SubjectDailyLog = loadSubjectLog();
          const nextDaily: DailyLogMap = { ...currentDaily };
          const nextSubj: SubjectDailyLog = { ...currentSubj };

          snap.forEach((d) => {
            const data = d.data();
            const key = String(data.date || d.id);
            if (!DATE_KEY_RE.test(key)) return;
            this.knownDailyLogKeys.add(key);
            const cWork = Math.max(0, Number(data.workSeconds) || 0);
            const cBreak = Math.max(0, Number(data.breakSeconds) || 0);
            const cSess = Math.max(0, Math.floor(Number(data.sessions) || 0));
            const loc = currentDaily[key] || { workSeconds: 0, breakSeconds: 0, sessions: 0 };
            nextDaily[key] = {
              workSeconds: Math.max(loc.workSeconds, cWork),
              breakSeconds: Math.max(loc.breakSeconds, cBreak),
              sessions: Math.max(loc.sessions, cSess),
            };
            const cSubjects = (data.subjects && typeof data.subjects === 'object' ? data.subjects : {}) as Record<string, number>;
            const mergedSub = { ...(currentSubj[key] || {}) };
            for (const [k, v] of Object.entries(cSubjects)) {
              mergedSub[k] = Math.max(Number(mergedSub[k]) || 0, Number(v) || 0);
            }
            if (Object.keys(mergedSub).length > 0) nextSubj[key] = mergedSub;
            this.syncedDailyLogSigs.set(key, dailyLogSignature(nextDaily[key], nextSubj[key] || {}));
          });

          runWithCloudHydration(() => {
            saveState({ ...loadState(), dailyLogsJson: DailyLog.serialize(nextDaily) });
            saveSubjectLog(nextSubj);
          });
          this.pendingDailyLogMap = nextDaily;
          this.pendingSubjectLogMap = nextSubj;
          emitSyncEvent(SYNC_EVENTS.DAILY_LOG_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.LIST, logsCol);
          }
        }
      )
    );

    // 4b. Live Focus/Odak timer state listener
    const focusPath = `users/${uid}/focusState/main`;
    this.unsubs.push(
      onSnapshot(
        doc(db, 'users', uid, 'focusState', 'main'),
        (snap) => {
          if (!snap.exists() || snap.metadata.hasPendingWrites) return;
          this.hasCloudFocusStateDoc = true;
          const data = snap.data();
          const cloudPayload = sanitizeFocusStateForCloud({
            active: data.active,
            workMs: data.workMs,
            breakMs: data.breakMs,
            lastTs: data.lastTs,
            pomoPhaseMs: data.pomoPhaseMs,
            pomoCompleted: data.pomoCompleted,
            pomoBreakIsLong: data.pomoBreakIsLong,
            pomoResumePhase: data.pomoResumePhase,
            controllerId: data.controllerId,
            clientUpdatedAt: data.clientUpdatedAt,
          });
          this.syncedFocusStateSig = JSON.stringify(cloudPayload);
          const localMeta = loadFocusSyncMeta();
          const myDeviceId = getOrCreateDeviceId();
          if (cloudPayload.controllerId === myDeviceId && cloudPayload.clientUpdatedAt <= localMeta.clientUpdatedAt) {
            return;
          }
          if (cloudPayload.clientUpdatedAt < localMeta.clientUpdatedAt) {
            return;
          }
          this.pendingFocusState = cloudPayload;
          runWithCloudHydration(() => {
            const st = loadState();
            saveState({
              ...st,
              wbActive: cloudPayload.active,
              wbWorkMs: cloudPayload.workMs,
              wbBreakMs: cloudPayload.breakMs,
              wbLastTimestamp: cloudPayload.lastTs,
              pomoPhaseMs: cloudPayload.pomoPhaseMs,
              pomoCompleted: cloudPayload.pomoCompleted,
              pomoBreakIsLong: cloudPayload.pomoBreakIsLong,
              pomoResumePhase: cloudPayload.pomoResumePhase,
            });
            saveFocusSyncMeta({
              controllerId: cloudPayload.controllerId,
              clientUpdatedAt: cloudPayload.clientUpdatedAt,
            });
          });
          emitSyncEvent(SYNC_EVENTS.FOCUS_STATE_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.GET, focusPath);
          }
        }
      )
    );

    // 5. Goals live listener
    const goalsCol = `users/${uid}/goals`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, goalsCol), where('ownerId', '==', uid), limit(50)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: GoalCountdown[] = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const g: GoalCountdown = {
              id: d.id,
              title: String(data.title || '').slice(0, 48),
              targetDate: String(data.targetDate || '').slice(0, 10),
              color: String(data.color || '#00E599').slice(0, 20),
            };
            items.push(g);
            nextIds.add(g.id);
            this.syncedGoalSigs.set(g.id, JSON.stringify(g));
          });
          this.knownGoalIds = nextIds;
          runWithCloudHydration(() => saveGoals(items));
          emitSyncEvent(SYNC_EVENTS.GOALS_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.LIST, goalsCol);
          }
        }
      )
    );

    // 6. Exams live listener
    const examsCol = `users/${uid}/exams`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, examsCol), where('ownerId', '==', uid), limit(100)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: MockExamEntry[] = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const e: MockExamEntry = {
              id: d.id,
              name: String(data.name || '').slice(0, 60),
              date: String(data.date || '').slice(0, 10),
              net: Number(data.net) || 0,
              note: String(data.note || '').slice(0, 120),
            };
            items.push(e);
            nextIds.add(e.id);
            this.syncedExamSigs.set(e.id, JSON.stringify(e));
          });
          this.knownExamIds = nextIds;
          items.sort((a, b) => (b.date || '').localeCompare(a.date || ''));
          runWithCloudHydration(() => saveExams(items));
          emitSyncEvent(SYNC_EVENTS.EXAMS_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.LIST, examsCol);
          }
        }
      )
    );

    // 7. Calendar events live listener
    const calCol = `users/${uid}/calendarEvents`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, calCol), where('ownerId', '==', uid), limit(200)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: CalendarEvent[] = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const ev: CalendarEvent = {
              id: d.id,
              y: Number(data.y) || 0,
              m: Number(data.m) || 1,
              d: Number(data.d) || 1,
              title: String(data.title || '').slice(0, 120),
              yearly: data.yearly === true,
            };
            items.push(ev);
            nextIds.add(ev.id);
            this.syncedEventSigs.set(ev.id, JSON.stringify(ev));
          });
          this.knownEventIds = nextIds;
          runWithCloudHydration(() => {
            saveState({ ...loadState(), calendarEventsJson: CalEvents.serialize(items) });
          });
          this.pendingCalendarEvents = items;
          emitSyncEvent(SYNC_EVENTS.CALENDAR_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) {
            handleFirestoreError(error, OperationType.LIST, calCol);
          }
        }
      )
    );

    // 8. Topics live listener
    const topicsCol = `users/${uid}/topics`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, topicsCol), where('ownerId', '==', uid), limit(300)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: TopicItem[] = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const item: TopicItem = {
              id: d.id,
              subject: String(data.subject || 'Matematik').slice(0, 32),
              title: String(data.title || '').slice(0, 120),
              completed: data.completed === true,
              reviewStage: Math.max(0, Math.min(10, Math.floor(Number(data.reviewStage) || 0))),
              nextReviewDate: typeof data.nextReviewDate === 'string' ? data.nextReviewDate.slice(0, 10) : '',
              lastReviewedAt: typeof data.lastReviewedAt === 'string' ? data.lastReviewedAt.slice(0, 10) : '',
            };
            items.push(item);
            nextIds.add(item.id);
            this.syncedTopicSigs.set(item.id, JSON.stringify(item));
          });
          this.knownTopicIds = nextIds;
          runWithCloudHydration(() => saveTopics(items));
          emitSyncEvent(SYNC_EVENTS.TOPICS_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) handleFirestoreError(error, OperationType.LIST, topicsCol);
        }
      )
    );

    // 9. Question logs live listener
    const qLogsCol = `users/${uid}/questionLogs`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, qLogsCol), where('ownerId', '==', uid), limit(400)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const current = loadQuestionLog();
          const nextLog: QuestionDailyLog = { ...current };
          snap.forEach((d) => {
            const data = d.data();
            const key = String(data.date || d.id);
            if (!DATE_KEY_RE.test(key)) return;
            this.knownQuestionKeys.add(key);
            const cloudCounts = (data.counts && typeof data.counts === 'object' ? data.counts : {}) as Record<string, number>;
            const mergedDay: Record<string, number> = { ...(current[key] || {}) };
            for (const [subj, cnt] of Object.entries(cloudCounts)) {
              mergedDay[subj] = Math.max(Number(mergedDay[subj]) || 0, Number(cnt) || 0);
            }
            if (Object.keys(mergedDay).length > 0) nextLog[key] = mergedDay;
            this.syncedQuestionSigs.set(key, JSON.stringify(nextLog[key] || {}));
          });
          runWithCloudHydration(() => saveQuestionLog(nextLog));
          emitSyncEvent(SYNC_EVENTS.QUESTIONS_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) handleFirestoreError(error, OperationType.LIST, qLogsCol);
        }
      )
    );

    // 10. Wrong questions live listener (metadata only; photos live in local IndexedDB)
    const wqCol = `users/${uid}/wrongQuestions`;
    this.unsubs.push(
      onSnapshot(
        query(collection(db, wqCol), where('ownerId', '==', uid), limit(300)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const items: WrongQuestionEntry[] = [];
          const nextIds = new Set<string>();
          snap.forEach((d) => {
            const data = d.data();
            const entry: WrongQuestionEntry = {
              id: d.id,
              subject: String(data.subject || 'Matematik').slice(0, 32),
              topic: String(data.topic || '').slice(0, 100),
              source: String(data.source || '').slice(0, 80),
              note: String(data.note || '').slice(0, 2000),
              status: data.status === 'mastered' ? 'mastered' : 'pending',
              reviewCount: Math.max(0, Math.min(500, Math.floor(Number(data.reviewCount) || 0))),
              date: typeof data.date === 'string' ? data.date.slice(0, 10) : '',
              ...(typeof data.photoAssetId === 'string' && data.photoAssetId
                ? { photoAssetId: data.photoAssetId.slice(0, 128) }
                : {}),
              ...(typeof data.photoTotalChunks === 'number' && data.photoTotalChunks > 0
                ? { photoTotalChunks: Math.min(8, Math.floor(data.photoTotalChunks)) }
                : {}),
            };
            items.push(entry);
            nextIds.add(entry.id);
            this.syncedWrongSigs.set(entry.id, JSON.stringify(entry));
          });
          this.knownWrongIds = nextIds;
          items.sort((a, b) => (b.date || '').localeCompare(a.date || ''));
          runWithCloudHydration(() => saveWrongQuestions(items));
          emitSyncEvent(SYNC_EVENTS.WRONG_QUESTIONS_HYDRATED);
          if (!snap.metadata.fromCache) this.setStatus('synced');
        },
        (error) => {
          if (!isOfflineOrNetworkError(error)) handleFirestoreError(error, OperationType.LIST, wqCol);
        }
      )
    );
  }

  private async pushSettings() {
    const uid = this.user?.uid;
    if (!uid || !this.settingsReady) return;
    const path = `users/${uid}/settings/main`;
    const ref = doc(db, 'users', uid, 'settings', 'main');
    const cfg = loadConfig();
    const subjects = loadSubjects().slice(0, 40);
    const dashboardLayout = loadDashboardLayout().slice(0, 30);
    const ambient = loadAmbientPrefs();
    const notyRetention = loadNotyRetention();
    const body = {
      config: sanitizeConfigForCloud(cfg),
      subjects,
      dashboardLayout,
      ambientPrefs: serializeAmbientForCloud(ambient),
      notyRetention,
    };
    const sig = JSON.stringify(body);
    if (this.hasCloudSettingsDoc && sig === this.syncedSettingsSig) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const payload = {
      ...body,
      updatedAt: serverTimestamp(),
    };
    try {
      if (this.hasCloudSettingsDoc) {
        await updateDoc(ref, payload);
      } else {
        await setDoc(ref, { ownerId: uid, ...payload });
        this.hasCloudSettingsDoc = true;
      }
      this.syncedSettingsSig = sig;
      this.setStatus(navigator.onLine ? 'synced' : 'offline');
    } catch (err) {
      if (isOfflineOrNetworkError(err)) {
        this.setStatus('offline');
      } else {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async pushNotes() {
    const uid = this.user?.uid;
    if (!uid) return;
    const lang = loadConfig().language === 'en' ? 'en' : 'tr';
    const notes = loadNotyNotes(lang).slice(0, 200);
    const nextIds = new Set<string>();
    let changed = false;

    for (let i = 0; i < notes.length; i++) {
      const note = notes[i];
      const safeId = toSafeDocId(note.id);
      nextIds.add(safeId);
      const sig = noteSignature(note, i);
      if (this.syncedNoteSigs.get(safeId) !== sig) {
        if (!changed) {
          this.setStatus(navigator.onLine ? 'syncing' : 'offline');
          changed = true;
        }
        await this.upsertNoteDoc(uid, note, i);
      }
    }

    for (const oldId of Array.from(this.knownNoteIds)) {
      if (!nextIds.has(oldId)) {
        if (!changed) {
          this.setStatus(navigator.onLine ? 'syncing' : 'offline');
          changed = true;
        }
        const path = `users/${uid}/notes/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'notes', oldId));
          this.knownNoteIds.delete(oldId);
          this.syncedNoteSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) {
            handleFirestoreError(err, OperationType.DELETE, path);
          }
        }
      }
    }
    if (changed) {
      this.setStatus(navigator.onLine ? 'synced' : 'offline');
    }
  }

  private async pushTodayIntention() {
    const uid = this.user?.uid;
    if (!uid) return;
    const intention = loadTodayIntention();
    const dk = intention.date;
    if (!DATE_KEY_RE.test(dk)) return;
    const focus = intention.focus.slice(0, 160);
    const priorities = sanitizePriorities(intention.priorities);
    const sig = JSON.stringify({ focus, priorities });
    if (this.knownIntentionKeys.has(dk) && sig === this.syncedIntentionSig) return;
    if (!this.knownIntentionKeys.has(dk) && !focus && priorities.length === 0) return;

    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const path = `users/${uid}/intentions/${dk}`;
    const ref = doc(db, 'users', uid, 'intentions', dk);
    const payload = {
      focus,
      priorities,
      updatedAt: serverTimestamp(),
    };
    try {
      if (this.knownIntentionKeys.has(dk)) {
        await updateDoc(ref, payload);
      } else {
        const existingSnap = await getDoc(ref);
        if (existingSnap.exists()) {
          this.knownIntentionKeys.add(dk);
          await updateDoc(ref, payload);
        } else {
          await setDoc(ref, { ownerId: uid, date: dk, ...payload });
          this.knownIntentionKeys.add(dk);
        }
      }
      this.syncedIntentionSig = sig;
      this.setStatus(navigator.onLine ? 'synced' : 'offline');
    } catch (err) {
      if (isOfflineOrNetworkError(err)) {
        this.setStatus('offline');
      } else {
        handleFirestoreError(err, OperationType.WRITE, path);
      }
    }
  }

  private async pushDailyLogs() {
    const uid = this.user?.uid;
    if (!uid) return;
    if (this.isPushingDailyLogs) {
      this.dailyLogsPushQueued = true;
      return;
    }
    this.isPushingDailyLogs = true;
    try {
      do {
        this.dailyLogsPushQueued = false;
        const daily = this.pendingDailyLogMap ?? DailyLog.parse(loadState().dailyLogsJson);
        const subj = this.pendingSubjectLogMap ?? loadSubjectLog();
        const keys = new Set([...Object.keys(daily), ...Object.keys(subj)]);
        let wroteAny = false;

        for (const key of keys) {
          if (!DATE_KEY_RE.test(key)) continue;
          const entry = daily[key] || { workSeconds: 0, breakSeconds: 0, sessions: 0 };
          const daySubj = subj[key] || {};
          const sig = dailyLogSignature(entry, daySubj);
          if (this.syncedDailyLogSigs.get(key) === sig) continue;
          if (entry.workSeconds <= 0 && entry.breakSeconds <= 0 && entry.sessions <= 0 && Object.keys(daySubj).length === 0) {
            continue;
          }
          if (!wroteAny) {
            this.setStatus(navigator.onLine ? 'syncing' : 'offline');
            wroteAny = true;
          }
          await this.upsertDailyLogDoc(uid, key, entry, daySubj);
          this.syncedDailyLogSigs.set(key, sig);
        }

        if (wroteAny) {
          this.setStatus(navigator.onLine ? 'synced' : 'offline');
        }
      } while (this.dailyLogsPushQueued);
    } finally {
      this.isPushingDailyLogs = false;
    }
  }

  private async pushGoals() {
    const uid = this.user?.uid;
    if (!uid) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const goals = loadGoals().slice(0, 50);
    const nextIds = new Set<string>();
    for (const g of goals) {
      const safeId = toSafeDocId(g.id);
      nextIds.add(safeId);
      if (this.syncedGoalSigs.get(safeId) !== JSON.stringify(g)) {
        await this.upsertGoalDoc(uid, g);
      }
    }
    for (const oldId of Array.from(this.knownGoalIds)) {
      if (!nextIds.has(oldId)) {
        const path = `users/${uid}/goals/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'goals', oldId));
          this.knownGoalIds.delete(oldId);
          this.syncedGoalSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) {
            handleFirestoreError(err, OperationType.DELETE, path);
          }
        }
      }
    }
    this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }

  private async pushExams() {
    const uid = this.user?.uid;
    if (!uid) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const exams = loadExams().slice(0, 100);
    const nextIds = new Set<string>();
    for (const e of exams) {
      const safeId = toSafeDocId(e.id);
      nextIds.add(safeId);
      if (this.syncedExamSigs.get(safeId) !== JSON.stringify(e)) {
        await this.upsertExamDoc(uid, e);
      }
    }
    for (const oldId of Array.from(this.knownExamIds)) {
      if (!nextIds.has(oldId)) {
        const path = `users/${uid}/exams/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'exams', oldId));
          this.knownExamIds.delete(oldId);
          this.syncedExamSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) {
            handleFirestoreError(err, OperationType.DELETE, path);
          }
        }
      }
    }
    this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }

  private async pushCalendarEvents() {
    const uid = this.user?.uid;
    if (!uid) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const events = (this.pendingCalendarEvents ?? (CalEvents.parse(loadState().calendarEventsJson) as CalendarEvent[])).slice(0, 200);
    const nextIds = new Set<string>();
    for (const ev of events) {
      const safeId = toSafeDocId(ev.id);
      nextIds.add(safeId);
      if (this.syncedEventSigs.get(safeId) !== JSON.stringify(ev)) {
        await this.upsertCalendarEventDoc(uid, ev);
      }
    }
    for (const oldId of Array.from(this.knownEventIds)) {
      if (!nextIds.has(oldId)) {
        const path = `users/${uid}/calendarEvents/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'calendarEvents', oldId));
          this.knownEventIds.delete(oldId);
          this.syncedEventSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) {
            handleFirestoreError(err, OperationType.DELETE, path);
          }
        }
      }
    }
    this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }

  private async mergeInitialTopics(uid: string) {
    const colPath = `users/${uid}/topics`;
    try {
      const snap = await getDocs(query(collection(db, colPath), where('ownerId', '==', uid), limit(300)));
      const localTopics = loadTopics();
      const cloudTopics: TopicItem[] = [];
      snap.forEach((d) => {
        const data = d.data();
        const item: TopicItem = {
          id: d.id,
          subject: String(data.subject || 'Matematik').slice(0, 32),
          title: String(data.title || '').slice(0, 120),
          completed: data.completed === true,
          reviewStage: Math.max(0, Math.min(10, Math.floor(Number(data.reviewStage) || 0))),
          nextReviewDate: typeof data.nextReviewDate === 'string' ? data.nextReviewDate.slice(0, 10) : '',
          lastReviewedAt: typeof data.lastReviewedAt === 'string' ? data.lastReviewedAt.slice(0, 10) : '',
        };
        cloudTopics.push(item);
        this.knownTopicIds.add(item.id);
        this.syncedTopicSigs.set(item.id, JSON.stringify(item));
      });
      const cloudIds = new Set(cloudTopics.map((t) => t.id));
      const merged = [...cloudTopics];
      const toUpload: TopicItem[] = [];
      localTopics.forEach((lt) => {
        const safeId = toSafeDocId(lt.id);
        if (!cloudIds.has(safeId)) {
          const item = { ...lt, id: safeId };
          merged.push(item);
          toUpload.push(item);
        }
      });
      runWithCloudHydration(() => saveTopics(merged));
      emitSyncEvent(SYNC_EVENTS.TOPICS_HYDRATED);
      for (const item of toUpload) {
        await this.upsertTopicDoc(uid, item);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.LIST, colPath);
    }
  }

  private async upsertTopicDoc(uid: string, t: TopicItem) {
    const safeId = toSafeDocId(t.id);
    const path = `users/${uid}/topics/${safeId}`;
    const ref = doc(db, 'users', uid, 'topics', safeId);
    const clean = {
      subject: String(t.subject || 'Matematik').trim().slice(0, 32) || 'Matematik',
      title: String(t.title || 'Konu').trim().slice(0, 120) || 'Konu',
      completed: t.completed === true,
      reviewStage: Math.max(0, Math.min(10, Math.floor(Number(t.reviewStage) || 0))),
      nextReviewDate: DATE_KEY_RE.test(t.nextReviewDate) ? t.nextReviewDate : '',
      lastReviewedAt: DATE_KEY_RE.test(t.lastReviewedAt) ? t.lastReviewedAt : '',
    };
    try {
      if (this.knownTopicIds.has(safeId)) {
        await updateDoc(ref, { ...clean, updatedAt: serverTimestamp() });
      } else {
        await setDoc(ref, { ownerId: uid, ...clean, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
        this.knownTopicIds.add(safeId);
      }
      this.syncedTopicSigs.set(safeId, JSON.stringify(t));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.WRITE, path);
    }
  }

  private async pushTopics() {
    const uid = this.user?.uid;
    if (!uid) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const items = loadTopics().slice(0, 300);
    const nextIds = new Set<string>();
    for (const item of items) {
      const safeId = toSafeDocId(item.id);
      nextIds.add(safeId);
      if (this.syncedTopicSigs.get(safeId) !== JSON.stringify(item)) {
        await this.upsertTopicDoc(uid, item);
      }
    }
    for (const oldId of Array.from(this.knownTopicIds)) {
      if (!nextIds.has(oldId)) {
        const path = `users/${uid}/topics/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'topics', oldId));
          this.knownTopicIds.delete(oldId);
          this.syncedTopicSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.DELETE, path);
        }
      }
    }
    this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }

  private async mergeInitialQuestionLogs(uid: string) {
    const colPath = `users/${uid}/questionLogs`;
    try {
      const snap = await getDocs(query(collection(db, colPath), where('ownerId', '==', uid), limit(400)));
      const local = loadQuestionLog();
      const merged: QuestionDailyLog = { ...local };
      const cloudDocs = new Map<string, Record<string, number>>();
      snap.forEach((d) => {
        const data = d.data();
        const key = String(data.date || d.id);
        if (!DATE_KEY_RE.test(key)) return;
        this.knownQuestionKeys.add(key);
        const counts = (data.counts && typeof data.counts === 'object' ? data.counts : {}) as Record<string, number>;
        cloudDocs.set(key, counts);
        const day: Record<string, number> = { ...(local[key] || {}) };
        for (const [subj, cnt] of Object.entries(counts)) {
          day[subj] = Math.max(Number(day[subj]) || 0, Number(cnt) || 0);
        }
        if (Object.keys(day).length > 0) merged[key] = day;
      });
      runWithCloudHydration(() => saveQuestionLog(merged));
      emitSyncEvent(SYNC_EVENTS.QUESTIONS_HYDRATED);
      for (const [key, day] of Object.entries(merged)) {
        if (!DATE_KEY_RE.test(key)) continue;
        this.syncedQuestionSigs.set(key, JSON.stringify(day));
        const c = cloudDocs.get(key);
        const needsPush = !c || Object.keys(day).some((k) => (day[k] || 0) > (c[k] || 0));
        if (needsPush && Object.keys(day).length > 0) {
          await this.upsertQuestionLogDoc(uid, key, day);
        }
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.LIST, colPath);
    }
  }

  private async upsertQuestionLogDoc(uid: string, dateKey: string, counts: Record<string, number>) {
    const path = `users/${uid}/questionLogs/${dateKey}`;
    const ref = doc(db, 'users', uid, 'questionLogs', dateKey);
    const cleanCounts: Record<string, number> = {};
    Object.entries(counts).slice(0, 40).forEach(([k, v]) => {
      const cleanKey = k.trim().slice(0, 32);
      const val = Math.max(0, Math.min(5000, Math.floor(Number(v) || 0)));
      if (cleanKey && val > 0) cleanCounts[cleanKey] = val;
    });
    const payload = { counts: cleanCounts, updatedAt: serverTimestamp() };
    try {
      if (this.knownQuestionKeys.has(dateKey)) {
        await updateDoc(ref, payload);
      } else {
        const existingSnap = await getDoc(ref);
        if (existingSnap.exists()) {
          this.knownQuestionKeys.add(dateKey);
          await updateDoc(ref, payload);
        } else {
          await setDoc(ref, { ownerId: uid, date: dateKey, ...payload });
          this.knownQuestionKeys.add(dateKey);
        }
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.WRITE, path);
    }
  }

  private async pushQuestionLogs() {
    const uid = this.user?.uid;
    if (!uid) return;
    const log = loadQuestionLog();
    let wroteAny = false;
    for (const [key, day] of Object.entries(log)) {
      if (!DATE_KEY_RE.test(key)) continue;
      const sig = JSON.stringify(day || {});
      if (this.syncedQuestionSigs.get(key) === sig) continue;
      if (Object.keys(day || {}).length === 0 && !this.knownQuestionKeys.has(key)) continue;
      if (!wroteAny) {
        this.setStatus(navigator.onLine ? 'syncing' : 'offline');
        wroteAny = true;
      }
      await this.upsertQuestionLogDoc(uid, key, day || {});
      this.syncedQuestionSigs.set(key, sig);
    }
    if (wroteAny) this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }

  private async mergeInitialWrongQuestions(uid: string) {
    const colPath = `users/${uid}/wrongQuestions`;
    try {
      const snap = await getDocs(query(collection(db, colPath), where('ownerId', '==', uid), limit(300)));
      const localItems = loadWrongQuestions();
      const cloudItems: WrongQuestionEntry[] = [];
      snap.forEach((d) => {
        const data = d.data();
        const entry: WrongQuestionEntry = {
          id: d.id,
          subject: String(data.subject || 'Matematik').slice(0, 32),
          topic: String(data.topic || '').slice(0, 100),
          source: String(data.source || '').slice(0, 80),
          note: String(data.note || '').slice(0, 2000),
          status: data.status === 'mastered' ? 'mastered' : 'pending',
          reviewCount: Math.max(0, Math.min(500, Math.floor(Number(data.reviewCount) || 0))),
          date: typeof data.date === 'string' ? data.date.slice(0, 10) : '',
          ...(typeof data.photoAssetId === 'string' && data.photoAssetId
            ? { photoAssetId: data.photoAssetId.slice(0, 128) }
            : {}),
          ...(typeof data.photoTotalChunks === 'number' && data.photoTotalChunks > 0
            ? { photoTotalChunks: Math.min(8, Math.floor(data.photoTotalChunks)) }
            : {}),
        };
        cloudItems.push(entry);
        this.knownWrongIds.add(entry.id);
        this.syncedWrongSigs.set(entry.id, JSON.stringify(entry));
      });
      const cloudIds = new Set(cloudItems.map((w) => w.id));
      const merged = [...cloudItems];
      const toUpload: WrongQuestionEntry[] = [];
      localItems.forEach((lw) => {
        const safeId = toSafeDocId(lw.id);
        if (!cloudIds.has(safeId)) {
          const item = { ...lw, id: safeId };
          merged.push(item);
          toUpload.push(item);
        }
      });
      merged.sort((a, b) => (b.date || '').localeCompare(a.date || ''));
      runWithCloudHydration(() => saveWrongQuestions(merged));
      emitSyncEvent(SYNC_EVENTS.WRONG_QUESTIONS_HYDRATED);
      for (const item of toUpload) {
        await this.upsertWrongQuestionDoc(uid, item);
      }
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.LIST, colPath);
    }
  }

  private async upsertWrongQuestionDoc(uid: string, w: WrongQuestionEntry) {
    const safeId = toSafeDocId(w.id);
    const path = `users/${uid}/wrongQuestions/${safeId}`;
    const ref = doc(db, 'users', uid, 'wrongQuestions', safeId);
    const clean = {
      subject: String(w.subject || 'Matematik').trim().slice(0, 32) || 'Matematik',
      topic: String(w.topic || 'Soru').trim().slice(0, 100) || 'Soru',
      source: String(w.source || '').trim().slice(0, 80),
      note: String(w.note || '').slice(0, 2000),
      status: w.status === 'mastered' ? 'mastered' : 'pending',
      reviewCount: Math.max(0, Math.min(500, Math.floor(Number(w.reviewCount) || 0))),
      date: DATE_KEY_RE.test(w.date) ? w.date : '',
      photoAssetId: typeof w.photoAssetId === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(w.photoAssetId) ? w.photoAssetId : '',
      photoTotalChunks: typeof w.photoTotalChunks === 'number' && w.photoTotalChunks > 0 ? Math.min(8, Math.floor(w.photoTotalChunks)) : 0,
    };
    try {
      if (this.knownWrongIds.has(safeId)) {
        await updateDoc(ref, { ...clean, updatedAt: serverTimestamp() });
      } else {
        await setDoc(ref, { ownerId: uid, ...clean, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
        this.knownWrongIds.add(safeId);
      }
      this.syncedWrongSigs.set(safeId, JSON.stringify(w));
    } catch (err) {
      if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.WRITE, path);
    }
  }

  private async pushWrongQuestions() {
    const uid = this.user?.uid;
    if (!uid) return;
    this.setStatus(navigator.onLine ? 'syncing' : 'offline');
    const items = loadWrongQuestions().slice(0, 300);
    const nextIds = new Set<string>();
    for (const item of items) {
      const safeId = toSafeDocId(item.id);
      nextIds.add(safeId);
      if (this.syncedWrongSigs.get(safeId) !== JSON.stringify(item)) {
        await this.upsertWrongQuestionDoc(uid, item);
      }
    }
    for (const oldId of Array.from(this.knownWrongIds)) {
      if (!nextIds.has(oldId)) {
        const path = `users/${uid}/wrongQuestions/${oldId}`;
        try {
          await deleteDoc(doc(db, 'users', uid, 'wrongQuestions', oldId));
          this.knownWrongIds.delete(oldId);
          this.syncedWrongSigs.delete(oldId);
        } catch (err) {
          if (!isOfflineOrNetworkError(err)) handleFirestoreError(err, OperationType.DELETE, path);
        }
      }
    }
    this.setStatus(navigator.onLine ? 'synced' : 'offline');
  }
}

export const cloudSync = new CloudSyncManager();
