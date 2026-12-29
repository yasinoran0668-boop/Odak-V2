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
          padding: compact ? '14px 10px' : '22px 18px',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: compact ? 8 : 14,
          overflow: 'hidden',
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
            fontSize: compact ? 13 : 20,
            fontWeight: 700,
            letterSpacing: '0.25em',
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
              fontSize: compact ? 34 : 64,
              fontWeight: 700,
              letterSpacing: '0.02em',
              display: 'flex',
              alignItems: 'center',
              gap: 6,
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

        <div style={{ display: 'flex', alignItems: 'center', gap: 14, flexWrap: 'wrap', justifyContent: 'center' }}>
          <span
            className="tabular"
            style={{
              color: theme.textPrimary,
              fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
              fontWeight: 600,
              fontSize: compact ? 12 : 16,
            }}
          >
            {clockData.dateNumeric}
          </span>
          <span style={{ width: 1, height: 14, background: theme.cardBorder }} />
          <span
            style={{
              color: theme.textSecondary,
              fontWeight: 600,
              fontSize: compact ? 12 : 16,
              letterSpacing: '0.12em',
            }}
          >
            {clockData.dateWritten}
          </span>
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 8 }}>
        {[
          { label: tr('ZONE:'), value: clockData.timeZone },
          { label: tr('DAY:'), value: String(clockData.dayOfYear) },
          { label: tr('ISO WK:'), value: `#${clockData.weekOfYear}` },
        ].map((pill) => (
          <div
            key={pill.label}
            style={{
              height: 30,
              borderRadius: 7,
              background: theme.subCardBg,
              border: `1px solid ${theme.cardBorder}`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              padding: '0 6px',
            }}
          >
            <span style={{ color: theme.textMuted, fontSize: 9, fontWeight: 700, letterSpacing: '0.06em' }}>{pill.label}</span>
            <span
              className="tabular"
              style={{
                color: theme.textPrimary,
                fontSize: 10.5,
                fontWeight: 700,
                fontFamily: 'ui-monospace, SFMono-Regular, monospace',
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
