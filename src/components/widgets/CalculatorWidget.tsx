import React, { useEffect, useState } from 'react';
import { Check, Copy, Delete, FlaskConical, History, Trash2, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import { AngleUnit, evaluateExpression, formatCalcNumber } from '../../lib/mathParser';

interface CalculatorWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

interface CalcHistoryItem {
  id: string;
  expr: string;
  result: string;
  ts: number;
}

const HISTORY_STORAGE_KEY = 'odak_calc_history_v1';

function loadHistory(): CalcHistoryItem[] {
  try {
    const raw = localStorage.getItem(HISTORY_STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) {
        return parsed.slice(0, 30);
      }
    }
  } catch {
    // ignore
  }
  return [];
}

function saveHistory(items: CalcHistoryItem[]): void {
  try {
    localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(items.slice(0, 30)));
  } catch {
    // ignore
  }
}

export const CalculatorWidget: React.FC<CalculatorWidgetProps> = ({ theme, tr }) => {
  const [expr, setExpr] = useState('');
  const [display, setDisplay] = useState('0');
  const [errorMsg, setErrorMsg] = useState('');
  const [scientific, setScientific] = useState(false);
  const [angleUnit, setAngleUnit] = useState<AngleUnit>('DEG');
  const [historyOpen, setHistoryOpen] = useState(false);
  const [history, setHistory] = useState<CalcHistoryItem[]>(() => loadHistory());
  const [justEvaluated, setJustEvaluated] = useState(false);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    saveHistory(history);
  }, [history]);

  const clearAll = () => {
    setExpr('');
    setDisplay('0');
    setErrorMsg('');
    setJustEvaluated(false);
  };

  const backspace = () => {
    setErrorMsg('');
    if (justEvaluated) {
      clearAll();
      return;
    }
    setExpr((prev) => {
      const next = prev.slice(0, -1);
      setDisplay(next || '0');
      return next;
    });
  };

  const appendToken = (token: string) => {
    setErrorMsg('');
    const isOperator = ['+', '-', '×', '÷', '^', '%'].includes(token);
    setExpr((prev) => {
      let base = prev;
      if (justEvaluated) {
        base = isOperator ? display : '';
        setJustEvaluated(false);
      }
      const next = base + token;
      setDisplay(next);
      return next;
    });
  };

  const evaluateInstant = (targetExpr: string, labelOverride?: string) => {
    try {
      const val = evaluateExpression(targetExpr, angleUnit);
      const formatted = formatCalcNumber(val);
      setErrorMsg('');
      setDisplay(formatted);
      setExpr(formatted);
      setJustEvaluated(true);
      setHistory((prev) => [
        {
          id: `${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
          expr: labelOverride || targetExpr,
          result: formatted,
          ts: Date.now(),
        },
        ...prev.slice(0, 29),
      ]);
    } catch (err) {
      const code = err instanceof Error ? err.message : 'SYNTAX';
      setErrorMsg(code === 'DIV_ZERO' ? tr('Cannot divide by zero') : tr('Invalid expression'));
      setJustEvaluated(false);
    }
  };

  const handleEquals = () => {
    if (!expr.trim()) return;
    evaluateInstant(expr);
  };

  const applyUnary = (fn: 'square' | 'cube' | 'sqrt' | 'cbrt' | 'inv' | 'neg') => {
    const current = expr.trim() || display || '0';
    if (fn === 'square') evaluateInstant(`(${current})^2`, `(${current})²`);
    else if (fn === 'cube') evaluateInstant(`(${current})^3`, `(${current})³`);
    else if (fn === 'sqrt') evaluateInstant(`sqrt(${current})`, `√(${current})`);
    else if (fn === 'cbrt') evaluateInstant(`cbrt(${current})`, `∛(${current})`);
    else if (fn === 'inv') evaluateInstant(`1/(${current})`, `1/(${current})`);
    else if (fn === 'neg') {
      setErrorMsg('');
      if (current.startsWith('-')) {
        const next = current.slice(1);
        setExpr(next);
        setDisplay(next || '0');
      } else {
        const next = current === '0' ? '-' : `-${current}`;
        setExpr(next);
        setDisplay(next);
      }
      setJustEvaluated(false);
    }
  };

  const handleCopyResult = async () => {
    try {
      await navigator.clipboard.writeText(display);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1200);
    } catch {
      // clipboard blocked
    }
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key >= '0' && e.key <= '9') {
      e.preventDefault();
      appendToken(e.key);
    } else if (e.key === '.') {
      e.preventDefault();
      appendToken('.');
    } else if (e.key === '+') {
      e.preventDefault();
      appendToken('+');
    } else if (e.key === '-') {
      e.preventDefault();
      appendToken('-');
    } else if (e.key === '*') {
      e.preventDefault();
      appendToken('×');
    } else if (e.key === '/') {
      e.preventDefault();
      appendToken('÷');
    } else if (e.key === '^' || e.key === '%' || e.key === '(' || e.key === ')' || e.key === '!') {
      e.preventDefault();
      appendToken(e.key);
    } else if (e.key === 'Enter' || e.key === '=') {
      e.preventDefault();
      handleEquals();
    } else if (e.key === 'Backspace') {
      e.preventDefault();
      backspace();
    } else if (e.key === 'Escape') {
      e.preventDefault();
      clearAll();
    }
  };

  const keyStyle = (variant: 'num' | 'op' | 'fn' | 'eq' | 'danger' = 'num'): React.CSSProperties => ({
    minHeight: scientific ? 30 : 36,
    borderRadius: 7,
    border: `1px solid ${variant === 'eq' ? 'transparent' : theme.cardBorder}`,
    background:
      variant === 'eq'
        ? theme.accentColor
        : variant === 'op'
          ? rgbaFromHex(theme.accentColor, 0.16)
          : variant === 'danger'
            ? 'rgba(239,68,68,0.14)'
            : variant === 'fn'
              ? theme.rowAlt
              : theme.buttonBg,
    color:
      variant === 'eq'
        ? theme.onAccentFg
        : variant === 'op'
          ? theme.accentColor
          : variant === 'danger'
            ? '#f87171'
            : variant === 'fn'
              ? theme.textSecondary
              : theme.textPrimary,
    fontSize: variant === 'fn' ? 11.5 : 13.5,
    fontWeight: 700,
    cursor: 'pointer',
    display: 'grid',
    placeItems: 'center',
    padding: '2px 4px',
  });

  return (
    <div
      tabIndex={0}
      onKeyDown={handleKeyDown}
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        padding: 10,
        display: 'flex',
        flexDirection: 'column',
        gap: 7,
        outline: 'none',
        overflow: 'hidden',
      }}
    >
      {/* Header toolbar */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 5, flexWrap: 'wrap' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
          <button
            type="button"
            onClick={() => setScientific((s) => !s)}
            style={{
              height: 24,
              padding: '0 8px',
              borderRadius: 6,
              border: `1px solid ${scientific ? theme.accentColor : theme.cardBorder}`,
              background: scientific ? rgbaFromHex(theme.accentColor, 0.18) : theme.buttonBg,
              color: scientific ? theme.accentColor : theme.textSecondary,
              fontSize: 10.5,
              fontWeight: 700,
              display: 'inline-flex',
              alignItems: 'center',
              gap: 4,
              cursor: 'pointer',
            }}
          >
            <FlaskConical size={12} />
            {scientific ? tr('Scientific') : tr('Standard')}
          </button>

          {scientific && (
            <button
              type="button"
              onClick={() => setAngleUnit((u) => (u === 'DEG' ? 'RAD' : 'DEG'))}
              style={{
                height: 24,
                padding: '0 7px',
                borderRadius: 6,
                border: `1px solid ${theme.cardBorder}`,
                background: theme.rowAlt,
                color: theme.textPrimary,
                fontSize: 10,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              {angleUnit}
            </button>
          )}
        </div>

        <button
          type="button"
          onClick={() => setHistoryOpen((o) => !o)}
          style={{
            height: 24,
            padding: '0 8px',
            borderRadius: 6,
            border: `1px solid ${historyOpen ? theme.accentColor : theme.cardBorder}`,
            background: historyOpen ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
            color: historyOpen ? theme.accentColor : theme.textSecondary,
            fontSize: 10.5,
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 4,
            cursor: 'pointer',
          }}
        >
          <History size={12} />
          <span>{tr('History')}</span>
          {history.length > 0 && (
            <span className="tabular" style={{ opacity: 0.75, fontSize: 9.5 }}>
              ({history.length})
            </span>
          )}
        </button>
      </div>

      {historyOpen ? (
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 6, minHeight: 0 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.1em', color: theme.textMuted, textTransform: 'uppercase' }}>
              {tr('History')}
            </span>
            <div style={{ display: 'flex', gap: 4 }}>
              {history.length > 0 && (
                <button
                  type="button"
                  onClick={() => setHistory([])}
                  style={{
                    height: 22,
                    padding: '0 7px',
                    borderRadius: 5,
                    border: 'none',
                    background: 'rgba(239,68,68,0.14)',
                    color: '#f87171',
                    fontSize: 10,
                    fontWeight: 700,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 3,
                    cursor: 'pointer',
                  }}
                >
                  <Trash2 size={10} />
                  {tr('Clear history')}
                </button>
              )}
              <button
                type="button"
                onClick={() => setHistoryOpen(false)}
                style={{
                  width: 22,
                  height: 22,
                  borderRadius: 5,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textSecondary,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                <X size={11} />
              </button>
            </div>
          </div>

          <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 4 }}>
            {history.length === 0 ? (
              <div style={{ flex: 1, display: 'grid', placeItems: 'center', fontSize: 11.5, color: theme.textMuted }}>
                {tr('No calculations yet')}
              </div>
            ) : (
              history.map((item) => (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => {
                    setExpr(item.result);
                    setDisplay(item.result);
                    setJustEvaluated(true);
                    setErrorMsg('');
                    setHistoryOpen(false);
                  }}
                  style={{
                    textAlign: 'right',
                    padding: '6px 9px',
                    borderRadius: 7,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.rowAlt,
                    cursor: 'pointer',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: 2,
                  }}
                >
                  <span className="tabular" style={{ fontSize: 10.5, color: theme.textMuted, wordBreak: 'break-all' }}>
                    {item.expr} =
                  </span>
                  <span
                    className="tabular"
                    style={{
                      fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                      fontSize: 13.5,
                      fontWeight: 700,
                      color: theme.textPrimary,
                    }}
                  >
                    {item.result}
                  </span>
                </button>
              ))
            )}
          </div>
        </div>
      ) : (
        <>
          {/* Display */}
          <div
            style={{
              borderRadius: 8,
              background: theme.rowAlt,
              border: `1px solid ${errorMsg ? 'rgba(239,68,68,0.5)' : theme.cardBorder}`,
              padding: '7px 10px',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'flex-end',
              gap: 2,
              position: 'relative',
            }}
          >
            <button
              type="button"
              onClick={handleCopyResult}
              title={copied ? tr('Copied!') : tr('Copy')}
              style={{
                position: 'absolute',
                left: 6,
                top: 6,
                width: 22,
                height: 22,
                borderRadius: 5,
                border: 'none',
                background: 'transparent',
                color: copied ? theme.accentColor : theme.textMuted,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              {copied ? <Check size={12} /> : <Copy size={12} />}
            </button>
            <div
              className="tabular"
              style={{
                fontSize: 10.5,
                color: errorMsg ? '#f87171' : theme.textMuted,
                minHeight: 14,
                maxWidth: 'calc(100% - 26px)',
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
              }}
            >
              {errorMsg || (history[0] && justEvaluated ? `${history[0].expr} =` : expr || ' ')}
            </div>
            <div
              className="tabular"
              style={{
                fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                fontSize: 'clamp(19px, 5.5vw, 26px)',
                fontWeight: 800,
                color: theme.textPrimary,
                lineHeight: 1.1,
                maxWidth: '100%',
                overflowX: 'auto',
                whiteSpace: 'nowrap',
              }}
            >
              {display}
            </div>
          </div>

          {/* Scientific rows */}
          {scientific && (
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(5, minmax(0, 1fr))', gap: 4 }}>
              <button type="button" onClick={() => applyUnary('square')} style={keyStyle('fn')}>x²</button>
              <button type="button" onClick={() => applyUnary('cube')} style={keyStyle('fn')}>x³</button>
              <button type="button" onClick={() => applyUnary('sqrt')} style={keyStyle('fn')}>√x</button>
              <button type="button" onClick={() => applyUnary('cbrt')} style={keyStyle('fn')}>∛x</button>
              <button type="button" onClick={() => appendToken('^')} style={keyStyle('fn')}>xʸ</button>

              <button type="button" onClick={() => appendToken('sin(')} style={keyStyle('fn')}>sin</button>
              <button type="button" onClick={() => appendToken('cos(')} style={keyStyle('fn')}>cos</button>
              <button type="button" onClick={() => appendToken('tan(')} style={keyStyle('fn')}>tan</button>
              <button type="button" onClick={() => appendToken('log(')} style={keyStyle('fn')}>log</button>
              <button type="button" onClick={() => appendToken('ln(')} style={keyStyle('fn')}>ln</button>

              <button type="button" onClick={() => appendToken('(')} style={keyStyle('fn')}>(</button>
              <button type="button" onClick={() => appendToken(')')} style={keyStyle('fn')}>)</button>
              <button type="button" onClick={() => applyUnary('inv')} style={keyStyle('fn')}>1/x</button>
              <button type="button" onClick={() => appendToken('π')} style={keyStyle('fn')}>π</button>
              <button type="button" onClick={() => appendToken('!')} style={keyStyle('fn')}>n!</button>
            </div>
          )}

          {/* Standard keypad */}
          <div style={{ flex: 1, display: 'grid', gridTemplateColumns: 'repeat(4, minmax(0, 1fr))', gap: 4 }}>
            <button type="button" onClick={clearAll} style={keyStyle('danger')}>C</button>
            <button type="button" onClick={backspace} style={keyStyle('fn')} aria-label="Backspace">
              <Delete size={14} />
            </button>
            <button type="button" onClick={() => appendToken('%')} style={keyStyle('fn')}>%</button>
            <button type="button" onClick={() => appendToken('÷')} style={keyStyle('op')}>÷</button>

            <button type="button" onClick={() => appendToken('7')} style={keyStyle('num')}>7</button>
            <button type="button" onClick={() => appendToken('8')} style={keyStyle('num')}>8</button>
            <button type="button" onClick={() => appendToken('9')} style={keyStyle('num')}>9</button>
            <button type="button" onClick={() => appendToken('×')} style={keyStyle('op')}>×</button>

            <button type="button" onClick={() => appendToken('4')} style={keyStyle('num')}>4</button>
            <button type="button" onClick={() => appendToken('5')} style={keyStyle('num')}>5</button>
            <button type="button" onClick={() => appendToken('6')} style={keyStyle('num')}>6</button>
            <button type="button" onClick={() => appendToken('-')} style={keyStyle('op')}>−</button>

            <button type="button" onClick={() => appendToken('1')} style={keyStyle('num')}>1</button>
            <button type="button" onClick={() => appendToken('2')} style={keyStyle('num')}>2</button>
            <button type="button" onClick={() => appendToken('3')} style={keyStyle('num')}>3</button>
            <button type="button" onClick={() => appendToken('+')} style={keyStyle('op')}>+</button>

            <button type="button" onClick={() => applyUnary('neg')} style={keyStyle('fn')}>±</button>
            <button type="button" onClick={() => appendToken('0')} style={keyStyle('num')}>0</button>
            <button type="button" onClick={() => appendToken('.')} style={keyStyle('num')}>.</button>
            <button type="button" onClick={handleEquals} style={keyStyle('eq')}>=</button>
          </div>
        </>
      )}
    </div>
  );
};
