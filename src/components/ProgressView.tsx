import React, { useMemo } from 'react';
import { DailyLogMap, TodoList } from '../lib/types';
import { ThemePalette } from '../lib/theme';
import * as DailyLog from '../lib/DailyLog.js';
import * as Strings from '../lib/Strings.js';

interface ProgressViewProps {
  dailyLog: DailyLogMap;
  dailyGoalHours: number;
  weeklyGoalHours: number;
  todoLists: TodoList[];
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

export const ProgressView: React.FC<ProgressViewProps> = ({
  dailyLog,
  dailyGoalHours,
  weeklyGoalHours,
  todoLists,
  lang,
  theme,
  tr,
}) => {
  const heatWeeks = 15;
  const today = new Date();

  const week = useMemo(() => DailyLog.weekStats(dailyLog, today, 7), [dailyLog]);
  const weekHours = week.reduce((s, d) => s + d.hours, 0);
  const chartMax = Math.max(dailyGoalHours, ...week.map((d) => d.hours)) * 1.1;
  const heat = useMemo(() => DailyLog.heat(dailyLog, today, heatWeeks), [dailyLog]);
  const streak = useMemo(() => DailyLog.streak(dailyLog, today, 600), [dailyLog]);

  const listStats = todoLists.map((l) => ({
    name: l.name,
    done: l.tasks.filter((t) => t.done).length,
    total: l.tasks.length,
  }));

  const formatHM = (hours: number) => {
    const t = DailyLog.formatHM(hours * 3600);
    return tr('%1h %2m', t.h, t.m);
  };

  const cardStyle: React.CSSProperties = {
    borderRadius: 10,
    background: theme.subCardBg,
    border: `1px solid ${theme.cardBorder}`,
    padding: 14,
    display: 'flex',
    flexDirection: 'column',
    gap: 10,
    minHeight: 240,
  };

  return (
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
      <div style={cardStyle}>
        <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
          {tr('STUDY DAYS')}
        </div>
        <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
          <span style={{ color: theme.accentColor, fontSize: 22, fontWeight: 700 }}>{streak}</span>
          <span style={{ color: theme.textMuted, fontSize: 11 }}>{tr('day streak')}</span>
        </div>

        <div style={{ flex: 1, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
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
                  title={`${cell.key}: ${formatHM(cell.seconds / 3600)}`}
                  style={{
                    aspectRatio: '1 / 1',
                    borderRadius: 3,
                    background: cell.future
                      ? 'transparent'
                      : cell.seconds <= 0
                        ? theme.rowAlt
                        : theme.accentColor,
                    border: cell.future ? `1px solid ${theme.cardBorder}` : 'none',
                    opacity,
                  }}
                />
              );
            })}
          </div>
        </div>
        <div style={{ fontSize: 10.5, color: theme.textMuted }}>{tr('Darker means more work that day')}</div>
      </div>

      {/* List progress */}
      <div style={cardStyle}>
        <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
          {tr('LIST PROGRESS')}
        </div>
        <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 10 }}>
          {listStats.length === 0 ? (
            <div style={{ color: theme.textMuted, fontSize: 12 }}>{tr('No tasks yet')}</div>
          ) : (
            listStats.map((ls) => (
              <div key={ls.name} style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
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
  );
};
