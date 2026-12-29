// Pure Web Audio API ambient focus sound generator (single + multi-layer mixer) + chimes + media preferences.
// Ambient sounds work completely offline with zero external assets.
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';
import { ChimeStyle } from './types';

export type AmbientSoundId = 'rain' | 'brown' | 'white' | 'ocean' | 'fire';
export type MediaSourceKind = 'ambient' | 'youtube' | 'spotify';
export type MixLevels = Partial<Record<AmbientSoundId, number>>;

export interface AmbientMixPreset {
  id: string;
  name: string;
  levels: MixLevels;
}

export interface SavedYoutubeItem {
  id: string;
  url: string;
  videoId?: string;
  listId?: string;
  title: string;
  author: string;
  thumbnail: string;
}

export interface AmbientPrefs {
  sound: AmbientSoundId | null;
  volume: number; // 0..1
  syncWithFocus: boolean;
  activeSource: MediaSourceKind;
  youtubeItems: SavedYoutubeItem[];
  activeYoutubeId: string | null;
  mixLevels?: MixLevels;
  mixPresets?: AmbientMixPreset[];
}

export const ALL_AMBIENT_SOUNDS: AmbientSoundId[] = ['rain', 'ocean', 'brown', 'white', 'fire'];

export const BUILTIN_MIX_PRESETS: AmbientMixPreset[] = [
  { id: 'builtin_library', name: 'Kütüphane Yağmuru', levels: { rain: 0.7, brown: 0.35 } },
  { id: 'builtin_fireside', name: 'Gece Şöminesi', levels: { fire: 0.8, rain: 0.4 } },
  { id: 'builtin_deep', name: 'Derin Odak', levels: { brown: 0.75, ocean: 0.3 } },
];

const PREFS_KEY = 'odak_ambient_prefs_v1';

export const DEFAULT_AMBIENT_PREFS: AmbientPrefs = {
  sound: null,
  volume: 0.4,
  syncWithFocus: false,
  activeSource: 'ambient',
  youtubeItems: [],
  activeYoutubeId: null,
  mixLevels: {},
  mixPresets: [],
};

export function sanitizeMixLevels(raw: unknown): MixLevels {
  if (!raw || typeof raw !== 'object') return {};
  const out: MixLevels = {};
  const rec = raw as Record<string, unknown>;
  for (const id of ALL_AMBIENT_SOUNDS) {
    const val = Number(rec[id]);
    if (isFinite(val) && val > 0.01) {
      out[id] = Math.round(Math.max(0, Math.min(1, val)) * 100) / 100;
    }
  }
  return out;
}

export function sanitizeMixPresets(raw: unknown): AmbientMixPreset[] {
  if (!Array.isArray(raw)) return [];
  const out: AmbientMixPreset[] = [];
  const seen = new Set<string>();
  for (const item of raw) {
    if (!item || typeof item !== 'object') continue;
    const rec = item as Record<string, unknown>;
    const id = typeof rec.id === 'string' && rec.id.trim() ? rec.id.trim().slice(0, 60) : '';
    const name = typeof rec.name === 'string' && rec.name.trim() ? rec.name.trim().slice(0, 40) : '';
    if (!id || !name || seen.has(id)) continue;
    seen.add(id);
    const levels = sanitizeMixLevels(rec.levels);
    if (Object.keys(levels).length === 0) continue;
    out.push({ id, name, levels });
    if (out.length >= 10) break;
  }
  return out;
}

export function sanitizeYoutubeItems(raw: unknown): SavedYoutubeItem[] {
  if (!Array.isArray(raw)) return [];
  const out: SavedYoutubeItem[] = [];
  const seen = new Set<string>();
  for (const item of raw) {
    if (!item || typeof item !== 'object') continue;
    const rec = item as Record<string, unknown>;
    const rawUrl = typeof rec.url === 'string' ? rec.url.trim().slice(0, 400) : '';
    if (!rawUrl) continue;
    let parsedUrl: URL;
    try {
      parsedUrl = new URL(rawUrl);
    } catch {
      continue;
    }
    if (parsedUrl.protocol !== 'https:') continue;
    const id = typeof rec.id === 'string' && rec.id.trim() ? rec.id.trim().slice(0, 80) : '';
    if (!id || seen.has(id)) continue;
    seen.add(id);
    const thumb = typeof rec.thumbnail === 'string' ? rec.thumbnail.trim().slice(0, 300) : '';
    const safeThumb = thumb.startsWith('https://') ? thumb : '';
    out.push({
      id,
      url: rawUrl,
      videoId: typeof rec.videoId === 'string' ? rec.videoId.slice(0, 20) : undefined,
      listId: typeof rec.listId === 'string' ? rec.listId.slice(0, 80) : undefined,
      title: typeof rec.title === 'string' && rec.title.trim() ? rec.title.trim().slice(0, 140) : 'YouTube',
      author: typeof rec.author === 'string' ? rec.author.trim().slice(0, 80) : 'YouTube',
      thumbnail: safeThumb,
    });
    if (out.length >= 25) break;
  }
  return out;
}

export function loadAmbientPrefs(): AmbientPrefs {
  try {
    const raw = localStorage.getItem(PREFS_KEY);
    if (!raw) return { ...DEFAULT_AMBIENT_PREFS, youtubeItems: [], mixLevels: {}, mixPresets: [] };
    const parsed = JSON.parse(raw);
    const validSources: MediaSourceKind[] = ['ambient', 'youtube', 'spotify'];
    const sound = ALL_AMBIENT_SOUNDS.includes(parsed?.sound) ? (parsed.sound as AmbientSoundId) : null;
    const activeSource = validSources.includes(parsed?.activeSource)
      ? (parsed.activeSource as MediaSourceKind)
      : 'ambient';
    const volume =
      typeof parsed?.volume === 'number' && isFinite(parsed.volume)
        ? Math.max(0, Math.min(1, parsed.volume))
        : DEFAULT_AMBIENT_PREFS.volume;
    const youtubeItems = sanitizeYoutubeItems(parsed?.youtubeItems);
    const activeYoutubeId =
      typeof parsed?.activeYoutubeId === 'string' && parsed.activeYoutubeId.trim()
        ? parsed.activeYoutubeId.trim().slice(0, 80)
        : null;
    const mixLevels = sanitizeMixLevels(parsed?.mixLevels);
    const mixPresets = sanitizeMixPresets(parsed?.mixPresets);
    return {
      sound,
      volume,
      syncWithFocus: parsed?.syncWithFocus === true,
      activeSource,
      youtubeItems,
      activeYoutubeId,
      mixLevels,
      mixPresets,
    };
  } catch {
    return { ...DEFAULT_AMBIENT_PREFS, youtubeItems: [], mixLevels: {}, mixPresets: [] };
  }
}

export function saveAmbientPrefs(prefs: AmbientPrefs): void {
  try {
    const clean: AmbientPrefs = {
      sound: prefs.sound,
      volume: Math.max(0, Math.min(1, Number(prefs.volume) || 0.4)),
      syncWithFocus: Boolean(prefs.syncWithFocus),
      activeSource: prefs.activeSource || 'ambient',
      youtubeItems: sanitizeYoutubeItems(prefs.youtubeItems),
      activeYoutubeId: prefs.activeYoutubeId || null,
      mixLevels: sanitizeMixLevels(prefs.mixLevels),
      mixPresets: sanitizeMixPresets(prefs.mixPresets),
    };
    const next = JSON.stringify(clean);
    if (localStorage.getItem(PREFS_KEY) === next) return;
    localStorage.setItem(PREFS_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.AMBIENT_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

interface ChannelEntry {
  gain: GainNode;
  nodes: AudioNode[];
  level: number;
}

class AmbientAudioEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private channels = new Map<AmbientSoundId, ChannelEntry>();
  private currentSound: AmbientSoundId | null = null;
  private volume = 0.4;
  private isPlaying = false;
  private listeners = new Set<() => void>();

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  private notify() {
    this.listeners.forEach((fn) => fn());
  }

  private ensureContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    try {
      if (!this.ctx) {
        const AudioCtx =
          window.AudioContext ||
          (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
        if (!AudioCtx) return null;
        this.ctx = new AudioCtx();
        this.masterGain = this.ctx.createGain();
        this.masterGain.gain.value = this.volume * 0.65;
        this.masterGain.connect(this.ctx.destination);
      }
      if (this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
      return this.ctx;
    } catch {
      return null;
    }
  }

  private stopChannel(sound: AmbientSoundId) {
    const ch = this.channels.get(sound);
    if (!ch) return;
    for (const node of ch.nodes) {
      try {
        if ('stop' in node && typeof (node as AudioScheduledSourceNode).stop === 'function') {
          (node as AudioScheduledSourceNode).stop();
        }
      } catch {
        // already stopped
      }
      try {
        node.disconnect();
      } catch {
        // ignore
      }
    }
    try {
      ch.gain.disconnect();
    } catch {
      // ignore
    }
    this.channels.delete(sound);
  }

  private stopAllChannels() {
    for (const key of Array.from(this.channels.keys())) {
      this.stopChannel(key);
    }
  }

  private createNoiseBuffer(ctx: AudioContext, type: 'white' | 'pink' | 'brown', seconds = 4): AudioBuffer {
    const sampleRate = ctx.sampleRate;
    const length = sampleRate * seconds;
    const buffer = ctx.createBuffer(1, length, sampleRate);
    const data = buffer.getChannelData(0);

    if (type === 'white') {
      for (let i = 0; i < length; i++) {
        data[i] = Math.random() * 2 - 1;
      }
    } else if (type === 'brown') {
      let lastOut = 0;
      for (let i = 0; i < length; i++) {
        const white = Math.random() * 2 - 1;
        data[i] = (lastOut + 0.02 * white) / 1.02;
        lastOut = data[i];
        data[i] *= 3.5;
      }
    } else {
      let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
      for (let i = 0; i < length; i++) {
        const white = Math.random() * 2 - 1;
        b0 = 0.99886 * b0 + white * 0.0555179;
        b1 = 0.99332 * b1 + white * 0.0750759;
        b2 = 0.96900 * b2 + white * 0.1538520;
        b3 = 0.86650 * b3 + white * 0.3104856;
        b4 = 0.55000 * b4 + white * 0.5329522;
        b5 = -0.7616 * b5 - white * 0.0168980;
        data[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11;
        b6 = white * 0.115926;
      }
    }
    return buffer;
  }

  private createCrackleBuffer(ctx: AudioContext, seconds = 5): AudioBuffer {
    const sampleRate = ctx.sampleRate;
    const length = sampleRate * seconds;
    const buffer = ctx.createBuffer(1, length, sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < length; i++) {
      const r = Math.random();
      if (r > 0.9992) {
        data[i] = (Math.random() * 2 - 1) * 0.95;
      } else if (r > 0.9985) {
        data[i] = (Math.random() * 2 - 1) * 0.35;
      } else {
        data[i] = 0;
      }
    }
    return buffer;
  }

  private startChannel(sound: AmbientSoundId, level: number) {
    const ctx = this.ensureContext();
    if (!ctx || !this.masterGain) return;

    const clamped = Math.max(0, Math.min(1, level));
    if (clamped <= 0.01) {
      this.stopChannel(sound);
      return;
    }

    const existing = this.channels.get(sound);
    if (existing) {
      existing.level = clamped;
      existing.gain.gain.setTargetAtTime(clamped, ctx.currentTime, 0.04);
      return;
    }

    const chGain = ctx.createGain();
    chGain.gain.setValueAtTime(clamped, ctx.currentTime);
    chGain.connect(this.masterGain);

    const nodes: AudioNode[] = [];

    if (sound === 'white') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'white', 4);
      src.loop = true;
      const filter = ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 3600;
      const g = ctx.createGain();
      g.gain.value = 0.28;
      src.connect(filter).connect(g).connect(chGain);
      src.start();
      nodes.push(src, filter, g);
    } else if (sound === 'brown') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'brown', 5);
      src.loop = true;
      const filter = ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 480;
      const g = ctx.createGain();
      g.gain.value = 0.9;
      src.connect(filter).connect(g).connect(chGain);
      src.start();
      nodes.push(src, filter, g);
    } else if (sound === 'rain') {
      const base = ctx.createBufferSource();
      base.buffer = this.createNoiseBuffer(ctx, 'pink', 5);
      base.loop = true;
      const lp = ctx.createBiquadFilter();
      lp.type = 'lowpass';
      lp.frequency.value = 1800;
      const bg = ctx.createGain();
      bg.gain.value = 0.72;
      base.connect(lp).connect(bg).connect(chGain);

      const drizzle = ctx.createBufferSource();
      drizzle.buffer = this.createNoiseBuffer(ctx, 'white', 4);
      drizzle.loop = true;
      const bp = ctx.createBiquadFilter();
      bp.type = 'bandpass';
      bp.frequency.value = 3800;
      bp.Q.value = 0.8;
      const dg = ctx.createGain();
      dg.gain.value = 0.14;
      drizzle.connect(bp).connect(dg).connect(chGain);

      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.12;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 0.08;
      lfo.connect(lfoGain).connect(bg.gain);

      base.start();
      drizzle.start();
      lfo.start();
      nodes.push(base, lp, bg, drizzle, bp, dg, lfo, lfoGain);
    } else if (sound === 'ocean') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'brown', 6);
      src.loop = true;
      const filter = ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 600;
      const waveGain = ctx.createGain();
      waveGain.gain.value = 0.55;

      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      lfo.frequency.value = 0.13;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 0.36;
      const lfoFilterGain = ctx.createGain();
      lfoFilterGain.gain.value = 420;

      lfo.connect(lfoGain).connect(waveGain.gain);
      lfo.connect(lfoFilterGain).connect(filter.frequency);
      src.connect(filter).connect(waveGain).connect(chGain);

      src.start();
      lfo.start();
      nodes.push(src, filter, waveGain, lfo, lfoGain, lfoFilterGain);
    } else if (sound === 'fire') {
      const rumble = ctx.createBufferSource();
      rumble.buffer = this.createNoiseBuffer(ctx, 'brown', 5);
      rumble.loop = true;
      const lp = ctx.createBiquadFilter();
      lp.type = 'lowpass';
      lp.frequency.value = 260;
      const rg = ctx.createGain();
      rg.gain.value = 0.85;
      rumble.connect(lp).connect(rg).connect(chGain);

      const crackle = ctx.createBufferSource();
      crackle.buffer = this.createCrackleBuffer(ctx, 6);
      crackle.loop = true;
      const hp = ctx.createBiquadFilter();
      hp.type = 'bandpass';
      hp.frequency.value = 2400;
      hp.Q.value = 0.7;
      const cg = ctx.createGain();
      cg.gain.value = 0.55;
      crackle.connect(hp).connect(cg).connect(chGain);

      rumble.start();
      crackle.start();
      nodes.push(rumble, lp, rg, crackle, hp, cg);
    }

    this.channels.set(sound, { gain: chGain, nodes, level: clamped });
  }

  getMixLevels(): MixLevels {
    const out: MixLevels = {};
    this.channels.forEach((ch, sound) => {
      if (ch.level > 0.01) out[sound] = Math.round(ch.level * 100) / 100;
    });
    return out;
  }

  getState() {
    return {
      currentSound: this.currentSound,
      isPlaying: this.isPlaying,
      volume: this.volume,
      mixLevels: this.getMixLevels(),
      activeCount: this.channels.size,
    };
  }

  setVolume(vol: number) {
    this.volume = Math.max(0, Math.min(1, vol));
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(this.volume * 0.65, this.ctx.currentTime, 0.04);
    }
    this.notify();
  }

  play(sound: AmbientSoundId) {
    const ctx = this.ensureContext();
    if (!ctx || !this.masterGain) return;

    this.stopAllChannels();
    this.masterGain.gain.setTargetAtTime(this.volume * 0.65, ctx.currentTime, 0.08);
    this.startChannel(sound, 1);
    this.currentSound = sound;
    this.isPlaying = this.channels.size > 0;
    this.notify();
  }

  setLayerLevel(sound: AmbientSoundId, level: number) {
    const ctx = this.ensureContext();
    if (!ctx || !this.masterGain) return;
    this.masterGain.gain.setTargetAtTime(this.volume * 0.65, ctx.currentTime, 0.06);
    if (level <= 0.01) {
      this.stopChannel(sound);
    } else {
      this.startChannel(sound, level);
    }
    const keys = Array.from(this.channels.keys());
    this.currentSound = keys[0] || null;
    this.isPlaying = keys.length > 0;
    this.notify();
  }

  applyMix(levels: MixLevels) {
    const ctx = this.ensureContext();
    if (!ctx || !this.masterGain) return;
    this.stopAllChannels();
    this.masterGain.gain.setTargetAtTime(this.volume * 0.65, ctx.currentTime, 0.08);
    for (const id of ALL_AMBIENT_SOUNDS) {
      const lvl = Number(levels[id]) || 0;
      if (lvl > 0.01) {
        this.startChannel(id, lvl);
      }
    }
    const keys = Array.from(this.channels.keys());
    this.currentSound = keys[0] || null;
    this.isPlaying = keys.length > 0;
    this.notify();
  }

  stop() {
    this.stopAllChannels();
    this.isPlaying = false;
    this.notify();
  }

  toggle(sound: AmbientSoundId) {
    if (this.isPlaying && this.currentSound === sound && this.channels.size === 1) {
      this.stop();
    } else {
      this.play(sound);
    }
  }

  playChime(kind: 'work_done' | 'break_done' = 'work_done', style: ChimeStyle = 'gentle') {
    const ctx = this.ensureContext();
    if (!ctx) return;

    const now = ctx.currentTime;

    if (style === 'bell') {
      const notes = kind === 'work_done' ? [587.33, 880] : [440, 659.25];
      notes.forEach((freq, i) => {
        const start = now + i * 0.28;
        const osc = ctx.createOscillator();
        const overtone = ctx.createOscillator();
        const gain = ctx.createGain();
        const otGain = ctx.createGain();
        osc.type = 'triangle';
        overtone.type = 'sine';
        osc.frequency.setValueAtTime(freq, start);
        overtone.frequency.setValueAtTime(freq * 2, start);
        gain.gain.setValueAtTime(0.0001, start);
        gain.gain.exponentialRampToValueAtTime(0.2, start + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.0001, start + 1.5);
        otGain.gain.value = 0.25;
        osc.connect(gain);
        overtone.connect(otGain).connect(gain);
        gain.connect(ctx.destination);
        osc.start(start);
        overtone.start(start);
        osc.stop(start + 1.55);
        overtone.stop(start + 1.55);
      });
      return;
    }

    if (style === 'chime') {
      const notes = kind === 'work_done' ? [659.25, 783.99, 987.77, 1318.5] : [523.25, 659.25, 783.99];
      notes.forEach((freq, i) => {
        const start = now + i * 0.14;
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, start);
        gain.gain.setValueAtTime(0.0001, start);
        gain.gain.exponentialRampToValueAtTime(0.14, start + 0.015);
        gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.95);
        osc.connect(gain).connect(ctx.destination);
        osc.start(start);
        osc.stop(start + 1.0);
      });
      return;
    }

    // Default 'gentle'
    const notes = kind === 'work_done' ? [523.25, 659.25, 783.99] : [440, 587.33];
    notes.forEach((freq, i) => {
      const start = now + i * 0.22;
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, start);
      gain.gain.setValueAtTime(0.0001, start);
      gain.gain.exponentialRampToValueAtTime(0.16, start + 0.03);
      gain.gain.exponentialRampToValueAtTime(0.0001, start + 1.15);
      osc.connect(gain).connect(ctx.destination);
      osc.start(start);
      osc.stop(start + 1.2);
    });
  }
}

export const ambientAudio = new AmbientAudioEngine();

