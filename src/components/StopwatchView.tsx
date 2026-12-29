import React from 'react';
import { Flag, Pause, Play, RotateCcw } from 'lucide-react';
import { StopwatchData } from '../lib/types';
import { ThemePalette } from '../lib/theme';

interface StopwatchViewProps {
  stopwatchData: StopwatchData;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onStart: () => void;
  onPause: () => void;
  onReset: () => void;
  onLap: () => void;
}

export const StopwatchView: React.FC<StopwatchViewProps> = ({
  stopwatchData,
  theme,
  tr,
  onStart,
  onPause,
  onReset,
  onLap,
}) => {
  const btnBase: React.CSSProperties = {
    flex: 1,
    height: 38,
    borderRadius: 8,
    display: 'inline-flex',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
    fontSize: 11,
    fontWeight: 700,
    letterSpacing: '0.1em',
    cursor: 'pointer',
    borderWidth: 1,
    borderStyle: 'solid',
    borderColor: theme.cardBorder,
    transition: 'all 140ms ease',
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10, height: '100%' }}>
      <div
        style={{
          height: 116,
          borderRadius: 10,
          background: theme.subCardBg,
          border: `1px solid ${theme.cardBorder}`,
          display: 'flex',
          alignItems: 'baseline',
          justifyContent: 'center',
          paddingTop: 32,
          position: 'relative',
          overflow: 'hidden',
          flexShrink: 0,
        }}
      >
        <div
          style={{
            position: 'absolute',
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            background: `linear-gradient(90deg, transparent, ${theme.specularGlint}, transparent)`,
          }}
        />
        <span
          className="tabular"
          style={{
            color: theme.textPrimary,
            fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
            fontWeight: 700,
            fontSize: stopwatchData.hasHours ? 'clamp(26px, 8.5vw, 36px)' : 'clamp(30px, 10.5vw, 46px)',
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
            fontSize: stopwatchData.hasHours ? 'clamp(18px, 5.5vw, 26px)' : 'clamp(20px, 6.5vw, 32px)',
            lineHeight: 1,
            marginLeft: 2,
          }}
        >
          .{stopwatchData.hundredths}
        </span>
      </div>

      <div style={{ display: 'flex', gap: 8 }}>
        <button
          type="button"
          onClick={stopwatchData.running ? onPause : onStart}
          style={{
            ...btnBase,
            borderColor: 'transparent',
            background: stopwatchData.running ? theme.dangerBg : theme.successBg,
            color: stopwatchData.running ? theme.onDangerFg : theme.onAccentFg,
          }}
        >
          {stopwatchData.running ? <Pause size={14} /> : <Play size={14} />}
          {stopwatchData.running ? tr('PAUSE') : tr('START')}
        </button>

        <button
          type="button"
          disabled={!stopwatchData.running}
          onClick={onLap}
          style={{
            ...btnBase,
            background: theme.buttonBg,
            color: theme.buttonFg,
            opacity: stopwatchData.running ? 1 : 0.45,
            cursor: stopwatchData.running ? 'pointer' : 'not-allowed',
          }}
        >
          <Flag size={14} />
          {tr('LAP')}
        </button>

        <button
          type="button"
          onClick={onReset}
          style={{
            ...btnBase,
            background: theme.buttonBg,
            color: theme.textSecondary,
          }}
        >
          <RotateCcw size={14} />
          {tr('RESET')}
        </button>
      </div>

      <div
        style={{
          flex: 1,
          minHeight: 120,
          borderRadius: 10,
          background: theme.subCardBg,
          border: `1px solid ${theme.cardBorder}`,
          padding: 10,
          overflowY: 'auto',
          display: 'flex',
          flexDirection: 'column',
          gap: 3,
        }}
      >
        {stopwatchData.laps.length === 0 ? (
          <div
            style={{
              flex: 1,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 8,
              color: theme.textMuted,
              fontSize: 12,
              textAlign: 'center',
            }}
          >
            <Flag size={20} style={{ opacity: 0.6 }} />
            <span>{tr('Press LAP while running to record split times')}</span>
          </div>
        ) : (
          stopwatchData.laps.map((lap, idx) => (
            <div
              key={lap.lapNumber}
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                padding: '6px 10px',
                borderRadius: 6,
                background: idx % 2 === 0 ? theme.rowAlt : 'transparent',
                fontFamily: 'ui-monospace, SFMono-Regular, monospace',
                fontSize: 12,
              }}
            >
              <span style={{ color: theme.textMuted }}>{tr('Lap %1', lap.lapNumber)}</span>
              <span style={{ display: 'flex', gap: 18 }}>
                <span className="tabular" style={{ color: theme.textSecondary }}>
                  +{lap.splitTime}
                </span>
                <span className="tabular" style={{ color: theme.textPrimary, fontWeight: 700 }}>
                  {lap.totalTime}
                </span>
              </span>
            </div>
          ))
        )}
      </div>
    </div>
  );
};
