import React, { useRef, useState } from 'react';
import { Bell, Cloud, Download, RotateCcw, Upload, Volume2, X } from 'lucide-react';
import { AppConfig, ChimeStyle, DigitStyle, LanguageSetting, MenuPosition, QuoteArchetype, ThemeMode } from '../lib/types';
import { ACCENT_PRESETS, ThemePalette, rgbaFromHex } from '../lib/theme';
import { isValidBookUrl } from '../lib/storage';
import { downloadOdakBackup, importOdakBackup } from '../lib/backup';
import { ambientAudio } from '../lib/ambientAudio';
import {
  NotificationPermissionState,
  getNotificationPermission,
  requestNotificationPermission,
} from '../lib/notifications';

interface SettingsModalProps {
  open: boolean;
  config: AppConfig;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  syncAccountLabel?: string | null;
  onOpenAccount?: () => void;
  onChange: (patch: Partial<AppConfig>) => void;
  onUploadBookHtml: (name: string, html: string) => void;
  onResetBookHtml: () => void;
  onClose: () => void;
}

function formatDateInput(d: Date): string {
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export const SettingsModal: React.FC<SettingsModalProps> = ({
  open,
  config,
  theme,
  tr,
  syncAccountLabel,
  onOpenAccount,
  onChange,
  onUploadBookHtml,
  onResetBookHtml,
  onClose,
}) => {
  const fileInputRef = useRef<HTMLInputElement>(null);
  const backupInputRef = useRef<HTMLInputElement>(null);
  const [urlError, setUrlError] = useState(false);
  const [backupStatus, setBackupStatus] = useState<{ ok: boolean; text: string } | null>(null);
  const [notifPermission, setNotifPermission] = useState<NotificationPermissionState>(() => getNotificationPermission());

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
    borderWidth: 1,
    borderStyle: 'solid',
    borderColor: theme.cardBorder,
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
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.atmosphericTint !== false}
              onChange={(e) => onChange({ atmosphericTint: e.target.checked })}
            />
            <span>{tr('Atmospheric lighting (time-of-day tint)')}</span>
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
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.pomoChimeEnabled !== false}
              onChange={(e) => onChange({ pomoChimeEnabled: e.target.checked })}
            />
            <span>{tr('Gentle chime when Pomodoro phase ends')}</span>
          </label>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Chime style:')}</span>
            <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
              <select
                value={config.chimeStyle || 'gentle'}
                onChange={(e) => onChange({ chimeStyle: e.target.value as ChimeStyle })}
                style={inputStyle}
              >
                <option value="gentle">{tr('Soft gentle')}</option>
                <option value="bell">{tr('Zen bell')}</option>
                <option value="chime">{tr('Crystal chime')}</option>
              </select>
              <button
                type="button"
                onClick={() => ambientAudio.playChime('work_done', config.chimeStyle || 'gentle')}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 4,
                  padding: '5px 9px',
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textSecondary,
                  fontSize: 11,
                  fontWeight: 600,
                  cursor: 'pointer',
                }}
              >
                <Volume2 size={12} />
                <span>{tr('Preview')}</span>
              </button>
            </div>
          </div>

          {/* Notifications & Screen */}
          <div style={sectionTitle}>{tr('Notifications & Screen')}</div>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.pomodoroNotify === true}
              onChange={(e) => onChange({ pomodoroNotify: e.target.checked })}
            />
            <span>{tr('Notify me when a work or break phase ends')}</span>
          </label>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.prayerNotifyEnabled === true}
              onChange={(e) => onChange({ prayerNotifyEnabled: e.target.checked })}
            />
            <span>{tr('Notify 5 minutes before prayer times')}</span>
          </label>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Browser notifications:')}</span>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <span
                style={{
                  fontSize: 11,
                  fontWeight: 600,
                  color:
                    notifPermission === 'granted'
                      ? theme.accentColor
                      : notifPermission === 'denied'
                        ? '#f87171'
                        : theme.textMuted,
                }}
              >
                {notifPermission === 'granted'
                  ? tr('Allowed')
                  : notifPermission === 'denied'
                    ? tr('Blocked in browser')
                    : notifPermission === 'unsupported'
                      ? tr('Not supported')
                      : tr('Not requested')}
              </span>
              {notifPermission === 'default' && (
                <button
                  type="button"
                  onClick={() => {
                    void requestNotificationPermission().then((res) => setNotifPermission(res));
                  }}
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    padding: '4px 9px',
                    borderRadius: 6,
                    border: `1px solid ${rgbaFromHex(theme.accentColor, 0.4)}`,
                    background: rgbaFromHex(theme.accentColor, 0.14),
                    color: theme.accentColor,
                    fontSize: 11,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  <Bell size={11} />
                  <span>{tr('Enable notifications')}</span>
                </button>
              )}
            </div>
          </div>
          <label style={{ ...rowStyle, justifyContent: 'flex-start', cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={config.wakeLockAutoFocus === true}
              onChange={(e) => onChange({ wakeLockAutoFocus: e.target.checked })}
            />
            <span>{tr('Keep screen awake while Focus or Stopwatch is running')}</span>
          </label>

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
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Daily question goal:')}</span>
            <input
              type="number"
              min={10}
              max={2000}
              value={config.dailyQuestionGoal ?? 120}
              onChange={(e) => onChange({ dailyQuestionGoal: Math.max(10, Math.min(2000, Number(e.target.value) || 120)) })}
              style={{ ...inputStyle, width: 80 }}
            />
          </div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('Exam target net:')}</span>
            <input
              type="number"
              min={0}
              max={1000}
              step={0.5}
              value={config.examTargetNet ?? 80}
              onChange={(e) => onChange({ examTargetNet: Math.max(0, Math.min(1000, Number(e.target.value) || 0)) })}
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

          {/* Book HTML Source */}
          <div style={sectionTitle}>{tr('Book HTML Source')}</div>
          <div style={rowStyle}>
            <span style={{ color: theme.textSecondary }}>{tr('HTML link or path:')}</span>
            <input
              type="text"
              value={config.bookUrl}
              placeholder="/book/index.html"
              onChange={(e) => {
                const val = e.target.value;
                onChange({ bookUrl: val, ...(config.bookHtmlName ? { bookHtmlName: '' } : {}) });
                setUrlError(val.trim().length > 0 && !isValidBookUrl(val));
              }}
              style={{
                ...inputStyle,
                width: '100%',
                maxWidth: 340,
                borderColor: urlError ? theme.dangerBg : theme.cardBorder,
              }}
            />
          </div>
          {urlError && (
            <div style={{ fontSize: 11, color: '#f87171', marginBottom: 4 }}>
              {tr('Invalid link. Use http://, https://, or a relative / path.')}
            </div>
          )}
          <div style={{ ...rowStyle, gap: 8 }}>
            <span style={{ color: theme.textSecondary }}>{tr('Upload HTML file:')}</span>
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
              <input
                ref={fileInputRef}
                type="file"
                accept=".html,.htm,text/html"
                style={{ display: 'none' }}
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (!file) return;
                  const reader = new FileReader();
                  reader.onload = () => {
                    if (typeof reader.result === 'string') {
                      onUploadBookHtml(file.name, reader.result);
                      setUrlError(false);
                    }
                  };
                  reader.readAsText(file);
                  e.target.value = '';
                }}
              />
              <button
                type="button"
                onClick={() => fileInputRef.current?.click()}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                  padding: '5px 10px',
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textPrimary,
                  fontSize: 11.5,
                  fontWeight: 600,
                  cursor: 'pointer',
                }}
              >
                <Upload size={12} />
                {tr('Choose .html file')}
              </button>
              {(config.bookHtmlName || config.bookUrl !== '/book/index.html') && (
                <button
                  type="button"
                  onClick={() => {
                    onResetBookHtml();
                    setUrlError(false);
                  }}
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    padding: '5px 10px',
                    borderRadius: 6,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textSecondary,
                    fontSize: 11.5,
                    fontWeight: 600,
                    cursor: 'pointer',
                  }}
                >
                  <RotateCcw size={12} />
                  {tr('Reset to default')}
                </button>
              )}
            </div>
          </div>
          {config.bookHtmlName && (
            <div style={{ fontSize: 11, color: theme.accentColor, marginTop: 2 }}>
              {tr('Using uploaded file:')} <strong>{config.bookHtmlName}</strong>
            </div>
          )}
          <div style={{ fontSize: 11, color: theme.textMuted, marginTop: 4 }}>
            {tr('Enter an https:// link or relative path (e.g. /book/index.html), or upload a local .html file.')}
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

          {/* Cloud Sync */}
          {onOpenAccount && (
            <>
              <div style={sectionTitle}>{tr('Cloud Sync')}</div>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap' }}>
                <span style={{ fontSize: 12, color: theme.textSecondary }}>
                  {syncAccountLabel ? `${tr('Signed in as')}: ${syncAccountLabel}` : tr('Offline mode — saved locally')}
                </span>
                <button
                  type="button"
                  onClick={() => {
                    onClose();
                    onOpenAccount();
                  }}
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 6,
                    padding: '6px 12px',
                    borderRadius: 7,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: rgbaFromHex(theme.accentColor, 0.4),
                    background: rgbaFromHex(theme.accentColor, 0.14),
                    color: theme.accentColor,
                    fontSize: 11.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  <Cloud size={13} />
                  {syncAccountLabel ? tr('Manage sync') : tr('Sign in with Google')}
                </button>
              </div>
            </>
          )}

          {/* Backup & Restore */}
          <div style={sectionTitle}>{tr('Backup & Restore')}</div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
            <button
              type="button"
              onClick={() => {
                const count = downloadOdakBackup();
                setBackupStatus({ ok: true, text: tr('Backup saved (%1 items)', count) });
              }}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 6,
                padding: '6px 12px',
                borderRadius: 7,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: rgbaFromHex(theme.accentColor, 0.4),
                background: rgbaFromHex(theme.accentColor, 0.14),
                color: theme.accentColor,
                fontSize: 11.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              <Download size={13} />
              {tr('Export all data (.json)')}
            </button>

            <input
              ref={backupInputRef}
              type="file"
              accept=".json,application/json"
              style={{ display: 'none' }}
              onChange={(e) => {
                const file = e.target.files?.[0];
                if (!file) return;
                const reader = new FileReader();
                reader.onload = () => {
                  if (typeof reader.result === 'string') {
                    const res = importOdakBackup(reader.result);
                    if (res.ok) {
                      setBackupStatus({ ok: true, text: tr('Restored %1 items. Reloading...', res.count) });
                      window.setTimeout(() => window.location.reload(), 900);
                    } else {
                      setBackupStatus({ ok: false, text: tr('Invalid backup file.') });
                    }
                  }
                };
                reader.readAsText(file);
                e.target.value = '';
              }}
            />
            <button
              type="button"
              onClick={() => backupInputRef.current?.click()}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 6,
                padding: '6px 12px',
                borderRadius: 7,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textPrimary,
                fontSize: 11.5,
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              <Upload size={13} />
              {tr('Import backup (.json)')}
            </button>
          </div>
          {backupStatus && (
            <div
              style={{
                fontSize: 11.5,
                marginTop: 6,
                color: backupStatus.ok ? theme.accentColor : '#f87171',
                fontWeight: 600,
              }}
            >
              {backupStatus.text}
            </div>
          )}
          <div style={{ fontSize: 11, color: theme.textMuted, marginTop: 4 }}>
            {tr('Transfer all notes, tasks, goals, exams, and settings between phone and computer.')}
          </div>
        </div>
      </div>
    </div>
  );
};
