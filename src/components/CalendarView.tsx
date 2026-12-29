import React, { useMemo, useState } from 'react';
import { ChevronLeft, ChevronRight, X } from 'lucide-react';
import { CalendarEvent, ClockData } from '../lib/types';
import { ThemePalette } from '../lib/theme';
import * as Strings from '../lib/Strings.js';
import * as Holidays from '../lib/Holidays.js';
import * as CalEvents from '../lib/CalendarEvents.js';

interface CalendarViewProps {
  clockData: ClockData;
  events: CalendarEvent[];
  showOfficial: boolean;
  showSpecial: boolean;
  lang: 'tr' | 'en';
  compact?: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onAdd: (year: number, month: number, day: number, title: string, yearly: boolean) => void;
  onRemove: (id: string) => void;
}

const OFFICIAL_COLOR = '#ff7a6b';
const SPECIAL_COLOR = '#6cb6ff';

export const CalendarView: React.FC<CalendarViewProps> = ({
  clockData,
  events,
  showOfficial,
  showSpecial,
  lang,
  compact = false,
  theme,
  tr,
  onAdd,
  onRemove,
}) => {
  const todayY = clockData.year;
  const todayM = clockData.month + 1;
  const todayD = clockData.day;

  const [viewYear, setViewYear] = useState(todayY);
  const [viewMonth, setViewMonth] = useState(todayM - 1);
  const [sel, setSel] = useState<{ y: number; m: number; d: number } | null>(null);
  const [noteText, setNoteText] = useState('');
  const [yearly, setYearly] = useState(false);

  const kindColor = (kind: string) =>
    kind === 'official' ? OFFICIAL_COLOR : kind === 'special' ? SPECIAL_COLOR : theme.accentColor;

  const infoFor = (y: number, m: number, d: number) => {
    const h = Holidays.forDate(y, m, d, lang, showOfficial, showSpecial);
    return {
      official: h.official,
      special: h.special,
      personal: CalEvents.forDate(events, y, m, d),
    };
  };

  const cells = useMemo(() => {
    const first = new Date(viewYear, viewMonth, 1);
    const offset = (first.getDay() + 6) % 7;
    const out: Array<{
      y: number;
      m: number;
      day: number;
      inMonth: boolean;
      isToday: boolean;
      official: boolean;
      kinds: string[];
    }> = [];
    for (let i = 0; i < 42; i++) {
      const d = new Date(viewYear, viewMonth, 1 - offset + i);
      const y = d.getFullYear();
      const m = d.getMonth() + 1;
      const day = d.getDate();
      const info = infoFor(y, m, day);
      const kinds: string[] = [];
      if (info.official.length > 0) kinds.push('official');
      if (info.special.length > 0) kinds.push('special');
      if (info.personal.length > 0) kinds.push('personal');
      out.push({
        y,
        m,
        day,
        inMonth: d.getMonth() === viewMonth,
        isToday: y === todayY && m === todayM && day === todayD,
        official: info.official.length > 0,
        kinds,
      });
    }
    return out;
  }, [viewYear, viewMonth, todayY, todayM, todayD, events, showOfficial, showSpecial, lang]);

  const selItems = useMemo(() => {
    if (!sel) return [];
    const info = infoFor(sel.y, sel.m, sel.d);
    return [
      ...info.personal.map((p) => ({ kind: 'personal', title: p.title, id: p.id, yearly: p.yearly })),
      ...info.official.map((title) => ({ kind: 'official', title, id: '', yearly: false })),
      ...info.special.map((title) => ({ kind: 'special', title, id: '', yearly: false })),
    ];
  }, [sel, events, showOfficial, showSpecial, lang]);

  const upcoming = useMemo(() => {
    return CalEvents.nextUp(todayY, todayM, todayD, 400, (y, m, d) => infoFor(y, m, d));
  }, [todayY, todayM, todayD, events, showOfficial, showSpecial, lang]);

  const shiftMonth = (delta: number) => {
    const d = new Date(viewYear, viewMonth + delta, 1);
    setViewYear(d.getFullYear());
    setViewMonth(d.getMonth());
  };

  const goToday = () => {
    setViewYear(todayY);
    setViewMonth(todayM - 1);
  };

  const submitNote = (e: React.FormEvent) => {
    e.preventDefault();
    if (!sel) return;
    const t = noteText.trim();
    if (!t) return;
    onAdd(sel.y, sel.m, sel.d, t, yearly);
    setNoteText('');
  };

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        padding: compact ? 8 : 12,
        display: 'grid',
        gridTemplateColumns: sel && !compact ? '1.35fr 1fr' : '1fr',
        gap: 12,
        minHeight: compact ? 180 : 320,
      }}
    >
      {/* Month grid */}
      {(!sel || !compact) && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6, minWidth: 0 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
            <button
              type="button"
              onClick={() => shiftMonth(-1)}
              aria-label="Previous month"
              style={{
                width: 28,
                height: 26,
                borderRadius: 6,
                border: 'none',
                background: theme.buttonBg,
                color: theme.textPrimary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <ChevronLeft size={15} />
            </button>
            <div
              style={{
                flex: 1,
                textAlign: 'center',
                color: theme.textPrimary,
                fontSize: compact ? 12 : 14,
                fontWeight: 700,
                letterSpacing: '0.08em',
              }}
            >
              {Strings.monthName(lang, viewMonth)} {viewYear}
            </div>
            <button
              type="button"
              onClick={goToday}
              style={{
                height: 26,
                padding: '0 10px',
                borderRadius: 6,
                border: 'none',
                background: theme.buttonBg,
                color: theme.textSecondary,
                fontSize: 10.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              {tr('Today')}
            </button>
            <button
              type="button"
              onClick={() => shiftMonth(1)}
              aria-label="Next month"
              style={{
                width: 28,
                height: 26,
                borderRadius: 6,
                border: 'none',
                background: theme.buttonBg,
                color: theme.textPrimary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <ChevronRight size={15} />
            </button>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)', gap: 2 }}>
            {[0, 1, 2, 3, 4, 5, 6].map((idx) => (
              <div
                key={idx}
                style={{
                  textAlign: 'center',
                  fontSize: 10,
                  fontWeight: 700,
                  color: idx >= 5 ? theme.accentColor : theme.textMuted,
                  padding: '2px 0',
                }}
              >
                {Strings.weekdayShort(lang, idx)}
              </div>
            ))}
          </div>

          <div
            style={{
              flex: 1,
              display: 'grid',
              gridTemplateColumns: 'repeat(7, 1fr)',
              gridTemplateRows: 'repeat(6, 1fr)',
              gap: 3,
            }}
          >
            {cells.map((cell) => {
              const isSelected = sel && sel.y === cell.y && sel.m === cell.m && sel.d === cell.day;
              return (
                <button
                  key={`${cell.y}-${cell.m}-${cell.day}`}
                  type="button"
                  onClick={() => {
                    setSel({ y: cell.y, m: cell.m, d: cell.day });
                    setNoteText('');
                    if (!cell.inMonth) {
                      setViewYear(cell.y);
                      setViewMonth(cell.m - 1);
                    }
                  }}
                  style={{
                    borderRadius: 6,
                    border: isSelected
                      ? `2px solid ${cell.isToday ? theme.textPrimary : theme.accentColor}`
                      : '1px solid transparent',
                    background: cell.isToday ? theme.accentColor : 'transparent',
                    color: cell.isToday
                      ? theme.onAccentFg
                      : cell.official
                        ? OFFICIAL_COLOR
                        : cell.inMonth
                          ? theme.textPrimary
                          : theme.textMuted,
                    opacity: cell.inMonth || cell.isToday ? 1 : 0.45,
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 2,
                    padding: 2,
                    cursor: 'pointer',
                    fontFamily: 'ui-monospace, SFMono-Regular, monospace',
                    fontWeight: cell.isToday || cell.official ? 700 : 600,
                    fontSize: compact ? 10.5 : 12,
                  }}
                >
                  <span className="tabular">{cell.day}</span>
                  {cell.kinds.length > 0 && (
                    <span style={{ display: 'flex', gap: 2 }}>
                      {cell.kinds.map((k) => (
                        <span
                          key={k}
                          style={{
                            width: 4,
                            height: 4,
                            borderRadius: '50%',
                            background: cell.isToday && k === 'personal' ? theme.onAccentFg : kindColor(k),
                          }}
                        />
                      ))}
                    </span>
                  )}
                </button>
              );
            })}
          </div>

          {upcoming && (
            <div
              style={{
                fontSize: compact ? 10 : 11,
                fontWeight: 600,
                color: theme.textSecondary,
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
              }}
            >
              {tr('Next:')}{' '}
              {upcoming.daysAway === 0
                ? tr('Today')
                : `${upcoming.day} ${Strings.monthShortName(lang, upcoming.month - 1)}`}{' '}
              — {upcoming.title}
            </div>
          )}
        </div>
      )}

      {/* Selected day detail panel */}
      {sel && (
        <div
          style={{
            borderRadius: 8,
            background: theme.buttonBg,
            border: `1px solid ${theme.cardBorder}`,
            padding: 12,
            display: 'flex',
            flexDirection: 'column',
            gap: 10,
            minHeight: 0,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 8 }}>
            <div>
              <div style={{ color: theme.textPrimary, fontSize: 15, fontWeight: 700 }}>
                {sel.d} {Strings.monthName(lang, sel.m - 1)} {sel.y}
              </div>
              <div
                style={{
                  color: theme.accentColor,
                  fontSize: 10,
                  fontWeight: 700,
                  letterSpacing: '0.16em',
                }}
              >
                {Strings.weekdayName(lang, new Date(sel.y, sel.m - 1, sel.d).getDay())}
              </div>
            </div>
            <button
              type="button"
              onClick={() => setSel(null)}
              aria-label={tr('Close')}
              style={{
                width: 24,
                height: 24,
                borderRadius: 6,
                border: 'none',
                background: 'transparent',
                color: theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <X size={15} />
            </button>
          </div>

          <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 6 }}>
            {selItems.length === 0 ? (
              <div style={{ color: theme.textMuted, fontSize: 12 }}>{tr('No entries for this day')}</div>
            ) : (
              selItems.map((item, i) => (
                <div key={`${item.kind}-${item.id || i}`} style={{ display: 'flex', alignItems: 'flex-start', gap: 8 }}>
                  <span
                    style={{
                      width: 7,
                      height: 7,
                      borderRadius: '50%',
                      marginTop: 5,
                      flexShrink: 0,
                      background: kindColor(item.kind),
                    }}
                  />
                  <span style={{ flex: 1, color: theme.textPrimary, fontSize: 12.5, fontWeight: 600 }}>
                    {item.title}
                    {item.yearly ? '  ↻' : ''}
                  </span>
                  {item.kind === 'personal' && (
                    <button
                      type="button"
                      onClick={() => onRemove(item.id)}
                      aria-label={tr('Delete note')}
                      style={{
                        border: 'none',
                        background: 'transparent',
                        color: theme.textSecondary,
                        cursor: 'pointer',
                        padding: 2,
                      }}
                    >
                      <X size={14} />
                    </button>
                  )}
                </div>
              ))
            )}
          </div>

          <form onSubmit={submitNote} style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            <div style={{ display: 'flex', gap: 6 }}>
              <input
                type="text"
                value={noteText}
                maxLength={80}
                onChange={(e) => setNoteText(e.target.value)}
                placeholder={tr("Add a note (e.g. Ali's birthday)")}
                style={{
                  flex: 1,
                  minWidth: 0,
                  padding: '6px 10px',
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.subCardBg,
                  color: theme.textPrimary,
                  fontSize: 12,
                  outline: 'none',
                }}
              />
              <button
                type="submit"
                disabled={!noteText.trim()}
                style={{
                  padding: '6px 12px',
                  borderRadius: 6,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  fontSize: 11.5,
                  fontWeight: 700,
                  cursor: noteText.trim() ? 'pointer' : 'not-allowed',
                  opacity: noteText.trim() ? 1 : 0.45,
                }}
              >
                {tr('Add')}
              </button>
            </div>
            <label
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 6,
                fontSize: 11.5,
                color: theme.textSecondary,
                cursor: 'pointer',
              }}
            >
              <input type="checkbox" checked={yearly} onChange={(e) => setYearly(e.target.checked)} />
              {tr('Repeat every year')}
            </label>
          </form>
        </div>
      )}
    </div>
  );
};
