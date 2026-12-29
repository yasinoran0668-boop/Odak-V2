import React, { useEffect, useState } from 'react';
import {
  ChevronDown,
  ChevronUp,
  CloudRain,
  Copy,
  Disc3,
  ExternalLink,
  Flame,
  Headphones,
  ListMusic,
  LogOut,
  LucideIcon,
  Pause,
  Play,
  Plus,
  RefreshCw,
  Sliders,
  Trash2,
  Volume2,
  VolumeX,
  Waves,
  Wind,
  X,
  Youtube,
} from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import {
  AmbientPrefs,
  AmbientSoundId,
  BUILTIN_MIX_PRESETS,
  MediaSourceKind,
  loadAmbientPrefs,
} from '../../lib/ambientAudio';
import { SpotifyPlaylistTrack, UnifiedMediaState, mediaController } from '../../lib/mediaController';
import { SYNC_EVENTS } from '../../lib/syncEvents';

interface AmbientSoundWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onPrefsChange?: (prefs: AmbientPrefs) => void;
}

const SOUND_OPTIONS: { id: AmbientSoundId; labelKey: string; icon: LucideIcon }[] = [
  { id: 'rain', labelKey: 'Rain', icon: CloudRain },
  { id: 'ocean', labelKey: 'Ocean Waves', icon: Waves },
  { id: 'brown', labelKey: 'Brown Noise', icon: Wind },
  { id: 'white', labelKey: 'White Noise', icon: Headphones },
  { id: 'fire', labelKey: 'Fireplace', icon: Flame },
];

function formatTrackDuration(ms: number): string {
  const sec = Math.max(0, Math.floor(ms / 1000));
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${m}:${s < 10 ? `0${s}` : s}`;
}

export const AmbientSoundWidget: React.FC<AmbientSoundWidgetProps> = ({ theme, tr, onPrefsChange }) => {
  const [prefs, setPrefs] = useState<AmbientPrefs>(() => loadAmbientPrefs());
  const [media, setMedia] = useState<UnifiedMediaState>(() => mediaController.getSnapshot());
  const [subTab, setSubTab] = useState<MediaSourceKind>(() => loadAmbientPrefs().activeSource || 'ambient');
  const [ambientMode, setAmbientMode] = useState<'single' | 'mix'>(() => {
    const p = loadAmbientPrefs();
    const keys = Object.keys(p.mixLevels || {}).filter((k) => ((p.mixLevels || {})[k as AmbientSoundId] || 0) > 0.01);
    return keys.length > 1 ? 'mix' : 'single';
  });
  const [mixName, setMixName] = useState('');
  const [ytInput, setYtInput] = useState('');
  const [copiedCallback, setCopiedCallback] = useState(false);
  const [expandedPlaylistId, setExpandedPlaylistId] = useState<string | null>(null);
  const [tracksByPlaylist, setTracksByPlaylist] = useState<Record<string, SpotifyPlaylistTrack[]>>({});
  const [loadingPlaylistId, setLoadingPlaylistId] = useState<string | null>(null);

  useEffect(() => {
    const syncState = () => {
      const nextPrefs = loadAmbientPrefs();
      setPrefs(nextPrefs);
      setMedia(mediaController.getSnapshot());
      onPrefsChange?.(nextPrefs);
    };
    const unsub = mediaController.subscribe(syncState);
    const onHydrated = () => syncState();
    window.addEventListener(SYNC_EVENTS.AMBIENT_HYDRATED, onHydrated);
    return () => {
      unsub();
      window.removeEventListener(SYNC_EVENTS.AMBIENT_HYDRATED, onHydrated);
    };
  }, [onPrefsChange]);

  const handleAddYoutube = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!ytInput.trim()) return;
    const res = await mediaController.addYoutubeUrl(ytInput);
    if (res.ok) {
      setYtInput('');
    }
  };

  const handleSaveMix = (e: React.FormEvent) => {
    e.preventDefault();
    if (!mixName.trim()) return;
    const saved = mediaController.saveAmbientMixPreset(mixName);
    if (saved) setMixName('');
  };

  const handleTogglePlaylistTracks = async (playlistId: string) => {
    if (expandedPlaylistId === playlistId) {
      setExpandedPlaylistId(null);
      return;
    }
    setExpandedPlaylistId(playlistId);
    if (tracksByPlaylist[playlistId]) return;
    setLoadingPlaylistId(playlistId);
    const tracks = await mediaController.loadSpotifyPlaylistTracks(playlistId);
    setTracksByPlaylist((prev) => ({ ...prev, [playlistId]: tracks }));
    setLoadingPlaylistId(null);
  };

  const callbackUrl = typeof window !== 'undefined' ? `${window.location.origin}/auth/callback` : '/auth/callback';

  const handleCopyCallback = () => {
    if (typeof navigator !== 'undefined' && navigator.clipboard) {
      navigator.clipboard.writeText(callbackUrl).then(() => {
        setCopiedCallback(true);
        window.setTimeout(() => setCopiedCallback(false), 1800);
      }).catch(() => {});
    }
  };

  const tabItems: { id: MediaSourceKind; label: string; icon: LucideIcon }[] = [
    { id: 'ambient', label: tr('Sounds'), icon: Headphones },
    { id: 'youtube', label: 'YouTube', icon: Youtube },
    { id: 'spotify', label: 'Spotify', icon: Disc3 },
  ];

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
        gap: 8,
        overflow: 'hidden',
      }}
    >
      {/* Header + 3-mode selector */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6, flexWrap: 'wrap' }}>
        <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
          {tr('AMBIENT SOUNDS')}
        </span>

        <div style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
          <div
            style={{
              display: 'inline-flex',
              padding: 2,
              borderRadius: 7,
              background: theme.rowAlt,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              gap: 2,
            }}
          >
            {tabItems.map((tab) => {
              const Icon = tab.icon;
              const active = subTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setSubTab(tab.id)}
                  style={{
                    height: 22,
                    padding: '0 7px',
                    borderRadius: 5,
                    border: 'none',
                    background: active ? rgbaFromHex(theme.accentColor, 0.2) : 'transparent',
                    color: active ? theme.accentColor : theme.textSecondary,
                    fontSize: 10,
                    fontWeight: active ? 700 : 600,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 4,
                    cursor: 'pointer',
                  }}
                >
                  <Icon size={11} />
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </div>

          {media.isPlaying && (
            <button
              type="button"
              onClick={() => void mediaController.pause()}
              title={tr('Stop')}
              style={{
                height: 24,
                padding: '0 7px',
                borderRadius: 6,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textSecondary,
                fontSize: 10,
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 4,
                cursor: 'pointer',
              }}
            >
              <VolumeX size={11} />
              <span>{tr('Stop')}</span>
            </button>
          )}
        </div>
      </div>

      {/* Main scrollable body */}
      <div style={{ flex: 1, minHeight: 0, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 8 }}>
        {/* TAB 1: AMBIENT NATURE SOUNDS (Single + Multi-layer Mixer) */}
        {subTab === 'ambient' && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            {/* Single / Mixer mode switch */}
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
              <div
                style={{
                  display: 'inline-flex',
                  padding: 2,
                  borderRadius: 6,
                  background: theme.rowAlt,
                  border: `1px solid ${theme.cardBorder}`,
                  gap: 2,
                }}
              >
                <button
                  type="button"
                  onClick={() => setAmbientMode('single')}
                  style={{
                    height: 20,
                    padding: '0 8px',
                    borderRadius: 4,
                    border: 'none',
                    background: ambientMode === 'single' ? rgbaFromHex(theme.accentColor, 0.2) : 'transparent',
                    color: ambientMode === 'single' ? theme.accentColor : theme.textSecondary,
                    fontSize: 10,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {tr('Single')}
                </button>
                <button
                  type="button"
                  onClick={() => setAmbientMode('mix')}
                  style={{
                    height: 20,
                    padding: '0 8px',
                    borderRadius: 4,
                    border: 'none',
                    background: ambientMode === 'mix' ? rgbaFromHex(theme.accentColor, 0.2) : 'transparent',
                    color: ambientMode === 'mix' ? theme.accentColor : theme.textSecondary,
                    fontSize: 10,
                    fontWeight: 700,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 4,
                    cursor: 'pointer',
                  }}
                >
                  <Sliders size={10} />
                  <span>{tr('Mixer')}</span>
                </button>
              </div>
              {ambientMode === 'mix' && media.ambientMixActiveCount > 0 && (
                <span className="tabular" style={{ fontSize: 10, color: theme.accentColor, fontWeight: 700 }}>
                  {tr('%1 layers active', media.ambientMixActiveCount)}
                </span>
              )}
            </div>

            {ambientMode === 'single' ? (
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(105px, 1fr))', gap: 6 }}>
                {SOUND_OPTIONS.map((opt) => {
                  const Icon = opt.icon;
                  const isCurrent =
                    media.activeSource === 'ambient' &&
                    media.isPlaying &&
                    media.ambientMixActiveCount <= 1 &&
                    media.ambientSound === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => mediaController.toggleAmbient(opt.id)}
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: 7,
                        padding: '9px 10px',
                        borderRadius: 8,
                        borderWidth: 1,
                        borderStyle: 'solid',
                        borderColor: isCurrent ? theme.accentColor : theme.cardBorder,
                        background: isCurrent ? rgbaFromHex(theme.accentColor, 0.16) : theme.rowAlt,
                        color: isCurrent ? theme.accentColor : theme.textPrimary,
                        fontSize: 11.5,
                        fontWeight: isCurrent ? 700 : 500,
                        cursor: 'pointer',
                        textAlign: 'left',
                        transition: 'all 140ms ease',
                      }}
                    >
                      <Icon size={15} />
                      <span style={{ whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                        {tr(opt.labelKey)}
                      </span>
                    </button>
                  );
                })}
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 7 }}>
                {/* Mix Presets */}
                <div style={{ display: 'flex', gap: 4, flexWrap: 'wrap' }}>
                  {BUILTIN_MIX_PRESETS.map((preset) => (
                    <button
                      key={preset.id}
                      type="button"
                      onClick={() => mediaController.applyAmbientMix(preset.levels)}
                      style={{
                        height: 22,
                        padding: '0 8px',
                        borderRadius: 6,
                        border: `1px solid ${theme.cardBorder}`,
                        background: theme.rowAlt,
                        color: theme.textSecondary,
                        fontSize: 10,
                        fontWeight: 600,
                        cursor: 'pointer',
                      }}
                    >
                      {preset.name}
                    </button>
                  ))}
                  {(prefs.mixPresets || []).map((preset) => (
                    <div
                      key={preset.id}
                      style={{
                        display: 'inline-flex',
                        alignItems: 'center',
                        height: 22,
                        borderRadius: 6,
                        border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
                        background: rgbaFromHex(theme.accentColor, 0.1),
                        overflow: 'hidden',
                      }}
                    >
                      <button
                        type="button"
                        onClick={() => mediaController.applyAmbientMix(preset.levels)}
                        style={{
                          height: '100%',
                          padding: '0 7px',
                          border: 'none',
                          background: 'transparent',
                          color: theme.accentColor,
                          fontSize: 10,
                          fontWeight: 700,
                          cursor: 'pointer',
                        }}
                      >
                        {preset.name}
                      </button>
                      <button
                        type="button"
                        onClick={() => mediaController.deleteAmbientMixPreset(preset.id)}
                        title={tr('Delete')}
                        style={{
                          width: 18,
                          height: '100%',
                          border: 'none',
                          background: 'transparent',
                          color: theme.textMuted,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: 'pointer',
                          padding: 0,
                        }}
                      >
                        <X size={10} />
                      </button>
                    </div>
                  ))}
                </div>

                {/* 5-Layer Sliders */}
                <div style={{ display: 'flex', flexDirection: 'column', gap: 5 }}>
                  {SOUND_OPTIONS.map((opt) => {
                    const Icon = opt.icon;
                    const lvl = Number(media.ambientMixLevels[opt.id] || 0);
                    const pct = Math.round(lvl * 100);
                    return (
                      <div key={opt.id} style={{ display: 'flex', alignItems: 'center', gap: 7 }}>
                        <Icon size={13} color={pct > 0 ? theme.accentColor : theme.textMuted} style={{ flexShrink: 0 }} />
                        <span
                          style={{
                            width: 82,
                            fontSize: 10.5,
                            fontWeight: pct > 0 ? 700 : 500,
                            color: pct > 0 ? theme.textPrimary : theme.textSecondary,
                            whiteSpace: 'nowrap',
                            overflow: 'hidden',
                            textOverflow: 'ellipsis',
                          }}
                        >
                          {tr(opt.labelKey)}
                        </span>
                        <input
                          type="range"
                          min={0}
                          max={1}
                          step={0.05}
                          value={lvl}
                          onChange={(e) => mediaController.setAmbientLayer(opt.id, parseFloat(e.target.value))}
                          style={{ flex: 1, minWidth: 0, accentColor: theme.accentColor }}
                        />
                        <span
                          className="tabular"
                          style={{ width: 32, textAlign: 'right', fontSize: 10, color: pct > 0 ? theme.accentColor : theme.textMuted }}
                        >
                          {pct}%
                        </span>
                      </div>
                    );
                  })}
                </div>

                {/* Save Custom Mix */}
                {media.ambientMixActiveCount > 0 && (
                  <form onSubmit={handleSaveMix} style={{ display: 'flex', gap: 5, marginTop: 2 }}>
                    <input
                      type="text"
                      value={mixName}
                      onChange={(e) => setMixName(e.target.value)}
                      placeholder={tr('Mix name...')}
                      maxLength={40}
                      style={{
                        flex: 1,
                        minWidth: 0,
                        height: 26,
                        borderRadius: 6,
                        border: `1px solid ${theme.cardBorder}`,
                        background: theme.rowAlt,
                        color: theme.textPrimary,
                        fontSize: 10.5,
                        padding: '0 8px',
                        outline: 'none',
                      }}
                    />
                    <button
                      type="submit"
                      disabled={!mixName.trim()}
                      style={{
                        height: 26,
                        padding: '0 9px',
                        borderRadius: 6,
                        border: 'none',
                        background: theme.accentColor,
                        color: theme.onAccentFg,
                        fontSize: 10,
                        fontWeight: 700,
                        cursor: mixName.trim() ? 'pointer' : 'not-allowed',
                        opacity: mixName.trim() ? 1 : 0.5,
                      }}
                    >
                      {tr('Save mix')}
                    </button>
                  </form>
                )}
              </div>
            )}
          </div>
        )}

        {/* TAB 2: YOUTUBE VIDEO / PLAYLIST LINK */}
        {subTab === 'youtube' && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 7 }}>
            <form onSubmit={handleAddYoutube} style={{ display: 'flex', gap: 5 }}>
              <input
                type="url"
                value={ytInput}
                onChange={(e) => setYtInput(e.target.value)}
                placeholder={tr('Paste YouTube video or playlist URL...')}
                style={{
                  flex: 1,
                  minWidth: 0,
                  height: 30,
                  borderRadius: 7,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  background: theme.rowAlt,
                  color: theme.textPrimary,
                  fontSize: 11.5,
                  padding: '0 9px',
                  outline: 'none',
                }}
              />
              <button
                type="submit"
                disabled={media.youtubeLoading || !ytInput.trim()}
                style={{
                  height: 30,
                  padding: '0 10px',
                  borderRadius: 7,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  fontSize: 11,
                  fontWeight: 700,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 4,
                  cursor: media.youtubeLoading ? 'wait' : 'pointer',
                  opacity: !ytInput.trim() ? 0.5 : 1,
                  flexShrink: 0,
                }}
              >
                <Plus size={13} />
                <span>{tr('Add & Play')}</span>
              </button>
            </form>

            {media.youtubeError && (
              <div style={{ fontSize: 11, color: '#f87171', padding: '2px 4px' }}>{media.youtubeError}</div>
            )}

            {media.youtubeItems.length === 0 ? (
              <div
                style={{
                  padding: '14px 10px',
                  borderRadius: 8,
                  background: theme.rowAlt,
                  color: theme.textMuted,
                  fontSize: 11.5,
                  textAlign: 'center',
                }}
              >
                {tr('Paste a YouTube video or playlist link above to play and save it across devices.')}
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 5 }}>
                {media.youtubeItems.map((item) => {
                  const isCurrent = media.activeSource === 'youtube' && media.activeYoutubeId === item.id;
                  const isPlayingThis = isCurrent && media.isPlaying;
                  return (
                    <div
                      key={item.id}
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: 8,
                        padding: '5px 7px',
                        borderRadius: 8,
                        borderWidth: 1,
                        borderStyle: 'solid',
                        borderColor: isCurrent ? theme.accentColor : theme.cardBorder,
                        background: isCurrent ? rgbaFromHex(theme.accentColor, 0.14) : theme.rowAlt,
                      }}
                    >
                      <button
                        type="button"
                        onClick={() => {
                          if (isCurrent) {
                            void mediaController.togglePlayPause();
                          } else {
                            mediaController.playYoutubeItem(item);
                          }
                        }}
                        style={{
                          flex: 1,
                          minWidth: 0,
                          display: 'flex',
                          alignItems: 'center',
                          gap: 8,
                          background: 'transparent',
                          border: 'none',
                          padding: 0,
                          cursor: 'pointer',
                          textAlign: 'left',
                        }}
                      >
                        <div
                          style={{
                            width: 40,
                            height: 28,
                            borderRadius: 5,
                            overflow: 'hidden',
                            background: theme.buttonBg,
                            flexShrink: 0,
                            position: 'relative',
                            display: 'grid',
                            placeItems: 'center',
                          }}
                        >
                          {item.thumbnail ? (
                            <img
                              src={item.thumbnail}
                              alt=""
                              style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                            />
                          ) : (
                            <Youtube size={14} color={theme.textMuted} />
                          )}
                          <div
                            style={{
                              position: 'absolute',
                              inset: 0,
                              background: isPlayingThis ? 'rgba(0,0,0,0.45)' : 'rgba(0,0,0,0.2)',
                              display: 'grid',
                              placeItems: 'center',
                            }}
                          >
                            {isPlayingThis ? (
                              <Pause size={11} color="#fff" />
                            ) : (
                              <Play size={11} color="#fff" />
                            )}
                          </div>
                        </div>

                        <div style={{ flex: 1, minWidth: 0 }}>
                          <div
                            style={{
                              fontSize: 11.5,
                              fontWeight: isCurrent ? 700 : 600,
                              color: isCurrent ? theme.accentColor : theme.textPrimary,
                              whiteSpace: 'nowrap',
                              overflow: 'hidden',
                              textOverflow: 'ellipsis',
                            }}
                          >
                            {item.title}
                          </div>
                          <div
                            style={{
                              fontSize: 10,
                              color: theme.textMuted,
                              display: 'flex',
                              alignItems: 'center',
                              gap: 4,
                              whiteSpace: 'nowrap',
                              overflow: 'hidden',
                              textOverflow: 'ellipsis',
                            }}
                          >
                            {item.listId && <ListMusic size={10} />}
                            <span>{item.listId ? `${tr('Playlist')} · ${item.author}` : item.author}</span>
                          </div>
                        </div>
                      </button>

                      <button
                        type="button"
                        onClick={() => mediaController.removeYoutubeItem(item.id)}
                        title={tr('Delete')}
                        style={{
                          width: 24,
                          height: 24,
                          borderRadius: 6,
                          border: 'none',
                          background: 'transparent',
                          color: theme.textMuted,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: 'pointer',
                          flexShrink: 0,
                        }}
                      >
                        <Trash2 size={12} />
                      </button>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}

        {/* TAB 3: SPOTIFY PREMIUM */}
        {subTab === 'spotify' && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 7 }}>
            {!media.spotifyConnected ? (
              <div
                style={{
                  borderRadius: 8,
                  padding: 10,
                  background: theme.rowAlt,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 8,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                  <div style={{ fontSize: 12, fontWeight: 700, color: theme.textPrimary }}>
                    {tr('Spotify Premium')}
                  </div>
                  <button
                    type="button"
                    disabled={media.spotifyConnecting || !media.spotifyConfigured}
                    onClick={() => void mediaController.connectSpotify()}
                    style={{
                      height: 28,
                      padding: '0 11px',
                      borderRadius: 7,
                      border: 'none',
                      background: '#1DB954',
                      color: '#041209',
                      fontSize: 11,
                      fontWeight: 700,
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: 5,
                      cursor: media.spotifyConfigured ? 'pointer' : 'not-allowed',
                      opacity: media.spotifyConfigured ? 1 : 0.55,
                    }}
                  >
                    <ExternalLink size={12} />
                    <span>
                      {media.spotifyConnecting ? tr('Connecting...') : tr('Connect Spotify')}
                    </span>
                  </button>
                </div>

                <div style={{ fontSize: 11, color: theme.textSecondary, lineHeight: 1.45 }}>
                  {media.spotifyConfigured
                    ? tr('Sign in with your Spotify Premium account to browse and play your playlists.')
                    : tr('Add SPOTIFY_CLIENT_ID and SPOTIFY_CLIENT_SECRET in Settings > Secrets to enable Spotify login.')}
                </div>

                {!media.spotifyConfigured && (
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 6,
                      fontSize: 10,
                      color: theme.textMuted,
                      background: theme.buttonBg,
                      padding: '5px 7px',
                      borderRadius: 6,
                    }}
                  >
                    <span style={{ flex: 1, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      Redirect URI: {callbackUrl}
                    </span>
                    <button
                      type="button"
                      onClick={handleCopyCallback}
                      style={{
                        border: 'none',
                        background: 'transparent',
                        color: theme.accentColor,
                        fontSize: 10,
                        fontWeight: 700,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: 3,
                        cursor: 'pointer',
                      }}
                    >
                      <Copy size={11} />
                      <span>{copiedCallback ? tr('Copied!') : tr('Copy')}</span>
                    </button>
                  </div>
                )}

                {media.spotifyError && (
                  <div style={{ fontSize: 11, color: '#f87171' }}>{media.spotifyError}</div>
                )}
              </div>
            ) : (
              <>
                {/* Connected header + device selector */}
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 6,
                    padding: '6px 8px',
                    borderRadius: 8,
                    background: theme.rowAlt,
                    flexWrap: 'wrap',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: 6, minWidth: 0 }}>
                    {media.spotifyUser?.image ? (
                      <img
                        src={media.spotifyUser.image}
                        alt=""
                        style={{ width: 20, height: 20, borderRadius: 999, objectFit: 'cover' }}
                      />
                    ) : (
                      <Disc3 size={15} color="#1DB954" />
                    )}
                    <span
                      style={{
                        fontSize: 11.5,
                        fontWeight: 700,
                        color: theme.textPrimary,
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                      }}
                    >
                      {media.spotifyUser?.displayName || 'Spotify'}
                    </span>
                    <span
                      style={{
                        fontSize: 9.5,
                        fontWeight: 700,
                        padding: '1px 5px',
                        borderRadius: 4,
                        background: 'rgba(29,185,84,0.16)',
                        color: '#1DB954',
                      }}
                    >
                      {media.spotifyUser?.product === 'premium' ? 'PREMIUM' : 'FREE'}
                    </span>
                  </div>

                  <div style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
                    <button
                      type="button"
                      onClick={() => {
                        void mediaController.loadSpotifyDevices();
                        void mediaController.loadSpotifyPlaylists();
                      }}
                      title={tr('Refresh')}
                      style={{
                        width: 24,
                        height: 24,
                        borderRadius: 6,
                        border: 'none',
                        background: theme.buttonBg,
                        color: theme.textSecondary,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <RefreshCw size={11} />
                    </button>
                    <button
                      type="button"
                      onClick={() => void mediaController.disconnectSpotify()}
                      title={tr('Sign out')}
                      style={{
                        height: 24,
                        padding: '0 7px',
                        borderRadius: 6,
                        border: 'none',
                        background: theme.buttonBg,
                        color: theme.textSecondary,
                        fontSize: 10,
                        fontWeight: 600,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: 4,
                        cursor: 'pointer',
                      }}
                    >
                      <LogOut size={11} />
                      <span>{tr('Sign out')}</span>
                    </button>
                  </div>
                </div>

                {/* Device selector */}
                <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                  <span style={{ fontSize: 10.5, color: theme.textMuted, whiteSpace: 'nowrap' }}>
                    {tr('Device:')}
                  </span>
                  <select
                    value={media.spotifySelectedDeviceId}
                    onChange={(e) => mediaController.selectSpotifyDevice(e.target.value)}
                    style={{
                      flex: 1,
                      minWidth: 0,
                      height: 26,
                      borderRadius: 6,
                      borderWidth: 1,
                      borderStyle: 'solid',
                      borderColor: theme.cardBorder,
                      background: theme.rowAlt,
                      color: theme.textPrimary,
                      fontSize: 11,
                      padding: '0 6px',
                    }}
                  >
                    {media.spotifySdkDeviceId && (
                      <option value={media.spotifySdkDeviceId}>Odak Focus HUD ({tr('This browser')})</option>
                    )}
                    {media.spotifyDevices
                      .filter((d) => d.id && d.id !== media.spotifySdkDeviceId)
                      .map((d) => (
                        <option key={d.id || d.name} value={d.id || ''}>
                          {d.name} ({d.type})
                        </option>
                      ))}
                    {!media.spotifySdkDeviceId && media.spotifyDevices.length === 0 && (
                      <option value="">{tr('No active device found')}</option>
                    )}
                  </select>
                </div>

                {media.spotifySdkUnsupported && (
                  <div style={{ fontSize: 10, color: theme.textMuted }}>
                    {tr('In-browser audio is limited on mobile browsers; select your Spotify app device above to control playback.')}
                  </div>
                )}

                {media.spotifyError && (
                  <div style={{ fontSize: 11, color: '#f87171' }}>{media.spotifyError}</div>
                )}

                {/* Playlist list */}
                {media.spotifyPlaylistsLoading ? (
                  <div style={{ fontSize: 11.5, color: theme.textMuted, padding: 8 }}>
                    {tr('Loading...')}
                  </div>
                ) : media.spotifyPlaylists.length === 0 ? (
                  <div style={{ fontSize: 11.5, color: theme.textMuted, padding: 8 }}>
                    {tr('No Spotify playlists found.')}
                  </div>
                ) : (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: 5 }}>
                    {media.spotifyPlaylists.map((pl) => {
                      const isExpanded = expandedPlaylistId === pl.id;
                      const tracks = tracksByPlaylist[pl.id] || [];
                      const isLoadingTracks = loadingPlaylistId === pl.id;
                      return (
                        <div
                          key={pl.id}
                          style={{
                            borderRadius: 8,
                            borderWidth: 1,
                            borderStyle: 'solid',
                            borderColor: isExpanded ? rgbaFromHex(theme.accentColor, 0.4) : theme.cardBorder,
                            background: theme.rowAlt,
                            overflow: 'hidden',
                          }}
                        >
                          <div style={{ display: 'flex', alignItems: 'center', gap: 6, padding: '5px 7px' }}>
                            <button
                              type="button"
                              onClick={() => void mediaController.playSpotifyPlaylist(pl.uri)}
                              style={{
                                flex: 1,
                                minWidth: 0,
                                display: 'flex',
                                alignItems: 'center',
                                gap: 8,
                                background: 'transparent',
                                border: 'none',
                                padding: 0,
                                cursor: 'pointer',
                                textAlign: 'left',
                              }}
                            >
                              <div
                                style={{
                                  width: 30,
                                  height: 30,
                                  borderRadius: 5,
                                  overflow: 'hidden',
                                  background: theme.buttonBg,
                                  flexShrink: 0,
                                  display: 'grid',
                                  placeItems: 'center',
                                }}
                              >
                                {pl.image ? (
                                  <img
                                    src={pl.image}
                                    alt=""
                                    style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                                  />
                                ) : (
                                  <Disc3 size={14} color="#1DB954" />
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
                                  {pl.name}
                                </div>
                                <div style={{ fontSize: 10, color: theme.textMuted }}>
                                  {tr('%1 tracks', pl.tracksTotal)}
                                </div>
                              </div>
                              <Play size={13} color="#1DB954" />
                            </button>
                            <button
                              type="button"
                              onClick={() => void handleTogglePlaylistTracks(pl.id)}
                              title={tr('Browse tracks')}
                              style={{
                                width: 24,
                                height: 24,
                                borderRadius: 6,
                                border: 'none',
                                background: theme.buttonBg,
                                color: isExpanded ? theme.accentColor : theme.textSecondary,
                                display: 'grid',
                                placeItems: 'center',
                                cursor: 'pointer',
                                flexShrink: 0,
                              }}
                            >
                              {isExpanded ? <ChevronUp size={13} /> : <ChevronDown size={13} />}
                            </button>
                          </div>

                          {isExpanded && (
                            <div
                              style={{
                                borderTop: `1px solid ${theme.cardBorder}`,
                                padding: '4px 6px 6px',
                                display: 'flex',
                                flexDirection: 'column',
                                gap: 3,
                                maxHeight: 155,
                                overflowY: 'auto',
                                background: rgbaFromHex('#000000', 0.14),
                              }}
                            >
                              {isLoadingTracks ? (
                                <div style={{ fontSize: 10.5, color: theme.textMuted, padding: '6px 4px' }}>
                                  {tr('Loading...')}
                                </div>
                              ) : tracks.length === 0 ? (
                                <div style={{ fontSize: 10.5, color: theme.textMuted, padding: '6px 4px' }}>
                                  {tr('No tracks available')}
                                </div>
                              ) : (
                                tracks.map((track, idx) => (
                                  <button
                                    key={`${track.uri}_${idx}`}
                                    type="button"
                                    onClick={() => void mediaController.playSpotifyTrack(pl.uri, track.uri)}
                                    style={{
                                      display: 'flex',
                                      alignItems: 'center',
                                      gap: 7,
                                      padding: '4px 6px',
                                      borderRadius: 5,
                                      border: 'none',
                                      background: 'transparent',
                                      cursor: 'pointer',
                                      textAlign: 'left',
                                    }}
                                  >
                                    <span className="tabular" style={{ width: 16, fontSize: 9.5, color: theme.textMuted }}>
                                      {idx + 1}
                                    </span>
                                    <div style={{ flex: 1, minWidth: 0 }}>
                                      <div
                                        style={{
                                          fontSize: 10.5,
                                          fontWeight: 600,
                                          color: theme.textPrimary,
                                          whiteSpace: 'nowrap',
                                          overflow: 'hidden',
                                          textOverflow: 'ellipsis',
                                        }}
                                      >
                                        {track.name}
                                      </div>
                                      {track.artists && (
                                        <div
                                          style={{
                                            fontSize: 9.5,
                                            color: theme.textMuted,
                                            whiteSpace: 'nowrap',
                                            overflow: 'hidden',
                                            textOverflow: 'ellipsis',
                                          }}
                                        >
                                          {track.artists}
                                        </div>
                                      )}
                                    </div>
                                    <span className="tabular" style={{ fontSize: 9.5, color: theme.textMuted }}>
                                      {formatTrackDuration(track.durationMs)}
                                    </span>
                                  </button>
                                ))
                              )}
                            </div>
                          )}
                        </div>
                      );
                    })}
                  </div>
                )}
              </>
            )}
          </div>
        )}
      </div>

      {/* Master volume */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
        <Volume2 size={14} color={theme.textMuted} />
        <input
          type="range"
          min={0}
          max={1}
          step={0.02}
          value={prefs.volume}
          onChange={(e) => mediaController.setVolume(parseFloat(e.target.value))}
          aria-label={tr('Volume')}
          style={{ flex: 1, accentColor: theme.accentColor }}
        />
        <span className="tabular" style={{ fontSize: 11, color: theme.textSecondary, minWidth: 32, textAlign: 'right' }}>
          {Math.round(prefs.volume * 100)}%
        </span>
      </div>

      {/* Sync with focus timer */}
      <label
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: 7,
          fontSize: 11,
          color: theme.textSecondary,
          cursor: 'pointer',
        }}
      >
        <input
          type="checkbox"
          checked={prefs.syncWithFocus}
          onChange={(e) => mediaController.setSyncWithFocus(e.target.checked)}
        />
        <span>{tr('Sync with Focus timer')}</span>
      </label>
    </div>
  );
};
