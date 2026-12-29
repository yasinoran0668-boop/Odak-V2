import React from 'react';
import { CheckCircle2 } from 'lucide-react';
import { CountdownData } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { FlipRow } from './FlipClock';

interface CountdownViewProps {
  timeData: CountdownData;
  showMilliseconds: boolean;
  showProgress: boolean;
  flipDigits: boolean;
  compact?: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

export const CountdownView: React.FC<CountdownViewProps> = ({
  timeData,
  showMilliseconds,
  showProgress,
  flipDigits,
  compact = false,
  theme,
  tr,
}) => {
  const parts = showMilliseconds
    ? [timeData.days, timeData.hours, timeData.minutes, timeData.seconds, timeData.milliseconds]
    : [timeData.days, timeData.hours, timeData.minutes, timeData.seconds];
  const labels = showMilliseconds
    ? [tr('Days'), tr('Hours'), tr('Mins'), tr('Secs'), tr('Msec')]
    : [tr('Days'), tr('Hours'), tr('Mins'), tr('Secs')];

  const cardStyle: React.CSSProperties = {
    flex: 1,
    minWidth: 68,
    display: 'flex',
    flexDirection: 'column',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
    padding: compact ? '14px 8px' : '22px 10px',
    borderRadius: 10,
    background: theme.subCardBg,
    border: `1px solid ${theme.cardBorder}`,
    position: 'relative',
    overflow: 'hidden',
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: compact ? 10 : 14, height: '100%', justifyContent: 'center' }}>
      <div
        style={{
          flex: 1,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          padding: compact ? '8px 6px' : '16px 8px',
        }}
      >
        {flipDigits ? (
          <FlipRow
            parts={parts}
            labels={labels}
            highlightIndex={3}
            plainFrom={showMilliseconds ? 4 : -1}
            size={compact ? 56 : 78}
            theme={theme}
          />
        ) : (
          <div style={{ display: 'flex', gap: 10, width: '100%', flexWrap: 'wrap' }}>
            {parts.map((val, idx) => {
              const isHighlight = idx === 3;
              return (
                <div
                  key={idx}
                  style={{
                    ...cardStyle,
                    borderColor: isHighlight ? rgbaFromHex(theme.accentColor, 0.45) : theme.cardBorder,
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
                      fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                      fontWeight: 700,
                      fontSize: compact ? 30 : 42,
                      lineHeight: 1,
                      color: isHighlight ? theme.accentColor : theme.textPrimary,
                    }}
                  >
                    {val}
                  </span>
                  <span
                    style={{
                      fontSize: 10,
                      fontWeight: 700,
                      letterSpacing: '0.12em',
                      textTransform: 'uppercase',
                      color: isHighlight ? theme.accentColor : theme.textMuted,
                    }}
                  >
                    {labels[idx]}
                  </span>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {timeData.isExpired && (
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 8,
            padding: '8px 14px',
            borderRadius: 8,
            background: rgbaFromHex(theme.accentColor, 0.14),
            border: `1px solid ${theme.accentColor}`,
            color: theme.accentColor,
            fontSize: 11,
            fontWeight: 700,
            letterSpacing: '0.1em',
          }}
        >
          <CheckCircle2 size={15} />
          <span>{tr('HORIZON REACHED - 100.000% COMPLETED')}</span>
        </div>
      )}

      {showProgress && (
        <div
          style={{
            padding: '10px 14px',
            borderRadius: 8,
            background: theme.subCardBg,
            border: `1px solid ${theme.cardBorder}`,
            display: 'flex',
            flexDirection: 'column',
            gap: 6,
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 10, fontWeight: 700, letterSpacing: '0.12em' }}>
            <span style={{ color: theme.textMuted }}>{tr('JOURNEY TO HORIZON')}</span>
            <span className="tabular" style={{ color: theme.accentColor, fontFamily: 'ui-monospace, SFMono-Regular, monospace' }}>
              {timeData.progressPercent}
            </span>
          </div>
          <div style={{ width: '100%', height: 6, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
            <div
              style={{
                width: `${Math.max(0, Math.min(100, timeData.progressRatio * 100))}%`,
                height: '100%',
                borderRadius: 999,
                background: theme.accentColor,
                boxShadow: `0 0 12px ${rgbaFromHex(theme.accentColor, 0.6)}`,
                transition: 'width 180ms ease-out',
              }}
            />
          </div>
        </div>
      )}
    </div>
  );
};
