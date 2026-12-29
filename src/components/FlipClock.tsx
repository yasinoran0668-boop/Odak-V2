import React, { useEffect, useMemo, useRef, useState } from 'react';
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
        borderRadius: Math.max(5, size * 0.12),
        boxShadow: size < 32 ? '0 3px 10px rgba(0,0,0,0.34)' : '0 6px 18px rgba(0,0,0,0.38)',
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
  const rowRef = useRef<HTMLDivElement>(null);
  const [containerWidth, setContainerWidth] = useState<number>(0);

  useEffect(() => {
    const el = rowRef.current;
    if (!el) return;
    const measure = () => {
      const w = el.getBoundingClientRect().width;
      if (w > 0) setContainerWidth(w);
    };
    measure();
    if (typeof ResizeObserver !== 'undefined') {
      const ro = new ResizeObserver(measure);
      ro.observe(el);
      return () => ro.disconnect();
    }
    window.addEventListener('resize', measure);
    return () => window.removeEventListener('resize', measure);
  }, []);

  const effectiveSize = useMemo(() => {
    if (containerWidth <= 0) return size;
    // Estimate exact width coefficient relative to digit `size`
    let widthUnits = 0;
    let constantPx = 6; // small safety padding
    parts.forEach((part, idx) => {
      const isPlain = plainFrom >= 0 && idx >= plainFrom;
      if (isPlain) {
        widthUnits += 0.95;
      } else {
        const count = Math.max(1, String(part).length);
        widthUnits += count * 0.72 + (count - 1) * 0.06;
        constantPx += (count - 1) * 1.5;
      }
      if (idx > 0) {
        if (colons) {
          widthUnits += 0.28; // colon glyph width
          widthUnits += 0.16; // 2 gaps around colon
          constantPx += 6;
        } else {
          widthUnits += 0.16;
          constantPx += 5;
        }
      }
    });
    const maxFitting = (containerWidth - constantPx) / Math.max(1, widthUnits);
    return Math.max(18, Math.min(size, Math.floor(maxFitting)));
  }, [containerWidth, parts, plainFrom, colons, size]);

  const partGap = colons
    ? Math.max(2, Math.round(effectiveSize * 0.09))
    : Math.max(5, Math.round(effectiveSize * 0.16));
  const digitGap = Math.max(2, Math.round(effectiveSize * 0.055));
  const isTiny = effectiveSize < 34;

  return (
    <div
      ref={rowRef}
      style={{
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        gap: partGap,
        flexWrap: 'nowrap',
        width: '100%',
        minWidth: 0,
        overflow: 'hidden',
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
                  fontSize: effectiveSize * 0.78,
                  color: theme.accentColor,
                  fontWeight: 700,
                  lineHeight: 1,
                  paddingBottom: labels ? (isTiny ? 13 : 18) : 4,
                  opacity: 0.9,
                  flexShrink: 0,
                }}
              >
                :
              </span>
            )}
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: isTiny ? 3 : 6, flexShrink: 0 }}>
              {isPlain ? (
                <div
                  style={{
                    height: effectiveSize * 1.1,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    minWidth: effectiveSize * 0.95,
                    borderRadius: Math.max(5, effectiveSize * 0.12),
                    background: theme.subCardBg,
                    border: `1px solid ${theme.cardBorder}`,
                  }}
                >
                  <span
                    className="font-din tabular"
                    style={{
                      fontSize: effectiveSize * 0.76,
                      fontWeight: 700,
                      color: theme.accentColor,
                      lineHeight: 1,
                    }}
                  >
                    {part}
                  </span>
                </div>
              ) : (
                <div style={{ display: 'flex', gap: digitGap }}>
                  {digits.map((ch, di) => (
                    <FlipDigit
                      key={`${idx}-${di}`}
                      value={ch}
                      size={effectiveSize}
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
                    fontSize: isTiny ? 8.5 : 10,
                    fontWeight: 700,
                    letterSpacing: isTiny ? '0.06em' : '0.12em',
                    textTransform: 'uppercase',
                    color: isHighlight ? theme.accentColor : theme.textMuted,
                    whiteSpace: 'nowrap',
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
