import React from 'react';
import { Check } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../lib/theme';

interface MarkdownViewProps {
  source: string;
  theme: ThemePalette;
  emptyText: string;
  onToggleCheckbox?: (lineIndex: number) => void;
}

function renderInline(text: string, theme: ThemePalette): React.ReactNode[] {
  const parts: React.ReactNode[] = [];
  const pattern = /(\*\*[^*]+\*\*|~~[^~]+~~|`[^`]+`|\*[^*]+\*)/g;
  let lastIndex = 0;
  let match: RegExpExecArray | null;
  let key = 0;

  while ((match = pattern.exec(text)) !== null) {
    if (match.index > lastIndex) {
      parts.push(text.slice(lastIndex, match.index));
    }
    const token = match[0];
    if (token.startsWith('**') && token.endsWith('**')) {
      parts.push(
        <strong key={key++} style={{ fontWeight: 700, color: theme.textPrimary }}>
          {token.slice(2, -2)}
        </strong>
      );
    } else if (token.startsWith('~~') && token.endsWith('~~')) {
      parts.push(
        <del key={key++} style={{ color: theme.textMuted }}>
          {token.slice(2, -2)}
        </del>
      );
    } else if (token.startsWith('`') && token.endsWith('`')) {
      parts.push(
        <code
          key={key++}
          style={{
            padding: '1px 5px',
            borderRadius: 4,
            background: theme.rowAlt,
            border: `1px solid ${theme.cardBorder}`,
            fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
            fontSize: '0.9em',
            color: theme.accentColor,
          }}
        >
          {token.slice(1, -1)}
        </code>
      );
    } else if (token.startsWith('*') && token.endsWith('*')) {
      parts.push(
        <em key={key++} style={{ fontStyle: 'italic' }}>
          {token.slice(1, -1)}
        </em>
      );
    }
    lastIndex = match.index + token.length;
  }

  if (lastIndex < text.length) {
    parts.push(text.slice(lastIndex));
  }
  return parts;
}

export const MarkdownView: React.FC<MarkdownViewProps> = ({ source, theme, emptyText, onToggleCheckbox }) => {
  if (!source.trim()) {
    return (
      <div
        style={{
          color: theme.textMuted,
          fontSize: 12,
          fontStyle: 'italic',
          padding: 12,
        }}
      >
        {emptyText}
      </div>
    );
  }

  const lines = source.replace(/\r\n?/g, '\n').split('\n');
  const nodes: React.ReactNode[] = [];
  let inCode = false;
  let codeLines: string[] = [];

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];

    if (line.trim().startsWith('```')) {
      if (inCode) {
        nodes.push(
          <pre
            key={`code-${i}`}
            style={{
              margin: '6px 0',
              padding: '8px 10px',
              borderRadius: 7,
              background: theme.rowAlt,
              border: `1px solid ${theme.cardBorder}`,
              overflowX: 'auto',
              fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
              fontSize: 11.5,
              lineHeight: 1.5,
              color: theme.textPrimary,
            }}
          >
            {codeLines.join('\n')}
          </pre>
        );
        codeLines = [];
        inCode = false;
      } else {
        inCode = true;
      }
      continue;
    }

    if (inCode) {
      codeLines.push(line);
      continue;
    }

    if (/^-{3,}$|^\*{3,}$/.test(line.trim())) {
      nodes.push(
        <hr
          key={`hr-${i}`}
          style={{ border: 'none', borderTop: `1px solid ${theme.cardBorder}`, margin: '8px 0' }}
        />
      );
      continue;
    }

    const hMatch = line.match(/^(#{1,3})\s+(.*)$/);
    if (hMatch) {
      const level = hMatch[1].length;
      nodes.push(
        <div
          key={`h-${i}`}
          style={{
            fontWeight: 700,
            color: level === 1 ? theme.accentColor : theme.textPrimary,
            fontSize: level === 1 ? 16 : level === 2 ? 14 : 13,
            margin: level === 1 ? '8px 0 4px' : '6px 0 3px',
            borderBottom: level === 1 ? `1px solid ${theme.cardBorder}` : 'none',
            paddingBottom: level === 1 ? 3 : 0,
          }}
        >
          {renderInline(hMatch[2], theme)}
        </div>
      );
      continue;
    }

    const checkMatch = line.match(/^\s*[-*]\s+\[([ xX])\]\s*(.*)$/);
    if (checkMatch) {
      const checked = checkMatch[1].toLowerCase() === 'x';
      const lineIdx = i;
      nodes.push(
        <div
          key={`chk-${i}`}
          onClick={() => onToggleCheckbox?.(lineIdx)}
          style={{
            display: 'flex',
            alignItems: 'flex-start',
            gap: 7,
            margin: '3px 0',
            cursor: onToggleCheckbox ? 'pointer' : 'default',
            fontSize: 12.5,
            lineHeight: 1.45,
          }}
        >
          <span
            style={{
              width: 15,
              height: 15,
              marginTop: 2,
              borderRadius: 4,
              border: `1.5px solid ${checked ? theme.accentColor : theme.textMuted}`,
              background: checked ? theme.accentColor : 'transparent',
              color: theme.onAccentFg,
              display: 'grid',
              placeItems: 'center',
              flexShrink: 0,
            }}
          >
            {checked && <Check size={10} strokeWidth={3} />}
          </span>
          <span
            style={{
              color: checked ? theme.textMuted : theme.textPrimary,
              textDecoration: checked ? 'line-through' : 'none',
            }}
          >
            {renderInline(checkMatch[2], theme)}
          </span>
        </div>
      );
      continue;
    }

    const quoteMatch = line.match(/^>\s*(.*)$/);
    if (quoteMatch) {
      nodes.push(
        <blockquote
          key={`q-${i}`}
          style={{
            margin: '4px 0',
            padding: '4px 10px',
            borderLeft: `3px solid ${theme.accentColor}`,
            background: rgbaFromHex(theme.accentColor, 0.08),
            borderRadius: '0 6px 6px 0',
            color: theme.textSecondary,
            fontSize: 12.5,
            fontStyle: 'italic',
          }}
        >
          {renderInline(quoteMatch[1], theme)}
        </blockquote>
      );
      continue;
    }

    const bulletMatch = line.match(/^\s*[-*•]\s+(.*)$/);
    if (bulletMatch) {
      nodes.push(
        <div
          key={`b-${i}`}
          style={{ display: 'flex', gap: 7, paddingLeft: 6, margin: '2px 0', fontSize: 12.5, color: theme.textPrimary }}
        >
          <span style={{ color: theme.accentColor, fontWeight: 700 }}>•</span>
          <span>{renderInline(bulletMatch[1], theme)}</span>
        </div>
      );
      continue;
    }

    const numMatch = line.match(/^\s*(\d+)\.\s+(.*)$/);
    if (numMatch) {
      nodes.push(
        <div
          key={`n-${i}`}
          style={{ display: 'flex', gap: 7, paddingLeft: 6, margin: '2px 0', fontSize: 12.5, color: theme.textPrimary }}
        >
          <span className="tabular" style={{ color: theme.accentColor, fontWeight: 700, minWidth: 16 }}>
            {numMatch[1]}.
          </span>
          <span>{renderInline(numMatch[2], theme)}</span>
        </div>
      );
      continue;
    }

    if (!line.trim()) {
      nodes.push(<div key={`sp-${i}`} style={{ height: 6 }} />);
      continue;
    }

    nodes.push(
      <div key={`p-${i}`} style={{ fontSize: 12.5, lineHeight: 1.55, color: theme.textPrimary, margin: '1px 0' }}>
        {renderInline(line, theme)}
      </div>
    );
  }

  return <div style={{ wordBreak: 'break-word' }}>{nodes}</div>;
};
