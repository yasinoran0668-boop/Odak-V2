import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export type DashboardWidgetId =
  | 'clock'
  | 'countdown'
  | 'today'
  | 'focus'
  | 'calendar'
  | 'tasks'
  | 'stopwatch'
  | 'progress'
  | 'weather'
  | 'prayer'
  | 'calculator'
  | 'ambient'
  | 'media'
  | 'goals'
  | 'intentions'
  | 'topics'
  | 'questions'
  | 'system';

export type DashboardWidgetSpan = 1 | 2 | 3 | 4;
export type DashboardWidgetHeight = 's' | 'm' | 'l';

export interface DashboardWidgetConfig {
  id: DashboardWidgetId;
  visible: boolean;
  span: DashboardWidgetSpan;
  height: DashboardWidgetHeight;
  customWidthPct?: number;
  customHeightPx?: number;
}

export interface DashboardWidgetMeta {
  id: DashboardWidgetId;
  titleKey: string;
  descKey: string;
  defaultVisible: boolean;
  defaultSpan: DashboardWidgetSpan;
  defaultHeight: DashboardWidgetHeight;
  minSpan: DashboardWidgetSpan;
}

const STORAGE_KEY = 'odak_dashboard_layout_v1';

/**
 * Central widget registry for Pano (Dashboard).
 * To add a new dashboard widget later: append an entry here and render it in DashboardView.
 */
export const DASHBOARD_WIDGET_REGISTRY: DashboardWidgetMeta[] = [
  {
    id: 'clock',
    titleKey: 'CLOCK',
    descKey: 'Digital clock and date',
    defaultVisible: true,
    defaultSpan: 2,
    defaultHeight: 's',
    minSpan: 1,
  },
  {
    id: 'countdown',
    titleKey: 'COUNTDOWN',
    descKey: 'Horizon countdown timer',
    defaultVisible: true,
    defaultSpan: 2,
    defaultHeight: 's',
    minSpan: 2,
  },
  {
    id: 'today',
    titleKey: 'TODAY',
    descKey: 'Daily goal ring and streak',
    defaultVisible: true,
    defaultSpan: 1,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'focus',
    titleKey: 'FOCUS',
    descKey: 'Work, break and Pomodoro timer',
    defaultVisible: true,
    defaultSpan: 3,
    defaultHeight: 'm',
    minSpan: 2,
  },
  {
    id: 'calendar',
    titleKey: 'CALENDAR',
    descKey: 'Monthly calendar and events',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'tasks',
    titleKey: 'NOTES',
    descKey: 'Sticky notes and archive',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'stopwatch',
    titleKey: 'STOPWATCH',
    descKey: 'Quick stopwatch and laps',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'progress',
    titleKey: 'PROGRESS',
    descKey: 'Weekly work summary chart',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 2,
  },
  {
    id: 'weather',
    titleKey: 'WEATHER',
    descKey: 'Detailed live weather and forecast',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'prayer',
    titleKey: 'PRAYER TIMES',
    descKey: 'Diyanet prayer times and countdown',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'calculator',
    titleKey: 'CALCULATOR',
    descKey: 'Standard and scientific calculator with history',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'l',
    minSpan: 1,
  },
  {
    id: 'ambient',
    titleKey: 'AMBIENT SOUNDS',
    descKey: 'Rain, ocean, noise and fireplace focus sounds',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'media',
    titleKey: 'MEDIA CONTROL',
    descKey: 'Play, pause and track YouTube, Spotify or ambient media',
    defaultVisible: true,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'goals',
    titleKey: 'GOALS',
    descKey: 'Multiple goal countdowns with live timers',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'intentions',
    titleKey: 'DAILY INTENTION',
    descKey: 'Main focus and checkable daily to-dos',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'topics',
    titleKey: 'TOPIC TRACKER',
    descKey: 'Syllabus topics and 1-3-7-14 day spaced repetition',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'questions',
    titleKey: 'QUESTION COUNTER',
    descKey: 'Daily solved question target and quick counter',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
  {
    id: 'system',
    titleKey: 'SYSTEM MONITOR & HARDWARE',
    descKey: 'CPU, RAM, network and multi-monitor brightness control',
    defaultVisible: false,
    defaultSpan: 2,
    defaultHeight: 'm',
    minSpan: 1,
  },
];

export const HEIGHT_PX: Record<DashboardWidgetHeight, number> = {
  s: 196,
  m: 280,
  l: 390,
};

export function getWidgetMeta(id: DashboardWidgetId): DashboardWidgetMeta | undefined {
  return DASHBOARD_WIDGET_REGISTRY.find((w) => w.id === id);
}

export function defaultDashboardLayout(): DashboardWidgetConfig[] {
  return DASHBOARD_WIDGET_REGISTRY.map((w) => ({
    id: w.id,
    visible: w.defaultVisible,
    span: w.defaultSpan,
    height: w.defaultHeight,
  }));
}

function isSpan(v: unknown): v is DashboardWidgetSpan {
  return v === 1 || v === 2 || v === 3 || v === 4;
}

function isHeight(v: unknown): v is DashboardWidgetHeight {
  return v === 's' || v === 'm' || v === 'l';
}

export function loadDashboardLayout(): DashboardWidgetConfig[] {
  const validIds = new Set<DashboardWidgetId>(DASHBOARD_WIDGET_REGISTRY.map((w) => w.id));
  const seen = new Set<DashboardWidgetId>();
  const result: DashboardWidgetConfig[] = [];

  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) {
        for (const item of parsed) {
          if (!item || typeof item !== 'object') continue;
          const id = item.id as DashboardWidgetId;
          if (!validIds.has(id) || seen.has(id)) continue;
          const meta = getWidgetMeta(id)!;
          const span: DashboardWidgetSpan = isSpan(item.span)
            ? (Math.max(meta.minSpan, item.span) as DashboardWidgetSpan)
            : meta.defaultSpan;
          const height: DashboardWidgetHeight = isHeight(item.height) ? item.height : meta.defaultHeight;
          const customHeightPx = typeof item.customHeightPx === 'number' ? Math.max(120, Math.min(900, item.customHeightPx)) : undefined;
          const customWidthPct = typeof item.customWidthPct === 'number' ? Math.max(15, Math.min(100, item.customWidthPct)) : undefined;
          result.push({
            id,
            visible: item.visible === true,
            span,
            height,
            ...(customWidthPct ? { customWidthPct } : {}),
            ...(customHeightPx ? { customHeightPx } : {}),
          });
          seen.add(id);
        }
      }
    }
  } catch {
    // fall through to defaults
  }

  // Append any newly registered widgets that weren't in saved layout
  for (const meta of DASHBOARD_WIDGET_REGISTRY) {
    if (!seen.has(meta.id)) {
      result.push({
        id: meta.id,
        visible: result.length === 0 || meta.id === 'media' ? meta.defaultVisible : false,
        span: meta.defaultSpan,
        height: meta.defaultHeight,
      });
    }
  }

  return result;
}

export function saveDashboardLayout(layout: DashboardWidgetConfig[]): void {
  try {
    const next = JSON.stringify(layout);
    if (localStorage.getItem(STORAGE_KEY) === next) return;
    localStorage.setItem(STORAGE_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.LAYOUT_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function moveWidgetInLayout(
  layout: DashboardWidgetConfig[],
  fromId: DashboardWidgetId,
  toId: DashboardWidgetId
): DashboardWidgetConfig[] {
  if (fromId === toId) return layout;
  const fromIdx = layout.findIndex((w) => w.id === fromId);
  const toIdx = layout.findIndex((w) => w.id === toId);
  if (fromIdx === -1 || toIdx === -1) return layout;
  const next = layout.slice();
  const [moved] = next.splice(fromIdx, 1);
  next.splice(toIdx, 0, moved);
  return next;
}

export function shiftVisibleWidget(
  layout: DashboardWidgetConfig[],
  id: DashboardWidgetId,
  delta: -1 | 1
): DashboardWidgetConfig[] {
  const visible = layout.filter((w) => w.visible);
  const pos = visible.findIndex((w) => w.id === id);
  const targetPos = pos + delta;
  if (pos === -1 || targetPos < 0 || targetPos >= visible.length) return layout;
  return moveWidgetInLayout(layout, id, visible[targetPos].id);
}

export interface DashboardProfile {
  id: string;
  name: string;
  builtin?: boolean;
  layout: DashboardWidgetConfig[];
}

const PROFILES_KEY = 'odak_dashboard_profiles_v1';

function buildLayoutWithVisible(
  visibleIds: DashboardWidgetId[],
  overrides: Partial<Record<DashboardWidgetId, Partial<Pick<DashboardWidgetConfig, 'span' | 'height' | 'customWidthPct' | 'customHeightPx'>>>> = {}
): DashboardWidgetConfig[] {
  const visibleSet = new Set(visibleIds);
  const orderMap = new Map<DashboardWidgetId, number>();
  visibleIds.forEach((id, i) => orderMap.set(id, i));

  const sorted = [...DASHBOARD_WIDGET_REGISTRY].sort((a, b) => {
    const ia = orderMap.has(a.id) ? orderMap.get(a.id)! : 999;
    const ib = orderMap.has(b.id) ? orderMap.get(b.id)! : 999;
    return ia - ib;
  });

  return sorted.map((meta) => {
    const ov = overrides[meta.id] || {};
    return {
      id: meta.id,
      visible: visibleSet.has(meta.id),
      span: ov.span ?? meta.defaultSpan,
      height: ov.height ?? meta.defaultHeight,
      ...(ov.customWidthPct ? { customWidthPct: ov.customWidthPct } : {}),
      ...(ov.customHeightPx ? { customHeightPx: ov.customHeightPx } : {}),
    };
  });
}

export const BUILTIN_DASHBOARD_PRESETS: DashboardProfile[] = [
  {
    id: 'preset_default',
    name: 'Varsayılan',
    builtin: true,
    layout: defaultDashboardLayout(),
  },
  {
    id: 'preset_library',
    name: 'Kütüphane Modu',
    builtin: true,
    layout: buildLayoutWithVisible(['focus', 'ambient', 'today', 'intentions', 'questions'], {
      focus: { span: 3, height: 'm', customWidthPct: 70, customHeightPx: 280 },
      today: { span: 1, height: 'm', customWidthPct: 30, customHeightPx: 280 },
      ambient: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
      intentions: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
      questions: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
    }),
  },
  {
    id: 'preset_exam',
    name: 'Deneme Sınavı',
    builtin: true,
    layout: buildLayoutWithVisible(['stopwatch', 'calculator', 'questions', 'topics', 'progress'], {
      stopwatch: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 320 },
      calculator: { span: 2, height: 'l', customWidthPct: 50, customHeightPx: 320 },
      questions: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
      topics: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
    }),
  },
  {
    id: 'preset_morning',
    name: 'Sabah Rutini',
    builtin: true,
    layout: buildLayoutWithVisible(['clock', 'weather', 'prayer', 'intentions', 'goals', 'topics'], {
      clock: { span: 2, height: 's', customWidthPct: 50, customHeightPx: 220 },
      weather: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 220 },
      prayer: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
      intentions: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
    }),
  },
  {
    id: 'preset_desktop_hub',
    name: 'Masaüstü Master HUD',
    builtin: true,
    layout: buildLayoutWithVisible(['weather', 'calculator', 'focus', 'system', 'media', 'topics'], {
      weather: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 290 },
      calculator: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 290 },
      focus: { span: 2, height: 'l', customWidthPct: 50, customHeightPx: 380 },
      system: { span: 2, height: 'l', customWidthPct: 50, customHeightPx: 380 },
      media: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
      topics: { span: 2, height: 'm', customWidthPct: 50, customHeightPx: 280 },
    }),
  },
];

export function loadDashboardProfiles(): DashboardProfile[] {
  try {
    const raw = localStorage.getItem(PROFILES_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    const validIds = new Set<DashboardWidgetId>(DASHBOARD_WIDGET_REGISTRY.map((w) => w.id));
    return parsed
      .filter((p) => p && typeof p.name === 'string' && Array.isArray(p.layout))
      .slice(0, 6)
      .map((p, idx) => ({
        id: String(p.id || `prof_${idx}`),
        name: String(p.name).trim().slice(0, 32) || 'Özel Pano',
        layout: (p.layout as DashboardWidgetConfig[]).filter((w) => w && validIds.has(w.id)),
      }));
  } catch {
    return [];
  }
}

export function saveDashboardProfile(name: string, layout: DashboardWidgetConfig[]): DashboardProfile[] {
  const cleanName = name.trim().slice(0, 32);
  if (!cleanName) return loadDashboardProfiles();
  const existing = loadDashboardProfiles();
  const entry: DashboardProfile = {
    id: `prof_${Date.now().toString(36)}`,
    name: cleanName,
    layout: layout.map((w) => ({ ...w })),
  };
  const next = [entry, ...existing.filter((p) => p.name.toLowerCase() !== cleanName.toLowerCase())].slice(0, 6);
  try {
    localStorage.setItem(PROFILES_KEY, JSON.stringify(next));
  } catch {
    // ignore storage errors
  }
  return next;
}

export function deleteDashboardProfile(id: string): DashboardProfile[] {
  const next = loadDashboardProfiles().filter((p) => p.id !== id);
  try {
    localStorage.setItem(PROFILES_KEY, JSON.stringify(next));
  } catch {
    // ignore storage errors
  }
  return next;
}

