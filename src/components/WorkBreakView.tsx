import React, { useEffect, useRef, useState } from 'react';
import { BookMarked, Pause, Play, Plus, RotateCcw } from 'lucide-react';
import { WorkBreakData } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { FlipRow } from './FlipClock';

interface WorkBreakViewProps {
  wbData: WorkBreakData;
  flipDigits: boolean;
  compact?: boolean;
  subjects?: string[];
  activeSubject?: string;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onMode: (pomodoro: boolean) => void;
  onToggle: () => void;
  onPause: () => void;
  onReset: () => void;
  onSelectSubject?: (subject: string) => void;
  onAddSubject?: (subject: string) => void;
}

export const WorkBreakView: React.FC<WorkBreakViewProps> = ({
  wbData,
  flipDigits,
  compact = false,
  subjects = [],
  activeSubject = '',
  theme,
  tr,
  onMode,
  onToggle,
  onPause,
  onReset,
  onSelectSubject,
  onAddSubject,
}) => {
  const [resetArmed, setResetArmed] = useState(false);
  const [addingSubject, setAddingSubject] = useState(false);
  const [subjectDraft, setSubjectDraft] = useState('');
  const armTimer = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (armTimer.current) window.clearTimeout(armTimer.current);
    };
  }, []);

  const isIdle = wbData.active === 'idle';
  const isWorking = wbData.active === 'work';
  const isPomodoro = wbData.pomodoro;

  const phaseLabel =
    wbData.phase === 'work'
      ? tr('WORK')
      : wbData.breakIsLong
        ? tr('LONG BREAK')
        : tr('SHORT BREAK');
  const statusLabel = isIdle ? (wbData.hasProgress ? tr('PAUSED') : tr('READY')) : tr('RUNNING');

  const toggleLabel = isIdle
    ? isPomodoro && wbData.hasProgress
      ? tr('RESUME')
      : tr('START WORK')
    : isWorking
      ? tr('TAKE BREAK')
      : tr('BACK TO WORK');

  const handleResetClick = () => {
    if (resetArmed) {
      if (armTimer.current) window.clearTimeout(armTimer.current);
      setResetArmed(false);
      onReset();
    } else {
      setResetArmed(true);
      armTimer.current = window.setTimeout(() => setResetArmed(false), 3000);
    }
  };

  const renderTimeDigits = (hms: string, isActive: boolean, small?: boolean) => {
    const parts = hms.split(':');
    if (flipDigits && !compact) {
      return (
        <FlipRow
          parts={parts}
          colons
          highlightIndex={isActive ? parts.length - 1 : -1}
          size={small ? 44 : 60}
          theme={theme}
        />
      );
    }
    return (
      <div
        className="tabular"
        style={{
          fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
          fontWeight: 700,
          fontSize: compact ? 'clamp(16px, 4.8vw, 22px)' : small ? 'clamp(18px, 5vw, 28px)' : 'clamp(26px, 8vw, 42px)',
          color: isActive ? theme.accentColor : theme.textPrimary,
          lineHeight: 1.1,
        }}
      >
        {hms}
      </div>
    );
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 8, height: '100%' }}>
      {/* Mode switch */}
      <div style={{ display: 'flex', gap: 6 }}>
        {[
          { label: 'FREE', pomodoro: false },
          { label: 'POMODORO', pomodoro: true },
        ].map((item) => {
          const selected = isPomodoro === item.pomodoro;
          return (
            <button
              key={item.label}
              type="button"
              onClick={() => onMode(item.pomodoro)}
              style={{
                flex: 1,
                height: 28,
                borderRadius: 6,
                background: selected ? rgbaFromHex(theme.accentColor, 0.18) : theme.buttonBg,
                border: `1px solid ${selected ? theme.accentColor : theme.cardBorder}`,
                color: selected ? theme.accentColor : theme.textSecondary,
                fontSize: 10,
                fontWeight: 700,
                letterSpacing: '0.12em',
                cursor: 'pointer',
              }}
            >
              {tr(item.label)}
            </button>
          );
        })}
      </div>

      {/* Subject selector strip */}
      {!compact && subjects.length > 0 && onSelectSubject && (
        <div style={{ display: 'flex', alignItems: 'center', gap: 5, flexWrap: 'wrap' }}>
          <span
            style={{
              fontSize: 9.5,
              fontWeight: 700,
              letterSpacing: '0.12em',
              color: theme.textMuted,
              display: 'inline-flex',
              alignItems: 'center',
              gap: 4,
              marginRight: 2,
            }}
          >
            <BookMarked size={11} />
            {tr('SUBJECT')}
          </span>
          <div style={{ display: 'flex', gap: 4, flexWrap: 'wrap', flex: 1, minWidth: 0 }}>
            {subjects.map((subj) => {
              const active = subj === activeSubject;
              return (
                <button
                  key={subj}
                  type="button"
                  onClick={() => onSelectSubject(subj)}
                  style={{
                    height: 22,
                    padding: '0 8px',
                    borderRadius: 999,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: active ? theme.accentColor : theme.cardBorder,
                    background: active ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
                    color: active ? theme.accentColor : theme.textSecondary,
                    fontSize: 10.5,
                    fontWeight: active ? 700 : 500,
                    cursor: 'pointer',
                    whiteSpace: 'nowrap',
                  }}
                >
                  {subj}
                </button>
              );
            })}
            {onAddSubject && !addingSubject && (
              <button
                type="button"
                onClick={() => setAddingSubject(true)}
                title={tr('Add subject')}
                style={{
                  height: 22,
                  padding: '0 7px',
                  borderRadius: 999,
                  borderWidth: 1,
                  borderStyle: 'dashed',
                  borderColor: theme.cardBorder,
                  background: 'transparent',
                  color: theme.textMuted,
                  fontSize: 10.5,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 2,
                  cursor: 'pointer',
                }}
              >
                <Plus size={11} />
              </button>
            )}
            {onAddSubject && addingSubject && (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  const clean = subjectDraft.trim();
                  if (clean) {
                    onAddSubject(clean);
                    onSelectSubject(clean);
                  }
                  setSubjectDraft('');
                  setAddingSubject(false);
                }}
                style={{ display: 'inline-flex', gap: 4 }}
              >
                <input
                  autoFocus
                  type="text"
                  maxLength={32}
                  value={subjectDraft}
                  onChange={(e) => setSubjectDraft(e.target.value)}
                  onBlur={() => {
                    if (!subjectDraft.trim()) setAddingSubject(false);
                  }}
                  placeholder={tr('Subject name')}
                  style={{
                    height: 22,
                    width: 110,
                    padding: '0 8px',
                    borderRadius: 999,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: theme.accentColor,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 10.5,
                    outline: 'none',
                  }}
                />
              </form>
            )}
          </div>
        </div>
      )}

      {/* Main card(s) */}
      {isPomodoro ? (
        <div
          style={{
            flex: 1,
            minHeight: compact ? 100 : 150,
            borderRadius: 10,
            background: theme.subCardBg,
            border: `1px solid ${!isIdle ? rgbaFromHex(theme.accentColor, 0.5) : theme.cardBorder}`,
            padding: compact ? 10 : 16,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 10,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 10, fontWeight: 700, letterSpacing: '0.16em' }}>
            <span style={{ color: theme.accentColor }}>{phaseLabel}</span>
            <span style={{ color: theme.textMuted }}>·</span>
            <span style={{ color: theme.textMuted }}>{statusLabel}</span>
          </div>

          {renderTimeDigits(wbData.phaseRemaining, !isIdle, false)}

          {/* Session dots */}
          <div style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
            {Array.from({ length: wbData.sessionsPerSet }).map((_, i) => (
              <span
                key={i}
                style={{
                  width: 8,
                  height: 8,
                  borderRadius: '50%',
                  background: i < wbData.sessionsDone ? theme.accentColor : theme.rowAlt,
                  border: `1px solid ${i < wbData.sessionsDone ? theme.accentColor : theme.cardBorder}`,
                }}
              />
            ))}
          </div>

          <div style={{ width: '100%', height: 5, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
            <div
              style={{
                width: `${Math.max(0, Math.min(100, wbData.phaseProgress * 100))}%`,
                height: '100%',
                background: theme.accentColor,
                transition: 'width 200ms linear',
              }}
            />
          </div>
        </div>
      ) : (
        <div style={{ flex: 1, display: 'flex', gap: 8, minHeight: compact ? 95 : 140 }}>
          {[
            { label: tr('WORK'), value: wbData.workTime, active: isWorking },
            { label: tr('BREAK'), value: wbData.breakTime, active: wbData.active === 'break' },
          ].map((c) => (
            <div
              key={c.label}
              style={{
                flex: 1,
                borderRadius: 10,
                background: theme.subCardBg,
                border: `1px solid ${c.active ? theme.accentColor : theme.cardBorder}`,
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                padding: compact ? 8 : 12,
                boxShadow: c.active ? `0 0 18px ${rgbaFromHex(theme.accentColor, 0.16)}` : 'none',
              }}
            >
              <span
                style={{
                  fontSize: 10,
                  fontWeight: 700,
                  letterSpacing: '0.16em',
                  color: c.active ? theme.accentColor : theme.textMuted,
                }}
              >
                {c.label}
              </span>
              {renderTimeDigits(c.value, c.active, true)}
            </div>
          ))}
        </div>
      )}

      {/* Controls */}
      <div style={{ display: 'flex', gap: 6 }}>
        <button
          type="button"
          onClick={onToggle}
          style={{
            flex: 1.8,
            height: 36,
            borderRadius: 7,
            border: 'none',
            background: isWorking ? theme.dangerBg : theme.successBg,
            color: isWorking ? theme.onDangerFg : theme.onAccentFg,
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 6,
            fontSize: 10.5,
            fontWeight: 700,
            letterSpacing: '0.1em',
            cursor: 'pointer',
          }}
        >
          {isWorking ? <Pause size={14} /> : <Play size={14} />}
          {toggleLabel}
        </button>

        <button
          type="button"
          disabled={isIdle}
          onClick={onPause}
          style={{
            flex: 1,
            height: 36,
            borderRadius: 7,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.buttonFg,
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 5,
            fontSize: 10.5,
            fontWeight: 700,
            letterSpacing: '0.1em',
            opacity: isIdle ? 0.45 : 1,
            cursor: isIdle ? 'not-allowed' : 'pointer',
          }}
        >
          <Pause size={13} />
          {!compact && tr('PAUSE')}
        </button>

        <button
          type="button"
          onClick={handleResetClick}
          style={{
            flex: 1,
            height: 36,
            borderRadius: 7,
            border: `1px solid ${resetArmed ? 'transparent' : theme.cardBorder}`,
            background: resetArmed ? theme.dangerBg : theme.buttonBg,
            color: resetArmed ? theme.onDangerFg : theme.textSecondary,
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 5,
            fontSize: 10.5,
            fontWeight: 700,
            letterSpacing: '0.1em',
            cursor: 'pointer',
          }}
        >
          <RotateCcw size={13} />
          {!compact && (resetArmed ? tr('CONFIRM') : tr('RESET'))}
        </button>
      </div>

      {/* Footer totals */}
      <div
        style={{
          height: 28,
          borderRadius: 7,
          background: theme.subCardBg,
          border: `1px solid ${theme.cardBorder}`,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 10,
          fontSize: 10.5,
        }}
      >
        {isPomodoro ? (
          <span
            className="tabular"
            style={{ color: theme.textSecondary, fontFamily: 'ui-monospace, SFMono-Regular, monospace', fontWeight: 700 }}
          >
            {tr('WORK')} {wbData.workTime} &nbsp;&nbsp; {tr('BREAK')} {wbData.breakTime}
          </span>
        ) : (
          <>
            <span style={{ color: theme.textMuted, fontWeight: 600, letterSpacing: '0.12em' }}>{tr('TOTAL')}</span>
            <span
              className="tabular"
              style={{ color: theme.textSecondary, fontFamily: 'ui-monospace, SFMono-Regular, monospace', fontWeight: 700 }}
            >
              {wbData.totalTime}
            </span>
          </>
        )}
      </div>
    </div>
  );
};
