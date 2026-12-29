import React, { useEffect, useState } from 'react';
import { ThemePalette } from '../lib/theme';

interface FlipDigitProps {
  value: string;
  size: number;
  cardColor: string;
  textColor: string;
  accent?: boolean;
}

export const FlipDigit: React.FC<FlipDigitProps> = ({ value, size, cardColor, textColor }) => {
  const [prev, setPrev] = useState(value);
  const [flipKey, setFlipKey] = useState(0);
  const [flipping, setFlipping] = useState(false);

  useEffect(() => {
    if (value !== prev) {
      setFlipping(true);
      setFlipKey((k) => k + 1);
      const t = window.setTimeout(() => {
        setPrev(value);
        setFlipping(false);
      }, 420);
      return () => window.clearTimeout(t);
    }
  }, [value, prev]);

  const width = size * 0.72;
  const height = size * 1.1;
  const fontSize = size * 0.94;

  const topBg = `linear-gradient(180deg, rgba(255,255,255,0.06) 0%, rgba(0,0,0,0.06) 100%), ${cardColor}`;
  const bottomBg = `linear-gradient(180deg, rgba(0,0,0,0.16) 0%, rgba(255,255,255,0.03) 100%), ${cardColor}`;

  return (
    <div
      className="flip-digit"
      style={{
        width,
        height,
        borderRadius: Math.max(6, size * 0.12),
        boxShadow: '0 6px 18px rgba(0,0,0,0.38)',
      }}
    >
      {/* Static upper: new value */}
      <div className="flip-half flip-half-top" style={{ background: topBg }}>
        <span className="flip-glyph" style={{ fontSize, color: textColor }}>
          {value}
        </span>
      </div>

      {/* Static lower: previous value while flipping, new value when settled */}
      <div className="flip-half flip-half-bottom" style={{ background: bottomBg }}>
        <span className="flip-glyph" style={{ fontSize, color: textColor }}>
          {flipping ? prev : value}
        </span>
      </div>

      {/* Animated flaps */}
      {flipping && (
        <React.Fragment key={flipKey}>
          <div className="flip-half flip-half-top flip-top-flap" style={{ background: topBg }}>
            <span className="flip-glyph" style={{ fontSize, color: textColor }}>
              {prev}
            </span>
          </div>
          <div className="flip-half flip-half-bottom flip-bottom-flap" style={{ background: bottomBg }}>
            <span className="flip-glyph" style={{ fontSize, color: textColor }}>
              {value}
            </span>
          </div>
        </React.Fragment>
      )}
    </div>
  );
};

interface FlipRowProps {
  parts: string[];
  labels?: string[];
  highlightIndex?: number;
  plainFrom?: number;
  colons?: boolean;
  size?: number;
  theme: ThemePalette;
}

export const FlipRow: React.FC<FlipRowProps> = ({
  parts,
  labels,
  highlightIndex = -1,
  plainFrom = -1,
  colons = false,
  size = 64,
  theme,
}) => {
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        gap: colons ? Math.max(4, size * 0.12) : Math.max(8, size * 0.2),
        flexWrap: 'wrap',
        width: '100%',
      }}
    >
      {parts.map((part, idx) => {
        const isPlain = plainFrom >= 0 && idx >= plainFrom;
        const isHighlight = idx === highlightIndex;
        const textColor = isHighlight ? theme.accentColor : theme.flipTextColor;
        const digits = String(part).split('');

        return (
          <React.Fragment key={idx}>
            {colons && idx > 0 && (
              <span
                className="font-din"
                style={{
                  fontSize: size * 0.8,
                  color: theme.accentColor,
                  fontWeight: 700,
                  lineHeight: 1,
                  paddingBottom: labels ? 18 : 4,
                  opacity: 0.9,
                }}
              >
                :
              </span>
            )}
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 6 }}>
              {isPlain ? (
                <div
                  style={{
                    height: size * 1.1,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    minWidth: size * 0.95,
                    borderRadius: Math.max(6, size * 0.12),
                    background: theme.subCardBg,
                    border: `1px solid ${theme.cardBorder}`,
                  }}
                >
                  <span
                    className="font-din tabular"
                    style={{
                      fontSize: size * 0.78,
                      fontWeight: 700,
                      color: theme.accentColor,
                      lineHeight: 1,
                    }}
                  >
                    {part}
                  </span>
                </div>
              ) : (
                <div style={{ display: 'flex', gap: Math.max(3, size * 0.06) }}>
                  {digits.map((ch, di) => (
                    <FlipDigit
                      key={`${idx}-${di}`}
                      value={ch}
                      size={size}
                      cardColor={theme.flipCardBg}
                      textColor={textColor}
                      accent={isHighlight}
                    />
                  ))}
                </div>
              )}
              {labels && labels[idx] && (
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
              )}
            </div>
          </React.Fragment>
        );
      })}
    </div>
  );
};
