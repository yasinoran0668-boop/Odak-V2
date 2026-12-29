import React from 'react';
import { CalendarEvent, ClockData, CountdownData, DailyLogMap, TodoList, WorkBreakData } from '../lib/types';
import { ThemePalette } from '../lib/theme';
import * as DailyLog from '../lib/DailyLog.js';
import * as Todos from '../lib/Todos.js';
import { ClockView } from './ClockView';
import { CalendarView } from './CalendarView';
import { CountdownView } from './CountdownView';
import { WorkBreakView } from './WorkBreakView';
import { TodoView } from './TodoView';

interface DashboardViewProps {
  clockData: ClockData;
  countdownData: CountdownData;
  wbData: WorkBreakData;
  dailyLog: DailyLogMap;
  dailyGoalHours: number;
  showMilliseconds: boolean;
  showProgress: boolean;
  flipDigits: boolean;
  calendarEvents: CalendarEvent[];
  showOfficial: boolean;
  showSpecial: boolean;
  todoLists: TodoList[];
  todoActiveList: string;
  undoVisible: boolean;
  undoText: string;
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onAddCalendarEvent: (y: number, m: number, d: number, title: string, yearly: boolean) => void;
  onRemoveCalendarEvent: (id: string) => void;
  onWbMode: (pomodoro: boolean) => void;
  onWbToggle: () => void;
  onWbPause: () => void;
  onWbReset: () => void;
  onTodoAdd: (text: string, pinned: boolean) => void;
  onTodoToggle: (id: string) => void;
  onTodoPin: (id: string) => void;
  onTodoEdit: (id: string, text: string) => void;
  onTodoRemove: (id: string) => void;
  onTodoClearDone: () => void;
  onTodoUndo: () => void;
  onSelectList: (id: string) => void;
  onAddList: (name: string) => void;
  onRenameList: (id: string, name: string) => void;
  onRemoveList: (id: string) => void;
  onNotesChange: (text: string) => void;
  onConvertNotes: (text: string, remaining: string) => void;
}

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
  const { theme, tr, dailyLog, dailyGoalHours, todoLists, todoActiveList } = props;
  const todaySeconds = DailyLog.workSeconds(dailyLog, DailyLog.dayKey(new Date()));
  const hm = DailyLog.formatHM(todaySeconds);
  const goalRatio = todaySeconds / (Math.max(1, dailyGoalHours) * 3600);
  const streak = DailyLog.streak(dailyLog, new Date(), 600);
  const activeList = Todos.listById(todoLists, todoActiveList);
  const starred = activeList ? Todos.openTasks(activeList.tasks).filter((t) => t.pin).slice(0, 3) : [];

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
      {/* Top row: Clock + Countdown */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))',
          gap: 10,
        }}
      >
        <div style={{ minHeight: 200 }}>
          <ClockView clockData={props.clockData} flipDigits={props.flipDigits} compact theme={theme} tr={tr} />
        </div>
        <div style={{ gridColumn: 'span 1', minHeight: 200 }}>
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
      </div>

      {/* Bottom row: Calendar, Today, Focus, Tasks */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
          gap: 10,
        }}
      >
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

        {/* Today Card */}
        <div
          style={{
            borderRadius: 10,
            background: theme.subCardBg,
            border: `1px solid ${theme.cardBorder}`,
            padding: 12,
            display: 'flex',
            flexDirection: 'column',
            gap: 10,
          }}
        >
          <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
            {tr('TODAY')}
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <GoalRing ratio={goalRatio} theme={theme} />
            <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
              <span style={{ color: theme.textPrimary, fontSize: 20, fontWeight: 700 }}>
                {tr('%1h %2m', hm.h, hm.m)}
              </span>
              <span style={{ color: theme.textMuted, fontSize: 11 }}>{tr('goal %1 hours', dailyGoalHours)}</span>
              <span style={{ color: theme.accentColor, fontSize: 11, fontWeight: 700 }}>
                {tr('%1 day streak', streak)}
              </span>
            </div>
          </div>
          {starred.length > 0 && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 4, marginTop: 4 }}>
              {starred.map((s) => (
                <div key={s.id} style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 12 }}>
                  <span style={{ color: theme.accentColor }}>★</span>
                  <span
                    style={{
                      color: theme.textPrimary,
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                    }}
                  >
                    {s.t}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>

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

        <TodoView
          lists={todoLists}
          activeId={todoActiveList}
          undoVisible={props.undoVisible}
          undoText={props.undoText}
          compact
          theme={theme}
          tr={tr}
          onAdd={props.onTodoAdd}
          onToggle={props.onTodoToggle}
          onPin={props.onTodoPin}
          onEdit={props.onTodoEdit}
          onRemove={props.onTodoRemove}
          onClearDone={props.onTodoClearDone}
          onUndo={props.onTodoUndo}
          onSelectList={props.onSelectList}
          onAddList={props.onAddList}
          onRenameList={props.onRenameList}
          onRemoveList={props.onRemoveList}
          onNotesChange={props.onNotesChange}
          onConvert={props.onConvertNotes}
        />
      </div>
    </div>
  );
};
