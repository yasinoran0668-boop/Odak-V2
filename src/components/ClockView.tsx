import React from 'react';
import { ClockData } from '../lib/types';
import { ThemePalette } from '../lib/theme';
import { FlipRow } from './FlipClock';

interface ClockViewProps {
  clockData: ClockData;
  flipDigits: boolean;
  compact?: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

export const ClockView: React.FC<ClockViewProps> = ({ clockData, flipDigits, compact = false, theme, tr }) => {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: compact ? 8 : 12, height: '100%' }}>
      <div
        style={{
          flex: 1,
          borderRadius: 10,
          background: theme.subCardBg,
          border: `1px solid ${theme.cardBorder}`,
          position: 'relative',
          padding: compact ? '10px 8px' : '20px 14px',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: compact ? 6 : 12,
          overflow: 'hidden',
          minWidth: 0,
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

        <div
          style={{
            color: theme.accentColor,
            fontSize: compact ? 'clamp(10px, 2.8vw, 13px)' : 'clamp(13px, 3.8vw, 20px)',
            fontWeight: 700,
            letterSpacing: compact ? '0.18em' : '0.22em',
            textTransform: 'uppercase',
            textAlign: 'center',
          }}
        >
          {clockData.weekday}
        </div>

        {flipDigits ? (
          <FlipRow
            parts={[clockData.hours, clockData.minutes, clockData.seconds]}
            colons
            highlightIndex={2}
            size={compact ? 38 : 74}
            theme={theme}
          />
        ) : (
          <div
            className="tabular"
            style={{
              fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
              fontSize: compact ? 'clamp(22px, 6.5vw, 34px)' : 'clamp(30px, 9.5vw, 64px)',
              fontWeight: 700,
              letterSpacing: '0.02em',
              display: 'flex',
              alignItems: 'center',
              gap: 4,
            }}
          >
            <span style={{ color: theme.textPrimary }}>{clockData.hours}</span>
            <span style={{ color: theme.accentColor }}>:</span>
            <span style={{ color: theme.textPrimary }}>{clockData.minutes}</span>
            <span style={{ color: theme.accentColor }}>:</span>
            <span style={{ color: theme.accentColor }}>{clockData.seconds}</span>
          </div>
        )}

        <div
          className="tabular"
          style={{
            color: theme.textSecondary,
            fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
            fontWeight: 600,
            fontSize: compact ? 13 : 18,
          }}
        >
          {clockData.smallHours}:{clockData.minutes}:{clockData.seconds}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap', justifyContent: 'center' }}>
          <span
            className="tabular"
            style={{
              color: theme.textPrimary,
              fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
              fontWeight: 600,
              fontSize: compact ? 11 : 'clamp(12px, 3vw, 16px)',
            }}
          >
            {clockData.dateNumeric}
          </span>
          <span style={{ width: 1, height: 12, background: theme.cardBorder }} />
          <span
            style={{
              color: theme.textSecondary,
              fontWeight: 600,
              fontSize: compact ? 11 : 'clamp(12px, 3vw, 16px)',
              letterSpacing: '0.08em',
            }}
          >
            {clockData.dateWritten}
          </span>
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(2, minmax(0, 1fr))', gap: 6 }}>
        {[
          { label: tr('DAY:'), value: String(clockData.dayOfYear) },
          { label: tr('ISO WK:'), value: `#${clockData.weekOfYear}` },
        ].map((pill) => (
          <div
            key={pill.label}
            style={{
              minHeight: 28,
              borderRadius: 7,
              background: theme.subCardBg,
              border: `1px solid ${theme.cardBorder}`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexWrap: 'wrap',
              gap: 3,
              padding: '3px 4px',
              minWidth: 0,
            }}
          >
            <span style={{ color: theme.textMuted, fontSize: 8.5, fontWeight: 700, letterSpacing: '0.04em', whiteSpace: 'nowrap' }}>{pill.label}</span>
            <span
              className="tabular"
              style={{
                color: theme.textPrimary,
                fontSize: 9.5,
                fontWeight: 700,
                fontFamily: 'ui-monospace, SFMono-Regular, monospace',
                whiteSpace: 'nowrap',
              }}
            >
              {pill.value}
            </span>
          </div>
        ))}
      </div>
    </div>
  );
};
