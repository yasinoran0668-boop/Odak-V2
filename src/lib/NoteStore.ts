import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export interface NotyNote {
  id: string;
  title: string;
  body: string;
  color: number;
  pinned: boolean;
  archived: boolean;
  archivedAt: string | null;
  ruled: boolean;
}

const NOTY_STORAGE_KEY = 'odak_noty_notes_v1';
const NOTY_RETENTION_KEY = 'odak_noty_retention_v1';

export type ArchiveRetention = 'never' | '30m' | '1d' | '7d' | '30d';

export function welcomeNote(id: string, title: string, body: string): NotyNote {
  return {
    id,
    title,
    body,
    color: 0,
    pinned: false,
    archived: false,
    archivedAt: null,
    ruled: false,
  };
}

export function createNote(notes: NotyNote[], id: string, paletteLength: number, untitledTitle: string): NotyNote {
  return {
    id,
    title: untitledTitle,
    body: '',
    color: notes.length % Math.max(1, paletteLength),
    pinned: false,
    archived: false,
    archivedAt: null,
    ruled: false,
  };
}

export function findNote(notes: NotyNote[], id: string): NotyNote | null {
  return notes.find((n) => n.id === id) || null;
}

export function withOrder(notes: NotyNote[], orderedIds: string[]): NotyNote[] {
  const byId = new Map<string, NotyNote>();
  notes.forEach((n) => byId.set(n.id, n));
  const seen = new Set<string>();
  const reordered: NotyNote[] = [];
  orderedIds.forEach((id) => {
    const n = byId.get(id);
    if (n && !seen.has(id) && !n.archived) {
      reordered.push(n);
      seen.add(id);
    }
  });
  notes.forEach((n) => {
    if (!seen.has(n.id)) reordered.push(n);
  });
  return reordered;
}

export function withBody(notes: NotyNote[], id: string, body: string): NotyNote[] {
  return notes.map((n) => (n.id === id ? { ...n, body } : n));
}

export function withTitle(notes: NotyNote[], id: string, title: string, fallbackTitle: string): NotyNote[] {
  const trimmed = title.trim();
  const nextTitle = trimmed.length > 0 ? trimmed.slice(0, 72) : fallbackTitle;
  return notes.map((n) => (n.id === id ? { ...n, title: nextTitle } : n));
}

export function withColor(notes: NotyNote[], id: string, color: number): NotyNote[] {
  return notes.map((n) => (n.id === id ? { ...n, color } : n));
}

export function withRuled(notes: NotyNote[], id: string, ruled: boolean): NotyNote[] {
  return notes.map((n) => (n.id === id ? { ...n, ruled } : n));
}

export function withPinned(notes: NotyNote[], id: string): NotyNote[] {
  return notes.map((n) => (n.id === id ? { ...n, pinned: !n.pinned } : n));
}

export function withArchived(notes: NotyNote[], id: string, archivedAt: string): NotyNote[] {
  const validIso = Number.isFinite(Date.parse(archivedAt)) ? archivedAt : null;
  return notes.map((n) => (n.id === id ? { ...n, archived: true, archivedAt: validIso } : n));
}

export function withRestored(notes: NotyNote[], id: string): NotyNote[] {
  return notes.map((n) => (n.id === id ? { ...n, archived: false, archivedAt: null } : n));
}

export function withToggledMarkdownChecklist(notes: NotyNote[], id: string, taskIndex: number): NotyNote[] {
  return notes.map((n) => {
    if (n.id !== id) return n;
    let seen = -1;
    const body = (n.body || '')
      .replace(/\r\n/g, '\n')
      .split('\n')
      .map((line) => {
        const match = line.match(/^(\s*[-*+]\s+\[)([ xX])(\]\s*.*)$/);
        if (!match) return line;
        seen += 1;
        if (seen !== taskIndex) return line;
        return `${match[1]}${match[2].toLowerCase() === 'x' ? ' ' : 'x'}${match[3]}`;
      })
      .join('\n');
    return { ...n, body };
  });
}

export function withoutExpiredArchived(notes: NotyNote[], nowMs: number, retentionMs: number): NotyNote[] {
  if (!Number.isFinite(nowMs) || !Number.isFinite(retentionMs) || retentionMs <= 0) return notes;
  return notes.filter((n) => {
    if (!n.archived || !n.archivedAt) return true;
    const ts = Date.parse(n.archivedAt);
    return !Number.isFinite(ts) || ts + retentionMs > nowMs;
  });
}

export function withoutArchived(notes: NotyNote[]): NotyNote[] {
  return notes.filter((n) => !n.archived);
}

export function withoutNote(notes: NotyNote[], id: string): NotyNote[] {
  return notes.filter((n) => n.id !== id);
}

export function retentionMsFor(code: ArchiveRetention): number {
  if (code === '30m') return 30 * 60 * 1000;
  if (code === '1d') return 24 * 60 * 60 * 1000;
  if (code === '7d') return 7 * 24 * 60 * 60 * 1000;
  if (code === '30d') return 30 * 24 * 60 * 60 * 1000;
  return 0;
}

export function loadNotyNotes(lang: 'tr' | 'en'): NotyNote[] {
  try {
    const raw = localStorage.getItem(NOTY_STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) {
        return parsed.map((n) => ({
          id: String(n.id || Date.now()),
          title: typeof n.title === 'string' && n.title.trim() ? n.title : lang === 'tr' ? 'Başlıksız not' : 'Untitled note',
          body: typeof n.body === 'string' ? n.body : '',
          color: typeof n.color === 'number' ? n.color : 0,
          pinned: n.pinned === true,
          archived: n.archived === true,
          archivedAt: typeof n.archivedAt === 'string' && Number.isFinite(Date.parse(n.archivedAt)) ? n.archivedAt : null,
          ruled: n.ruled === true,
        }));
      }
    }
  } catch {
    // fall through to welcome note
  }
  return [
    welcomeNote(
      String(Date.now()),
      lang === 'tr' ? "Noty'ye Hoş Geldin" : 'Welcome to Noty',
      lang === 'tr'
        ? 'Metin seçerek **kalın**, *italik*, alıntı veya yapılacaklar satırı ekleyebilirsin.\n\n> Notların renkli kağıt kartlarında ve arşivde güvenle saklanır.\n\n- [ ] İlk notunu düzenle\n- [x] Noty özelliklerini keşfet'
        : 'Select text to apply **bold**, *italic*, quote, or checklist blocks.\n\n> Your notes are kept safe with color cards and a recoverable archive.\n\n- [ ] Edit your first note\n- [x] Explore Noty features'
    ),
  ];
}

export function saveNotyNotes(notes: NotyNote[]): void {
  try {
    const next = JSON.stringify(notes);
    if (localStorage.getItem(NOTY_STORAGE_KEY) === next) return;
    localStorage.setItem(NOTY_STORAGE_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.NOTES_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function loadNotyRetention(): ArchiveRetention {
  try {
    const raw = localStorage.getItem(NOTY_RETENTION_KEY);
    if (raw === '30m' || raw === '1d' || raw === '7d' || raw === '30d' || raw === 'never') {
      return raw;
    }
  } catch {
    // ignore
  }
  return 'never';
}

export function saveNotyRetention(value: ArchiveRetention): void {
  try {
    if (localStorage.getItem(NOTY_RETENTION_KEY) === value) return;
    localStorage.setItem(NOTY_RETENTION_KEY, value);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.CONFIG_SAVED);
    }
  } catch {
    // ignore
  }
}
