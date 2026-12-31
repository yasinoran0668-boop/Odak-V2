// Cross-device Firestore sync & chunked image cache for the Kitap HTML app (Yanlış Sorular Kitabım)
// and My Notebook (wrongQuestions) photos.
import {
  Unsubscribe,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import { OperationType, auth, db, handleFirestoreError } from './firebase';

const MEDIA_CACHE_DB = 'odak_book_media_cache_v1';
const MEDIA_CACHE_STORE = 'assets';
const MAX_CHUNK_CHARS = 640_000;
const MAX_CHUNKS = 8;
const SAFE_ID_RE = /^[a-zA-Z0-9_-]{1,128}$/;
const DATA_URL_RE = /^data:(image\/(?:jpeg|png|webp));base64,([A-Za-z0-9+/=]+)$/;
const ALLOWED_MIMES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const ALLOWED_FILTERS = new Set(['clean_marks', 'bw', 'color', 'original']);

export type BookSyncStatus = 'signed_out' | 'idle' | 'syncing' | 'synced' | 'offline' | 'error';

export interface BookSyncState {
  status: BookSyncStatus;
  detail?: string;
}

export interface BookSubjectRecord {
  id: string;
  name: string;
  color: string;
  deleted?: boolean;
  updatedAt: number;
}

export interface BookTopicRecord {
  id: string;
  subjectId: string;
  name: string;
  deleted?: boolean;
  updatedAt: number;
}

export interface BookNoteImageMeta {
  id: string;
  assetId: string;
  totalChunks: number;
  width: number;
  height: number;
  name: string;
  createdAt: number;
}

export interface BookNoteImageFull extends BookNoteImageMeta {
  dataUrl: string;
}

export interface BookQuestionRecord {
  id: string;
  subjectId: string;
  topicId: string;
  width: number;
  height: number;
  filterMode: 'clean_marks' | 'bw' | 'color' | 'original';
  cleanStrength: number;
  removeHighlighter: boolean;
  answer: string;
  reason: string;
  note: string;
  starred: boolean;
  fullWidth: boolean;
  solved: boolean;
  reviewCount: number;
  nextReviewAt: number;
  createdAt: number;
  updatedAt: number;
  processedAssetId?: string;
  processedTotalChunks?: number;
  originalAssetId?: string;
  originalTotalChunks?: number;
  processedDataUrl?: string;
  originalDataUrl?: string;
  deleted?: boolean;
}

export interface BookNoteRecord {
  id: string;
  topicId: string;
  subjectId: string;
  content: string;
  images: (BookNoteImageMeta | BookNoteImageFull)[];
  updatedAt: number;
  deleted?: boolean;
}

function safeId(raw: unknown): string | null {
  const s = String(raw ?? '').trim();
  if (!SAFE_ID_RE.test(s)) return null;
  return s;
}

function toSafeId(raw: unknown, fallbackPrefix = 'bk'): string {
  const cleaned = String(raw ?? '')
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, '_')
    .slice(0, 110);
  return cleaned || `${fallbackPrefix}_${Date.now().toString(36)}`;
}

function clampTs(raw: unknown): number {
  const n = Math.floor(Number(raw) || 0);
  if (!Number.isFinite(n) || n < 0) return Date.now();
  return Math.min(9_999_999_999_999, n);
}

function isOfflineError(err: unknown): boolean {
  const msg = err instanceof Error ? err.message.toLowerCase() : String(err).toLowerCase();
  const code = (err as { code?: string })?.code || '';
  return (
    code === 'unavailable' ||
    code === 'failed-precondition' ||
    msg.includes('offline') ||
    msg.includes('network') ||
    msg.includes('unavailable')
  );
}

// ---------- Local IndexedDB Cache for Immutable Media Assets ----------

function openMediaCacheDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(MEDIA_CACHE_DB, 1);
    req.onupgradeneeded = () => {
      const idb = req.result;
      if (!idb.objectStoreNames.contains(MEDIA_CACHE_STORE)) {
        idb.createObjectStore(MEDIA_CACHE_STORE);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('IndexedDB open failed'));
  });
}

async function getCachedAsset(assetId: string): Promise<string | null> {
  try {
    const idb = await openMediaCacheDb();
    const res = await new Promise<string | null>((resolve) => {
      const tx = idb.transaction(MEDIA_CACHE_STORE, 'readonly');
      const req = tx.objectStore(MEDIA_CACHE_STORE).get(assetId);
      req.onsuccess = () => resolve(typeof req.result === 'string' ? req.result : null);
      req.onerror = () => resolve(null);
    });
    idb.close();
    return res;
  } catch {
    return null;
  }
}

async function putCachedAsset(assetId: string, dataUrl: string): Promise<void> {
  try {
    const idb = await openMediaCacheDb();
    await new Promise<void>((resolve) => {
      const tx = idb.transaction(MEDIA_CACHE_STORE, 'readwrite');
      tx.objectStore(MEDIA_CACHE_STORE).put(dataUrl, assetId);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
    idb.close();
  } catch {
    // ignore cache failures
  }
}

async function deleteCachedAsset(assetId: string): Promise<void> {
  try {
    const idb = await openMediaCacheDb();
    await new Promise<void>((resolve) => {
      const tx = idb.transaction(MEDIA_CACHE_STORE, 'readwrite');
      tx.objectStore(MEDIA_CACHE_STORE).delete(assetId);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
    idb.close();
  } catch {
    // ignore
  }
}

// ---------- Image Validation & Compression ----------

function parseSafeImageDataUrl(raw: unknown): { mimeType: 'image/jpeg' | 'image/png' | 'image/webp'; base64: string; full: string } | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  const m = DATA_URL_RE.exec(trimmed);
  if (!m) return null;
  const mimeType = m[1] as 'image/jpeg' | 'image/png' | 'image/webp';
  const base64 = m[2];
  if (!ALLOWED_MIMES.has(mimeType) || !base64) return null;
  return { mimeType, base64, full: `data:${mimeType};base64,${base64}` };
}

async function optimizeImageForCloud(dataUrl: string, maxDim = 1500, quality = 0.78): Promise<string> {
  const parsed = parseSafeImageDataUrl(dataUrl);
  if (!parsed) throw new Error('Unsupported image format');
  // Small images under ~420 KB base64 upload directly in a single chunk with no re-encode loss.
  if (parsed.base64.length <= 420_000) return parsed.full;

  return new Promise((resolve) => {
    const img = new Image();
    img.onload = () => {
      try {
        const w0 = img.naturalWidth || img.width || 1;
        const h0 = img.naturalHeight || img.height || 1;
        const scale = Math.min(1, maxDim / Math.max(w0, h0));
        const w = Math.max(1, Math.round(w0 * scale));
        const h = Math.max(1, Math.round(h0 * scale));
        const c = document.createElement('canvas');
        c.width = w;
        c.height = h;
        const ctx = c.getContext('2d');
        if (!ctx) {
          resolve(parsed.full);
          return;
        }
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(0, 0, w, h);
        ctx.drawImage(img, 0, 0, w, h);
        const compressed = c.toDataURL('image/jpeg', quality);
        resolve(compressed.length < parsed.full.length ? compressed : parsed.full);
      } catch {
        resolve(parsed.full);
      }
    };
    img.onerror = () => resolve(parsed.full);
    img.src = parsed.full;
  });
}

function makeAssetId(prefix: string, hint: string): string {
  const rnd = Math.random().toString(36).slice(2, 8);
  const stamp = Date.now().toString(36);
  const cleanHint = toSafeId(hint, 'img').slice(0, 40);
  return `${prefix}_${cleanHint}_${stamp}_${rnd}`.slice(0, 100);
}

// ---------- Shared Chunked Media Upload / Download / Delete ----------

export async function uploadCloudMediaAsset(
  uid: string,
  rawDataUrl: string,
  preferredAssetId?: string
): Promise<{ assetId: string; totalChunks: number } | null> {
  const optimized = await optimizeImageForCloud(rawDataUrl);
  const parsed = parseSafeImageDataUrl(optimized);
  if (!parsed) return null;

  const totalChunks = Math.ceil(parsed.base64.length / MAX_CHUNK_CHARS);
  if (totalChunks < 1 || totalChunks > MAX_CHUNKS) {
    throw new Error('Görsel boyutu bulut senkronizasyon sınırını aşıyor.');
  }

  const assetId = safeId(preferredAssetId) || makeAssetId('ba', 'img');

  // If chunk 0 is already cached & uploaded, still verify caller didn't want a new immutable ID
  await putCachedAsset(assetId, parsed.full);

  for (let i = 0; i < totalChunks; i++) {
    const start = i * MAX_CHUNK_CHARS;
    const data = parsed.base64.slice(start, start + MAX_CHUNK_CHARS);
    const chunkId = `${assetId}_c${i}`;
    const path = `users/${uid}/bookMediaChunks/${chunkId}`;
    const ref = doc(db, 'users', uid, 'bookMediaChunks', chunkId);
    try {
      await setDoc(ref, {
        ownerId: uid,
        assetId,
        chunkIndex: i,
        totalChunks,
        mimeType: parsed.mimeType,
        data,
        createdAt: serverTimestamp(),
      });
    } catch (err) {
      if (isOfflineError(err)) throw err;
      handleFirestoreError(err, OperationType.CREATE, path);
    }
  }

  return { assetId, totalChunks };
}

export async function downloadCloudMediaAsset(
  uid: string,
  assetId: string,
  totalChunks: number
): Promise<string | null> {
  const validId = safeId(assetId);
  const chunks = Math.floor(Number(totalChunks) || 0);
  if (!validId || chunks < 1 || chunks > MAX_CHUNKS) return null;

  const cached = await getCachedAsset(validId);
  if (cached && parseSafeImageDataUrl(cached)) return cached;

  try {
    const snaps = await Promise.all(
      Array.from({ length: chunks }, (_, i) =>
        getDoc(doc(db, 'users', uid, 'bookMediaChunks', `${validId}_c${i}`))
      )
    );
    let mimeType = '';
    let joined = '';
    for (let i = 0; i < snaps.length; i++) {
      const snap = snaps[i];
      if (!snap.exists()) return null;
      const d = snap.data();
      if (typeof d.data !== 'string' || !d.data) return null;
      const m = String(d.mimeType || '');
      if (!ALLOWED_MIMES.has(m)) return null;
      if (!mimeType) mimeType = m;
      else if (mimeType !== m) return null;
      joined += d.data;
    }
    const candidate = `data:${mimeType};base64,${joined}`;
    const verified = parseSafeImageDataUrl(candidate);
    if (!verified) return null;
    await putCachedAsset(validId, verified.full);
    return verified.full;
  } catch (err) {
    if (isOfflineError(err)) return null;
    handleFirestoreError(err, OperationType.GET, `users/${uid}/bookMediaChunks/${validId}_c0`);
  }
}

export async function deleteCloudMediaAsset(
  uid: string,
  assetId: string | undefined,
  totalChunks: number | undefined
): Promise<void> {
  const validId = safeId(assetId);
  const chunks = Math.floor(Number(totalChunks) || 0);
  if (!validId || chunks < 1 || chunks > MAX_CHUNKS) return;

  await deleteCachedAsset(validId);
  for (let i = 0; i < chunks; i++) {
    const chunkId = `${validId}_c${i}`;
    try {
      await deleteDoc(doc(db, 'users', uid, 'bookMediaChunks', chunkId));
    } catch {
      // Ignore missing/offline chunk deletion
    }
  }
}

// ---------- Book HTML Bridge & Firestore Sync Controller ----------

interface CloudSubjectRow {
  id: string;
  name: string;
  color: string;
  deleted: boolean;
  clientUpdatedAt: number;
}

interface CloudTopicRow {
  id: string;
  subjectId: string;
  name: string;
  deleted: boolean;
  clientUpdatedAt: number;
}

interface CloudQuestionRow {
  id: string;
  subjectId: string;
  topicId: string;
  width: number;
  height: number;
  filterMode: 'clean_marks' | 'bw' | 'color' | 'original';
  cleanStrength: number;
  removeHighlighter: boolean;
  answer: string;
  reason: string;
  note: string;
  starred: boolean;
  fullWidth: boolean;
  solved: boolean;
  reviewCount: number;
  nextReviewAt: number;
  createdAtMs: number;
  processedAssetId: string;
  processedTotalChunks: number;
  originalAssetId: string;
  originalTotalChunks: number;
  deleted: boolean;
  clientUpdatedAt: number;
}

interface CloudNoteRow {
  id: string;
  topicId: string;
  subjectId: string;
  content: string;
  images: BookNoteImageMeta[];
  deleted: boolean;
  clientUpdatedAt: number;
}

interface ReadyManifest {
  subjects: { id: string; name: string; updatedAt: number }[];
  topics: { id: string; subjectId: string; name: string; updatedAt: number }[];
  questions: { id: string; updatedAt: number }[];
  notes: { id: string; updatedAt: number }[];
  tombstones: { id: string; store: string; deletedAt: number }[];
}

function sanitizeNoteImagesMeta(raw: unknown): BookNoteImageMeta[] {
  if (!Array.isArray(raw)) return [];
  const out: BookNoteImageMeta[] = [];
  for (const item of raw.slice(0, 40)) {
    if (!item || typeof item !== 'object') continue;
    const obj = item as Record<string, unknown>;
    const id = safeId(obj.id) || makeAssetId('ni', 'meta');
    const assetId = safeId(obj.assetId);
    const totalChunks = Math.floor(Number(obj.totalChunks) || 0);
    if (!assetId || totalChunks < 1 || totalChunks > MAX_CHUNKS) continue;
    out.push({
      id,
      assetId,
      totalChunks,
      width: Math.max(0, Math.min(10000, Math.floor(Number(obj.width) || 0))),
      height: Math.max(0, Math.min(10000, Math.floor(Number(obj.height) || 0))),
      name: String(obj.name || 'Ders notu görseli').slice(0, 120),
      createdAt: clampTs(obj.createdAt),
    });
  }
  return out;
}

export class BookHtmlSyncController {
  private uid: string | null = null;
  private iframe: HTMLIFrameElement | null = null;
  private unsubs: Unsubscribe[] = [];
  private onState: (state: BookSyncState) => void;
  private cloudSubjects = new Map<string, CloudSubjectRow>();
  private cloudTopics = new Map<string, CloudTopicRow>();
  private cloudQuestions = new Map<string, CloudQuestionRow>();
  private cloudNotes = new Map<string, CloudNoteRow>();
  private initialLoaded = false;
  private iframeReady = false;
  private pendingManifest: ReadyManifest | null = null;
  private activeOps = 0;

  // Map local image IDs to already-uploaded immutable asset IDs so re-saves never re-upload unchanged photos!
  private noteImgAssetMap = new Map<string, { assetId: string; totalChunks: number }>();
  private questionImgSigMap = new Map<string, { assetId: string; totalChunks: number; hash: string }>();
  private pullingMediaIds = new Set<string>();

  constructor(onState: (state: BookSyncState) => void) {
    this.onState = onState;
  }

  private setState(status: BookSyncStatus, detail?: string) {
    this.onState({ status, detail });
  }

  private beginOp(detail?: string) {
    this.activeOps += 1;
    this.setState('syncing', detail);
    this.postToIframe({ type: 'ODAK_BOOK_SYNC_STATUS', status: 'syncing', detail: detail || '' });
  }

  private endOp(errorDetail?: string) {
    this.activeOps = Math.max(0, this.activeOps - 1);
    if (errorDetail) {
      this.setState('error', errorDetail);
      this.postToIframe({ type: 'ODAK_BOOK_SYNC_STATUS', status: 'error', detail: errorDetail });
      return;
    }
    if (this.activeOps === 0) {
      const next: BookSyncStatus = navigator.onLine ? 'synced' : 'offline';
      this.setState(next);
      this.postToIframe({ type: 'ODAK_BOOK_SYNC_STATUS', status: next, detail: '' });
    }
  }

  private postToIframe(payload: Record<string, unknown>) {
    const win = this.iframe?.contentWindow;
    if (!win) return;
    try {
      win.postMessage(payload, window.location.origin);
    } catch {
      // ignore closed frame
    }
  }

  attachIframe(iframe: HTMLIFrameElement | null) {
    this.iframe = iframe;
  }

  start(uid: string | null) {
    if (this.uid === uid && this.unsubs.length > 0) return;
    this.stop();
    this.uid = uid;
    if (!uid) {
      this.setState('signed_out');
      return;
    }

    this.setState('idle');
    this.initialLoaded = false;

    void this.initialFetchAndListen(uid);
  }

  stop() {
    this.unsubs.forEach((u) => u());
    this.unsubs = [];
    this.uid = null;
    this.initialLoaded = false;
    this.iframeReady = false;
    this.pendingManifest = null;
    this.activeOps = 0;
  }

  private async initialFetchAndListen(uid: string) {
    try {
      this.beginOp('Yükleniyor...');
      const [subSnap, topSnap, qSnap, nSnap] = await Promise.all([
        getDocs(query(collection(db, `users/${uid}/bookSubjects`), where('ownerId', '==', uid), limit(100))),
        getDocs(query(collection(db, `users/${uid}/bookTopics`), where('ownerId', '==', uid), limit(400))),
        getDocs(query(collection(db, `users/${uid}/bookQuestions`), where('ownerId', '==', uid), limit(500))),
        getDocs(query(collection(db, `users/${uid}/bookNotes`), where('ownerId', '==', uid), limit(400))),
      ]);

      if (this.uid !== uid) return;

      this.cloudSubjects.clear();
      subSnap.forEach((d) => this.recordSubjectSnap(d.id, d.data()));
      this.cloudTopics.clear();
      topSnap.forEach((d) => this.recordTopicSnap(d.id, d.data()));
      this.cloudQuestions.clear();
      qSnap.forEach((d) => this.recordQuestionSnap(d.id, d.data()));
      this.cloudNotes.clear();
      nSnap.forEach((d) => this.recordNoteSnap(d.id, d.data()));

      this.initialLoaded = true;
      this.attachListeners(uid);
      this.endOp();

      if (this.iframeReady && this.pendingManifest) {
        await this.reconcileWithManifest(this.pendingManifest);
        this.pendingManifest = null;
      }
    } catch (err) {
      if (isOfflineError(err)) {
        this.endOp();
        this.setState('offline');
      } else {
        this.endOp('Bulut bağlantısı kurulamadı');
        handleFirestoreError(err, OperationType.LIST, `users/${uid}/bookQuestions`);
      }
    }
  }

  private recordSubjectSnap(id: string, data: Record<string, unknown>): CloudSubjectRow {
    const row: CloudSubjectRow = {
      id,
      name: String(data.name || '').slice(0, 80),
      color: String(data.color || '#2563eb').slice(0, 20),
      deleted: data.deleted === true,
      clientUpdatedAt: clampTs(data.clientUpdatedAt),
    };
    this.cloudSubjects.set(id, row);
    return row;
  }

  private recordTopicSnap(id: string, data: Record<string, unknown>): CloudTopicRow {
    const row: CloudTopicRow = {
      id,
      subjectId: String(data.subjectId || '').slice(0, 128),
      name: String(data.name || '').slice(0, 140),
      deleted: data.deleted === true,
      clientUpdatedAt: clampTs(data.clientUpdatedAt),
    };
    this.cloudTopics.set(id, row);
    return row;
  }

  private recordQuestionSnap(id: string, data: Record<string, unknown>): CloudQuestionRow {
    const f = String(data.filterMode || 'clean_marks');
    const row: CloudQuestionRow = {
      id,
      subjectId: String(data.subjectId || '').slice(0, 128),
      topicId: String(data.topicId || '').slice(0, 128),
      width: Math.max(0, Math.min(10000, Math.floor(Number(data.width) || 0))),
      height: Math.max(0, Math.min(10000, Math.floor(Number(data.height) || 0))),
      filterMode: (ALLOWED_FILTERS.has(f) ? f : 'clean_marks') as CloudQuestionRow['filterMode'],
      cleanStrength: Math.max(0, Math.min(100, Number(data.cleanStrength) || 65)),
      removeHighlighter: data.removeHighlighter !== false,
      answer: String(data.answer || '').slice(0, 100),
      reason: String(data.reason || '').slice(0, 80),
      note: String(data.note || '').slice(0, 4000),
      starred: data.starred === true,
      fullWidth: data.fullWidth === true,
      solved: data.solved === true,
      reviewCount: Math.max(0, Math.min(500, Math.floor(Number(data.reviewCount) || 0))),
      nextReviewAt: clampTs(data.nextReviewAt),
      createdAtMs: clampTs(data.createdAtMs),
      processedAssetId: String(data.processedAssetId || ''),
      processedTotalChunks: Math.max(0, Math.min(MAX_CHUNKS, Math.floor(Number(data.processedTotalChunks) || 0))),
      originalAssetId: String(data.originalAssetId || ''),
      originalTotalChunks: Math.max(0, Math.min(MAX_CHUNKS, Math.floor(Number(data.originalTotalChunks) || 0))),
      deleted: data.deleted === true,
      clientUpdatedAt: clampTs(data.clientUpdatedAt),
    };
    this.cloudQuestions.set(id, row);
    return row;
  }

  private recordNoteSnap(id: string, data: Record<string, unknown>): CloudNoteRow {
    const images = sanitizeNoteImagesMeta(data.images);
    images.forEach((im) => {
      this.noteImgAssetMap.set(im.id, { assetId: im.assetId, totalChunks: im.totalChunks });
    });
    const row: CloudNoteRow = {
      id,
      topicId: String(data.topicId || '').slice(0, 128),
      subjectId: String(data.subjectId || '').slice(0, 128),
      content: String(data.content || '').slice(0, 100_000),
      images,
      deleted: data.deleted === true,
      clientUpdatedAt: clampTs(data.clientUpdatedAt),
    };
    this.cloudNotes.set(id, row);
    return row;
  }

  private attachListeners(uid: string) {
    // Subjects
    this.unsubs.push(
      onSnapshot(
        query(collection(db, `users/${uid}/bookSubjects`), where('ownerId', '==', uid), limit(100)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const updates: BookSubjectRecord[] = [];
          snap.docChanges().forEach((ch) => {
            if (ch.type === 'removed') return;
            const row = this.recordSubjectSnap(ch.doc.id, ch.doc.data());
            updates.push({ id: row.id, name: row.name, color: row.color, deleted: row.deleted, updatedAt: row.clientUpdatedAt });
          });
          if (updates.length > 0 && this.iframeReady) {
            this.postToIframe({ type: 'ODAK_BOOK_SYNC_PULL', subjects: updates });
          }
        },
        (err) => {
          if (!isOfflineError(err)) handleFirestoreError(err, OperationType.LIST, `users/${uid}/bookSubjects`);
        }
      )
    );

    // Topics
    this.unsubs.push(
      onSnapshot(
        query(collection(db, `users/${uid}/bookTopics`), where('ownerId', '==', uid), limit(400)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const updates: BookTopicRecord[] = [];
          snap.docChanges().forEach((ch) => {
            if (ch.type === 'removed') return;
            const row = this.recordTopicSnap(ch.doc.id, ch.doc.data());
            updates.push({ id: row.id, subjectId: row.subjectId, name: row.name, deleted: row.deleted, updatedAt: row.clientUpdatedAt });
          });
          if (updates.length > 0 && this.iframeReady) {
            this.postToIframe({ type: 'ODAK_BOOK_SYNC_PULL', topics: updates });
          }
        },
        (err) => {
          if (!isOfflineError(err)) handleFirestoreError(err, OperationType.LIST, `users/${uid}/bookTopics`);
        }
      )
    );

    // Questions
    this.unsubs.push(
      onSnapshot(
        query(collection(db, `users/${uid}/bookQuestions`), where('ownerId', '==', uid), limit(500)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const changed: CloudQuestionRow[] = [];
          snap.docChanges().forEach((ch) => {
            if (ch.type === 'removed') return;
            changed.push(this.recordQuestionSnap(ch.doc.id, ch.doc.data()));
          });
          if (changed.length > 0 && this.iframeReady) {
            void this.hydrateAndPushQuestions(uid, changed);
          }
        },
        (err) => {
          if (!isOfflineError(err)) handleFirestoreError(err, OperationType.LIST, `users/${uid}/bookQuestions`);
        }
      )
    );

    // Notes
    this.unsubs.push(
      onSnapshot(
        query(collection(db, `users/${uid}/bookNotes`), where('ownerId', '==', uid), limit(400)),
        (snap) => {
          if (snap.metadata.hasPendingWrites) return;
          const changed: CloudNoteRow[] = [];
          snap.docChanges().forEach((ch) => {
            if (ch.type === 'removed') return;
            changed.push(this.recordNoteSnap(ch.doc.id, ch.doc.data()));
          });
          if (changed.length > 0 && this.iframeReady) {
            void this.hydrateAndPushNotes(uid, changed);
          }
        },
        (err) => {
          if (!isOfflineError(err)) handleFirestoreError(err, OperationType.LIST, `users/${uid}/bookNotes`);
        }
      )
    );
  }

  async triggerManualSync() {
    if (!this.uid) {
      this.setState('signed_out');
      this.postToIframe({ type: 'ODAK_BOOK_SYNC_STATUS', status: 'signed_out', detail: 'Önce Odak hesabına giriş yap.' });
      return;
    }
    this.postToIframe({ type: 'ODAK_BOOK_REQUEST_MANIFEST' });
  }

  async handleMessage(event: MessageEvent) {
    if (!this.iframe || event.source !== this.iframe.contentWindow) return;
    if (event.origin !== window.location.origin) return;
    const msg = event.data as Record<string, unknown> | null;
    if (!msg || typeof msg !== 'object' || typeof msg.type !== 'string') return;

    const uid = this.uid || auth.currentUser?.uid || null;

    if (msg.type === 'ODAK_BOOK_READY' || msg.type === 'ODAK_BOOK_MANIFEST') {
      this.iframeReady = true;
      const manifest = this.parseManifest(msg.manifest);
      if (!uid) {
        this.postToIframe({ type: 'ODAK_BOOK_SYNC_STATUS', status: 'signed_out', detail: '' });
        this.setState('signed_out');
        return;
      }
      if (!this.initialLoaded) {
        this.pendingManifest = manifest;
        return;
      }
      await this.reconcileWithManifest(manifest);
      return;
    }

    if (msg.type === 'ODAK_BOOK_SYNC_NOW') {
      await this.triggerManualSync();
      return;
    }

    if (!uid) return;

    if (msg.type === 'ODAK_BOOK_UPSERT') {
      await this.handleUpsert(uid, String(msg.store || ''), msg.item);
      return;
    }

    if (msg.type === 'ODAK_BOOK_DELETE') {
      await this.handleDelete(uid, String(msg.store || ''), msg.id, msg.deletedAt);
      return;
    }
  }

  private parseManifest(raw: unknown): ReadyManifest {
    const obj = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
    const arr = (k: string) => (Array.isArray(obj[k]) ? (obj[k] as Record<string, unknown>[]) : []);
    return {
      subjects: arr('subjects').slice(0, 200).map((s) => ({
        id: String(s?.id || ''),
        name: String(s?.name || ''),
        updatedAt: clampTs(s?.updatedAt),
      })),
      topics: arr('topics').slice(0, 1000).map((t) => ({
        id: String(t?.id || ''),
        subjectId: String(t?.subjectId || ''),
        name: String(t?.name || ''),
        updatedAt: clampTs(t?.updatedAt),
      })),
      questions: arr('questions').slice(0, 1000).map((q) => ({
        id: String(q?.id || ''),
        updatedAt: clampTs(q?.updatedAt),
      })),
      notes: arr('notes').slice(0, 600).map((n) => ({
        id: String(n?.id || ''),
        updatedAt: clampTs(n?.updatedAt),
      })),
      tombstones: arr('tombstones').slice(0, 1000).map((t) => ({
        id: String(t?.id || ''),
        store: String(t?.store || ''),
        deletedAt: clampTs(t?.deletedAt),
      })),
    };
  }

  private async reconcileWithManifest(manifest: ReadyManifest) {
    const uid = this.uid;
    if (!uid) return;

    this.beginOp('Eşitleniyor...');
    try {
      const localTombMap = new Map<string, number>();
      manifest.tombstones.forEach((t) => {
        localTombMap.set(`${t.store}:${t.id}`, t.deletedAt);
      });

      const localSubMap = new Map(manifest.subjects.map((s) => [s.id, s]));
      const localTopMap = new Map(manifest.topics.map((t) => [t.id, t]));
      const localQMap = new Map(manifest.questions.map((q) => [q.id, q]));
      const localNoteMap = new Map(manifest.notes.map((n) => [n.id, n]));

      const pullSubjects: BookSubjectRecord[] = [];
      const pullTopics: BookTopicRecord[] = [];
      const pullQuestions: CloudQuestionRow[] = [];
      const pullNotes: CloudNoteRow[] = [];

      const needUpload = {
        subjects: [] as string[],
        topics: [] as string[],
        questions: [] as string[],
        notes: [] as string[],
      };

      // Subjects
      for (const [id, c] of this.cloudSubjects) {
        const loc = localSubMap.get(id);
        const tomb = localTombMap.get(`subjects:${id}`) || 0;
        if (c.deleted) {
          if (loc && loc.updatedAt < c.clientUpdatedAt) {
            pullSubjects.push({ id, name: c.name, color: c.color, deleted: true, updatedAt: c.clientUpdatedAt });
          }
        } else if (tomb > c.clientUpdatedAt) {
          await this.handleDelete(uid, 'subjects', id, tomb);
        } else if (!loc || loc.updatedAt < c.clientUpdatedAt) {
          pullSubjects.push({ id, name: c.name, color: c.color, deleted: false, updatedAt: c.clientUpdatedAt });
        } else if (loc.updatedAt > c.clientUpdatedAt) {
          needUpload.subjects.push(id);
        }
      }
      for (const loc of manifest.subjects) {
        if (!this.cloudSubjects.has(loc.id)) needUpload.subjects.push(loc.id);
      }

      // Topics
      for (const [id, c] of this.cloudTopics) {
        const loc = localTopMap.get(id);
        const tomb = localTombMap.get(`topics:${id}`) || 0;
        if (c.deleted) {
          if (loc && loc.updatedAt < c.clientUpdatedAt) {
            pullTopics.push({ id, subjectId: c.subjectId, name: c.name, deleted: true, updatedAt: c.clientUpdatedAt });
          }
        } else if (tomb > c.clientUpdatedAt) {
          await this.handleDelete(uid, 'topics', id, tomb);
        } else if (!loc || loc.updatedAt < c.clientUpdatedAt) {
          pullTopics.push({ id, subjectId: c.subjectId, name: c.name, deleted: false, updatedAt: c.clientUpdatedAt });
        } else if (loc.updatedAt > c.clientUpdatedAt) {
          needUpload.topics.push(id);
        }
      }
      for (const loc of manifest.topics) {
        if (!this.cloudTopics.has(loc.id)) needUpload.topics.push(loc.id);
      }

      // Questions
      for (const [id, c] of this.cloudQuestions) {
        const loc = localQMap.get(id);
        const tomb = localTombMap.get(`questions:${id}`) || 0;
        if (c.deleted) {
          if (loc && loc.updatedAt < c.clientUpdatedAt) pullQuestions.push(c);
        } else if (tomb > c.clientUpdatedAt) {
          await this.handleDelete(uid, 'questions', id, tomb);
        } else if (!loc || loc.updatedAt < c.clientUpdatedAt) {
          pullQuestions.push(c);
        } else if (loc.updatedAt > c.clientUpdatedAt) {
          needUpload.questions.push(id);
        }
      }
      for (const loc of manifest.questions) {
        if (!this.cloudQuestions.has(loc.id)) needUpload.questions.push(loc.id);
      }

      // Notes
      for (const [id, c] of this.cloudNotes) {
        const loc = localNoteMap.get(id);
        const tomb = localTombMap.get(`notes:${id}`) || 0;
        if (c.deleted) {
          if (loc && loc.updatedAt < c.clientUpdatedAt) pullNotes.push(c);
        } else if (tomb > c.clientUpdatedAt) {
          await this.handleDelete(uid, 'notes', id, tomb);
        } else if (!loc || loc.updatedAt < c.clientUpdatedAt) {
          pullNotes.push(c);
        } else if (loc.updatedAt > c.clientUpdatedAt) {
          needUpload.notes.push(id);
        }
      }
      for (const loc of manifest.notes) {
        if (!this.cloudNotes.has(loc.id)) needUpload.notes.push(loc.id);
      }

      // Push metadata-only subjects & topics right away
      if (pullSubjects.length > 0 || pullTopics.length > 0) {
        this.postToIframe({
          type: 'ODAK_BOOK_SYNC_PULL',
          subjects: pullSubjects,
          topics: pullTopics,
          initialTaxonomyDone: this.cloudSubjects.size > 0,
        });
      } else {
        this.postToIframe({
          type: 'ODAK_BOOK_SYNC_PULL',
          initialTaxonomyDone: this.cloudSubjects.size > 0,
        });
      }

      if (pullQuestions.length > 0) {
        await this.hydrateAndPushQuestions(uid, pullQuestions);
      }
      if (pullNotes.length > 0) {
        await this.hydrateAndPushNotes(uid, pullNotes);
      }

      if (
        needUpload.subjects.length > 0 ||
        needUpload.topics.length > 0 ||
        needUpload.questions.length > 0 ||
        needUpload.notes.length > 0
      ) {
        this.postToIframe({
          type: 'ODAK_BOOK_REQUEST_UPLOAD',
          ids: needUpload,
        });
      }

      this.endOp();
    } catch (err) {
      this.endOp(isOfflineError(err) ? undefined : 'Eşitleme hatası');
    }
  }

  private async hydrateAndPushQuestions(uid: string, rows: CloudQuestionRow[]) {
    const ready: BookQuestionRecord[] = [];
    for (const q of rows) {
      if (q.deleted) {
        ready.push({
          id: q.id,
          subjectId: q.subjectId,
          topicId: q.topicId,
          width: q.width,
          height: q.height,
          filterMode: q.filterMode,
          cleanStrength: q.cleanStrength,
          removeHighlighter: q.removeHighlighter,
          answer: q.answer,
          reason: q.reason,
          note: q.note,
          starred: q.starred,
          fullWidth: q.fullWidth,
          solved: q.solved,
          reviewCount: q.reviewCount,
          nextReviewAt: q.nextReviewAt,
          createdAt: q.createdAtMs,
          updatedAt: q.clientUpdatedAt,
          deleted: true,
        });
        continue;
      }
      const key = `q:${q.id}:${q.clientUpdatedAt}`;
      if (this.pullingMediaIds.has(key)) continue;
      this.pullingMediaIds.add(key);
      try {
        const processedDataUrl =
          q.processedAssetId && q.processedTotalChunks > 0
            ? await downloadCloudMediaAsset(uid, q.processedAssetId, q.processedTotalChunks)
            : null;
        const originalDataUrl =
          q.originalAssetId === q.processedAssetId
            ? processedDataUrl
            : q.originalAssetId && q.originalTotalChunks > 0
              ? await downloadCloudMediaAsset(uid, q.originalAssetId, q.originalTotalChunks)
              : processedDataUrl;

        ready.push({
          id: q.id,
          subjectId: q.subjectId,
          topicId: q.topicId,
          width: q.width,
          height: q.height,
          filterMode: q.filterMode,
          cleanStrength: q.cleanStrength,
          removeHighlighter: q.removeHighlighter,
          answer: q.answer,
          reason: q.reason,
          note: q.note,
          starred: q.starred,
          fullWidth: q.fullWidth,
          solved: q.solved,
          reviewCount: q.reviewCount,
          nextReviewAt: q.nextReviewAt,
          createdAt: q.createdAtMs,
          updatedAt: q.clientUpdatedAt,
          processedAssetId: q.processedAssetId,
          processedTotalChunks: q.processedTotalChunks,
          originalAssetId: q.originalAssetId,
          originalTotalChunks: q.originalTotalChunks,
          processedDataUrl: processedDataUrl || undefined,
          originalDataUrl: originalDataUrl || processedDataUrl || undefined,
          deleted: false,
        });
      } finally {
        this.pullingMediaIds.delete(key);
      }
    }
    if (ready.length > 0) {
      this.postToIframe({ type: 'ODAK_BOOK_SYNC_PULL', questions: ready });
    }
  }

  private async hydrateAndPushNotes(uid: string, rows: CloudNoteRow[]) {
    const ready: BookNoteRecord[] = [];
    for (const n of rows) {
      if (n.deleted) {
        ready.push({
          id: n.id,
          topicId: n.topicId,
          subjectId: n.subjectId,
          content: '',
          images: [],
          updatedAt: n.clientUpdatedAt,
          deleted: true,
        });
        continue;
      }
      const key = `n:${n.id}:${n.clientUpdatedAt}`;
      if (this.pullingMediaIds.has(key)) continue;
      this.pullingMediaIds.add(key);
      try {
        const hydratedImages: BookNoteImageFull[] = [];
        for (const meta of n.images) {
          const dataUrl = await downloadCloudMediaAsset(uid, meta.assetId, meta.totalChunks);
          if (dataUrl) {
            hydratedImages.push({ ...meta, dataUrl });
          }
        }
        ready.push({
          id: n.id,
          topicId: n.topicId,
          subjectId: n.subjectId,
          content: n.content,
          images: hydratedImages,
          updatedAt: n.clientUpdatedAt,
          deleted: false,
        });
      } finally {
        this.pullingMediaIds.delete(key);
      }
    }
    if (ready.length > 0) {
      this.postToIframe({ type: 'ODAK_BOOK_SYNC_PULL', notes: ready });
    }
  }

  private simpleHash(s: string): string {
    let h = 2166136261;
    const step = Math.max(1, Math.floor(s.length / 256));
    for (let i = 0; i < s.length; i += step) {
      h ^= s.charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return `${s.length}_${(h >>> 0).toString(36)}`;
  }

  private async handleUpsert(uid: string, store: string, rawItem: unknown) {
    if (!rawItem || typeof rawItem !== 'object') return;
    const item = rawItem as Record<string, unknown>;
    const id = toSafeId(item.id, store.slice(0, 2) || 'bk');
    const clientUpdatedAt = clampTs(item.updatedAt || Date.now());

    this.beginOp('Kaydediliyor...');
    try {
      if (store === 'subjects') {
        const name = String(item.name || '').trim().slice(0, 80);
        if (!name) return;
        const color = String(item.color || '#2563eb').trim().slice(0, 20) || '#2563eb';
        const ref = doc(db, 'users', uid, 'bookSubjects', id);
        const body = { name, color, deleted: false, clientUpdatedAt, updatedAt: serverTimestamp() };
        if (this.cloudSubjects.has(id)) {
          await updateDoc(ref, body);
        } else {
          await setDoc(ref, { ownerId: uid, ...body });
        }
        this.recordSubjectSnap(id, { ...body, clientUpdatedAt });
        return;
      }

      if (store === 'topics') {
        const subjectId = toSafeId(item.subjectId, 'sub');
        const name = String(item.name || '').trim().slice(0, 140);
        if (!name) return;
        const ref = doc(db, 'users', uid, 'bookTopics', id);
        const body = { subjectId, name, deleted: false, clientUpdatedAt, updatedAt: serverTimestamp() };
        if (this.cloudTopics.has(id)) {
          await updateDoc(ref, body);
        } else {
          await setDoc(ref, { ownerId: uid, ...body });
        }
        this.recordTopicSnap(id, { ...body, clientUpdatedAt });
        return;
      }

      if (store === 'questions') {
        const existing = this.cloudQuestions.get(id);
        let processedAssetId = existing?.processedAssetId || '';
        let processedTotalChunks = existing?.processedTotalChunks || 0;
        let originalAssetId = existing?.originalAssetId || '';
        let originalTotalChunks = existing?.originalTotalChunks || 0;

        const procRaw = typeof item.processedDataUrl === 'string' ? item.processedDataUrl : '';
        const origRaw = typeof item.originalDataUrl === 'string' ? item.originalDataUrl : '';

        if (procRaw && parseSafeImageDataUrl(procRaw)) {
          const procHash = this.simpleHash(procRaw);
          const prevProc = this.questionImgSigMap.get(`${id}:proc`);
          if (!prevProc || prevProc.hash !== procHash || !processedAssetId) {
            const uploaded = await uploadCloudMediaAsset(uid, procRaw, makeAssetId('qp', id));
            if (uploaded) {
              if (existing?.processedAssetId && existing.processedAssetId !== uploaded.assetId && existing.processedAssetId !== existing.originalAssetId) {
                void deleteCloudMediaAsset(uid, existing.processedAssetId, existing.processedTotalChunks);
              }
              processedAssetId = uploaded.assetId;
              processedTotalChunks = uploaded.totalChunks;
              this.questionImgSigMap.set(`${id}:proc`, { ...uploaded, hash: procHash });
            }
          }
        }

        if (origRaw && parseSafeImageDataUrl(origRaw)) {
          if (origRaw === procRaw && processedAssetId) {
            if (existing?.originalAssetId && existing.originalAssetId !== processedAssetId && existing.originalAssetId !== existing.processedAssetId) {
              void deleteCloudMediaAsset(uid, existing.originalAssetId, existing.originalTotalChunks);
            }
            originalAssetId = processedAssetId;
            originalTotalChunks = processedTotalChunks;
          } else {
            const origHash = this.simpleHash(origRaw);
            const prevOrig = this.questionImgSigMap.get(`${id}:orig`);
            if (!prevOrig || prevOrig.hash !== origHash || !originalAssetId || originalAssetId === processedAssetId) {
              const uploaded = await uploadCloudMediaAsset(uid, origRaw, makeAssetId('qo', id));
              if (uploaded) {
                if (existing?.originalAssetId && existing.originalAssetId !== uploaded.assetId && existing.originalAssetId !== processedAssetId) {
                  void deleteCloudMediaAsset(uid, existing.originalAssetId, existing.originalTotalChunks);
                }
                originalAssetId = uploaded.assetId;
                originalTotalChunks = uploaded.totalChunks;
                this.questionImgSigMap.set(`${id}:orig`, { ...uploaded, hash: origHash });
              }
            }
          }
        } else if (!originalAssetId && processedAssetId) {
          originalAssetId = processedAssetId;
          originalTotalChunks = processedTotalChunks;
        }

        const fRaw = String(item.filterMode || 'clean_marks');
        const filterMode = (ALLOWED_FILTERS.has(fRaw) ? fRaw : 'clean_marks') as CloudQuestionRow['filterMode'];
        const body = {
          subjectId: toSafeId(item.subjectId, 'sub'),
          topicId: toSafeId(item.topicId, 'top'),
          width: Math.max(0, Math.min(10000, Math.floor(Number(item.width) || 0))),
          height: Math.max(0, Math.min(10000, Math.floor(Number(item.height) || 0))),
          filterMode,
          cleanStrength: Math.max(0, Math.min(100, Number(item.cleanStrength) || 65)),
          removeHighlighter: item.removeHighlighter !== false,
          answer: String(item.answer || '').slice(0, 100),
          reason: String(item.reason || '').slice(0, 80),
          note: String(item.note || '').slice(0, 4000),
          starred: item.starred === true,
          fullWidth: item.fullWidth === true,
          solved: item.solved === true,
          reviewCount: Math.max(0, Math.min(500, Math.floor(Number(item.reviewCount) || 0))),
          nextReviewAt: clampTs(item.nextReviewAt),
          createdAtMs: clampTs(item.createdAt || clientUpdatedAt),
          processedAssetId,
          processedTotalChunks,
          originalAssetId,
          originalTotalChunks,
          deleted: false,
          clientUpdatedAt,
          updatedAt: serverTimestamp(),
        };
        const ref = doc(db, 'users', uid, 'bookQuestions', id);
        if (existing) {
          await updateDoc(ref, body);
        } else {
          await setDoc(ref, { ownerId: uid, ...body });
        }
        this.recordQuestionSnap(id, { ...body, clientUpdatedAt });
        return;
      }

      if (store === 'notes') {
        const existing = this.cloudNotes.get(id);
        const rawImages = Array.isArray(item.images) ? item.images.slice(0, 40) : [];
        const metaImages: BookNoteImageMeta[] = [];
        const nextAssetIds = new Set<string>();

        for (const rImg of rawImages) {
          if (!rImg || typeof rImg !== 'object') continue;
          const imgObj = rImg as Record<string, unknown>;
          const imgId = toSafeId(imgObj.id, 'ni');
          const cached = this.noteImgAssetMap.get(imgId);
          let assetId = cached?.assetId || safeId(imgObj.assetId) || '';
          let totalChunks = cached?.totalChunks || Math.floor(Number(imgObj.totalChunks) || 0);

          if (!assetId || totalChunks < 1) {
            const rawUrl = typeof imgObj.dataUrl === 'string' ? imgObj.dataUrl : '';
            if (!parseSafeImageDataUrl(rawUrl)) continue;
            const uploaded = await uploadCloudMediaAsset(uid, rawUrl, makeAssetId('ni', imgId));
            if (!uploaded) continue;
            assetId = uploaded.assetId;
            totalChunks = uploaded.totalChunks;
            this.noteImgAssetMap.set(imgId, uploaded);
          }

          nextAssetIds.add(assetId);
          metaImages.push({
            id: imgId,
            assetId,
            totalChunks,
            width: Math.max(0, Math.min(10000, Math.floor(Number(imgObj.width) || 0))),
            height: Math.max(0, Math.min(10000, Math.floor(Number(imgObj.height) || 0))),
            name: String(imgObj.name || 'Ders notu görseli').slice(0, 120),
            createdAt: clampTs(imgObj.createdAt),
          });
        }

        // Delete removed note image chunks
        if (existing) {
          for (const oldImg of existing.images) {
            if (!nextAssetIds.has(oldImg.assetId)) {
              void deleteCloudMediaAsset(uid, oldImg.assetId, oldImg.totalChunks);
              this.noteImgAssetMap.delete(oldImg.id);
            }
          }
        }

        const body = {
          topicId: toSafeId(item.topicId || id, 'top'),
          subjectId: toSafeId(item.subjectId, 'sub'),
          content: String(item.content || '').slice(0, 100_000),
          images: metaImages,
          deleted: false,
          clientUpdatedAt,
          updatedAt: serverTimestamp(),
        };
        const ref = doc(db, 'users', uid, 'bookNotes', id);
        if (existing) {
          await updateDoc(ref, body);
        } else {
          await setDoc(ref, { ownerId: uid, ...body });
        }
        this.recordNoteSnap(id, { ...body, clientUpdatedAt });
      }
    } catch (err) {
      if (isOfflineError(err)) {
        this.endOp();
        this.setState('offline');
      } else {
        const errMsg = err instanceof Error ? err.message : 'Kayıt eşitlenemedi';
        this.endOp(errMsg.slice(0, 120));
      }
      return;
    }
    this.endOp();
  }

  private async handleDelete(uid: string, store: string, rawId: unknown, rawDeletedAt: unknown) {
    const id = toSafeId(rawId, store.slice(0, 2) || 'bk');
    const clientUpdatedAt = clampTs(rawDeletedAt || Date.now());

    this.beginOp('Siliniyor...');
    try {
      if (store === 'subjects') {
        const existing = this.cloudSubjects.get(id);
        const ref = doc(db, 'users', uid, 'bookSubjects', id);
        const body = {
          name: existing?.name || 'Silindi',
          color: existing?.color || '#64748b',
          deleted: true,
          clientUpdatedAt,
          updatedAt: serverTimestamp(),
        };
        if (existing) await updateDoc(ref, body);
        else await setDoc(ref, { ownerId: uid, ...body });
        this.recordSubjectSnap(id, body);
      } else if (store === 'topics') {
        const existing = this.cloudTopics.get(id);
        const ref = doc(db, 'users', uid, 'bookTopics', id);
        const body = {
          subjectId: existing?.subjectId || 'deleted',
          name: existing?.name || 'Silindi',
          deleted: true,
          clientUpdatedAt,
          updatedAt: serverTimestamp(),
        };
        if (existing) await updateDoc(ref, body);
        else await setDoc(ref, { ownerId: uid, ...body });
        this.recordTopicSnap(id, body);
      } else if (store === 'questions') {
        const existing = this.cloudQuestions.get(id);
        if (existing) {
          void deleteCloudMediaAsset(uid, existing.processedAssetId, existing.processedTotalChunks);
          if (existing.originalAssetId && existing.originalAssetId !== existing.processedAssetId) {
            void deleteCloudMediaAsset(uid, existing.originalAssetId, existing.originalTotalChunks);
          }
          const ref = doc(db, 'users', uid, 'bookQuestions', id);
          const body = {
            ...existing,
            processedAssetId: '',
            processedTotalChunks: 0,
            originalAssetId: '',
            originalTotalChunks: 0,
            deleted: true,
            clientUpdatedAt,
            updatedAt: serverTimestamp(),
          };
          await updateDoc(ref, body);
          this.recordQuestionSnap(id, { ...body, clientUpdatedAt });
        }
      } else if (store === 'notes') {
        const existing = this.cloudNotes.get(id);
        if (existing) {
          for (const oldImg of existing.images) {
            void deleteCloudMediaAsset(uid, oldImg.assetId, oldImg.totalChunks);
            this.noteImgAssetMap.delete(oldImg.id);
          }
          const ref = doc(db, 'users', uid, 'bookNotes', id);
          const body = {
            topicId: existing.topicId,
            subjectId: existing.subjectId,
            content: '',
            images: [],
            deleted: true,
            clientUpdatedAt,
            updatedAt: serverTimestamp(),
          };
          await updateDoc(ref, body);
          this.recordNoteSnap(id, { ...body, clientUpdatedAt });
        }
      }
    } catch (err) {
      if (isOfflineError(err)) {
        this.endOp();
        this.setState('offline');
      } else {
        this.endOp('Silme eşitlenemedi');
      }
      return;
    }
    this.endOp();
  }
}
