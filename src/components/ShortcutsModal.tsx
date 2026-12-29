import React from 'react';
import { Keyboard, X } from 'lucide-react';
import { ThemePalette } from '../lib/theme';

interface ShortcutsModalProps {
  open: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onClose: () => void;
}

export const ShortcutsModal: React.FC<ShortcutsModalProps> = ({ open, theme, tr, onClose }) => {
  if (!open) return null;

  const items = [
    { keys: '1 – 8', desc: tr('Switch between main tabs') },
    { keys: 'F', desc: tr('Toggle fullscreen') },
    { keys: 'Z', desc: tr('Toggle Zen Focus mode') },
    { keys: 'Space', desc: tr('Start or pause focus timer (in Focus/Zen)') },
    { keys: '?', desc: tr('Show keyboard shortcuts') },
    { keys: 'Esc', desc: tr('Close active modal or Zen mode') },
  ];

  return (
    <div
      onClick={onClose}
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 90,
        background: 'rgba(0, 0, 0, 0.65)',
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
          maxWidth: 440,
          borderRadius: 14,
          background: theme.cardBg,
          borderWidth: 1,
          borderStyle: 'solid',
          borderColor: theme.cardBorderHover,
          boxShadow: '0 24px 60px rgba(0, 0, 0, 0.6)',
          overflow: 'hidden',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '13px 16px',
            borderBottomWidth: 1,
            borderBottomStyle: 'solid',
            borderBottomColor: theme.cardBorder,
          }}
        >
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8, color: theme.textPrimary, fontSize: 14, fontWeight: 700 }}>
            <Keyboard size={16} color={theme.accentColor} />
            {tr('Keyboard Shortcuts')}
          </span>
          <button
            type="button"
            onClick={onClose}
            aria-label={tr('Close')}
            style={{
              width: 28,
              height: 28,
              borderRadius: 8,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              background: theme.buttonBg,
              color: theme.textPrimary,
              display: 'grid',
              placeItems: 'center',
              cursor: 'pointer',
            }}
          >
            <X size={15} />
          </button>
        </div>

        <div style={{ padding: 14, display: 'flex', flexDirection: 'column', gap: 6 }}>
          {items.map((item) => (
            <div
              key={item.keys}
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                padding: '7px 10px',
                borderRadius: 8,
                background: theme.rowAlt,
              }}
            >
              <span style={{ fontSize: 12.5, color: theme.textSecondary }}>{item.desc}</span>
              <kbd
                style={{
                  fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                  fontSize: 11,
                  fontWeight: 700,
                  color: theme.accentColor,
                  background: theme.buttonBg,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  borderRadius: 5,
                  padding: '2px 7px',
                  whiteSpace: 'nowrap',
                }}
              >
                {item.keys}
              </kbd>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};
