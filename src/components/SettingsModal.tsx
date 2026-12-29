import React from 'react';
import { X } from 'lucide-react';
import { AppConfig, DigitStyle, LanguageSetting, MenuPosition, QuoteArchetype, ThemeMode, TodoRetention } from '../lib/types';
import { ACCENT_PRESETS, ThemePalette, rgbaFromHex } from '../lib/theme';

interface SettingsModalProps {
  open: boolean;
  config: AppConfig;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onChange: (patch: Partial<AppConfig>) => void;
  onClose: () => void;
}

function formatDateInput(d: Date): string {
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export const SettingsModal: React.FC<SettingsModalProps> = ({ open, config, theme, tr, onChange, onClose }) => {
  if (!open) return null;

  const sectionTitle: React.CSSProperties = {
    fontSize: 10.5,
    fontWeight: 700,
    letterSpacing: '0.14em',
    textTransform: 'uppercase',
    color: theme.accentColor,
    margin: '14px 0 8px',
    paddingBottom: 4,
    borderBottom: `1px solid ${theme.cardBorder}`,
  };

  const rowStyle: React.CSSProperties = {
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'space-between',
    gap: 12,
    padding: '5px 0',
    fontSize: 12.5,
    color: theme.textPrimary,
    flexWrap: 'wrap',
  };

  const inputStyle: React.CSSProperties = {
    padding: '5px 9px',
    borderRadius: 6,
    border: `1px solid ${theme.cardBorder}`,
    background: theme.buttonBg,
    color: theme.textPrimary,
    fontSize: 12,
    outline: 'none',
  };

  const applyPreset = (start: string, target: string, title?: string) => {
    onChange({
      startTimestamp: start,
      targetTimestamp: target,
      ...(title ? { customTitle: title } : {}),
    });
  };

  const today = new Date();
  const hundred = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 100);

  return (
    <div
      onClick={onClose}
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 80,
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
          maxWidth: 640,
          maxHeight: '88vh',
          display: 'flex',
          flexDirection: 'column',
          borderRadius: 14,
          background: theme.cardBg,
          border: `1px solid ${theme.cardBorderHover}`,
          boxShadow: '0 24px 60px rgba(0, 0, 0, 0.6)',
          overflow: 'hidden',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '14px 18px',
            borderBottom: `1px solid ${theme.cardBorder}`,
          }}
        >
          <span style={{ color: theme.textPrimary, fontSize: 15, fontWeight: 700 }}>{tr('Configure Ticking')}</span>
          <button
            type="button"
            onClick={onClose}
            aria-label={tr('Close')}
            style={{
              width: 30,
              height: 30,
              borderRadius: 8,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              display: 'grid',
              placeItems: 'center',
              cursor: 'pointer',
            }}
          >
            <X size={16} />
          </button>
        </div>

        <div style={{ padding: '4px 18px 20px', overflowY: 'auto' }}>
          {/* Horizon */}
          <div style={sectionTitle}>{tr('Target horizon date')}</div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Milestone title:')}</span>
            <input
              type="text"
              value={config.customTitle}
              onChange={(e) => onChange({ customTitle: e.target.value })}
              style={{ ...inputStyle, width: 220 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Start date:')}</span>
            <input
              type="date"
              value={config.startTimestamp}
              onChange={(e) => onChange({ startTimestamp: e.target.value })}
              style={inputStyle}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('End date:')}</span>
            <input
              type="date"
              value={config.targetTimestamp}
              onChange={(e) => onChange({ targetTimestamp: e.target.value })}
              style={inputStyle}
            />
          </div>
          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, marginTop: 6 }}>
            <span style={{ fontSize: 11.5, color: theme.textMuted, alignSelf: 'center', marginRight: 4 }}>
              {tr('Quick presets:')}
            </span>
            {[
              { label: tr('New Year 2027'), start: '2026-01-01', end: '2027-01-01' },
              { label: tr('End of 2026'), start: '2026-01-01', end: '2026-12-31' },
              { label: tr('100-Day Goal'), start: formatDateInput(today), end: formatDateInput(hundred) },
              { label: tr('Oct 25, 2026'), start: '2026-01-01', end: '2026-10-25' },
            ].map((p) => (
              <button
                key={p.label}
                type="button"
                onClick={() => applyPreset(p.start, p.end)}
                style={{
                  padding: '4px 9px',
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textSecondary,
                  fontSize: 11,
                  fontWeight: 600,
                  cursor: 'pointer',
                }}
              >
                {p.label}
              </button>
            ))}
          </div>

          {/* Display */}
          <div style={sectionTitle}>{tr('Display and aesthetic')}</div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Language:')}</span>
            <select
              value={config.language}
              onChange={(e) => onChange({ language: e.target.value as LanguageSetting })}
              style={inputStyle}
            >
              <option value="tr">Türkçe</option>
              <option value="en">English</option>
              <option value="auto">{tr('Automatic (system language)')}</option>
            </select>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Visual theme:')}</span>
            <select
              value={config.themeMode}
              onChange={(e) => onChange({ themeMode: e.target.value as ThemeMode })}
              style={inputStyle}
            >
              <option value="obsidian">{tr('Vercel Obsidian Glass (Dark HUD)')}</option>
              <option value="ocean">{tr('Ocean Glass (blue glass)')}</option>
              <option value="system">{tr('Plasma System Theme Adaptive')}</option>
            </select>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Menu position:')}</span>
            <select
              value={config.menuPosition}
              onChange={(e) => onChange({ menuPosition: e.target.value as MenuPosition })}
              style={inputStyle}
            >
              <option value="bottom">{tr('Bottom')}</option>
              <option value="top">{tr('Top')}</option>
              <option value="left">{tr('Left side')}</option>
              <option value="right">{tr('Right side')}</option>
            </select>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Digit style:')}</span>
            <select
              value={config.digitStyle}
              onChange={(e) => onChange({ digitStyle: e.target.value as DigitStyle })}
              style={inputStyle}
            >
              <option value="flip">{tr('Flip cards')}</option>
              <option value="plain">{tr('Plain digits')}</option>
            </select>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Accent color:')}</span>
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
              {ACCENT_PRESETS.map((p) => {
                const selected = config.accentColor.toLowerCase() === p.hex.toLowerCase();
                return (
                  <button
                    key={p.hex}
                    type="button"
                    title={p.name}
                    onClick={() => onChange({ accentColor: p.hex })}
                    style={{
                      width: 22,
                      height: 22,
                      borderRadius: '50%',
                      background: p.hex,
                      border: selected ? `2px solid ${theme.textPrimary}` : '1px solid rgba(128,128,128,0.4)',
                      boxShadow: selected ? `0 0 8px ${rgbaFromHex(p.hex, 0.7)}` : 'none',
                      cursor: 'pointer',
                    }}
                  />
                );
              })}
              <input
                type="color"
                value={config.accentColor}
                onChange={(e) => onChange({ accentColor: e.target.value })}
                style={{ width: 28, height: 24, border: 'none', background: 'transparent', cursor: 'pointer' }}
              />
            </div>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>
              {tr('Glass opacity:')} {Math.round(config.translucency * 100)}%
            </span>
            <input
              type="range"
              min={0.2}
              max={1}
              step={0.02}
              value={config.translucency}
              onChange={(e) => onChange({ translucency: parseFloat(e.target.value) })}
              style={{ width: 180 }}
            />
          </div>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.showMilliseconds}
              onChange={(e) => onChange({ showMilliseconds: e.target.checked })}
            />
            <span>{tr('Show sub-second milliseconds ticker')}</span>
          </label>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.showProgress}
              onChange={(e) => onChange({ showProgress: e.target.checked })}
            />
            <span>{tr('Display journey percentage progress bar')}</span>
          </label>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.hourFormat24}
              onChange={(e) => onChange({ hourFormat24: e.target.checked })}
            />
            <span>{tr('24-hour clock large, 12-hour small')}</span>
          </label>

          {/* Pomodoro */}
          <div style={sectionTitle}>{tr('Pomodoro')}</div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Work length (minutes):')}</span>
            <input
              type="number"
              min={1}
              max={180}
              value={config.pomodoroWorkMin}
              onChange={(e) => onChange({ pomodoroWorkMin: Math.max(1, Number(e.target.value) || 25) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Short break (minutes):')}</span>
            <input
              type="number"
              min={1}
              max={60}
              value={config.pomodoroBreakMin}
              onChange={(e) => onChange({ pomodoroBreakMin: Math.max(1, Number(e.target.value) || 5) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Long break (minutes):')}</span>
            <input
              type="number"
              min={1}
              max={120}
              value={config.pomodoroLongBreakMin}
              onChange={(e) => onChange({ pomodoroLongBreakMin: Math.max(1, Number(e.target.value) || 15) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Sessions before a long break:')}</span>
            <input
              type="number"
              min={2}
              max={10}
              value={config.pomodoroSessionsPerSet}
              onChange={(e) => onChange({ pomodoroSessionsPerSet: Math.max(2, Number(e.target.value) || 4) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>

          {/* Goals */}
          <div style={sectionTitle}>{tr('Dashboard Goals')}</div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Daily work hour goal:')}</span>
            <input
              type="number"
              min={1}
              max={24}
              value={config.dailyGoalHours}
              onChange={(e) => onChange({ dailyGoalHours: Math.max(1, Number(e.target.value) || 6) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Weekly work hour goal:')}</span>
            <input
              type="number"
              min={1}
              max={168}
              value={config.weeklyGoalHours}
              onChange={(e) => onChange({ weeklyGoalHours: Math.max(1, Number(e.target.value) || 40) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>

          {/* Calendar & Notes */}
          <div style={sectionTitle}>{tr('Calendar')} &amp; {tr('Notes')}</div>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.calendarShowOfficial}
              onChange={(e) => onChange({ calendarShowOfficial: e.target.checked })}
            />
            <span>{tr('Show public holidays and religious festivals')}</span>
          </label>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.calendarShowSpecial}
              onChange={(e) => onChange({ calendarShowSpecial: e.target.checked })}
            />
            <span>{tr("Show special days (Mother's Day, Teachers' Day...)")}</span>
          </label>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Finished tasks:')}</span>
            <select
              value={config.todoRetention}
              onChange={(e) => onChange({ todoRetention: e.target.value as TodoRetention })}
              style={inputStyle}
            >
              <option value="never">{tr('Keep forever')}</option>
              <option value="1d">{tr('Delete after 1 day')}</option>
              <option value="7d">{tr('Delete after 7 days')}</option>
              <option value="30d">{tr('Delete after 30 days')}</option>
            </select>
          </div>

          {/* Quotes */}
          <div style={sectionTitle}>{tr('Intellect and quotes')}</div>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.showQuoteBar}
              onChange={(e) => onChange({ showQuoteBar: e.target.checked })}
            />
            <span>{tr('Display intellect and focus quote capsule')}</span>
          </label>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Resonance style:')}</span>
            <select
              value={config.quoteArchetype}
              onChange={(e) => onChange({ quoteArchetype: e.target.value as QuoteArchetype })}
              style={{ ...inputStyle, maxWidth: 320 }}
            >
              <option value="adaptive">{tr('Adaptive (blends with journey and milestone)')}</option>
              <option value="stoic">{tr('Stoic and discipline (Seneca, Aurelius, Epictetus)')}</option>
              <option value="builder">{tr('Builders and craft (Da Vinci, Feynman, Jobs)')}</option>
              <option value="cosmic">{tr('Cosmic perspective (Carl Sagan, Rilke, Eastern thought)')}</option>
              <option value="intensity">{tr('High-intensity focus (Action, grit, momentum)')}</option>
              <option value="archive">{tr('Motivation archive (500+ Turkish quotes)')}</option>
            </select>
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Refresh rhythm:')}</span>
            <select
              value={config.quoteIntervalMinutes}
              onChange={(e) => onChange({ quoteIntervalMinutes: Number(e.target.value) })}
              style={inputStyle}
            >
              <option value={1}>{tr('Every minute')}</option>
              <option value={5}>{tr('Every 5 minutes')}</option>
              <option value={10}>{tr('Every 10 minutes')}</option>
              <option value={15}>{tr('Every 15 minutes')}</option>
              <option value={30}>{tr('Every 30 minutes')}</option>
              <option value={60}>{tr('Every hour')}</option>
              <option value={180}>{tr('Every 3 hours')}</option>
              <option value={360}>{tr('Every 6 hours')}</option>
            </select>
          </div>
        </div>
      </div>
    </div>
  );
};
