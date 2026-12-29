import React, { useEffect, useState } from 'react';
import {
  CloudRain,
  Disc3,
  Headphones,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  Volume2,
  Youtube,
} from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import { UnifiedMediaState, mediaController } from '../../lib/mediaController';

interface MediaControlWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

function formatMediaTime(sec: number): string {
  const s = Math.max(0, Math.floor(sec || 0));
  const hrs = Math.floor(s / 3600);
  const mins = Math.floor((s % 3600) / 60);
  const rem = s % 60;
  const pad = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return hrs > 0 ? `${hrs}:${pad(mins)}:${pad(rem)}` : `${mins}:${pad(rem)}`;
}

export const MediaControlWidget: React.FC<MediaControlWidgetProps> = ({ theme, tr }) => {
  const [media, setMedia] = useState<UnifiedMediaState>(() => mediaController.getSnapshot());

  useEffect(() => {
    const unsub = mediaController.subscribe(() => {
      setMedia(mediaController.getSnapshot());
    });
    return unsub;
  }, []);

  const sourceBadge =
    media.activeSource === 'youtube'
      ? { label: 'YouTube', color: '#FF4444', icon: Youtube }
      : media.activeSource === 'spotify'
        ? { label: 'Spotify', color: '#1DB954', icon: Disc3 }
        : media.activeSource === 'ambient'
          ? { label: tr('Sounds'), color: theme.accentColor, icon: Headphones }
          : null;

  const progressRatio =
    media.durationSec > 0 ? Math.max(0, Math.min(1, media.positionSec / media.durationSec)) : 0;

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        borderWidth: 1,
        borderStyle: 'solid',
        borderColor: theme.cardBorder,
        padding: 12,
        display: 'flex',
        flexDirection: 'column',
        gap: 10,
        position: 'relative',
        overflow: 'hidden',
      }}
    >
      {/* Subtle blurred cover glow */}
      {media.artwork && (
        <div
          aria-hidden="true"
          style={{
            position: 'absolute',
            inset: 0,
            backgroundImage: `url(${media.artwork})`,
            backgroundSize: 'cover',
            backgroundPosition: 'center',
            opacity: 0.12,
            filter: 'blur(22px)',
            pointerEvents: 'none',
          }}
        />
      )}

      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, position: 'relative' }}>
        <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
          {tr('MEDIA CONTROL')}
        </span>

        {sourceBadge && (
          <span
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 4,
              padding: '2px 7px',
              borderRadius: 999,
              fontSize: 9.5,
              fontWeight: 700,
              background: rgbaFromHex(sourceBadge.color, 0.16),
              color: sourceBadge.color,
            }}
          >
            <sourceBadge.icon size={11} />
            <span>{sourceBadge.label}</span>
          </span>
        )}
      </div>

      {/* Main track / video info */}
      <div style={{ flex: 1, minHeight: 0, display: 'flex', flexDirection: 'column', justifyContent: 'center', gap: 10, position: 'relative' }}>
        {media.activeSource === 'none' ? (
          <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8, textAlign: 'center', padding: '4px 6px' }}>
            <div style={{ fontSize: 12.5, fontWeight: 700, color: theme.textPrimary }}>
              {tr('No active media')}
            </div>
            <div style={{ fontSize: 11, color: theme.textMuted, lineHeight: 1.4 }}>
              {tr('Controls YouTube, Spotify, or Ambient Sounds inside Odak.')}
            </div>
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', justifyContent: 'center', marginTop: 2 }}>
              <button
                type="button"
                onClick={() => mediaController.playAmbient('rain')}
                style={{
                  height: 28,
                  padding: '0 10px',
                  borderRadius: 7,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  background: theme.buttonBg,
                  color: theme.textPrimary,
                  fontSize: 11,
                  fontWeight: 600,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                  cursor: 'pointer',
                }}
              >
                <CloudRain size={12} color={theme.accentColor} />
                <span>{tr('Rain')}</span>
              </button>
              {media.youtubeItems.length > 0 && (
                <button
                  type="button"
                  onClick={() => mediaController.playYoutubeItem(media.youtubeItems[0])}
                  style={{
                    height: 28,
                    padding: '0 10px',
                    borderRadius: 7,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: theme.cardBorder,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 11,
                    fontWeight: 600,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    cursor: 'pointer',
                  }}
                >
                  <Youtube size={12} color="#FF4444" />
                  <span>{tr('Play last YouTube')}</span>
                </button>
              )}
              {!media.spotifyConnected && media.spotifyConfigured && (
                <button
                  type="button"
                  onClick={() => void mediaController.connectSpotify()}
                  style={{
                    height: 28,
                    padding: '0 10px',
                    borderRadius: 7,
                    border: 'none',
                    background: '#1DB954',
                    color: '#041209',
                    fontSize: 11,
                    fontWeight: 700,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    cursor: 'pointer',
                  }}
                >
                  <Disc3 size={12} />
                  <span>{tr('Connect Spotify')}</span>
                </button>
              )}
            </div>
          </div>
        ) : (
          <>
            <div style={{ display: 'flex', alignItems: 'center', gap: 11, minWidth: 0 }}>
              {/* Artwork */}
              <div
                style={{
                  width: 62,
                  height: 62,
                  borderRadius: 9,
                  overflow: 'hidden',
                  background: theme.rowAlt,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  flexShrink: 0,
                  display: 'grid',
                  placeItems: 'center',
                }}
              >
                {media.artwork ? (
                  <img
                    src={media.artwork}
                    alt=""
                    style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                  />
                ) : media.activeSource === 'youtube' ? (
                  <Youtube size={24} color="#FF4444" />
                ) : media.activeSource === 'spotify' ? (
                  <Disc3 size={24} color="#1DB954" />
                ) : (
                  <Headphones size={24} color={theme.accentColor} />
                )}
              </div>

              {/* Title + Subtitle */}
              <div style={{ flex: 1, minWidth: 0, display: 'flex', flexDirection: 'column', gap: 3 }}>
                <div
                  style={{
                    fontSize: 13.5,
                    fontWeight: 700,
                    color: theme.textPrimary,
                    overflow: 'hidden',
                    display: '-webkit-box',
                    WebkitLineClamp: 2,
                    WebkitBoxOrient: 'vertical',
                    lineHeight: 1.25,
                  }}
                >
                  {media.activeSource === 'ambient' ? tr(media.title || 'Ambient') : media.title}
                </div>
                <div
                  style={{
                    fontSize: 11.5,
                    color: theme.textSecondary,
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {media.activeSource === 'ambient' ? tr(media.subtitle || 'AMBIENT SOUNDS') : media.subtitle}
                </div>
              </div>
            </div>

            {/* Progress bar for YouTube / Spotify */}
            {media.durationSec > 0 && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 3 }}>
                <input
                  type="range"
                  min={0}
                  max={media.durationSec}
                  step={1}
                  value={Math.min(media.durationSec, media.positionSec)}
                  disabled={!media.canSeek}
                  onChange={(e) => mediaController.seekTo(parseFloat(e.target.value))}
                  aria-label={tr('Seek')}
                  style={{
                    width: '100%',
                    height: 4,
                    accentColor: media.activeSource === 'spotify' ? '#1DB954' : theme.accentColor,
                    cursor: media.canSeek ? 'pointer' : 'default',
                  }}
                />
                <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 10, color: theme.textMuted }} className="tabular">
                  <span>{formatMediaTime(media.positionSec)}</span>
                  <span>{formatMediaTime(media.durationSec)}</span>
                </div>
                <div
                  aria-hidden="true"
                  style={{
                    display: 'none',
                    width: `${Math.round(progressRatio * 100)}%`,
                  }}
                />
              </div>
            )}
          </>
        )}
      </div>

      {/* Transport + Volume bar */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, position: 'relative' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
          <button
            type="button"
            disabled={!media.canNextPrev}
            onClick={() => void mediaController.prev()}
            title={tr('Previous')}
            style={{
              width: 30,
              height: 30,
              borderRadius: 8,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              background: theme.buttonBg,
              color: theme.textPrimary,
              opacity: media.canNextPrev ? 1 : 0.4,
              cursor: media.canNextPrev ? 'pointer' : 'not-allowed',
              display: 'grid',
              placeItems: 'center',
            }}
          >
            <SkipBack size={13} />
          </button>

          <button
            type="button"
            onClick={() => void mediaController.togglePlayPause()}
            title={media.isPlaying ? tr('PAUSE') : tr('START')}
            style={{
              width: 34,
              height: 34,
              borderRadius: 9,
              border: 'none',
              background: media.activeSource === 'spotify' ? '#1DB954' : theme.accentColor,
              color: media.activeSource === 'spotify' ? '#041209' : theme.onAccentFg,
              cursor: 'pointer',
              display: 'grid',
              placeItems: 'center',
            }}
          >
            {media.isPlaying ? <Pause size={15} /> : <Play size={15} />}
          </button>

          <button
            type="button"
            disabled={!media.canNextPrev}
            onClick={() => void mediaController.next()}
            title={tr('Next track')}
            style={{
              width: 30,
              height: 30,
              borderRadius: 8,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              background: theme.buttonBg,
              color: theme.textPrimary,
              opacity: media.canNextPrev ? 1 : 0.4,
              cursor: media.canNextPrev ? 'pointer' : 'not-allowed',
              display: 'grid',
              placeItems: 'center',
            }}
          >
            <SkipForward size={13} />
          </button>
        </div>

        {/* Compact volume */}
        <div style={{ display: 'flex', alignItems: 'center', gap: 5, flex: 1, maxWidth: 150 }}>
          <Volume2 size={13} color={theme.textMuted} />
          <input
            type="range"
            min={0}
            max={1}
            step={0.02}
            value={media.volume}
            onChange={(e) => mediaController.setVolume(parseFloat(e.target.value))}
            aria-label={tr('Volume')}
            style={{ flex: 1, minWidth: 0, accentColor: theme.accentColor }}
          />
        </div>
      </div>
    </div>
  );
};
