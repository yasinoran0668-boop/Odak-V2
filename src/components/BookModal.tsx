import React from 'react';
import { BookOpen, X } from 'lucide-react';
import { ThemePalette } from '../lib/theme';

interface BookModalProps {
  open: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onClose: () => void;
}

export const BookModal: React.FC<BookModalProps> = ({ open, theme, tr, onClose }) => {
  if (!open) return null;

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 90,
        background: 'rgba(2, 6, 23, 0.92)',
        display: 'flex',
        flexDirection: 'column',
      }}
    >
      <div
        style={{
          height: 44,
          padding: '0 14px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          background: theme.cardBg,
          borderBottom: `1px solid ${theme.cardBorder}`,
          color: theme.textPrimary,
          flexShrink: 0,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, fontWeight: 700 }}>
          <BookOpen size={15} color={theme.accentColor} />
          <span>Yanlış Sorular Kitabım</span>
        </div>
        <button
          type="button"
          onClick={onClose}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 5,
            padding: '5px 10px',
            borderRadius: 7,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.textPrimary,
            fontSize: 11.5,
            fontWeight: 700,
            cursor: 'pointer',
          }}
        >
          <X size={14} />
          {tr('Close')}
        </button>
      </div>
      <iframe
        title="Yanlış Sorular Kitabım"
        src="/book/index.html"
        style={{
          flex: 1,
          width: '100%',
          border: 'none',
          background: '#0b1120',
        }}
      />
    </div>
  );
};
