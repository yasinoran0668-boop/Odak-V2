// In-app Wrong Questions Notebook store (metadata synced via Firestore, compressed photos stored locally in IndexedDB).
import { SYNC_EVENTS, emitSyncEvent, isCloudHydrating } from './syncEvents';

export type WrongQuestionStatus = 'pending' | 'mastered';

export interface WrongQuestionEntry {
  id: string;
  subject: string;
  topic: string;
  source: string;
  note: string;
  status: WrongQuestionStatus;
  reviewCount: number;
  date: string; // YYYY-MM-DD
  photoAssetId?: string;
  photoTotalChunks?: number;
}

const WQ_STORAGE_KEY = 'odak_wrong_questions_v1';
const IDB_NAME = 'odak_wrong_media_v1';
const IDB_STORE = 'images';

function todayIso(): string {
  const d = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function loadWrongQuestions(): WrongQuestionEntry[] {
  try {
    const raw = localStorage.getItem(WQ_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((item) => item && typeof item.topic === 'string' && item.topic.trim())
      .map((item) => ({
        id: String(item.id || `wq_${Date.now().toString(36)}`),
        subject: String(item.subject || 'Matematik').trim().slice(0, 32),
        topic: String(item.topic).trim().slice(0, 100),
        source: typeof item.source === 'string' ? item.source.trim().slice(0, 80) : '',
        note: typeof item.note === 'string' ? item.note.slice(0, 2000) : '',
        status: (item.status === 'mastered' ? 'mastered' : 'pending') as WrongQuestionStatus,
        reviewCount: Math.max(0, Math.min(500, Math.floor(Number(item.reviewCount) || 0))),
        date: typeof item.date === 'string' ? item.date.slice(0, 10) : todayIso(),
        ...(typeof item.photoAssetId === 'string' && item.photoAssetId
          ? { photoAssetId: item.photoAssetId.slice(0, 128) }
          : {}),
        ...(typeof item.photoTotalChunks === 'number' && item.photoTotalChunks > 0
          ? { photoTotalChunks: Math.min(8, Math.floor(item.photoTotalChunks)) }
          : {}),
      }))
      .sort((a, b) => (b.date || '').localeCompare(a.date || ''));
  } catch {
    return [];
  }
}

export function saveWrongQuestions(items: WrongQuestionEntry[]): void {
  try {
    const next = JSON.stringify(items);
    if (localStorage.getItem(WQ_STORAGE_KEY) === next) return;
    localStorage.setItem(WQ_STORAGE_KEY, next);
    if (!isCloudHydrating()) {
      emitSyncEvent(SYNC_EVENTS.WRONG_QUESTIONS_SAVED);
    }
  } catch {
    // ignore storage errors
  }
}

export function createWrongQuestion(input: {
  subject: string;
  topic: string;
  source: string;
  note: string;
  date?: string;
}): WrongQuestionEntry {
  return {
    id: `wq_${Date.now().toString(36)}_${Math.floor(Math.random() * 10000).toString(36)}`,
    subject: input.subject.trim().slice(0, 32) || 'Matematik',
    topic: input.topic.trim().slice(0, 100),
    source: input.source.trim().slice(0, 80),
    note: input.note.trim().slice(0, 2000),
    status: 'pending',
    reviewCount: 0,
    date: (input.date || todayIso()).slice(0, 10),
  };
}

// IndexedDB local photo cache (keeps photos crisp offline without bloating Firestore or localStorage)
function openMediaDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(IDB_NAME, 1);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(IDB_STORE)) {
        db.createObjectStore(IDB_STORE);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('IndexedDB open error'));
  });
}

export async function saveWrongQuestionImage(id: string, dataUrl: string): Promise<void> {
  try {
    const db = await openMediaDb();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(IDB_STORE, 'readwrite');
      tx.objectStore(IDB_STORE).put(dataUrl, id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
    db.close();
  } catch {
    // ignore IndexedDB errors
  }
}

export async function loadWrongQuestionImage(id: string): Promise<string | null> {
  try {
    const db = await openMediaDb();
    const res = await new Promise<string | null>((resolve) => {
      const tx = db.transaction(IDB_STORE, 'readonly');
      const req = tx.objectStore(IDB_STORE).get(id);
      req.onsuccess = () => resolve(typeof req.result === 'string' ? req.result : null);
      req.onerror = () => resolve(null);
    });
    db.close();
    return res;
  } catch {
    return null;
  }
}

export async function deleteWrongQuestionImage(id: string): Promise<void> {
  try {
    const db = await openMediaDb();
    await new Promise<void>((resolve) => {
      const tx = db.transaction(IDB_STORE, 'readwrite');
      tx.objectStore(IDB_STORE).delete(id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
    db.close();
  } catch {
    // ignore
  }
}

export async function compressQuestionPhoto(file: File, maxDim = 1280, quality = 0.82): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result !== 'string') {
        reject(new Error('Invalid file'));
        return;
      }
      const img = new Image();
      img.onload = () => {
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height, 1));
        const w = Math.max(1, Math.round(img.width * scale));
        const h = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          resolve(reader.result as string);
          return;
        }
        ctx.drawImage(img, 0, 0, w, h);
        resolve(canvas.toDataURL('image/jpeg', quality));
      };
      img.onerror = () => reject(new Error('Image decode failed'));
      img.src = reader.result;
    };
    reader.onerror = () => reject(new Error('File read failed'));
    reader.readAsDataURL(file);
  });
}
