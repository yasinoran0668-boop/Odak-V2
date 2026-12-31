import React, { useEffect, useState } from 'react';
import {
  Disc3,
  Headphones,
  Minimize2,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  Sparkles,
  Volume2,
  VolumeX,
  Youtube,
} from 'lucide-react';
import { WorkBreakData } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { ambientAudio, loadAmbientPrefs } from '../lib/ambientAudio';
import { INTENTIONS_EVENT, loadTodayIntention } from '../lib/intentionsStore';
import { UnifiedMediaState, mediaController } from '../lib/mediaController';
import { FlipRow } from './FlipClock';

interface ZenModeOverlayProps {
  open: boolean;
  wbData: WorkBreakData;
  activeSubject: string;
  flipDigits: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onToggle: () => void;
  onPause: () => void;
  onClose: () => void;
}

export const ZenModeOverlay: React.FC<ZenModeOverlayProps> = ({
  open,
  wbData,
  activeSubject,
  flipDigits,
  theme,
  tr,
  onToggle,
  onPause,
  onClose,
}) => {
  const [soundPlaying, setSoundPlaying] = useState(() => ambientAudio.getState().isPlaying);
  const [media, setMedia] = useState<UnifiedMediaState>(() => mediaController.getSnapshot());
  const [dailyFocus, setDailyFocus] = useState<string>(() => loadTodayIntention().focus.trim());

  useEffect(() => {
    const unsubAmb = ambientAudio.subscribe(() => {
      setSoundPlaying(ambientAudio.getState().isPlaying);
    });
    const unsubMedia = mediaController.subscribe(() => {
      setMedia(mediaController.getSnapshot());
    });
    const onIntention = () => {
      setDailyFocus(loadTodayIntention().focus.trim());
    };
    window.addEventListener(INTENTIONS_EVENT, onIntention);
    return () => {
      unsubAmb();
      unsubMedia();
      window.removeEventListener(INTENTIONS_EVENT, onIntention);
    };
  }, []);

  if (!open) return null;

  const isIdle = wbData.active === 'idle';
  const isPomodoro = wbData.pomodoro;
  const displayStr = isPomodoro
    ? wbData.phaseRemaining
    : wbData.active === 'break'
      ? wbData.breakTime
      : wbData.workTime;

  const phaseLabel =
    wbData.phase === 'work'
      ? tr('WORK')
      : wbData.breakIsLong
        ? tr('LONG BREAK')
        : tr('SHORT BREAK');

  const handleToggleAmbient = () => {
    if (soundPlaying) {
      ambientAudio.stop();
    } else {
      const prefs = loadAmbientPrefs();
      ambientAudio.setVolume(prefs.volume);
      if (Object.keys(prefs.mixLevels || {}).length > 1 && prefs.mixLevels) {
        mediaController.applyAmbientMix(prefs.mixLevels);
      } else {
        mediaController.playAmbient(prefs.sound || 'rain');
      }
    }
  };

  const parts = displayStr.split(':');
  const SourceIcon =
    media.activeSource === 'spotify' ? Disc3 : media.activeSource === 'youtube' ? Youtube : Headphones;

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 95,
        background: theme.pageBg,
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'center',
        padding: 24,
      }}
    >
      {/* Subtle ambient glow */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          pointerEvents: 'none',
          background: `radial-gradient(circle at 50% 48%, ${rgbaFromHex(theme.accentColor, isIdle ? 0.05 : 0.14)} 0%, transparent 62%)`,
          transition: 'background 500ms ease',
        }}
      />

      {/* Top right close button */}
      <button
        type="button"
        onClick={onClose}
        className="odak-zen-close-safe"
        style={{
          position: 'absolute',
          top: 20,
          right: 20,
          height: 34,
          padding: '0 12px',
          borderRadius: 999,
          borderWidth: 1,
          borderStyle: 'solid',
          borderColor: theme.cardBorder,
          background: theme.buttonBg,
          color: theme.textSecondary,
          fontSize: 11,
          fontWeight: 700,
          letterSpacing: '0.08em',
          display: 'inline-flex',
          alignItems: 'center',
          gap: 6,
          cursor: 'pointer',
          zIndex: 2,
        }}
      >
        <Minimize2 size={14} />
        <span>ESC</span>
      </button>

      {/* Center content */}
      <div
        style={{
          position: 'relative',
          zIndex: 1,
          width: '100%',
          maxWidth: 780,
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          gap: 22,
        }}
      >
        {/* Phase, subject & daily intention */}
        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8 }}>
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 10,
              fontSize: 12,
              fontWeight: 700,
              letterSpacing: '0.2em',
              textTransform: 'uppercase',
            }}
          >
            <span style={{ color: theme.accentColor }}>{phaseLabel}</span>
            {activeSubject && (
              <>
                <span style={{ color: theme.textMuted }}>·</span>
                <span style={{ color: theme.textSecondary }}>{activeSubject}</span>
              </>
            )}
          </div>

          {dailyFocus && (
            <div
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 6,
                padding: '4px 12px',
                borderRadius: 8,
                border: `1px solid ${rgbaFromHex(theme.accentColor, 0.28)}`,
                background: rgbaFromHex(theme.accentColor, 0.08),
                color: theme.textPrimary,
                fontSize: 12.5,
                fontWeight: 600,
                maxWidth: 520,
                textAlign: 'center',
              }}
            >
              <Sparkles size={12} color={theme.accentColor} style={{ flexShrink: 0 }} />
              <span style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                {dailyFocus}
              </span>
            </div>
          )}
        </div>

        {/* Giant timer */}
        <div style={{ width: '100%', display: 'flex', justifyContent: 'center' }}>
          {flipDigits ? (
            <FlipRow
              parts={parts}
              colons
              highlightIndex={!isIdle ? parts.length - 1 : -1}
              size={104}
              theme={theme}
            />
          ) : (
            <div
              className="tabular"
              style={{
                fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                fontWeight: 700,
                fontSize: 'clamp(54px, 16vw, 132px)',
                color: isIdle ? theme.textPrimary : theme.accentColor,
                lineHeight: 1,
                letterSpacing: '0.02em',
              }}
            >
              {displayStr}
            </div>
          )}
        </div>

        {/* Subtle progress bar for Pomodoro */}
        {isPomodoro && (
          <div style={{ width: '100%', maxWidth: 420, height: 4, borderRadius: 999, background: theme.rowAlt, overflow: 'hidden' }}>
            <div
              style={{
                width: `${Math.max(0, Math.min(100, wbData.phaseProgress * 100))}%`,
                height: '100%',
                background: theme.accentColor,
                transition: 'width 250ms linear',
              }}
            />
          </div>
        )}

        {/* Controls */}
        <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap', justifyContent: 'center' }}>
          <button
            type="button"
            onClick={isIdle ? onToggle : onPause}
            style={{
              height: 46,
              padding: '0 26px',
              borderRadius: 999,
              border: 'none',
              background: isIdle ? theme.successBg : theme.dangerBg,
              color: isIdle ? theme.onAccentFg : theme.onDangerFg,
              fontSize: 12.5,
              fontWeight: 700,
              letterSpacing: '0.12em',
              display: 'inline-flex',
              alignItems: 'center',
              gap: 8,
              cursor: 'pointer',
            }}
          >
            {isIdle ? <Play size={16} /> : <Pause size={16} />}
            {isIdle ? (isPomodoro && wbData.hasProgress ? tr('RESUME') : tr('START')) : tr('PAUSE')}
          </button>

          {!isIdle && (
            <button
              type="button"
              onClick={onToggle}
              title={wbData.active === 'work' ? tr('TAKE BREAK') : tr('BACK TO WORK')}
              style={{
                height: 46,
                width: 46,
                borderRadius: '50%',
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
              <SkipForward size={17} />
            </button>
          )}

          <button
            type="button"
            onClick={handleToggleAmbient}
            title={tr('AMBIENT SOUNDS')}
            style={{
              height: 46,
              width: 46,
              borderRadius: '50%',
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: soundPlaying ? theme.accentColor : theme.cardBorder,
              background: soundPlaying ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
              color: soundPlaying ? theme.accentColor : theme.textSecondary,
              display: 'grid',
              placeItems: 'center',
              cursor: 'pointer',
            }}
          >
            {soundPlaying ? <Volume2 size={17} /> : <VolumeX size={17} />}
          </button>
        </div>

        {/* Zen Mini Media Player Bar */}
        {media.activeSource !== 'none' && (
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 10,
              padding: '7px 12px',
              borderRadius: 10,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.subCardBg,
              maxWidth: 420,
              width: '100%',
            }}
          >
            <div
              style={{
                width: 28,
                height: 28,
                borderRadius: 6,
                overflow: 'hidden',
                background: theme.rowAlt,
                display: 'grid',
                placeItems: 'center',
                flexShrink: 0,
              }}
            >
              {media.artwork ? (
                <img src={media.artwork} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
              ) : (
                <SourceIcon size={14} color={theme.accentColor} />
              )}
            </div>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div
                style={{
                  fontSize: 11.5,
                  fontWeight: 600,
                  color: theme.textPrimary,
                  whiteSpace: 'nowrap',
                  overflow: 'hidden',
                  textOverflow: 'ellipsis',
                }}
              >
                {media.title}
              </div>
              <div
                style={{
                  fontSize: 9.5,
                  color: theme.textMuted,
                  whiteSpace: 'nowrap',
                  overflow: 'hidden',
                  textOverflow: 'ellipsis',
                }}
              >
                {media.subtitle}
              </div>
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: 4, flexShrink: 0 }}>
              {media.canNextPrev && (
                <button
                  type="button"
                  onClick={() => void mediaController.prev()}
                  title={tr('Previous')}
                  style={{
                    width: 26,
                    height: 26,
                    borderRadius: 6,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textSecondary,
                    display: 'grid',
                    placeItems: 'center',
                    cursor: 'pointer',
                  }}
                >
                  <SkipBack size={12} />
                </button>
              )}
              <button
                type="button"
                onClick={() => void mediaController.togglePlayPause()}
                title={media.isPlaying ? tr('PAUSE') : tr('START')}
                style={{
                  width: 28,
                  height: 28,
                  borderRadius: 7,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                {media.isPlaying ? <Pause size={13} /> : <Play size={13} />}
              </button>
              {media.canNextPrev && (
                <button
                  type="button"
                  onClick={() => void mediaController.next()}
                  title={tr('Next track')}
                  style={{
                    width: 26,
                    height: 26,
                    borderRadius: 6,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textSecondary,
                    display: 'grid',
                    placeItems: 'center',
                    cursor: 'pointer',
                  }}
                >
                  <SkipForward size={12} />
                </button>
              )}
            </div>
          </div>
        )}

        {/* Hint */}
        <div style={{ fontSize: 11, color: theme.textMuted, letterSpacing: '0.06em' }}>
          {tr('Space: Start/Pause · Esc: Exit Zen mode')}
        </div>
      </div>
    </div>
  );
};

