import {
  ALL_AMBIENT_SOUNDS,
  AmbientMixPreset,
  AmbientPrefs,
  AmbientSoundId,
  MediaSourceKind,
  MixLevels,
  SavedYoutubeItem,
  ambientAudio,
  loadAmbientPrefs,
  saveAmbientPrefs,
} from './ambientAudio';
import { SYNC_EVENTS } from './syncEvents';

export interface SpotifyProfile {
  id: string;
  displayName: string;
  product: string;
  image: string;
}

export interface SpotifyPlaylistSummary {
  id: string;
  name: string;
  uri: string;
  image: string;
  tracksTotal: number;
  owner: string;
}

export interface SpotifyPlaylistTrack {
  id: string;
  name: string;
  uri: string;
  artists: string;
  durationMs: number;
  albumImage: string;
}

export interface SpotifyDeviceInfo {
  id: string | null;
  name: string;
  type: string;
  is_active: boolean;
  volume_percent: number | null;
}

export interface SpotifyActiveTrack {
  title: string;
  artist: string;
  album: string;
  artwork: string;
  isPlaying: boolean;
  positionMs: number;
  durationMs: number;
  deviceName: string;
}

export interface UnifiedMediaState {
  activeSource: MediaSourceKind | 'none';
  isPlaying: boolean;
  title: string;
  subtitle: string;
  artwork: string;
  positionSec: number;
  durationSec: number;
  canNextPrev: boolean;
  canSeek: boolean;
  volume: number;
  ambientSound: AmbientSoundId | null;
  ambientMixLevels: MixLevels;
  ambientMixActiveCount: number;
  youtubeItems: SavedYoutubeItem[];
  activeYoutubeId: string | null;
  youtubeLoading: boolean;
  youtubeError: string | null;
  spotifyConfigured: boolean;
  spotifyConnected: boolean;
  spotifyChecking: boolean;
  spotifyConnecting: boolean;
  spotifyError: string | null;
  spotifyUser: SpotifyProfile | null;
  spotifyPlaylists: SpotifyPlaylistSummary[];
  spotifyPlaylistsLoading: boolean;
  spotifyDevices: SpotifyDeviceInfo[];
  spotifySelectedDeviceId: string;
  spotifySdkDeviceId: string;
  spotifySdkReady: boolean;
  spotifySdkUnsupported: boolean;
  spotifyTrack: SpotifyActiveTrack | null;
}

interface YTPlayerInstance {
  loadVideoById(videoId: string): void;
  cueVideoById(videoId: string): void;
  loadPlaylist(opts: { list: string; listType: 'playlist'; index?: number }): void;
  playVideo(): void;
  pauseVideo(): void;
  stopVideo(): void;
  nextVideo(): void;
  previousVideo(): void;
  seekTo(seconds: number, allowSeekAhead: boolean): void;
  setVolume(volume: number): void;
  getPlayerState(): number;
  getCurrentTime(): number;
  getDuration(): number;
  getVideoData(): { video_id?: string; title?: string; author?: string };
  destroy(): void;
}

interface SpotifyPlayerState {
  paused: boolean;
  position: number;
  duration: number;
  track_window?: {
    current_track?: {
      name?: string;
      artists?: Array<{ name?: string }>;
      album?: { name?: string; images?: Array<{ url?: string }> };
    };
  };
}

interface SpotifyPlayerInstance {
  connect(): Promise<boolean>;
  disconnect(): void;
  setVolume(vol: number): Promise<void>;
  togglePlay(): Promise<void>;
  pause(): Promise<void>;
  resume(): Promise<void>;
  nextTrack(): Promise<void>;
  previousTrack(): Promise<void>;
  seek(positionMs: number): Promise<void>;
  addListener(event: string, cb: (payload: unknown) => void): void;
}

declare global {
  interface Window {
    YT?: {
      Player: new (
        el: HTMLElement | string,
        opts: {
          width?: string | number;
          height?: string | number;
          playerVars?: Record<string, string | number>;
          events?: {
            onReady?: () => void;
            onStateChange?: (e: { data: number }) => void;
            onError?: (e: { data: number }) => void;
          };
        },
      ) => YTPlayerInstance;
    };
    onYouTubeIframeAPIReady?: () => void;
    Spotify?: {
      Player: new (opts: {
        name: string;
        getOAuthToken: (cb: (token: string) => void) => void;
        volume?: number;
      }) => SpotifyPlayerInstance;
    };
    onSpotifyWebPlaybackSDKReady?: () => void;
  }
}

const YOUTUBE_VIDEO_ID_RE = /^[a-zA-Z0-9_-]{11}$/;
const YOUTUBE_LIST_ID_RE = /^[a-zA-Z0-9_-]{10,64}$/;
const YOUTUBE_HOSTS = new Set([
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'youtu.be',
  'music.youtube.com',
]);

const AMBIENT_LABELS: Record<AmbientSoundId, string> = {
  rain: 'Rain',
  ocean: 'Ocean Waves',
  brown: 'Brown Noise',
  white: 'White Noise',
  fire: 'Fireplace',
};

export function parseYoutubeUrl(
  rawInput: string,
): { url: string; videoId?: string; listId?: string } | null {
  const trimmed = rawInput.trim();
  if (!trimmed || trimmed.length > 500) return null;
  const normalized = /^https?:\/\//i.test(trimmed) ? trimmed : `https://${trimmed}`;
  let parsed: URL;
  try {
    parsed = new URL(normalized);
  } catch {
    return null;
  }
  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') return null;
  const host = parsed.hostname.toLowerCase();
  if (!YOUTUBE_HOSTS.has(host)) return null;

  let videoId: string | undefined;
  let listId: string | undefined;

  const rawList = parsed.searchParams.get('list');
  if (rawList && YOUTUBE_LIST_ID_RE.test(rawList)) {
    listId = rawList;
  }

  if (host === 'youtu.be') {
    const seg = parsed.pathname.split('/').filter(Boolean)[0] || '';
    if (YOUTUBE_VIDEO_ID_RE.test(seg)) videoId = seg;
  } else {
    const vParam = parsed.searchParams.get('v') || '';
    if (YOUTUBE_VIDEO_ID_RE.test(vParam)) {
      videoId = vParam;
    } else {
      const segs = parsed.pathname.split('/').filter(Boolean);
      if ((segs[0] === 'shorts' || segs[0] === 'live' || segs[0] === 'embed') && segs[1]) {
        if (YOUTUBE_VIDEO_ID_RE.test(segs[1])) videoId = segs[1];
      }
    }
  }

  if (!videoId && !listId) return null;

  const canonicalUrl =
    listId && !videoId
      ? `https://www.youtube.com/playlist?list=${listId}`
      : videoId && listId
        ? `https://www.youtube.com/watch?v=${videoId}&list=${listId}`
        : `https://www.youtube.com/watch?v=${videoId}`;

  return { url: canonicalUrl, videoId, listId };
}

class MediaController {
  private listeners = new Set<() => void>();
  private initialized = false;

  // YouTube internals
  private ytContainer: HTMLElement | null = null;
  private ytPlayer: YTPlayerInstance | null = null;
  private ytReady = false;
  private ytApiLoading = false;
  private ytPendingItem: SavedYoutubeItem | null = null;
  private ytIsPlaying = false;
  private ytTitle = '';
  private ytAuthor = '';
  private ytThumbnail = '';
  private ytPositionSec = 0;
  private ytDurationSec = 0;
  private ytError: string | null = null;
  private ytLoading = false;
  private ytPollTimer: number | null = null;

  // Spotify internals
  private spotifyConfigured = true;
  private spotifyConnected = false;
  private spotifyChecking = false;
  private spotifyConnecting = false;
  private spotifyError: string | null = null;
  private spotifyUser: SpotifyProfile | null = null;
  private spotifyPlaylists: SpotifyPlaylistSummary[] = [];
  private spotifyPlaylistsLoading = false;
  private spotifyDevices: SpotifyDeviceInfo[] = [];
  private spotifySelectedDeviceId = '';
  private spotifySdkDeviceId = '';
  private spotifySdkReady = false;
  private spotifySdkUnsupported = false;
  private spotifyPlayer: SpotifyPlayerInstance | null = null;
  private spotifySdkLoading = false;
  private spotifyTrack: SpotifyActiveTrack | null = null;
  private spotifyPollTimer: number | null = null;
  private playlistTracksCache = new Map<string, SpotifyPlaylistTrack[]>();
  private oauthPopupRef: Window | null = null;
  private oauthPollTimer: number | null = null;

  private activeSource: MediaSourceKind | 'none' = 'ambient';

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  private notify() {
    this.syncMediaSession();
    this.listeners.forEach((fn) => fn());
  }

  init() {
    if (this.initialized || typeof window === 'undefined') return;
    this.initialized = true;

    const prefs = loadAmbientPrefs();
    ambientAudio.setVolume(prefs.volume);
    this.activeSource = prefs.activeSource || 'ambient';

    ambientAudio.subscribe(() => {
      const amb = ambientAudio.getState();
      if (amb.isPlaying) {
        this.activeSource = 'ambient';
        this.pauseYoutubeInternal();
        this.pauseSpotifyInternal();
      }
      this.notify();
    });

    window.addEventListener(SYNC_EVENTS.AMBIENT_HYDRATED, () => {
      const fresh = loadAmbientPrefs();
      ambientAudio.setVolume(fresh.volume);
      if (this.ytPlayer && this.ytReady) {
        this.ytPlayer.setVolume(Math.round(fresh.volume * 100));
      }
      this.notify();
    });

    window.addEventListener('message', (event: MessageEvent) => {
      if (event.origin !== window.location.origin) return;
      if (!this.oauthPopupRef || event.source !== this.oauthPopupRef) return;
      if (event.data?.type === 'OAUTH_AUTH_SUCCESS') {
        this.stopOAuthPopupPoll();
        this.oauthPopupRef = null;
        this.spotifyConnecting = false;
        this.spotifyError = null;
        void this.refreshSpotifyStatus();
      } else if (event.data?.type === 'OAUTH_AUTH_ERROR') {
        this.stopOAuthPopupPoll();
        this.oauthPopupRef = null;
        this.spotifyConnecting = false;
        this.spotifyError = String(event.data.error || 'Spotify bağlantısı başarısız oldu.');
        this.notify();
      }
    });

    void this.refreshSpotifyStatus();
  }

  mountYoutubeContainer(el: HTMLElement | null) {
    this.ytContainer = el;
    if (el && this.ytPendingItem) {
      this.ensureYoutubePlayer();
    }
  }

  getSnapshot(): UnifiedMediaState {
    const prefs = loadAmbientPrefs();
    const amb = ambientAudio.getState();
    const activeYt =
      prefs.youtubeItems.find((i) => i.id === prefs.activeYoutubeId) || prefs.youtubeItems[0] || null;

    let effectiveSource = this.activeSource;
    if (amb.isPlaying) effectiveSource = 'ambient';
    else if (this.ytIsPlaying) effectiveSource = 'youtube';
    else if (this.spotifyTrack?.isPlaying) effectiveSource = 'spotify';

    let isPlaying = false;
    let title = '';
    let subtitle = '';
    let artwork = '';
    let positionSec = 0;
    let durationSec = 0;
    let canNextPrev = false;
    let canSeek = false;

    if (effectiveSource === 'youtube' && (activeYt || this.ytTitle)) {
      isPlaying = this.ytIsPlaying;
      title = this.ytTitle || activeYt?.title || 'YouTube';
      subtitle = this.ytAuthor || activeYt?.author || 'YouTube';
      artwork =
        this.ytThumbnail ||
        activeYt?.thumbnail ||
        (activeYt?.videoId ? `https://i.ytimg.com/vi/${activeYt.videoId}/hqdefault.jpg` : '');
      positionSec = this.ytPositionSec;
      durationSec = this.ytDurationSec;
      canNextPrev = Boolean(activeYt?.listId || prefs.youtubeItems.length > 1);
      canSeek = durationSec > 0;
    } else if (effectiveSource === 'spotify' && this.spotifyConnected) {
      if (this.spotifyTrack) {
        isPlaying = this.spotifyTrack.isPlaying;
        title = this.spotifyTrack.title || 'Spotify';
        subtitle = this.spotifyTrack.artist || this.spotifyTrack.deviceName || 'Spotify Premium';
        artwork = this.spotifyTrack.artwork;
        positionSec = Math.floor(this.spotifyTrack.positionMs / 1000);
        durationSec = Math.floor(this.spotifyTrack.durationMs / 1000);
        canNextPrev = true;
        canSeek = Boolean(this.spotifyPlayer && this.spotifySdkReady && durationSec > 0);
      } else {
        title = this.spotifyUser?.displayName || 'Spotify Premium';
        subtitle = 'Bir çalma listesi seç';
        artwork = this.spotifyUser?.image || '';
      }
    } else if (
      effectiveSource === 'ambient' &&
      (amb.isPlaying || amb.currentSound || prefs.sound || Object.keys(prefs.mixLevels || {}).length > 0)
    ) {
      const mixKeys = ALL_AMBIENT_SOUNDS.filter((id) => (amb.mixLevels[id] || 0) > 0.01);
      const soundId = amb.currentSound || prefs.sound;
      isPlaying = amb.isPlaying;
      if (amb.activeCount > 1 && mixKeys.length > 1) {
        title = mixKeys.slice(0, 2).map((id) => AMBIENT_LABELS[id]).join(' + ') + (mixKeys.length > 2 ? ` (+${mixKeys.length - 2})` : '');
      } else {
        title = soundId ? AMBIENT_LABELS[soundId] : 'Ambient Mix';
      }
      subtitle = 'AMBIENT SOUNDS';
    } else {
      effectiveSource = 'none';
    }

    const mixLevels = amb.isPlaying ? amb.mixLevels : prefs.mixLevels || {};
    const mixActiveCount = ALL_AMBIENT_SOUNDS.filter((id) => (mixLevels[id] || 0) > 0.01).length;

    return {
      activeSource: effectiveSource,
      isPlaying,
      title,
      subtitle,
      artwork,
      positionSec,
      durationSec,
      canNextPrev,
      canSeek,
      volume: prefs.volume,
      ambientSound: amb.currentSound || prefs.sound,
      ambientMixLevels: mixLevels,
      ambientMixActiveCount: amb.isPlaying ? amb.activeCount : mixActiveCount,
      youtubeItems: prefs.youtubeItems,
      activeYoutubeId: activeYt?.id || null,
      youtubeLoading: this.ytLoading,
      youtubeError: this.ytError,
      spotifyConfigured: this.spotifyConfigured,
      spotifyConnected: this.spotifyConnected,
      spotifyChecking: this.spotifyChecking,
      spotifyConnecting: this.spotifyConnecting,
      spotifyError: this.spotifyError,
      spotifyUser: this.spotifyUser,
      spotifyPlaylists: this.spotifyPlaylists,
      spotifyPlaylistsLoading: this.spotifyPlaylistsLoading,
      spotifyDevices: this.spotifyDevices,
      spotifySelectedDeviceId: this.spotifySelectedDeviceId || this.spotifySdkDeviceId,
      spotifySdkDeviceId: this.spotifySdkDeviceId,
      spotifySdkReady: this.spotifySdkReady,
      spotifySdkUnsupported: this.spotifySdkUnsupported,
      spotifyTrack: this.spotifyTrack,
    };
  }

  private updatePrefs(patch: Partial<AmbientPrefs>) {
    const cur = loadAmbientPrefs();
    saveAmbientPrefs({ ...cur, ...patch });
    this.notify();
  }

  // ---- Ambient Sound Actions ----
  playAmbient(sound: AmbientSoundId) {
    const prefs = loadAmbientPrefs();
    this.activeSource = 'ambient';
    this.pauseYoutubeInternal();
    this.pauseSpotifyInternal();
    ambientAudio.setVolume(prefs.volume);
    ambientAudio.play(sound);
    this.updatePrefs({ sound, activeSource: 'ambient' });
  }

  toggleAmbient(sound: AmbientSoundId) {
    const amb = ambientAudio.getState();
    if (amb.isPlaying && amb.currentSound === sound && amb.activeCount === 1) {
      ambientAudio.stop();
    } else {
      this.playAmbient(sound);
    }
  }

  setAmbientLayer(sound: AmbientSoundId, level: number) {
    const prefs = loadAmbientPrefs();
    if (level > 0.01) {
      this.activeSource = 'ambient';
      this.pauseYoutubeInternal();
      this.pauseSpotifyInternal();
    }
    ambientAudio.setVolume(prefs.volume);
    ambientAudio.setLayerLevel(sound, level);
    const liveLevels = ambientAudio.getMixLevels();
    const firstActive = ALL_AMBIENT_SOUNDS.find((id) => (liveLevels[id] || 0) > 0.01) || prefs.sound;
    this.updatePrefs({
      mixLevels: liveLevels,
      sound: firstActive,
      activeSource: 'ambient',
    });
  }

  applyAmbientMix(levels: MixLevels) {
    const prefs = loadAmbientPrefs();
    this.activeSource = 'ambient';
    this.pauseYoutubeInternal();
    this.pauseSpotifyInternal();
    ambientAudio.setVolume(prefs.volume);
    ambientAudio.applyMix(levels);
    const liveLevels = ambientAudio.getMixLevels();
    const firstActive = ALL_AMBIENT_SOUNDS.find((id) => (liveLevels[id] || 0) > 0.01) || prefs.sound;
    this.updatePrefs({
      mixLevels: liveLevels,
      sound: firstActive,
      activeSource: 'ambient',
    });
  }

  saveAmbientMixPreset(name: string): AmbientMixPreset | null {
    const trimmed = name.trim().slice(0, 40);
    if (!trimmed) return null;
    const prefs = loadAmbientPrefs();
    const live = ambientAudio.getMixLevels();
    const sourceLevels = Object.keys(live).length > 0 ? live : prefs.mixLevels || {};
    if (Object.keys(sourceLevels).length === 0) return null;
    const preset: AmbientMixPreset = {
      id: `mix_${Date.now().toString(36)}`,
      name: trimmed,
      levels: sourceLevels,
    };
    const nextPresets = [preset, ...(prefs.mixPresets || [])].slice(0, 10);
    this.updatePrefs({ mixPresets: nextPresets });
    return preset;
  }

  deleteAmbientMixPreset(id: string) {
    const prefs = loadAmbientPrefs();
    const nextPresets = (prefs.mixPresets || []).filter((p) => p.id !== id);
    this.updatePrefs({ mixPresets: nextPresets });
  }

  // ---- YouTube Actions ----
  async addYoutubeUrl(rawUrl: string): Promise<{ ok: boolean; error?: string }> {
    const parsed = parseYoutubeUrl(rawUrl);
    if (!parsed) {
      this.ytError = 'Geçersiz YouTube bağlantısı.';
      this.notify();
      return { ok: false, error: this.ytError };
    }

    this.ytLoading = true;
    this.ytError = null;
    this.notify();

    let title = parsed.listId ? 'YouTube Playlist' : 'YouTube Video';
    let author = 'YouTube';
    let thumbnail = parsed.videoId ? `https://i.ytimg.com/vi/${parsed.videoId}/hqdefault.jpg` : '';

    try {
      const resp = await fetch(`/api/youtube/oembed?url=${encodeURIComponent(parsed.url)}`);
      if (resp.ok) {
        const meta = (await resp.json()) as { title?: string; author?: string; thumbnail?: string };
        if (meta.title) title = meta.title;
        if (meta.author) author = meta.author;
        if (meta.thumbnail) thumbnail = meta.thumbnail;
      }
    } catch {
      // Fallback title/thumbnail works offline or if oEmbed fails
    }

    const id = parsed.listId ? `yt_list_${parsed.listId}` : `yt_vid_${parsed.videoId}`;
    const item: SavedYoutubeItem = {
      id,
      url: parsed.url,
      videoId: parsed.videoId,
      listId: parsed.listId,
      title,
      author,
      thumbnail,
    };

    const cur = loadAmbientPrefs();
    const filtered = cur.youtubeItems.filter((x) => x.id !== id);
    const nextItems = [item, ...filtered].slice(0, 25);

    this.ytLoading = false;
    this.updatePrefs({
      youtubeItems: nextItems,
      activeYoutubeId: id,
      activeSource: 'youtube',
    });

    this.playYoutubeItem(item);
    return { ok: true };
  }

  removeYoutubeItem(id: string) {
    const cur = loadAmbientPrefs();
    const nextItems = cur.youtubeItems.filter((x) => x.id !== id);
    const nextActive = cur.activeYoutubeId === id ? nextItems[0]?.id || null : cur.activeYoutubeId;
    if (cur.activeYoutubeId === id) {
      this.pauseYoutubeInternal();
      this.ytTitle = '';
      this.ytAuthor = '';
      this.ytThumbnail = '';
      this.ytPositionSec = 0;
      this.ytDurationSec = 0;
    }
    this.updatePrefs({ youtubeItems: nextItems, activeYoutubeId: nextActive });
  }

  playYoutubeItem(item: SavedYoutubeItem) {
    this.activeSource = 'youtube';
    this.ytError = null;
    this.ytTitle = item.title;
    this.ytAuthor = item.author;
    this.ytThumbnail = item.thumbnail;
    this.ytPositionSec = 0;
    this.ytDurationSec = 0;
    this.ytPendingItem = item;

    ambientAudio.stop();
    this.pauseSpotifyInternal();
    this.updatePrefs({ activeSource: 'youtube', activeYoutubeId: item.id });

    if (this.ytReady && this.ytPlayer) {
      this.loadYoutubeItemIntoPlayer(item);
    } else {
      this.ensureYoutubePlayer();
    }
  }

  private loadYoutubeItemIntoPlayer(item: SavedYoutubeItem) {
    if (!this.ytPlayer) return;
    const prefs = loadAmbientPrefs();
    this.ytPlayer.setVolume(Math.round(prefs.volume * 100));
    if (item.listId) {
      this.ytPlayer.loadPlaylist({ list: item.listId, listType: 'playlist', index: 0 });
    } else if (item.videoId) {
      this.ytPlayer.loadVideoById(item.videoId);
    }
    this.ytIsPlaying = true;
    this.startYoutubePoll();
    this.notify();
  }

  private ensureYoutubePlayer() {
    if (!this.ytContainer) return;
    if (this.ytPlayer) return;

    const createPlayer = () => {
      if (!this.ytContainer || !window.YT?.Player || this.ytPlayer) return;
      this.ytContainer.innerHTML = '';
      const hostDiv = document.createElement('div');
      this.ytContainer.appendChild(hostDiv);

      this.ytPlayer = new window.YT.Player(hostDiv, {
        width: '240',
        height: '135',
        playerVars: {
          autoplay: 1,
          playsinline: 1,
          rel: 0,
          modestbranding: 1,
          origin: window.location.origin,
        },
        events: {
          onReady: () => {
            this.ytReady = true;
            if (this.ytPendingItem) {
              this.loadYoutubeItemIntoPlayer(this.ytPendingItem);
            }
          },
          onStateChange: (ev) => {
            // 1 = playing, 2 = paused, 0 = ended, 3 = buffering
            if (ev.data === 1) {
              this.ytIsPlaying = true;
              this.activeSource = 'youtube';
              this.ytError = null;
              this.startYoutubePoll();
              this.readYoutubeMetadata();
            } else if (ev.data === 2 || ev.data === 0) {
              this.ytIsPlaying = false;
              this.stopYoutubePoll();
              this.readYoutubeMetadata();
            }
            this.notify();
          },
          onError: (ev) => {
            this.ytIsPlaying = false;
            this.stopYoutubePoll();
            if (ev.data === 101 || ev.data === 150) {
              this.ytError = 'Bu video gömülü oynatmaya izin vermiyor.';
            } else {
              this.ytError = 'YouTube videosu yüklenemedi.';
            }
            this.notify();
          },
        },
      });
    };

    if (window.YT?.Player) {
      createPlayer();
      return;
    }

    if (this.ytApiLoading) return;
    this.ytApiLoading = true;
    const prevReady = window.onYouTubeIframeAPIReady;
    window.onYouTubeIframeAPIReady = () => {
      this.ytApiLoading = false;
      prevReady?.();
      createPlayer();
    };
    const script = document.createElement('script');
    script.src = 'https://www.youtube.com/iframe_api';
    script.async = true;
    document.head.appendChild(script);
  }

  private readYoutubeMetadata() {
    if (!this.ytPlayer || !this.ytReady) return;
    try {
      const data = this.ytPlayer.getVideoData();
      if (data?.title) this.ytTitle = data.title;
      if (data?.author) this.ytAuthor = data.author;
      if (data?.video_id) {
        this.ytThumbnail = `https://i.ytimg.com/vi/${data.video_id}/hqdefault.jpg`;
      }
      const cur = this.ytPlayer.getCurrentTime();
      const dur = this.ytPlayer.getDuration();
      if (isFinite(cur)) this.ytPositionSec = Math.max(0, cur);
      if (isFinite(dur) && dur > 0) this.ytDurationSec = dur;
    } catch {
      // ignore transient YT API read issues
    }
  }

  private startYoutubePoll() {
    this.stopYoutubePoll();
    this.ytPollTimer = window.setInterval(() => {
      this.readYoutubeMetadata();
      this.notify();
    }, 600);
  }

  private stopYoutubePoll() {
    if (this.ytPollTimer !== null) {
      window.clearInterval(this.ytPollTimer);
      this.ytPollTimer = null;
    }
  }

  private pauseYoutubeInternal() {
    if (this.ytPlayer && this.ytReady && this.ytIsPlaying) {
      try {
        this.ytPlayer.pauseVideo();
      } catch {
        // ignore
      }
    }
    this.ytIsPlaying = false;
    this.stopYoutubePoll();
  }

  // ---- Spotify OAuth & Playback Actions ----
  private stopOAuthPopupPoll() {
    if (this.oauthPollTimer !== null) {
      window.clearInterval(this.oauthPollTimer);
      this.oauthPollTimer = null;
    }
  }

  async connectSpotify() {
    this.spotifyError = null;
    this.spotifyConnecting = true;
    this.notify();
    try {
      const resp = await fetch('/api/auth/url', { credentials: 'include' });
      const data = (await resp.json().catch(() => ({}))) as { url?: string; error?: string };
      if (!resp.ok || !data.url) {
        throw new Error(data.error || 'Spotify bağlantı adresi alınamadı.');
      }

      const popup = window.open(data.url, 'spotify_oauth_popup', 'width=560,height=720');
      if (!popup) {
        this.spotifyConnecting = false;
        this.spotifyError = 'Açılır pencere engellendi. Lütfen bu site için açılır pencerelere izin verin.';
        this.notify();
        return;
      }

      this.oauthPopupRef = popup;
      this.stopOAuthPopupPoll();
      this.oauthPollTimer = window.setInterval(async () => {
        if (!popup.closed) return;
        this.stopOAuthPopupPoll();
        this.oauthPopupRef = null;
        this.spotifyConnecting = false;
        await this.refreshSpotifyStatus();
      }, 500);
    } catch (err) {
      this.spotifyConnecting = false;
      this.spotifyError = err instanceof Error ? err.message : 'Spotify bağlantı hatası';
      this.notify();
    }
  }

  async disconnectSpotify() {
    try {
      await fetch('/api/auth/logout', { method: 'POST', credentials: 'include' });
    } catch {
      // ignore
    }
    this.stopSpotifyPoll();
    if (this.spotifyPlayer) {
      try {
        this.spotifyPlayer.disconnect();
      } catch {
        // ignore
      }
      this.spotifyPlayer = null;
    }
    this.spotifyConnected = false;
    this.spotifyUser = null;
    this.spotifyPlaylists = [];
    this.spotifyDevices = [];
    this.spotifySdkDeviceId = '';
    this.spotifySelectedDeviceId = '';
    this.spotifySdkReady = false;
    this.spotifyTrack = null;
    if (this.activeSource === 'spotify') {
      this.activeSource = 'ambient';
      this.updatePrefs({ activeSource: 'ambient' });
    } else {
      this.notify();
    }
  }

  async refreshSpotifyStatus() {
    this.spotifyChecking = true;
    this.notify();
    try {
      const resp = await fetch('/api/auth/status', { credentials: 'include' });
      if (!resp.ok) throw new Error('Status check failed');
      const data = (await resp.json()) as {
        configured?: boolean;
        connected?: boolean;
        user?: SpotifyProfile | null;
      };
      this.spotifyConfigured = data.configured !== false;
      this.spotifyConnected = Boolean(data.connected);
      this.spotifyUser = data.user || null;
      this.spotifyChecking = false;

      if (this.spotifyConnected) {
        await Promise.all([
          this.loadSpotifyPlaylists(),
          this.loadSpotifyDevices(),
          this.refreshSpotifyPlayback(),
        ]);
        if (this.spotifyUser?.product === 'premium') {
          this.initSpotifyWebPlaybackSdk();
        }
        this.startSpotifyPoll();
      } else {
        this.stopSpotifyPoll();
      }
      this.notify();
    } catch {
      this.spotifyChecking = false;
      this.notify();
    }
  }

  async loadSpotifyPlaylists() {
    if (!this.spotifyConnected) return;
    this.spotifyPlaylistsLoading = true;
    this.notify();
    try {
      const resp = await fetch('/api/spotify/playlists', { credentials: 'include' });
      if (resp.ok) {
        const data = (await resp.json()) as { playlists?: SpotifyPlaylistSummary[] };
        this.spotifyPlaylists = data.playlists || [];
      }
    } catch {
      // ignore
    } finally {
      this.spotifyPlaylistsLoading = false;
      this.notify();
    }
  }

  async loadSpotifyDevices() {
    if (!this.spotifyConnected) return;
    try {
      const resp = await fetch('/api/spotify/devices', { credentials: 'include' });
      if (resp.ok) {
        const data = (await resp.json()) as { devices?: SpotifyDeviceInfo[] };
        this.spotifyDevices = data.devices || [];
        const active = this.spotifyDevices.find((d) => d.is_active && d.id);
        if (!this.spotifySelectedDeviceId && active?.id) {
          this.spotifySelectedDeviceId = active.id;
        }
      }
    } catch {
      // ignore
    }
  }

  async refreshSpotifyPlayback() {
    if (!this.spotifyConnected) return;
    try {
      const resp = await fetch('/api/spotify/playback', { credentials: 'include' });
      if (!resp.ok) return;
      const data = (await resp.json()) as {
        active?: boolean;
        isPlaying?: boolean;
        progressMs?: number;
        durationMs?: number;
        title?: string;
        artist?: string;
        album?: string;
        artwork?: string;
        deviceId?: string;
        deviceName?: string;
      };
      if (data.active && data.title) {
        this.spotifyTrack = {
          title: data.title,
          artist: data.artist || '',
          album: data.album || '',
          artwork: data.artwork || '',
          isPlaying: Boolean(data.isPlaying),
          positionMs: Number(data.progressMs) || 0,
          durationMs: Number(data.durationMs) || 0,
          deviceName: data.deviceName || '',
        };
        if (data.isPlaying && this.activeSource !== 'youtube' && !ambientAudio.getState().isPlaying) {
          this.activeSource = 'spotify';
        }
      }
      this.notify();
    } catch {
      // ignore transient errors
    }
  }

  private startSpotifyPoll() {
    this.stopSpotifyPoll();
    this.spotifyPollTimer = window.setInterval(() => {
      if (this.spotifyConnected) {
        void this.refreshSpotifyPlayback();
      }
    }, 3500);
  }

  private stopSpotifyPoll() {
    if (this.spotifyPollTimer !== null) {
      window.clearInterval(this.spotifyPollTimer);
      this.spotifyPollTimer = null;
    }
  }

  private initSpotifyWebPlaybackSdk() {
    if (this.spotifyPlayer || this.spotifySdkLoading || this.spotifySdkUnsupported) return;

    const createPlayer = () => {
      if (!window.Spotify?.Player || this.spotifyPlayer) return;
      const prefs = loadAmbientPrefs();
      const player = new window.Spotify.Player({
        name: 'Odak Focus HUD',
        volume: prefs.volume,
        getOAuthToken: (cb) => {
          fetch('/api/spotify/sdk-token', { credentials: 'include' })
            .then((r) => (r.ok ? r.json() : null))
            .then((d: { token?: string } | null) => {
              if (d?.token) cb(d.token);
            })
            .catch(() => {});
        },
      });

      player.addListener('ready', (raw) => {
        const info = raw as { device_id?: string };
        if (info?.device_id) {
          this.spotifySdkDeviceId = info.device_id;
          this.spotifySdkReady = true;
          this.spotifySdkUnsupported = false;
          if (!this.spotifySelectedDeviceId) {
            this.spotifySelectedDeviceId = info.device_id;
          }
          void this.loadSpotifyDevices();
          this.notify();
        }
      });

      player.addListener('not_ready', () => {
        this.spotifySdkReady = false;
        this.notify();
      });

      player.addListener('initialization_error', () => {
        // Common on mobile browsers (Android Chrome) — fall back to Spotify Connect API cleanly
        this.spotifySdkUnsupported = true;
        this.spotifySdkReady = false;
        this.notify();
      });

      player.addListener('account_error', () => {
        this.spotifySdkUnsupported = true;
        this.spotifySdkReady = false;
        this.notify();
      });

      player.addListener('player_state_changed', (raw) => {
        const st = raw as SpotifyPlayerState | null;
        if (!st) return;
        const track = st.track_window?.current_track;
        if (track?.name) {
          this.spotifyTrack = {
            title: track.name,
            artist: (track.artists || []).map((a) => a.name).filter(Boolean).join(', '),
            album: track.album?.name || '',
            artwork: track.album?.images?.[0]?.url || '',
            isPlaying: !st.paused,
            positionMs: Number(st.position) || 0,
            durationMs: Number(st.duration) || 0,
            deviceName: 'Odak Focus HUD',
          };
          if (!st.paused) {
            this.activeSource = 'spotify';
            ambientAudio.stop();
            this.pauseYoutubeInternal();
          }
          this.notify();
        }
      });

      this.spotifyPlayer = player;
      void player.connect();
    };

    if (window.Spotify?.Player) {
      createPlayer();
      return;
    }

    this.spotifySdkLoading = true;
    const prevReady = window.onSpotifyWebPlaybackSDKReady;
    window.onSpotifyWebPlaybackSDKReady = () => {
      this.spotifySdkLoading = false;
      prevReady?.();
      createPlayer();
    };
    const script = document.createElement('script');
    script.src = 'https://sdk.scdn.co/spotify-player.js';
    script.async = true;
    document.head.appendChild(script);
  }

  selectSpotifyDevice(deviceId: string) {
    this.spotifySelectedDeviceId = deviceId;
    this.notify();
  }

  async loadSpotifyPlaylistTracks(playlistId: string, force = false): Promise<SpotifyPlaylistTrack[]> {
    if (!this.spotifyConnected || !playlistId) return [];
    if (!force && this.playlistTracksCache.has(playlistId)) {
      return this.playlistTracksCache.get(playlistId) || [];
    }
    try {
      const resp = await fetch(
        `/api/spotify/playlist-tracks?playlistId=${encodeURIComponent(playlistId)}`,
        { credentials: 'include' },
      );
      if (!resp.ok) return [];
      const data = (await resp.json()) as { tracks?: SpotifyPlaylistTrack[] };
      const tracks = Array.isArray(data.tracks) ? data.tracks : [];
      this.playlistTracksCache.set(playlistId, tracks);
      return tracks;
    } catch {
      return [];
    }
  }

  async playSpotifyPlaylist(contextUri: string, trackUri?: string) {
    this.spotifyError = null;
    this.activeSource = 'spotify';
    ambientAudio.stop();
    this.pauseYoutubeInternal();
    this.updatePrefs({ activeSource: 'spotify' });

    const targetDevice = this.spotifySelectedDeviceId || this.spotifySdkDeviceId || undefined;
    try {
      const resp = await fetch('/api/spotify/play', {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contextUri,
          ...(trackUri ? { trackUri } : {}),
          deviceId: targetDevice,
        }),
      });
      if (!resp.ok) {
        const errData = (await resp.json().catch(() => ({}))) as { error?: string };
        if (resp.status === 404) {
          await this.loadSpotifyDevices();
          this.spotifyError =
            'Aktif Spotify cihazı bulunamadı. Cihazınızda Spotify uygulamasını açıp bir kez dokunun.';
        } else {
          this.spotifyError = errData.error || 'Çalma başlatılamadı.';
        }
        this.notify();
        return;
      }
      window.setTimeout(() => void this.refreshSpotifyPlayback(), 450);
    } catch {
      this.spotifyError = 'Spotify çalma isteği gönderilemedi.';
      this.notify();
    }
  }

  async playSpotifyTrack(contextUri: string, trackUri: string) {
    await this.playSpotifyPlaylist(contextUri, trackUri);
  }

  private pauseSpotifyInternal() {
    if (this.spotifyPlayer && this.spotifySdkReady && this.spotifyTrack?.isPlaying) {
      this.spotifyPlayer.pause().catch(() => {});
    } else if (this.spotifyConnected && this.spotifyTrack?.isPlaying) {
      fetch('/api/spotify/pause', {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          deviceId: this.spotifySelectedDeviceId || this.spotifySdkDeviceId || undefined,
        }),
      }).catch(() => {});
    }
  }

  // ---- Unified Media Controls ----
  async togglePlayPause() {
    const snap = this.getSnapshot();
    if (snap.isPlaying) {
      await this.pause();
    } else {
      await this.play();
    }
  }

  async play() {
    const prefs = loadAmbientPrefs();
    const source = this.activeSource === 'none' ? prefs.activeSource : this.activeSource;

    if (source === 'youtube') {
      ambientAudio.stop();
      this.pauseSpotifyInternal();
      if (this.ytPlayer && this.ytReady) {
        this.ytPlayer.playVideo();
        this.ytIsPlaying = true;
        this.startYoutubePoll();
        this.notify();
      } else {
        const item =
          prefs.youtubeItems.find((i) => i.id === prefs.activeYoutubeId) || prefs.youtubeItems[0];
        if (item) this.playYoutubeItem(item);
      }
      return;
    }

    if (source === 'spotify' && this.spotifyConnected) {
      ambientAudio.stop();
      this.pauseYoutubeInternal();
      this.activeSource = 'spotify';
      const targetDevice = this.spotifySelectedDeviceId || this.spotifySdkDeviceId || undefined;
      if (
        this.spotifyPlayer &&
        this.spotifySdkReady &&
        targetDevice === this.spotifySdkDeviceId &&
        this.spotifyTrack
      ) {
        await this.spotifyPlayer.resume().catch(() => {});
      } else {
        await fetch('/api/spotify/play', {
          method: 'POST',
          credentials: 'include',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ deviceId: targetDevice }),
        }).catch(() => {});
      }
      window.setTimeout(() => void this.refreshSpotifyPlayback(), 350);
      return;
    }

    // Default: ambient sound (restore multi-layer mix if saved, else single sound)
    const mixEntries = Object.keys(prefs.mixLevels || {}).filter(
      (k) => ((prefs.mixLevels || {})[k as AmbientSoundId] || 0) > 0.01,
    );
    if (mixEntries.length > 1 && prefs.mixLevels) {
      this.applyAmbientMix(prefs.mixLevels);
    } else {
      this.playAmbient(prefs.sound || 'rain');
    }
  }

  async pause() {
    const snap = this.getSnapshot();
    if (snap.activeSource === 'ambient') {
      ambientAudio.stop();
      return;
    }
    if (snap.activeSource === 'youtube') {
      this.pauseYoutubeInternal();
      this.notify();
      return;
    }
    if (snap.activeSource === 'spotify') {
      this.pauseSpotifyInternal();
      if (this.spotifyTrack) {
        this.spotifyTrack = { ...this.spotifyTrack, isPlaying: false };
      }
      this.notify();
    }
  }

  async next() {
    const snap = this.getSnapshot();
    if (snap.activeSource === 'youtube') {
      const prefs = loadAmbientPrefs();
      const cur = prefs.youtubeItems.find((i) => i.id === prefs.activeYoutubeId);
      if (cur?.listId && this.ytPlayer && this.ytReady) {
        this.ytPlayer.nextVideo();
        window.setTimeout(() => {
          this.readYoutubeMetadata();
          this.notify();
        }, 500);
      } else if (prefs.youtubeItems.length > 1) {
        const idx = prefs.youtubeItems.findIndex((i) => i.id === prefs.activeYoutubeId);
        const nextItem = prefs.youtubeItems[(idx + 1) % prefs.youtubeItems.length];
        if (nextItem) this.playYoutubeItem(nextItem);
      }
      return;
    }
    if (snap.activeSource === 'spotify' && this.spotifyConnected) {
      const targetDevice = this.spotifySelectedDeviceId || this.spotifySdkDeviceId || undefined;
      if (this.spotifyPlayer && this.spotifySdkReady && targetDevice === this.spotifySdkDeviceId) {
        await this.spotifyPlayer.nextTrack().catch(() => {});
      } else {
        await fetch('/api/spotify/next', {
          method: 'POST',
          credentials: 'include',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ deviceId: targetDevice }),
        }).catch(() => {});
      }
      window.setTimeout(() => void this.refreshSpotifyPlayback(), 400);
    }
  }

  async prev() {
    const snap = this.getSnapshot();
    if (snap.activeSource === 'youtube') {
      const prefs = loadAmbientPrefs();
      const cur = prefs.youtubeItems.find((i) => i.id === prefs.activeYoutubeId);
      if (cur?.listId && this.ytPlayer && this.ytReady) {
        this.ytPlayer.previousVideo();
        window.setTimeout(() => {
          this.readYoutubeMetadata();
          this.notify();
        }, 500);
      } else if (prefs.youtubeItems.length > 1) {
        const idx = prefs.youtubeItems.findIndex((i) => i.id === prefs.activeYoutubeId);
        const prevIdx = (idx - 1 + prefs.youtubeItems.length) % prefs.youtubeItems.length;
        const prevItem = prefs.youtubeItems[prevIdx];
        if (prevItem) this.playYoutubeItem(prevItem);
      }
      return;
    }
    if (snap.activeSource === 'spotify' && this.spotifyConnected) {
      const targetDevice = this.spotifySelectedDeviceId || this.spotifySdkDeviceId || undefined;
      if (this.spotifyPlayer && this.spotifySdkReady && targetDevice === this.spotifySdkDeviceId) {
        await this.spotifyPlayer.previousTrack().catch(() => {});
      } else {
        await fetch('/api/spotify/previous', {
          method: 'POST',
          credentials: 'include',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ deviceId: targetDevice }),
        }).catch(() => {});
      }
      window.setTimeout(() => void this.refreshSpotifyPlayback(), 400);
    }
  }

  seekTo(seconds: number) {
    const snap = this.getSnapshot();
    const clamped = Math.max(0, Math.min(snap.durationSec || 0, seconds));
    if (snap.activeSource === 'youtube' && this.ytPlayer && this.ytReady) {
      this.ytPlayer.seekTo(clamped, true);
      this.ytPositionSec = clamped;
      this.notify();
    } else if (snap.activeSource === 'spotify' && this.spotifyPlayer && this.spotifySdkReady) {
      this.spotifyPlayer.seek(Math.round(clamped * 1000)).catch(() => {});
    }
  }

  setVolume(vol: number) {
    const clamped = Math.max(0, Math.min(1, vol));
    ambientAudio.setVolume(clamped);
    if (this.ytPlayer && this.ytReady) {
      this.ytPlayer.setVolume(Math.round(clamped * 100));
    }
    if (this.spotifyPlayer && this.spotifySdkReady) {
      this.spotifyPlayer.setVolume(clamped).catch(() => {});
    }
    this.updatePrefs({ volume: clamped });
  }

  setSyncWithFocus(checked: boolean) {
    this.updatePrefs({ syncWithFocus: checked });
  }

  syncWithFocusPhase(phase: 'idle' | 'work' | 'break') {
    const prefs = loadAmbientPrefs();
    if (!prefs.syncWithFocus) return;
    if (phase === 'work') {
      void this.play();
    } else {
      void this.pause();
    }
  }

  private syncMediaSession() {
    if (typeof navigator === 'undefined' || !('mediaSession' in navigator)) return;
    try {
      const amb = ambientAudio.getState();
      const isYoutube = this.activeSource === 'youtube' || this.ytIsPlaying;
      const isSpotify = this.activeSource === 'spotify' || Boolean(this.spotifyTrack?.isPlaying);
      const isPlaying = amb.isPlaying || this.ytIsPlaying || Boolean(this.spotifyTrack?.isPlaying);

      let title = '';
      let artist = 'Odak';
      let artworkUrl = '';
      if (isYoutube && this.ytTitle) {
        title = this.ytTitle;
        artist = this.ytAuthor || 'YouTube';
        artworkUrl = this.ytThumbnail;
      } else if (isSpotify && this.spotifyTrack) {
        title = this.spotifyTrack.title;
        artist = this.spotifyTrack.artist || 'Spotify';
        artworkUrl = this.spotifyTrack.artwork;
      } else if (amb.currentSound) {
        title = AMBIENT_LABELS[amb.currentSound];
        artist = 'Odak Ortam Sesleri';
      }

      if (title && 'MediaMetadata' in window) {
        navigator.mediaSession.metadata = new window.MediaMetadata({
          title,
          artist,
          album: 'Odak Focus HUD',
          artwork: artworkUrl ? [{ src: artworkUrl, sizes: '480x360', type: 'image/jpeg' }] : [],
        });
      }
      navigator.mediaSession.playbackState = isPlaying ? 'playing' : 'paused';
      navigator.mediaSession.setActionHandler('play', () => {
        void this.play();
      });
      navigator.mediaSession.setActionHandler('pause', () => {
        void this.pause();
      });
      navigator.mediaSession.setActionHandler('nexttrack', () => {
        void this.next();
      });
      navigator.mediaSession.setActionHandler('previoustrack', () => {
        void this.prev();
      });
    } catch {
      // ignore unsupported MediaSession handlers
    }
  }
}

export const mediaController = new MediaController();
