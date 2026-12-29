import React, { useState } from 'react';
import { Download, Share, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { usePWAInstall } from '../lib/usePWAInstall';

interface PWAInstallButtonProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  compact?: boolean;
}

export const PWAInstallButton: React.FC<PWAInstallButtonProps> = ({ theme, tr, compact = false }) => {
  const { isInstallable, isInstalled, isIOS, install } = usePWAInstall();
  const [showIOSGuide, setShowIOSGuide] = useState(false);

  if (isInstalled) return null;

  if (isInstallable) {
    return (
      <button
        type="button"
        onClick={install}
        title={tr('Install App')}
        style={{
          height: 28,
          padding: compact ? '0 8px' : '0 10px',
          borderRadius: 999,
          border: `1px solid ${rgbaFromHex(theme.accentColor, 0.45)}`,
          background: rgbaFromHex(theme.accentColor, 0.14),
          color: theme.accentColor,
          fontSize: 10,
          fontWeight: 700,
          display: 'inline-flex',
          alignItems: 'center',
          gap: 5,
          cursor: 'pointer',
          whiteSpace: 'nowrap',
        }}
      >
        <Download size={12} />
        {!compact && <span>{tr('Install App')}</span>}
      </button>
    );
  }

  if (isIOS) {
    return (
      <>
        <button
          type="button"
          onClick={() => setShowIOSGuide(true)}
          title={tr('Install on iOS')}
          style={{
            height: 28,
            padding: compact ? '0 8px' : '0 10px',
            borderRadius: 999,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.textPrimary,
            fontSize: 10,
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 5,
            cursor: 'pointer',
            whiteSpace: 'nowrap',
          }}
        >
          <Share size={12} color={theme.accentColor} />
          {!compact && <span>{tr('Install App')}</span>}
        </button>

        {showIOSGuide && (
          <div
            onClick={() => setShowIOSGuide(false)}
            style={{
              position: 'fixed',
              inset: 0,
              zIndex: 120,
              background: 'rgba(0,0,0,0.68)',
              backdropFilter: 'blur(6px)',
              display: 'grid',
              placeItems: 'center',
              padding: 16,
            }}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              style={{
                width: '100%',
                maxWidth: 340,
                borderRadius: 14,
                background: theme.cardBg,
                border: `1px solid ${theme.cardBorderHover}`,
                padding: 18,
                display: 'flex',
                flexDirection: 'column',
                gap: 10,
                color: theme.textPrimary,
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                <strong style={{ fontSize: 14 }}>{tr('Install on iPhone / iPad')}</strong>
                <button
                  type="button"
                  onClick={() => setShowIOSGuide(false)}
                  style={{
                    width: 26,
                    height: 26,
                    borderRadius: 6,
                    border: 'none',
                    background: theme.buttonBg,
                    color: theme.textSecondary,
                    display: 'grid',
                    placeItems: 'center',
                    cursor: 'pointer',
                  }}
                >
                  <X size={14} />
                </button>
              </div>
              <p style={{ margin: 0, fontSize: 12.5, lineHeight: 1.55, color: theme.textSecondary }}>
                {tr('1. Tap the Share button in Safari.')}
                <br />
                {tr('2. Scroll down and tap Add to Home Screen.')}
              </p>
            </div>
          </div>
        )}
      </>
    );
  }

  return null;
};
