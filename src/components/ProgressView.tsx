import React, { useEffect, useMemo, useState } from 'react';
import { BookOpen, FileBarChart2, Plus, Trash2, TrendingUp } from 'lucide-react';
import { DailyLogMap } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import * as DailyLog from '../lib/DailyLog.js';
import * as Strings from '../lib/Strings.js';
import { INTENTIONS_EVENT, loadTodayIntention } from '../lib/intentionsStore';
import { loadNotyNotes } from '../lib/NoteStore';
import { SYNC_EVENTS } from '../lib/syncEvents';
import { WeeklyReportModal } from './WeeklyReportModal';
import {
  MockExamEntry,
  SubjectDailyLog,
  aggregateSubjectTotals,
  createExam,
  getSubjectColor,
  loadExams,
  saveExams,
} from '../lib/studyStore';

interface ProgressViewProps {
  dailyLog: DailyLogMap;
  dailyGoalHours: number;
  weeklyGoalHours: number;
  subjects: string[];
  subjectLog: SubjectDailyLog;
  examTargetNet?: number;
  onChangeTargetNet?: (target: number) => void;
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

function todayIso(): string {
  const d = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export const ProgressView: React.FC<ProgressViewProps> = ({
  dailyLog,
  dailyGoalHours,
  weeklyGoalHours,
  subjects,
  subjectLog,
  examTargetNet = 80,
  onChangeTargetNet,
  lang,
  theme,
  tr,
}) => {
  const heatWeeks = 15;
  const today = new Date();

  const [subjectRangeDays, setSubjectRangeDays] = useState<7 | 30>(7);
  const [reportOpen, setReportOpen] = useState(false);
  const [hoveredExamId, setHoveredExamId] = useState<string | null>(null);
  const [editingTarget, setEditingTarget] = useState(false);
  const [targetDraft, setTargetDraft] = useState(String(examTargetNet));

  useEffect(() => {
    setTargetDraft(String(examTargetNet));
  }, [examTargetNet]);

  const week = useMemo(() => DailyLog.weekStats(dailyLog, today, 7), [dailyLog]);
  const weekHours = week.reduce((s, d) => s + d.hours, 0);
  const chartMax = Math.max(dailyGoalHours, ...week.map((d) => d.hours)) * 1.1;
  const heat = useMemo(() => DailyLog.heat(dailyLog, today, heatWeeks), [dailyLog]);
  const streak = useMemo(() => DailyLog.streak(dailyLog, today, 600), [dailyLog]);

  const subjectTotals = useMemo(
    () => aggregateSubjectTotals(subjectLog, subjectRangeDays),
    [subjectLog, subjectRangeDays]
  );
  const subjectTotalSum = subjectTotals.reduce((acc, s) => acc + s.seconds, 0);

  // Mock Exams state
  const [exams, setExams] = useState<MockExamEntry[]>(() => loadExams());
  const [examName, setExamName] = useState('');
  const [examNet, setExamNet] = useState('');
  const [examDate, setExamDate] = useState(() => todayIso());
  const [examNote, setExamNote] = useState('');

  useEffect(() => {
    saveExams(exams);
  }, [exams]);

  useEffect(() => {
    const onExamsHydrated = () => {
      const fresh = loadExams();
      setExams((prev) => (JSON.stringify(prev) === JSON.stringify(fresh) ? prev : fresh));
    };
    window.addEventListener(SYNC_EVENTS.EXAMS_HYDRATED, onExamsHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.EXAMS_HYDRATED, onExamsHydrated);
  }, []);

  const handleAddExam = (e: React.FormEvent) => {
    e.preventDefault();
    const name = examName.trim();
    const netNum = parseFloat(examNet.replace(',', '.'));
    if (!name || !isFinite(netNum)) return;
    const entry = createExam(name, examDate || todayIso(), netNum, examNote);
    setExams((prev) => [entry, ...prev].sort((a, b) => (b.date || '').localeCompare(a.date || '')));
    setExamName('');
    setExamNet('');
    setExamNote('');
  };

  const handleDeleteExam = (id: string) => {
    setExams((prev) => prev.filter((x) => x.id !== id));
  };

  const avgNet = exams.length > 0 ? exams.reduce((a, b) => a + b.net, 0) / exams.length : 0;
  const bestNet = exams.length > 0 ? Math.max(...exams.map((x) => x.net)) : 0;
  const chronoExams = useMemo(
    () =>
      exams
        .slice()
        .sort((a, b) => (a.date || '').localeCompare(b.date || '')),
    [exams]
  );
  const latestExam = chronoExams.length > 0 ? chronoExams[chronoExams.length - 1] : null;
  const prevExam = chronoExams.length > 1 ? chronoExams[chronoExams.length - 2] : null;
  const examDelta = latestExam && prevExam ? latestExam.net - prevExam.net : null;

  const commitTargetNet = () => {
    setEditingTarget(false);
    const val = Math.max(0, Math.min(1000, Math.round((Number(targetDraft) || examTargetNet) * 10) / 10));
    setTargetDraft(String(val));
    onChangeTargetNet?.(val);
  };

  const [intentionTick, setIntentionTick] = useState(0);
  useEffect(() => {
    const onIntention = () => setIntentionTick((n) => n + 1);
    window.addEventListener(INTENTIONS_EVENT, onIntention);
    window.addEventListener(SYNC_EVENTS.NOTES_HYDRATED, onIntention);
    return () => {
      window.removeEventListener(INTENTIONS_EVENT, onIntention);
      window.removeEventListener(SYNC_EVENTS.NOTES_HYDRATED, onIntention);
    };
  }, []);

  const intentionStats = useMemo(() => {
    const data = loadTodayIntention();
    const total = data.priorities.length;
    const done = data.priorities.filter((p) => p.done).length;
    return { focus: data.focus, done, total };
  }, [intentionTick]);

  const notyChecklists = useMemo(() => {
    const notes = loadNotyNotes(lang).filter((n) => !n.archived);
    return notes
      .map((n) => {
        const lines = (n.body || '').replace(/\r\n?/g, '\n').split('\n');
        let total = 0;
        let done = 0;
        for (const line of lines) {
          if (/^\s*[-*+]\s+\[[ xX]\]/.test(line)) {
            total += 1;
            if (/^\s*[-*+]\s+\[[xX]\]/.test(line)) done += 1;
          }
        }
        return { id: n.id, name: n.title, done, total };
      })
      .filter((x) => x.total > 0);
  }, [lang, intentionTick]);

  const formatHM = (hours: number) => {
    const t = DailyLog.formatHM(hours * 3600);
    return tr('%1h %2m', t.h, t.m);
  };

  const cardStyle: React.CSSProperties = {
    borderRadius: 10,
    background: theme.subCardBg,
    borderWidth: 1,
    borderStyle: 'solid',
    borderColor: theme.cardBorder,
    padding: 14,
    display: 'flex',
    flexDirection: 'column',
    gap: 10,
    minHeight: 240,
  };

  const inputStyle: React.CSSProperties = {
    padding: '5px 8px',
    borderRadius: 6,
    borderWidth: 1,
    borderStyle: 'solid',
    borderColor: theme.cardBorder,
    background: theme.buttonBg,
    color: theme.textPrimary,
    fontSize: 12,
    outline: 'none',
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
      <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
        <button
          type="button"
          onClick={() => setReportOpen(true)}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 6,
            padding: '5px 11px',
            borderRadius: 7,
            border: `1px solid ${rgbaFromHex(theme.accentColor, 0.4)}`,
            background: rgbaFromHex(theme.accentColor, 0.12),
            color: theme.accentColor,
            fontSize: 11.5,
            fontWeight: 700,
            cursor: 'pointer',
          }}
        >
          <FileBarChart2 size={13} />
          {tr('Weekly Report / PNG')}
        </button>
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))', gap: 10 }}>
        {/* Weekly work time */}
        <div style={cardStyle}>
          <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
            {tr('WEEKLY WORK TIME')}
          </div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: 8, flexWrap: 'wrap' }}>
            <span style={{ color: theme.textPrimary, fontSize: 22, fontWeight: 700 }}>{formatHM(weekHours)}</span>
            <span style={{ color: theme.textMuted, fontSize: 11 }}>
              {tr('goal %1 hours', weeklyGoalHours)} · {Math.round((weekHours / Math.max(1, weeklyGoalHours)) * 100)}%
            </span>
          </div>

          <div style={{ flex: 1, position: 'relative', minHeight: 140, display: 'flex', alignItems: 'flex-end', gap: 6, paddingTop: 12 }}>
            <div
              style={{
                position: 'absolute',
                left: 0,
                right: 0,
                top: `calc(12px + (100% - 32px) * ${1 - Math.min(1, dailyGoalHours / chartMax)})`,
                height: 1,
                background: theme.cardBorderHover,
              }}
            />
            {week.map((day) => {
              const pct = day.hours <= 0 ? 0 : Math.max(3, Math.min(100, (day.hours / chartMax) * 100));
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
                    gap: 6,
                  }}
                >
                  <div
                    style={{
                      width: '68%',
                      maxWidth: 36,
                      height: `${pct}%`,
                      minHeight: day.hours > 0 ? 4 : 0,
                      borderRadius: 4,
                      background: theme.accentColor,
                      opacity: day.isToday ? 1 : 0.65,
                      transition: 'height 200ms ease',
                    }}
                  />
                  <span
                    style={{
                      fontSize: 10,
                      fontWeight: day.isToday ? 700 : 500,
                      color: day.isToday ? theme.textPrimary : theme.textMuted,
                    }}
                  >
                    {Strings.weekdayShort(lang, day.weekday)}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Heat map */}
        {(() => {
          const [hoveredCell, setHoveredCell] = useState<{ key: string; seconds: number } | null>(null);
          const activeDaysCount = heat.filter((c) => c.seconds > 0 && !c.future).length;
          return (
            <div style={cardStyle}>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
                <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
                  {tr('STUDY DAYS')}
                </div>
                <div style={{ fontSize: 10, color: theme.accentColor, fontWeight: 700 }}>
                  {activeDaysCount} {tr('active streak')}
                </div>
              </div>
              <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
                <span style={{ color: theme.accentColor, fontSize: 22, fontWeight: 700 }}>{streak}</span>
                <span style={{ color: theme.textMuted, fontSize: 11 }}>{tr('day streak')}</span>
              </div>

              <div style={{ flex: 1, display: 'flex', flexDirection: 'column', justifyContent: 'center', gap: 6 }}>
                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: `repeat(${heatWeeks}, 1fr)`,
                    gap: 3,
                    width: '100%',
                    maxWidth: 320,
                  }}
                >
                  {heat.map((cell) => {
                    const ratio = cell.seconds / (Math.max(1, dailyGoalHours) * 3600);
                    const opacity =
                      cell.seconds <= 0 ? 1 : ratio < 0.34 ? 0.4 : ratio < 0.67 ? 0.65 : ratio < 1 ? 0.85 : 1;
                    return (
                      <div
                        key={cell.key}
                        onMouseEnter={() => setHoveredCell({ key: cell.key, seconds: cell.seconds })}
                        onMouseLeave={() => setHoveredCell(null)}
                        style={{
                          aspectRatio: '1 / 1',
                          borderRadius: 3,
                          background: cell.future
                            ? 'transparent'
                            : cell.seconds <= 0
                              ? theme.rowAlt
                              : theme.accentColor,
                          borderWidth: cell.future ? 1 : 0,
                          borderStyle: 'solid',
                          borderColor: theme.cardBorder,
                          opacity,
                          cursor: 'pointer',
                        }}
                      />
                    );
                  })}
                </div>
              </div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 10, color: theme.textMuted }}>
                <span>{hoveredCell ? `${hoveredCell.key}: ${formatHM(hoveredCell.seconds / 3600)}` : tr('Darker means more work that day')}</span>
                <div style={{ display: 'flex', alignItems: 'center', gap: 3 }}>
                  <span style={{ width: 8, height: 8, borderRadius: 2, background: theme.rowAlt }} />
                  <span style={{ width: 8, height: 8, borderRadius: 2, background: theme.accentColor, opacity: 0.4 }} />
                  <span style={{ width: 8, height: 8, borderRadius: 2, background: theme.accentColor }} />
                </div>
              </div>
            </div>
          );
        })()}

        {/* Daily Intention & Noty checklist progress */}
        <div style={cardStyle}>
          <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
            {tr('DAILY INTENTION PROGRESS')}
          </div>
          <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 12 }}>
            {/* Today's intention bar */}
            <div style={{ display: 'flex', flexDirection: 'column', gap: 5 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12 }}>
                <span style={{ color: theme.textPrimary, fontWeight: 700 }}>{tr("Today's intentions")}</span>
                <span className="tabular" style={{ color: theme.accentColor, fontWeight: 700 }}>
                  {intentionStats.done}/{intentionStats.total}
                </span>
              </div>
              {intentionStats.total === 0 ? (
                <div style={{ color: theme.textMuted, fontSize: 11.5 }}>{tr('No intention tasks yet')}</div>
              ) : (
                <div style={{ height: 7, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
                  <div
                    style={{
                      width: `${(intentionStats.done / intentionStats.total) * 100}%`,
                      height: '100%',
                      borderRadius: 999,
                      background: theme.accentColor,
                      transition: 'width 200ms ease',
                    }}
                  />
                </div>
              )}
            </div>

            {/* Noty markdown checklists */}
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
              <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.1em', color: theme.textMuted }}>
                {tr('Noty checklists').toUpperCase()}
              </div>
              {notyChecklists.length === 0 ? (
                <div style={{ color: theme.textMuted, fontSize: 11.5 }}>{tr('No checklists in notes yet')}</div>
              ) : (
                notyChecklists.map((ls) => (
                  <div key={ls.id} style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12 }}>
                      <span style={{ color: theme.textPrimary, fontWeight: 600 }}>{ls.name}</span>
                      <span className="tabular" style={{ color: theme.textSecondary, fontWeight: 700 }}>
                        {ls.done}/{ls.total}
                      </span>
                    </div>
                    <div style={{ height: 6, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
                      <div
                        style={{
                          width: `${ls.total > 0 ? (ls.done / ls.total) * 100 : 0}%`,
                          height: '100%',
                          borderRadius: 999,
                          background: theme.accentColor,
                          transition: 'width 200ms ease',
                        }}
                      />
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      </div>

      {/* Bottom row: Subject Distribution + Mock Exams */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: 10 }}>
        {/* Subject breakdown */}
        <div style={cardStyle}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
            <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
              <BookOpen size={12} color={theme.accentColor} />
              {tr('SUBJECT DISTRIBUTION')}
            </div>
            <div style={{ display: 'inline-flex', gap: 3 }}>
              {([7, 30] as const).map((days) => {
                const active = subjectRangeDays === days;
                return (
                  <button
                    key={days}
                    type="button"
                    onClick={() => setSubjectRangeDays(days)}
                    style={{
                      height: 20,
                      padding: '0 7px',
                      borderRadius: 5,
                      border: 'none',
                      background: active ? rgbaFromHex(theme.accentColor, 0.16) : theme.rowAlt,
                      color: active ? theme.accentColor : theme.textMuted,
                      fontSize: 10,
                      fontWeight: 700,
                      cursor: 'pointer',
                    }}
                  >
                    {days}g
                  </button>
                );
              })}
            </div>
          </div>

          {subjectTotals.length === 0 ? (
            <div style={{ flex: 1, display: 'flex', flexDirection: 'column', justifyContent: 'center', alignItems: 'center', textAlign: 'center', gap: 4, color: theme.textMuted, fontSize: 12 }}>
              <div style={{ fontWeight: 600, color: theme.textSecondary }}>{tr('No subject focus recorded yet')}</div>
              <div style={{ fontSize: 11 }}>{tr('Select a subject in the Focus tab to track time.')}</div>
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 9, overflowY: 'auto' }}>
              {subjectTotals.map((item) => {
                const pct = subjectTotalSum > 0 ? (item.seconds / subjectTotalSum) * 100 : 0;
                const color = getSubjectColor(item.subject, subjects);
                return (
                  <div key={item.subject} style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12, gap: 8 }}>
                      <span style={{ color: theme.textPrimary, fontWeight: 600, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                        <span style={{ width: 8, height: 8, borderRadius: '50%', background: color }} />
                        {item.subject}
                      </span>
                      <span className="tabular" style={{ color: theme.textSecondary, fontWeight: 700, fontSize: 11.5 }}>
                        {formatHM(item.seconds / 3600)} · {Math.round(pct)}%
                      </span>
                    </div>
                    <div style={{ height: 7, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
                      <div
                        style={{
                          width: `${Math.max(3, pct)}%`,
                          height: '100%',
                          borderRadius: 999,
                          background: color,
                          transition: 'width 220ms ease',
                        }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>

        {/* Mock exam net scores */}
        <div style={cardStyle}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
            <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
              <TrendingUp size={12} color={theme.accentColor} />
              {tr('MOCK EXAM SCORES')}
            </span>
            <div className="tabular" style={{ display: 'flex', alignItems: 'center', gap: 10, fontSize: 10.5, color: theme.textSecondary, flexWrap: 'wrap' }}>
              {editingTarget ? (
                <input
                  autoFocus
                  type="number"
                  step="0.5"
                  value={targetDraft}
                  onChange={(e) => setTargetDraft(e.target.value)}
                  onBlur={commitTargetNet}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') commitTargetNet();
                    else if (e.key === 'Escape') setEditingTarget(false);
                  }}
                  style={{ ...inputStyle, width: 64, padding: '2px 6px', fontSize: 10.5 }}
                />
              ) : (
                <button
                  type="button"
                  onClick={() => setEditingTarget(true)}
                  title={tr('Edit target net')}
                  style={{
                    border: 'none',
                    background: theme.rowAlt,
                    color: theme.textSecondary,
                    borderRadius: 5,
                    padding: '2px 6px',
                    fontSize: 10.5,
                    cursor: 'pointer',
                  }}
                >
                  {tr('Target')}: <strong style={{ color: '#F5A623' }}>{examTargetNet}</strong>
                </button>
              )}
              {exams.length > 0 && (
                <>
                  <span>
                    {tr('Average')}: <strong style={{ color: theme.textPrimary }}>{avgNet.toFixed(1)}</strong>
                  </span>
                  <span>
                    {tr('Best')}: <strong style={{ color: theme.accentColor }}>{bestNet.toFixed(1)}</strong>
                  </span>
                  {examDelta !== null && (
                    <span style={{ color: examDelta >= 0 ? theme.accentColor : '#f87171', fontWeight: 700 }}>
                      {examDelta >= 0 ? `+${examDelta.toFixed(1)}` : examDelta.toFixed(1)}
                    </span>
                  )}
                </>
              )}
            </div>
          </div>

          {chronoExams.length >= 2 && (() => {
            const vals = chronoExams.map((e) => e.net);
            const minV = Math.min(...vals, examTargetNet) - 5;
            const maxV = Math.max(...vals, examTargetNet) + 5;
            const spanV = Math.max(10, maxV - minV);
            const W = 360;
            const H = 96;
            const padX = 12;
            const padY = 12;
            const points = chronoExams.map((ex, i) => {
              const x = padX + (i / Math.max(1, chronoExams.length - 1)) * (W - padX * 2);
              const y = H - padY - ((ex.net - minV) / spanV) * (H - padY * 2);
              return { ex, x, y };
            });
            const targetY = H - padY - ((examTargetNet - minV) / spanV) * (H - padY * 2);
            const linePath = points.map((p, idx) => `${idx === 0 ? 'M' : 'L'} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join(' ');
            const areaPath = `${linePath} L ${points[points.length - 1].x.toFixed(1)} ${(H - padY).toFixed(1)} L ${points[0].x.toFixed(1)} ${(H - padY).toFixed(1)} Z`;
            const activePt = points.find((p) => p.ex.id === hoveredExamId) || points[points.length - 1];

            return (
              <div style={{ borderRadius: 8, background: theme.rowAlt, padding: '8px 10px' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 10.5, marginBottom: 4 }}>
                  <span style={{ fontWeight: 700, color: theme.textPrimary }}>{activePt.ex.name}</span>
                  <span style={{ color: theme.accentColor, fontWeight: 700 }}>
                    {activePt.ex.net} {tr('Net')} · {activePt.ex.date}
                  </span>
                </div>
                <svg viewBox={`0 0 ${W} ${H}`} style={{ width: '100%', height: 96, overflow: 'visible' }}>
                  <defs>
                    <linearGradient id="examTrendFill" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="0%" stopColor={theme.accentColor} stopOpacity="0.3" />
                      <stop offset="100%" stopColor={theme.accentColor} stopOpacity="0.0" />
                    </linearGradient>
                  </defs>
                  {/* Target dashed line */}
                  <line
                    x1={padX}
                    y1={targetY}
                    x2={W - padX}
                    y2={targetY}
                    stroke="#F5A623"
                    strokeDasharray="4 4"
                    strokeOpacity={0.65}
                    strokeWidth={1.2}
                  />
                  <path d={areaPath} fill="url(#examTrendFill)" />
                  <path d={linePath} fill="none" stroke={theme.accentColor} strokeWidth={2.2} strokeLinejoin="round" strokeLinecap="round" />
                  {points.map((p) => {
                    const active = p.ex.id === activePt.ex.id;
                    return (
                      <circle
                        key={p.ex.id}
                        cx={p.x}
                        cy={p.y}
                        r={active ? 4.5 : 3}
                        fill={active ? theme.accentColor : theme.cardBg}
                        stroke={theme.accentColor}
                        strokeWidth={2}
                        style={{ cursor: 'pointer' }}
                        onMouseEnter={() => setHoveredExamId(p.ex.id)}
                        onClick={() => setHoveredExamId(p.ex.id)}
                      />
                    );
                  })}
                </svg>
              </div>
            );
          })()}

          <form onSubmit={handleAddExam} style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
            <input
              type="text"
              value={examName}
              onChange={(e) => setExamName(e.target.value)}
              placeholder={tr('Exam name (e.g. TYT #4)')}
              maxLength={60}
              style={{ ...inputStyle, flex: '1 1 130px', minWidth: 110 }}
            />
            <input
              type="number"
              step="0.25"
              value={examNet}
              onChange={(e) => setExamNet(e.target.value)}
              placeholder={tr('Net')}
              style={{ ...inputStyle, width: 74 }}
            />
            <input
              type="date"
              value={examDate}
              onChange={(e) => setExamDate(e.target.value)}
              style={{ ...inputStyle, width: 124 }}
            />
            <input
              type="text"
              value={examNote}
              onChange={(e) => setExamNote(e.target.value)}
              placeholder={tr('Note (optional)')}
              maxLength={120}
              style={{ ...inputStyle, flex: '1 1 120px', minWidth: 100 }}
            />
            <button
              type="submit"
              disabled={!examName.trim() || !examNet.trim()}
              style={{
                padding: '5px 10px',
                borderRadius: 6,
                border: 'none',
                background: theme.accentColor,
                color: theme.onAccentFg,
                fontSize: 11,
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 4,
                cursor: examName.trim() && examNet.trim() ? 'pointer' : 'not-allowed',
                opacity: examName.trim() && examNet.trim() ? 1 : 0.45,
              }}
            >
              <Plus size={12} />
              {tr('Add')}
            </button>
          </form>

          <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 5, maxHeight: 190 }}>
            {exams.length === 0 ? (
              <div style={{ color: theme.textMuted, fontSize: 12, textAlign: 'center', padding: 14 }}>
                {tr('No mock exams recorded yet')}
              </div>
            ) : (
              exams.map((ex) => (
                <div
                  key={ex.id}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 8,
                    padding: '6px 9px',
                    borderRadius: 7,
                    background: theme.rowAlt,
                  }}
                >
                  <div style={{ minWidth: 0, flex: 1 }}>
                    <div style={{ fontSize: 12.5, fontWeight: 700, color: theme.textPrimary, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                      {ex.name}
                    </div>
                    <div style={{ fontSize: 10.5, color: theme.textMuted }}>
                      {ex.date}
                      {ex.note ? ` · ${ex.note}` : ''}
                    </div>
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexShrink: 0 }}>
                    <span
                      className="tabular"
                      style={{
                        padding: '2px 8px',
                        borderRadius: 999,
                        background: rgbaFromHex(theme.accentColor, 0.14),
                        color: theme.accentColor,
                        fontSize: 12,
                        fontWeight: 700,
                      }}
                    >
                      {ex.net} {tr('Net')}
                    </span>
                    <button
                      type="button"
                      onClick={() => handleDeleteExam(ex.id)}
                      title={tr('Delete')}
                      style={{
                        width: 22,
                        height: 22,
                        borderRadius: 5,
                        border: 'none',
                        background: 'transparent',
                        color: theme.textMuted,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <Trash2 size={12} />
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>
      </div>
      <WeeklyReportModal
        open={reportOpen}
        dailyLog={dailyLog}
        weeklyGoalHours={weeklyGoalHours}
        subjectLog={subjectLog}
        subjects={subjects}
        lang={lang}
        theme={theme}
        tr={tr}
        onClose={() => setReportOpen(false)}
      />
    </div>
  );
};


