import React, { useState } from 'react';
import { Check, Copy, RefreshCw } from 'lucide-react';
import { ThemePalette } from '../lib/theme';

interface QuoteBarProps {
  text: string;
  author: string;
  isLoading: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onRefresh: () => void;
}

export const QuoteBar: React.FC<QuoteBarProps> = ({ text, author, isLoading, theme, tr, onRefresh }) => {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    const full = author ? `"${text}" — ${author}` : `"${text}"`;
    try {
      await navigator.clipboard.writeText(full);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1800);
    } catch {
      // clipboard blocked
    }
  };

  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: 10,
        padding: '10px 14px',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
      }}
    >
      <div style={{ flex: 1, minWidth: 0 }}>
        <div
          style={{
            color: theme.textPrimary,
            fontSize: text.length > 120 ? 11.5 : 12.5,
            fontStyle: 'italic',
            lineHeight: 1.45,
          }}
        >
          “{text}”
        </div>
        {author && (
          <div style={{ color: theme.accentColor, fontSize: 10.5, fontWeight: 700, marginTop: 2 }}>
            — {author}
          </div>
        )}
      </div>

      <div style={{ display: 'flex', gap: 4, flexShrink: 0 }}>
        <button
          type="button"
          onClick={handleCopy}
          title={copied ? tr('Copied to clipboard') : tr('Copy quote')}
          style={{
            width: 28,
            height: 28,
            borderRadius: 7,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: copied ? theme.accentColor : theme.textSecondary,
            display: 'grid',
            placeItems: 'center',
            cursor: 'pointer',
          }}
        >
          {copied ? <Check size={13} /> : <Copy size={13} />}
        </button>
        <button
          type="button"
          onClick={onRefresh}
          title={tr('New quote')}
          style={{
            width: 28,
            height: 28,
            borderRadius: 7,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.textSecondary,
            display: 'grid',
            placeItems: 'center',
            cursor: 'pointer',
          }}
        >
          <RefreshCw size={13} style={{ opacity: isLoading ? 0.5 : 1 }} />
        </button>
      </div>
    </div>
  );
};
