import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  BarChart3,
  Calculator,
  CalendarDays,
  Check,
  CheckSquare,
  ChevronLeft,
  ChevronRight,
  Clock,
  CloudSun,
  Cpu,
  Disc3,
  Flag,
  Flame,
  GripVertical,
  Headphones,
  Hourglass,
  Layers,
  LayoutTemplate,
  LucideIcon,
  MoonStar,
  Pause,
  Play,
  Plus,
  RotateCcw,
  Save,
  SlidersHorizontal,
  Sparkles,
  Target,
  Timer,
  Trash2,
  Trophy,
  X,
} from 'lucide-react';
import {
  CalendarEvent,
  ClockData,
  CountdownData,
  DailyLogMap,
  StopwatchData,
  WorkBreakData,
} from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import {
  BUILTIN_DASHBOARD_PRESETS,
  DASHBOARD_WIDGET_REGISTRY,
  DashboardProfile,
  DashboardWidgetConfig,
  DashboardWidgetHeight,
  DashboardWidgetId,
  DashboardWidgetSpan,
  HEIGHT_PX,
  defaultDashboardLayout,
  deleteDashboardProfile,
  getWidgetMeta,
  loadDashboardLayout,
  loadDashboardProfiles,
  moveWidgetInLayout,
  saveDashboardLayout,
  saveDashboardProfile,
  shiftVisibleWidget,
} from '../lib/dashboardLayout';
import * as DailyLog from '../lib/DailyLog.js';
import * as Strings from '../lib/Strings.js';
import { INTENTIONS_EVENT, PriorityItem, loadTodayIntention } from '../lib/intentionsStore';
import { SYNC_EVENTS } from '../lib/syncEvents';
import { ClockView } from './ClockView';
import { CalendarView } from './CalendarView';
import { CountdownView } from './CountdownView';
import { WorkBreakView } from './WorkBreakView';
import { NotyDeck } from './NotyDeck';
import { WeatherWidget } from './widgets/WeatherWidget';
import { PrayerTimesWidget } from './widgets/PrayerTimesWidget';
import { CalculatorWidget } from './widgets/CalculatorWidget';
import { AmbientSoundWidget } from './widgets/AmbientSoundWidget';
import { MediaControlWidget } from './widgets/MediaControlWidget';
import { GoalsWidget } from './widgets/GoalsWidget';
import { IntentionsWidget } from './widgets/IntentionsWidget';
import { TopicsWidget } from './widgets/TopicsWidget';
import { QuestionCounterWidget } from './widgets/QuestionCounterWidget';
import { SystemMonitorWidget } from './widgets/SystemMonitorWidget';

interface DashboardViewProps {
  clockData: ClockData;
  countdownData: CountdownData;
  wbData: WorkBreakData;
  stopwatchData: StopwatchData;
  dailyLog: DailyLogMap;
  dailyGoalHours: number;
  weeklyGoalHours: number;
  showMilliseconds: boolean;
  showProgress: boolean;
  flipDigits: boolean;
  calendarEvents: CalendarEvent[];
  showOfficial: boolean;
  showSpecial: boolean;
  lang: 'tr' | 'en';
  subjects: string[];
  activeSubject: string;
  dailyQuestionGoal: number;
  onChangeDailyQuestionGoal?: (goal: number) => void;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onAddCalendarEvent: (y: number, m: number, d: number, title: string, yearly: boolean) => void;
  onRemoveCalendarEvent: (id: string) => void;
  onWbMode: (pomodoro: boolean) => void;
  onWbToggle: () => void;
  onWbPause: () => void;
  onWbReset: () => void;
  onStopwatchStart: () => void;
  onStopwatchPause: () => void;
  onStopwatchReset: () => void;
  onStopwatchLap: () => void;
}

const WIDGET_ICONS: Record<DashboardWidgetId, LucideIcon> = {
  clock: Clock,
  countdown: Hourglass,
  today: Flame,
  focus: Target,
  calendar: CalendarDays,
  tasks: CheckSquare,
  stopwatch: Timer,
  progress: BarChart3,
  weather: CloudSun,
  prayer: MoonStar,
  calculator: Calculator,
  ambient: Headphones,
  media: Disc3,
  goals: Trophy,
  intentions: Sparkles,
  topics: Layers,
  questions: Check,
  system: Cpu,
};

const HEIGHT_ORDER: DashboardWidgetHeight[] = ['s', 'm', 'l'];

const GoalRing: React.FC<{ ratio: number; theme: ThemePalette }> = ({ ratio, theme }) => {
  const clamped = Math.max(0, Math.min(1, ratio));
  const r = 34;
  const c = 2 * Math.PI * r;
  const offset = c * (1 - clamped);

  return (
    <svg width={84} height={84} viewBox="0 0 84 84" style={{ flexShrink: 0 }}>
      <circle cx={42} cy={42} r={r} fill="none" stroke={theme.rowAlt} strokeWidth={8} />
      <circle
        cx={42}
        cy={42}
        r={r}
        fill="none"
        stroke={theme.accentColor}
        strokeWidth={8}
        strokeDasharray={c}
        strokeDashoffset={offset}
        strokeLinecap="round"
        transform="rotate(-90 42 42)"
        style={{ transition: 'stroke-dashoffset 250ms ease' }}
      />
      <text
        x={42}
        y={46}
        textAnchor="middle"
        fill={theme.textPrimary}
        fontSize={16}
        fontWeight={700}
        fontFamily="ui-monospace, SFMono-Regular, monospace"
      >
        {Math.round(clamped * 100)}%
      </text>
    </svg>
  );
};

export const DashboardView: React.FC<DashboardViewProps> = (props) => {
  const { theme, tr, dailyLog, dailyGoalHours, weeklyGoalHours, stopwatchData } = props;

  const [layout, setLayout] = useState<DashboardWidgetConfig[]>(() => loadDashboardLayout());
  const [editing, setEditing] = useState(false);
  const [customProfiles, setCustomProfiles] = useState<DashboardProfile[]>(() => loadDashboardProfiles());
  const [savingProfile, setSavingProfile] = useState(false);
  const [profileNameDraft, setProfileNameDraft] = useState('');
  const [draggedId, setDraggedId] = useState<DashboardWidgetId | null>(null);
  const [dragOverId, setDragOverId] = useState<DashboardWidgetId | null>(null);
  const [resizingId, setResizingId] = useState<DashboardWidgetId | null>(null);
  const [todayTodos, setTodayTodos] = useState<PriorityItem[]>(() =>
    loadTodayIntention()
      .priorities.filter((p) => !p.done)
      .sort((a, b) => ((a.pinned === true) === (b.pinned === true) ? 0 : a.pinned ? -1 : 1))
      .slice(0, 3)
  );

  useEffect(() => {
    const sync = () => {
      setTodayTodos(
        loadTodayIntention()
          .priorities.filter((p) => !p.done)
          .sort((a, b) => ((a.pinned === true) === (b.pinned === true) ? 0 : a.pinned ? -1 : 1))
          .slice(0, 3)
      );
    };
    window.addEventListener(INTENTIONS_EVENT, sync);
    return () => window.removeEventListener(INTENTIONS_EVENT, sync);
  }, []);

  const gridRef = useRef<HTMLDivElement>(null);
  const activeDragRef = useRef<{
    id: DashboardWidgetId;
    mode: 'e' | 's' | 'se';
    startX: number;
    startY: number;
    startWidthPx: number;
    startHeightPx: number;
    containerWidth: number;
    cardElement: HTMLElement;
    badgeElement: HTMLElement | null;
    currentPct: number;
    currentHeightPx: number;
  } | null>(null);

  useEffect(() => {
    saveDashboardLayout(layout);
  }, [layout]);

  useEffect(() => {
    const onHydrated = () => {
      const fresh = loadDashboardLayout();
      setLayout((prev) => (JSON.stringify(prev) === JSON.stringify(fresh) ? prev : fresh));
    };
    window.addEventListener(SYNC_EVENTS.LAYOUT_HYDRATED, onHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.LAYOUT_HYDRATED, onHydrated);
  }, []);

  const visibleWidgets = useMemo(() => layout.filter((w) => w.visible), [layout]);
  const hiddenWidgets = useMemo(
    () =>
      DASHBOARD_WIDGET_REGISTRY.filter((meta) => {
        const cfg = layout.find((w) => w.id === meta.id);
        return !cfg || !cfg.visible;
      }),
    [layout]
  );

  // Derived data for Today and Progress widgets
  const todaySeconds = DailyLog.workSeconds(dailyLog, DailyLog.dayKey(new Date()));
  const hm = DailyLog.formatHM(todaySeconds);
  const goalRatio = todaySeconds / (Math.max(1, dailyGoalHours) * 3600);
  const streak = DailyLog.streak(dailyLog, new Date(), 600);
  const week = useMemo(() => DailyLog.weekStats(dailyLog, new Date(), 7), [dailyLog]);
  const weekHours = week.reduce((s, d) => s + d.hours, 0);
  const weekChartMax = Math.max(dailyGoalHours, ...week.map((d) => d.hours)) * 1.1;

  const setWidgetVisible = (id: DashboardWidgetId, visible: boolean) => {
    setLayout((prev) => prev.map((w) => (w.id === id ? { ...w, visible } : w)));
  };

  const getWidgetWidthStyle = (w: DashboardWidgetConfig): string => {
    let pct = w.customWidthPct;
    if (typeof pct !== 'number') {
      pct = w.span === 1 ? 25 : w.span === 2 ? 50 : w.span === 3 ? 75 : 100;
    }
    pct = Math.max(15, Math.min(100, Math.round(pct * 10) / 10));
    if (pct >= 99) return '100%';
    const gapDeduction = (10 * (100 - pct)) / 100;
    return `calc(${pct}% - ${gapDeduction.toFixed(2)}px)`;
  };

  const getWidgetHeightPx = (w: DashboardWidgetConfig): number => {
    if (typeof w.customHeightPx === 'number') {
      return Math.max(120, Math.min(850, Math.round(w.customHeightPx)));
    }
    return HEIGHT_PX[w.height] || 280;
  };

  const setWidgetWidth = (id: DashboardWidgetId, pct: number) => {
    setLayout((prev) =>
      prev.map((w) =>
        w.id === id
          ? {
              ...w,
              customWidthPct: pct,
              span: pct <= 25 ? 1 : pct <= 50 ? 2 : pct <= 75 ? 3 : 4,
            }
          : w
      )
    );
  };

  const setWidgetSize = (id: DashboardWidgetId, pct: number, heightPx: number) => {
    setLayout((prev) =>
      prev.map((w) =>
        w.id === id
          ? {
              ...w,
              customWidthPct: pct,
              customHeightPx: heightPx,
              span: pct <= 25 ? 1 : pct <= 50 ? 2 : pct <= 75 ? 3 : 4,
            }
          : w
      )
    );
  };

  const adjustWidgetWidth = (id: DashboardWidgetId, deltaPct: number) => {
    setLayout((prev) =>
      prev.map((w) => {
        if (w.id !== id) return w;
        const curPct = w.customWidthPct || (w.span === 1 ? 25 : w.span === 2 ? 50 : w.span === 3 ? 75 : 100);
        const nextPct = Math.max(15, Math.min(100, Math.round((curPct + deltaPct) * 10) / 10));
        return {
          ...w,
          customWidthPct: nextPct,
          span: nextPct <= 25 ? 1 : nextPct <= 50 ? 2 : nextPct <= 75 ? 3 : 4,
        };
      })
    );
  };

  const adjustWidgetHeight = (id: DashboardWidgetId, deltaPx: number) => {
    setLayout((prev) =>
      prev.map((w) => {
        if (w.id !== id) return w;
        const curH = getWidgetHeightPx(w);
        const nextH = Math.max(120, Math.min(850, curH + deltaPx));
        return { ...w, customHeightPx: nextH };
      })
    );
  };

  const handleResetLayout = () => {
    setLayout(defaultDashboardLayout());
  };

  // Ultra-smooth zero-lag direct DOM pointer resize
  const startResize = (e: React.PointerEvent, w: DashboardWidgetConfig, mode: 'e' | 's' | 'se' = 'se') => {
    e.preventDefault();
    e.stopPropagation();
    const cardEl = (e.currentTarget.closest('.pano-grid-item') as HTMLElement) || null;
    if (!cardEl || !gridRef.current) return;

    const rect = cardEl.getBoundingClientRect();
    const containerW = gridRef.current.getBoundingClientRect().width || 800;
    const initialPct = w.customWidthPct || (w.span === 1 ? 25 : w.span === 2 ? 50 : w.span === 3 ? 75 : 100);
    const initialH = getWidgetHeightPx(w);

    activeDragRef.current = {
      id: w.id,
      mode,
      startX: e.clientX,
      startY: e.clientY,
      startWidthPx: rect.width,
      startHeightPx: rect.height,
      containerWidth: containerW,
      cardElement: cardEl,
      badgeElement: cardEl.querySelector('.pano-dim-badge') as HTMLElement | null,
      currentPct: initialPct,
      currentHeightPx: initialH,
    };

    try {
      (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    } catch {
      // ignore
    }

    setResizingId(w.id);
  };

  const onResizeHandleMove = (e: React.PointerEvent) => {
    const drag = activeDragRef.current;
    if (!drag) return;
    e.preventDefault();

    const dx = e.clientX - drag.startX;
    const dy = e.clientY - drag.startY;

    if (drag.mode === 'e' || drag.mode === 'se') {
      const nextWidthPx = Math.max(130, Math.min(drag.containerWidth, drag.startWidthPx + dx));
      const nextPct = Math.max(15, Math.min(100, Math.round((nextWidthPx / drag.containerWidth) * 100)));
      drag.currentPct = nextPct;
      if (nextPct >= 99) {
        drag.cardElement.style.width = '100%';
      } else {
        const gapDeduction = (10 * (100 - nextPct)) / 100;
        drag.cardElement.style.width = `calc(${nextPct}% - ${gapDeduction.toFixed(2)}px)`;
      }
    }

    if (drag.mode === 's' || drag.mode === 'se') {
      const nextHeightPx = Math.max(120, Math.min(850, Math.round(drag.startHeightPx + dy)));
      drag.currentHeightPx = nextHeightPx;
      drag.cardElement.style.height = `${nextHeightPx}px`;
    }

    if (drag.badgeElement) {
      drag.badgeElement.textContent = `${drag.currentPct}% · ${drag.currentHeightPx}px`;
      drag.badgeElement.style.display = 'block';
    }
  };

  const onResizeHandleUp = (e: React.PointerEvent) => {
    const drag = activeDragRef.current;
    if (!drag) return;

    try {
      (e.currentTarget as HTMLElement).releasePointerCapture(e.pointerId);
    } catch {
      // ignore
    }

    const finalPct = drag.currentPct;
    const finalH = drag.currentHeightPx;
    const targetId = drag.id;

    if (drag.badgeElement) {
      drag.badgeElement.style.display = 'none';
    }

    activeDragRef.current = null;
    setResizingId(null);

    setLayout((prev) =>
      prev.map((item) =>
        item.id === targetId
          ? {
              ...item,
              customWidthPct: finalPct,
              customHeightPx: finalH,
              span: finalPct <= 25 ? 1 : finalPct <= 50 ? 2 : finalPct <= 75 ? 3 : 4,
            }
          : item
      )
    );
  };

  const heightLabel = (h: DashboardWidgetHeight) =>
    h === 's' ? tr('Short') : h === 'm' ? tr('Medium') : tr('Tall');

  const formatHM = (hours: number) => {
    const t = DailyLog.formatHM(hours * 3600);
    return tr('%1h %2m', t.h, t.m);
  };

  const renderWidgetContent = (w: DashboardWidgetConfig) => {
    switch (w.id) {
      case 'clock':
        return (
          <div style={{ height: '100%', width: '100%', overflow: 'hidden' }}>
            <ClockView clockData={props.clockData} flipDigits={props.flipDigits} compact theme={theme} tr={tr} />
          </div>
        );

      case 'countdown':
        return (
          <div style={{ height: '100%', borderRadius: 10, background: theme.subCardBg, border: `1px solid ${theme.cardBorder}`, padding: 12, display: 'flex', flexDirection: 'column', justifyContent: 'center' }}>
            <CountdownView
              timeData={props.countdownData}
              showMilliseconds={props.showMilliseconds}
              showProgress={props.showProgress}
              flipDigits={props.flipDigits}
              compact
              theme={theme}
              tr={tr}
            />
          </div>
        );

      case 'today':
        return (
          <div
            style={{
              height: '100%',
              borderRadius: 10,
              background: theme.subCardBg,
              border: `1px solid ${theme.cardBorder}`,
              padding: 12,
              display: 'flex',
              flexDirection: 'column',
              gap: 10,
              overflowY: 'auto',
            }}
          >
            <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
              {tr('TODAY')}
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap' }}>
              <GoalRing ratio={goalRatio} theme={theme} />
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
                <span style={{ color: theme.textPrimary, fontSize: 19, fontWeight: 700 }}>
                  {tr('%1h %2m', hm.h, hm.m)}
                </span>
                <span style={{ color: theme.textMuted, fontSize: 11 }}>{tr('goal %1 hours', dailyGoalHours)}</span>
                <span style={{ color: theme.accentColor, fontSize: 11, fontWeight: 700 }}>
                  {tr('%1 day streak', streak)}
                </span>
              </div>
            </div>
            {todayTodos.length > 0 && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 4, marginTop: 2 }}>
                {todayTodos.map((s) => (
                  <div key={s.id} style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 12 }}>
                    <span style={{ color: theme.accentColor }}>{s.pinned ? '★' : '•'}</span>
                    <span
                      style={{
                        color: theme.textPrimary,
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                      }}
                    >
                      {s.text}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        );

      case 'focus':
        return (
          <WorkBreakView
            wbData={props.wbData}
            flipDigits={props.flipDigits}
            compact
            theme={theme}
            tr={tr}
            onMode={props.onWbMode}
            onToggle={props.onWbToggle}
            onPause={props.onWbPause}
            onReset={props.onWbReset}
          />
        );

      case 'calendar':
        return (
          <CalendarView
            clockData={props.clockData}
            events={props.calendarEvents}
            showOfficial={props.showOfficial}
            showSpecial={props.showSpecial}
            lang={props.lang}
            compact
            theme={theme}
            tr={tr}
            onAdd={props.onAddCalendarEvent}
            onRemove={props.onRemoveCalendarEvent}
          />
        );

      case 'tasks':
        return (
          <div
            style={{
              height: '100%',
              borderRadius: 10,
              background: theme.subCardBg,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              padding: 8,
              display: 'flex',
              flexDirection: 'column',
              overflow: 'hidden',
            }}
          >
            <NotyDeck lang={props.lang} compact theme={theme} tr={tr} />
          </div>
        );

      case 'stopwatch':
        return (
          <div
            style={{
              height: '100%',
              borderRadius: 10,
              background: theme.subCardBg,
              border: `1px solid ${theme.cardBorder}`,
              padding: 12,
              display: 'flex',
              flexDirection: 'column',
              gap: 10,
              overflowY: 'auto',
            }}
          >
            <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
              {tr('STOPWATCH')}
            </div>
            <div style={{ display: 'flex', alignItems: 'baseline', justifyContent: 'center', padding: '6px 0' }}>
              <span
                className="tabular"
                style={{
                  color: theme.textPrimary,
                  fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                  fontWeight: 700,
                  fontSize: stopwatchData.hasHours ? 'clamp(20px, 6.2vw, 28px)' : 'clamp(24px, 7.8vw, 34px)',
                  lineHeight: 1,
                }}
              >
                {stopwatchData.hasHours ? `${stopwatchData.hours}:` : ''}
                {stopwatchData.minutes}:{stopwatchData.seconds}
              </span>
              <span
                className="tabular"
                style={{
                  color: theme.accentColor,
                  fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                  fontWeight: 700,
                  fontSize: 'clamp(14px, 4.5vw, 20px)',
                  marginLeft: 2,
                }}
              >
                .{stopwatchData.hundredths}
              </span>
            </div>

            <div style={{ display: 'flex', gap: 6 }}>
              <button
                type="button"
                onClick={stopwatchData.running ? props.onStopwatchPause : props.onStopwatchStart}
                style={{
                  flex: 1,
                  height: 30,
                  borderRadius: 7,
                  border: 'none',
                  background: stopwatchData.running ? theme.dangerBg : theme.successBg,
                  color: stopwatchData.running ? theme.onDangerFg : theme.onAccentFg,
                  fontSize: 10.5,
                  fontWeight: 700,
                  display: 'inline-flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 4,
                  cursor: 'pointer',
                }}
              >
                {stopwatchData.running ? <Pause size={12} /> : <Play size={12} />}
                {stopwatchData.running ? tr('PAUSE') : tr('START')}
              </button>
              <button
                type="button"
                disabled={!stopwatchData.running}
                onClick={props.onStopwatchLap}
                style={{
                  height: 30,
                  padding: '0 10px',
                  borderRadius: 7,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.buttonFg,
                  opacity: stopwatchData.running ? 1 : 0.45,
                  cursor: stopwatchData.running ? 'pointer' : 'not-allowed',
                  display: 'grid',
                  placeItems: 'center',
                }}
                title={tr('LAP')}
              >
                <Flag size={12} />
              </button>
              <button
                type="button"
                onClick={props.onStopwatchReset}
                style={{
                  height: 30,
                  padding: '0 10px',
                  borderRadius: 7,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textSecondary,
                  cursor: 'pointer',
                  display: 'grid',
                  placeItems: 'center',
                }}
                title={tr('RESET')}
              >
                <RotateCcw size={12} />
              </button>
            </div>

            {stopwatchData.laps.length > 0 && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2, marginTop: 2 }}>
                {stopwatchData.laps.slice(0, 3).map((lap) => (
                  <div
                    key={lap.lapNumber}
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      fontSize: 11,
                      padding: '3px 6px',
                      borderRadius: 5,
                      background: theme.rowAlt,
                      fontFamily: 'ui-monospace, SFMono-Regular, monospace',
                    }}
                  >
                    <span style={{ color: theme.textMuted }}>{tr('Lap %1', lap.lapNumber)}</span>
                    <span className="tabular" style={{ color: theme.textPrimary, fontWeight: 700 }}>
                      {lap.totalTime}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        );

      case 'progress':
        return (
          <div
            style={{
              height: '100%',
              borderRadius: 10,
              background: theme.subCardBg,
              border: `1px solid ${theme.cardBorder}`,
              padding: 12,
              display: 'flex',
              flexDirection: 'column',
              gap: 8,
              overflow: 'hidden',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
              <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
                {tr('WEEKLY WORK TIME')}
              </span>
              <span className="tabular" style={{ fontSize: 11, color: theme.accentColor, fontWeight: 700 }}>
                {tr('%1 day streak', streak)}
              </span>
            </div>
            <div style={{ display: 'flex', alignItems: 'baseline', gap: 8, flexWrap: 'wrap' }}>
              <span style={{ color: theme.textPrimary, fontSize: 18, fontWeight: 700 }}>{formatHM(weekHours)}</span>
              <span style={{ color: theme.textMuted, fontSize: 10.5 }}>
                {tr('goal %1 hours', weeklyGoalHours)} · {Math.round((weekHours / Math.max(1, weeklyGoalHours)) * 100)}%
              </span>
            </div>
            <div style={{ flex: 1, minHeight: 80, display: 'flex', alignItems: 'flex-end', gap: 6, paddingTop: 6 }}>
              {week.map((day) => {
                const pct = day.hours <= 0 ? 0 : Math.max(4, Math.min(100, (day.hours / weekChartMax) * 100));
                return (
                  <div
                    key={day.key}
                    title={`${day.key}: ${formatHM(day.hours)}`}
                    style={{
                      flex: 1,
                      height: '100%',
                      display: 'flex',
                      flexDirection: 'column',
                      justifyContent: 'flex-end',
                      alignItems: 'center',
                      gap: 4,
                    }}
                  >
                    <div
                      style={{
                        width: '70%',
                        maxWidth: 32,
                        height: `${pct}%`,
                        minHeight: day.hours > 0 ? 4 : 0,
                        borderRadius: 4,
                        background: theme.accentColor,
                        opacity: day.isToday ? 1 : 0.6,
                      }}
                    />
                    <span
                      style={{
                        fontSize: 9.5,
                        fontWeight: day.isToday ? 700 : 500,
                        color: day.isToday ? theme.textPrimary : theme.textMuted,
                      }}
                    >
                      {Strings.weekdayShort(props.lang, day.weekday)}
                    </span>
                  </div>
                );
              })}
            </div>
          </div>
        );

      case 'weather':
        return <WeatherWidget lang={props.lang} theme={theme} tr={tr} />;

      case 'prayer':
        return <PrayerTimesWidget lang={props.lang} theme={theme} tr={tr} />;

      case 'calculator':
        return <CalculatorWidget theme={theme} tr={tr} />;

      case 'ambient':
        return <AmbientSoundWidget theme={theme} tr={tr} />;

      case 'media':
        return <MediaControlWidget theme={theme} tr={tr} />;

      case 'goals':
        return <GoalsWidget theme={theme} tr={tr} />;

      case 'intentions':
        return <IntentionsWidget theme={theme} tr={tr} />;

      case 'topics':
        return (
          <TopicsWidget
            theme={theme}
            tr={tr}
            subjects={props.subjects}
            activeSubject={props.activeSubject}
            onAddCalendarEvent={(dateKey, title) => {
              const m = dateKey.match(/^(\d{4})-(\d{2})-(\d{2})$/);
              if (!m) return;
              props.onAddCalendarEvent(parseInt(m[1], 10), parseInt(m[2], 10), parseInt(m[3], 10), title, false);
            }}
          />
        );

      case 'questions':
        return (
          <QuestionCounterWidget
            theme={theme}
            tr={tr}
            subjects={props.subjects}
            activeSubject={props.activeSubject}
            dailyQuestionGoal={props.dailyQuestionGoal}
            onChangeDailyGoal={props.onChangeDailyQuestionGoal}
          />
        );

      case 'system':
        return <SystemMonitorWidget theme={theme} tr={tr} />;
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10, height: '100%' }}>
      {/* Top Pano bar */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
          <LayoutTemplate size={13} color={theme.textMuted} />
          {[...BUILTIN_DASHBOARD_PRESETS, ...customProfiles].map((prof) => {
            const matches =
              JSON.stringify(prof.layout.map((w) => [w.id, w.visible])) ===
              JSON.stringify(layout.map((w) => [w.id, w.visible]));
            return (
              <div key={prof.id} style={{ display: 'inline-flex', alignItems: 'center', gap: 2 }}>
                <button
                  type="button"
                  onClick={() => setLayout(prof.layout.map((w) => ({ ...w })))}
                  style={{
                    height: 25,
                    padding: '0 9px',
                    borderRadius: 6,
                    border: `1px solid ${matches ? rgbaFromHex(theme.accentColor, 0.45) : theme.cardBorder}`,
                    background: matches ? rgbaFromHex(theme.accentColor, 0.14) : theme.buttonBg,
                    color: matches ? theme.accentColor : theme.textSecondary,
                    fontSize: 10.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {prof.name}
                </button>
                {!prof.builtin && editing && (
                  <button
                    type="button"
                    onClick={() => setCustomProfiles(deleteDashboardProfile(prof.id))}
                    title={tr('Delete')}
                    style={{
                      width: 20,
                      height: 20,
                      borderRadius: 5,
                      border: 'none',
                      background: 'transparent',
                      color: theme.textMuted,
                      display: 'grid',
                      placeItems: 'center',
                      cursor: 'pointer',
                    }}
                  >
                    <Trash2 size={11} />
                  </button>
                )}
              </div>
            );
          })}

          {savingProfile ? (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (!profileNameDraft.trim()) return;
                setCustomProfiles(saveDashboardProfile(profileNameDraft, layout));
                setProfileNameDraft('');
                setSavingProfile(false);
              }}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
            >
              <input
                autoFocus
                type="text"
                value={profileNameDraft}
                onChange={(e) => setProfileNameDraft(e.target.value)}
                placeholder={tr('Profile name...')}
                maxLength={32}
                style={{
                  height: 25,
                  width: 115,
                  padding: '0 7px',
                  borderRadius: 6,
                  border: `1px solid ${theme.accentColor}`,
                  background: theme.buttonBg,
                  color: theme.textPrimary,
                  fontSize: 11,
                  outline: 'none',
                }}
              />
              <button
                type="submit"
                style={{
                  height: 25,
                  padding: '0 8px',
                  borderRadius: 6,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  fontSize: 10.5,
                  fontWeight: 700,
                  cursor: 'pointer',
                }}
              >
                {tr('Save')}
              </button>
              <button
                type="button"
                onClick={() => setSavingProfile(false)}
                style={{
                  height: 25,
                  width: 24,
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textMuted,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                <X size={11} />
              </button>
            </form>
          ) : (
            <button
              type="button"
              onClick={() => setSavingProfile(true)}
              title={tr('Save current layout as profile')}
              style={{
                height: 25,
                padding: '0 8px',
                borderRadius: 6,
                border: `1px dashed ${theme.cardBorder}`,
                background: 'transparent',
                color: theme.textMuted,
                fontSize: 10.5,
                fontWeight: 600,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 4,
                cursor: 'pointer',
              }}
            >
              <Save size={11} />
              {tr('Save profile')}
            </button>
          )}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          {editing && (
            <button
              type="button"
              onClick={handleResetLayout}
              style={{
                height: 28,
                padding: '0 10px',
                borderRadius: 7,
                border: `1px solid ${theme.cardBorder}`,
                background: theme.buttonBg,
                color: theme.textSecondary,
                fontSize: 11,
                fontWeight: 600,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                cursor: 'pointer',
              }}
            >
              <RotateCcw size={12} />
              {tr('Reset layout')}
            </button>
          )}

          <button
            type="button"
            onClick={() => setEditing((v) => !v)}
            style={{
              height: 28,
              padding: '0 11px',
              borderRadius: 7,
              border: `1px solid ${editing ? theme.accentColor : theme.cardBorder}`,
              background: editing ? theme.accentColor : theme.buttonBg,
              color: editing ? theme.onAccentFg : theme.textPrimary,
              fontSize: 11,
              fontWeight: 700,
              display: 'inline-flex',
              alignItems: 'center',
              gap: 5,
              cursor: 'pointer',
            }}
          >
            {editing ? <Check size={13} /> : <SlidersHorizontal size={12} />}
            {editing ? tr('Done editing') : tr('Customize')}
          </button>
        </div>
      </div>

      {/* Add Widget Tray (only in Customize mode) */}
      {editing && (
        <div
          style={{
            borderRadius: 10,
            border: `1px solid ${rgbaFromHex(theme.accentColor, 0.3)}`,
            background: rgbaFromHex(theme.accentColor, 0.06),
            padding: 10,
            display: 'flex',
            flexDirection: 'column',
            gap: 8,
          }}
        >
          <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.12em', color: theme.accentColor, textTransform: 'uppercase' }}>
            {tr('Add widget')}
          </div>
          {hiddenWidgets.length === 0 ? (
            <div style={{ fontSize: 11.5, color: theme.textMuted }}>{tr('All widgets are visible')}</div>
          ) : (
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
              {hiddenWidgets.map((meta) => {
                const Icon = WIDGET_ICONS[meta.id];
                return (
                  <button
                    key={meta.id}
                    type="button"
                    onClick={() => setWidgetVisible(meta.id, true)}
                    title={tr(meta.descKey)}
                    style={{
                      height: 30,
                      padding: '0 10px',
                      borderRadius: 8,
                      border: `1px solid ${theme.cardBorder}`,
                      background: theme.subCardBg,
                      color: theme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: 600,
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: 6,
                      cursor: 'pointer',
                    }}
                  >
                    <Icon size={13} />
                    <span>{tr(meta.titleKey)}</span>
                    <Plus size={12} color={theme.accentColor} />
                  </button>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* Grid */}
      {visibleWidgets.length === 0 ? (
        <div
          style={{
            flex: 1,
            minHeight: 220,
            borderRadius: 12,
            border: `1px dashed ${theme.cardBorder}`,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 8,
            color: theme.textMuted,
            padding: 20,
            textAlign: 'center',
          }}
        >
          <div style={{ fontSize: 14, fontWeight: 700, color: theme.textPrimary }}>{tr('Dashboard is empty')}</div>
          <div style={{ fontSize: 12 }}>{tr('Add the widgets you want to see here.')}</div>
          <div style={{ display: 'flex', gap: 8, marginTop: 6 }}>
            <button
              type="button"
              onClick={() => setEditing(true)}
              style={{
                padding: '6px 12px',
                borderRadius: 7,
                border: 'none',
                background: theme.accentColor,
                color: theme.onAccentFg,
                fontSize: 11.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              {tr('Add widget')}
            </button>
            <button
              type="button"
              onClick={handleResetLayout}
              style={{
                padding: '6px 12px',
                borderRadius: 7,
                border: `1px solid ${theme.cardBorder}`,
                background: theme.buttonBg,
                color: theme.textPrimary,
                fontSize: 11.5,
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              {tr('Restore defaults')}
            </button>
          </div>
        </div>
      ) : (
        <div ref={gridRef} className="pano-grid">
          {visibleWidgets.map((w, idx) => {
            const meta = getWidgetMeta(w.id);
            const isResizing = resizingId === w.id;
            const wPct = Math.round(w.customWidthPct || (w.span === 1 ? 25 : w.span === 2 ? 50 : w.span === 3 ? 75 : 100));
            const hPx = getWidgetHeightPx(w);

            const toolBtn = (active = false): React.CSSProperties => ({
              height: 20,
              padding: '0 5px',
              borderRadius: 4,
              border: `1px solid ${active ? theme.accentColor : theme.cardBorder}`,
              background: active ? theme.accentColor : theme.buttonBg,
              color: active ? theme.onAccentFg : theme.textSecondary,
              fontSize: 9.5,
              fontWeight: 700,
              cursor: 'pointer',
              lineHeight: 1,
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
            });

            return (
              <div
                key={w.id}
                className="pano-grid-item"
                style={{
                  position: 'relative',
                  width: getWidgetWidthStyle(w),
                  height: `${hPx}px`,
                  minWidth: 130,
                  minHeight: 120,
                  borderRadius: 11,
                  display: 'flex',
                  flexDirection: 'column',
                  outline: editing
                    ? isResizing
                      ? `2px solid ${theme.accentColor}`
                      : `1.5px dashed ${rgbaFromHex(theme.accentColor, 0.45)}`
                    : 'none',
                  outlineOffset: editing ? 2 : 0,
                  transition: isResizing ? 'none' : 'box-shadow 140ms ease',
                }}
              >
                {/* Real-time dimension HUD badge during drag */}
                <div
                  className="pano-dim-badge"
                  style={{
                    display: isResizing ? 'block' : 'none',
                    position: 'absolute',
                    top: 6,
                    right: 6,
                    padding: '3px 7px',
                    borderRadius: 5,
                    background: 'rgba(0,0,0,0.85)',
                    border: `1px solid ${theme.accentColor}`,
                    color: theme.accentColor,
                    fontSize: 10,
                    fontWeight: 700,
                    fontFamily: 'ui-monospace, SFMono-Regular, monospace',
                    pointerEvents: 'none',
                    zIndex: 30,
                  }}
                >
                  {`${wPct}% · ${hPx}px`}
                </div>

                {/* Customize control bar overlay */}
                {editing && (
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      gap: 4,
                      padding: '4px 6px',
                      marginBottom: 4,
                      borderRadius: 8,
                      background: theme.subCardBg,
                      border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
                      fontSize: 10,
                      flexShrink: 0,
                      flexWrap: 'wrap',
                      zIndex: 10,
                    }}
                  >
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: 4, minWidth: 0 }}>
                      <GripVertical size={12} color={theme.accentColor} style={{ flexShrink: 0 }} />
                      <span
                        style={{
                          fontWeight: 700,
                          color: theme.textPrimary,
                          whiteSpace: 'nowrap',
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                          maxWidth: 80,
                        }}
                      >
                        {meta ? tr(meta.titleKey) : w.id}
                      </span>
                      <span
                        className="tabular"
                        style={{
                          fontSize: 9,
                          fontWeight: 700,
                          color: theme.accentColor,
                          padding: '1px 4px',
                          borderRadius: 3,
                          background: rgbaFromHex(theme.accentColor, 0.12),
                        }}
                      >
                        {wPct}% · {hPx}px
                      </span>
                    </div>

                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: 3, flexWrap: 'wrap' }}>
                      {/* Width quick buttons */}
                      <div className="pano-hide-mobile" style={{ display: 'inline-flex', gap: 2 }}>
                        <button type="button" onClick={() => setWidgetSize(w.id, 20, 160)} title={tr('1x1 Mini tile')} style={toolBtn(wPct <= 22 && hPx <= 170)}>
                          1x1
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 25)} title={tr('1/4 Width')} style={toolBtn(wPct === 25)}>
                          1/4
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 33.3)} title={tr('1/3 Width')} style={toolBtn(wPct >= 33 && wPct <= 34)}>
                          1/3
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 50)} title={tr('1/2 Width')} style={toolBtn(wPct === 50)}>
                          1/2
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 66.6)} title={tr('2/3 Width')} style={toolBtn(wPct >= 66 && wPct <= 67)}>
                          2/3
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 75)} title={tr('3/4 Width')} style={toolBtn(wPct === 75)}>
                          3/4
                        </button>
                        <button type="button" onClick={() => setWidgetWidth(w.id, 100)} title={tr('Full Width')} style={toolBtn(wPct === 100)}>
                          {tr('Full')}
                        </button>
                        <button type="button" onClick={() => adjustWidgetWidth(w.id, -2)} title={tr('Width −2%')} style={toolBtn()}>
                          −
                        </button>
                        <button type="button" onClick={() => adjustWidgetWidth(w.id, 2)} title={tr('Width +2%')} style={toolBtn()}>
                          +
                        </button>
                      </div>

                      {/* Height quick buttons */}
                      <div className="pano-hide-mobile" style={{ display: 'inline-flex', gap: 2 }}>
                        <button type="button" onClick={() => setLayout((prev) => prev.map((item) => (item.id === w.id ? { ...item, customHeightPx: 190, height: 's' } : item)))} style={toolBtn(hPx <= 210)}>
                          {tr('Short')}
                        </button>
                        <button type="button" onClick={() => setLayout((prev) => prev.map((item) => (item.id === w.id ? { ...item, customHeightPx: 280, height: 'm' } : item)))} style={toolBtn(hPx > 210 && hPx <= 330)}>
                          {tr('Medium')}
                        </button>
                        <button type="button" onClick={() => setLayout((prev) => prev.map((item) => (item.id === w.id ? { ...item, customHeightPx: 390, height: 'l' } : item)))} style={toolBtn(hPx > 330)}>
                          {tr('Tall')}
                        </button>
                        <button type="button" onClick={() => adjustWidgetHeight(w.id, -20)} title={tr('Height −20px')} style={toolBtn()}>
                          ↕−
                        </button>
                        <button type="button" onClick={() => adjustWidgetHeight(w.id, 20)} title={tr('Height +20px')} style={toolBtn()}>
                          ↕+
                        </button>
                      </div>

                      {/* Reorder left/right */}
                      <button
                        type="button"
                        disabled={idx === 0}
                        title={tr('Move left')}
                        onClick={() => setLayout((prev) => shiftVisibleWidget(prev, w.id, -1))}
                        style={{
                          width: 19,
                          height: 19,
                          borderRadius: 4,
                          border: 'none',
                          background: theme.buttonBg,
                          color: theme.textSecondary,
                          opacity: idx === 0 ? 0.35 : 1,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: idx === 0 ? 'default' : 'pointer',
                        }}
                      >
                        <ChevronLeft size={11} />
                      </button>
                      <button
                        type="button"
                        disabled={idx === visibleWidgets.length - 1}
                        title={tr('Move right')}
                        onClick={() => setLayout((prev) => shiftVisibleWidget(prev, w.id, 1))}
                        style={{
                          width: 19,
                          height: 19,
                          borderRadius: 4,
                          border: 'none',
                          background: theme.buttonBg,
                          color: theme.textSecondary,
                          opacity: idx === visibleWidgets.length - 1 ? 0.35 : 1,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: idx === visibleWidgets.length - 1 ? 'default' : 'pointer',
                        }}
                      >
                        <ChevronRight size={11} />
                      </button>

                      {/* Remove button */}
                      <button
                        type="button"
                        title={tr('Remove widget')}
                        onClick={() => setWidgetVisible(w.id, false)}
                        style={{
                          width: 19,
                          height: 19,
                          borderRadius: 4,
                          border: 'none',
                          background: 'rgba(239,68,68,0.16)',
                          color: '#f87171',
                          display: 'grid',
                          placeItems: 'center',
                          cursor: 'pointer',
                        }}
                      >
                        <X size={11} />
                      </button>
                    </div>
                  </div>
                )}

                {/* Widget body */}
                <div style={{ flex: 1, minHeight: 0, width: '100%', overflow: 'hidden', display: 'flex', flexDirection: 'column' }}>
                  {renderWidgetContent(w)}
                </div>

                {/* Corner & Edge drag-to-resize handles (fluid 120fps direct pointer capture) */}
                {editing && (
                  <>
                    {/* Bottom-right diagonal corner handle */}
                    <div
                      className="pano-hide-mobile"
                      onPointerDown={(e) => startResize(e, w, 'se')}
                      onPointerMove={onResizeHandleMove}
                      onPointerUp={onResizeHandleUp}
                      title={tr('Drag corner to resize width & height')}
                      style={{
                        position: 'absolute',
                        right: 0,
                        bottom: 0,
                        width: 20,
                        height: 20,
                        cursor: 'nwse-resize',
                        touchAction: 'none',
                        zIndex: 25,
                        borderBottomRightRadius: 10,
                        background: `linear-gradient(135deg, transparent 40%, ${theme.accentColor} 40%, ${theme.accentColor} 55%, transparent 55%, transparent 70%, ${theme.accentColor} 70%)`,
                        opacity: 0.9,
                      }}
                    />
                    {/* Right edge width handle */}
                    <div
                      className="pano-hide-mobile"
                      onPointerDown={(e) => startResize(e, w, 'e')}
                      onPointerMove={onResizeHandleMove}
                      onPointerUp={onResizeHandleUp}
                      title={tr('Drag edge to resize width')}
                      style={{
                        position: 'absolute',
                        right: -3,
                        top: 24,
                        bottom: 24,
                        width: 9,
                        cursor: 'ew-resize',
                        touchAction: 'none',
                        zIndex: 24,
                      }}
                    />
                    {/* Bottom edge height handle */}
                    <div
                      className="pano-hide-mobile"
                      onPointerDown={(e) => startResize(e, w, 's')}
                      onPointerMove={onResizeHandleMove}
                      onPointerUp={onResizeHandleUp}
                      title={tr('Drag edge to resize height')}
                      style={{
                        position: 'absolute',
                        left: 24,
                        right: 24,
                        bottom: -3,
                        height: 9,
                        cursor: 'ns-resize',
                        touchAction: 'none',
                        zIndex: 24,
                      }}
                    />
                  </>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
