import React, { useEffect, useMemo, useState } from 'react';
import { CheckCircle2, Edit3 } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import { SYNC_EVENTS } from '../../lib/syncEvents';
import {
  QuestionDailyLog,
  addQuestionDelta,
  getDayTotalQuestions,
  loadQuestionLog,
  saveQuestionLog,
  todayQuestionDateKey,
} from '../../lib/questionsStore';

interface QuestionCounterWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  subjects: string[];
  activeSubject: string;
  dailyQuestionGoal: number;
  onChangeDailyGoal?: (goal: number) => void;
}

export const QuestionCounterWidget: React.FC<QuestionCounterWidgetProps> = ({
  theme,
  tr,
  subjects,
  activeSubject,
  dailyQuestionGoal,
  onChangeDailyGoal,
}) => {
  const [qLog, setQLog] = useState<QuestionDailyLog>(() => loadQuestionLog());
  const [selectedSubject, setSelectedSubject] = useState<string>(activeSubject || subjects[0] || 'Matematik');
  const [editingGoal, setEditingGoal] = useState(false);
  const [goalDraft, setGoalDraft] = useState(String(dailyQuestionGoal || 120));

  useEffect(() => {
    if (activeSubject && subjects.includes(activeSubject)) {
      setSelectedSubject(activeSubject);
    }
  }, [activeSubject, subjects]);

  useEffect(() => {
    setGoalDraft(String(dailyQuestionGoal || 120));
  }, [dailyQuestionGoal]);

  useEffect(() => {
    const onHydrated = () => setQLog(loadQuestionLog());
    window.addEventListener(SYNC_EVENTS.QUESTIONS_HYDRATED, onHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.QUESTIONS_HYDRATED, onHydrated);
  }, []);

  const todayKey = todayQuestionDateKey();
  const todayCounts = qLog[todayKey] || {};
  const todayTotal = getDayTotalQuestions(qLog, todayKey);
  const goal = Math.max(10, Number(dailyQuestionGoal) || 120);
  const pct = Math.min(100, Math.round((todayTotal / goal) * 100));
  const currentSubjectCount = Number(todayCounts[selectedSubject]) || 0;

  const subjectBreakdown = useMemo(
    () =>
      Object.entries(todayCounts)
        .filter(([, cnt]) => Number(cnt) > 0)
        .sort((a, b) => Number(b[1]) - Number(a[1])),
    [todayCounts]
  );

  const applyDelta = (delta: number) => {
    const target = selectedSubject || subjects[0] || 'Matematik';
    setQLog((prev) => {
      const next = addQuestionDelta(prev, todayKey, target, delta);
      saveQuestionLog(next);
      return next;
    });
  };

  const commitGoal = () => {
    setEditingGoal(false);
    const val = Math.max(10, Math.min(2000, Math.round(Number(goalDraft) || goal)));
    setGoalDraft(String(val));
    onChangeDailyGoal?.(val);
  };

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        borderWidth: 1,
        borderStyle: 'solid',
        borderColor: theme.cardBorder,
        padding: 12,
        display: 'flex',
        flexDirection: 'column',
        gap: 9,
        overflow: 'hidden',
      }}
    >
      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
        <span
          style={{
            fontSize: 10,
            fontWeight: 700,
            letterSpacing: '0.14em',
            color: theme.textMuted,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 5,
          }}
        >
          <CheckCircle2 size={11} color={theme.accentColor} />
          {tr('QUESTION COUNTER')}
        </span>

        {editingGoal ? (
          <input
            autoFocus
            type="number"
            min={10}
            max={2000}
            value={goalDraft}
            onChange={(e) => setGoalDraft(e.target.value)}
            onBlur={commitGoal}
            onKeyDown={(e) => {
              if (e.key === 'Enter') commitGoal();
              else if (e.key === 'Escape') setEditingGoal(false);
            }}
            style={{
              width: 64,
              padding: '2px 6px',
              borderRadius: 5,
              border: `1px solid ${theme.accentColor}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 11,
              fontWeight: 700,
              outline: 'none',
            }}
          />
        ) : (
          <button
            type="button"
            onClick={() => setEditingGoal(true)}
            title={tr('Edit daily question goal')}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 4,
              padding: '2px 6px',
              borderRadius: 5,
              border: 'none',
              background: theme.rowAlt,
              color: theme.textSecondary,
              fontSize: 10.5,
              fontWeight: 700,
              fontVariantNumeric: 'tabular-nums',
              cursor: 'pointer',
            }}
          >
            <span>
              {todayTotal} / {goal}
            </span>
            <Edit3 size={10} />
          </button>
        )}
      </div>

      {/* Progress bar + total */}
      <div>
        <div style={{ display: 'flex', alignItems: 'baseline', justifyContent: 'space-between', marginBottom: 4 }}>
          <span
            style={{
              fontSize: 22,
              fontWeight: 800,
              color: theme.textPrimary,
              fontVariantNumeric: 'tabular-nums',
              lineHeight: 1.1,
            }}
          >
            {todayTotal} <span style={{ fontSize: 11, fontWeight: 600, color: theme.textMuted }}>{tr('questions')}</span>
          </span>
          <span
            style={{
              fontSize: 12,
              fontWeight: 700,
              color: pct >= 100 ? theme.accentColor : theme.textSecondary,
              fontVariantNumeric: 'tabular-nums',
            }}
          >
            %{pct}
          </span>
        </div>
        <div style={{ height: 6, borderRadius: 99, background: theme.rowAlt, overflow: 'hidden' }}>
          <div
            style={{
              width: `${pct}%`,
              height: '100%',
              borderRadius: 99,
              background: theme.accentColor,
              transition: 'width 200ms ease',
            }}
          />
        </div>
      </div>

      {/* Subject selector + quick increment buttons */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 5, flexWrap: 'wrap' }}>
        <select
          value={selectedSubject}
          onChange={(e) => setSelectedSubject(e.target.value)}
          style={{
            flex: 1,
            minWidth: 96,
            padding: '5px 7px',
            borderRadius: 6,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.textPrimary,
            fontSize: 11.5,
            fontWeight: 600,
            outline: 'none',
          }}
        >
          {subjects.map((s) => (
            <option key={s} value={s} style={{ background: '#0f172a', color: '#f8fafc' }}>
              {s} ({Number(todayCounts[s]) || 0})
            </option>
          ))}
        </select>

        {[-1, 1, 5, 10, 20].map((delta) => {
          const isSub = delta < 0;
          return (
            <button
              key={delta}
              type="button"
              disabled={isSub && currentSubjectCount === 0}
              onClick={() => applyDelta(delta)}
              style={{
                height: 28,
                padding: '0 8px',
                borderRadius: 6,
                border: `1px solid ${isSub ? theme.cardBorder : rgbaFromHex(theme.accentColor, 0.35)}`,
                background: isSub ? theme.buttonBg : rgbaFromHex(theme.accentColor, 0.14),
                color: isSub ? theme.textSecondary : theme.accentColor,
                fontSize: 11,
                fontWeight: 800,
                fontVariantNumeric: 'tabular-nums',
                cursor: isSub && currentSubjectCount === 0 ? 'not-allowed' : 'pointer',
                opacity: isSub && currentSubjectCount === 0 ? 0.4 : 1,
              }}
            >
              {delta > 0 ? `+${delta}` : delta}
            </button>
          );
        })}
      </div>

      {/* Today's per-subject breakdown */}
      <div style={{ flex: 1, minHeight: 0, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 4 }}>
        {subjectBreakdown.length === 0 ? (
          <div style={{ flex: 1, display: 'grid', placeItems: 'center', fontSize: 11, color: theme.textMuted, textAlign: 'center' }}>
            {tr('Tap +1, +5, +10 or +20 as you finish sets.')}
          </div>
        ) : (
          subjectBreakdown.map(([subj, cnt]) => {
            const share = todayTotal > 0 ? Math.round((Number(cnt) / todayTotal) * 100) : 0;
            return (
              <div
                key={subj}
                onClick={() => setSelectedSubject(subj)}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  padding: '4px 8px',
                  borderRadius: 6,
                  background: subj === selectedSubject ? rgbaFromHex(theme.accentColor, 0.1) : theme.rowAlt,
                  cursor: 'pointer',
                }}
              >
                <span style={{ fontSize: 11.5, fontWeight: 600, color: theme.textPrimary }}>{subj}</span>
                <span style={{ fontSize: 11.5, fontWeight: 700, color: theme.accentColor, fontVariantNumeric: 'tabular-nums' }}>
                  {cnt} <span style={{ fontSize: 10, color: theme.textMuted }}>({share}%)</span>
                </span>
              </div>
            );
          })
        )}
      </div>
    </div>
  );
};
