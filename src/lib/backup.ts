// Single-file JSON backup export/import for all Odak localStorage keys.

export interface OdakBackupPayload {
  app: 'odak';
  version: 1;
  exportedAt: string;
  data: Record<string, string>;
}

const PREFIX = 'odak_';

export function buildOdakBackup(): OdakBackupPayload {
  const data: Record<string, string> = {};
  try {
    for (let i = 0; i < localStorage.length; i++) {
      const key = localStorage.key(i);
      if (!key || !key.startsWith(PREFIX)) continue;
      const val = localStorage.getItem(key);
      if (val !== null) {
        data[key] = val;
      }
    }
  } catch {
    // ignore storage errors
  }
  return {
    app: 'odak',
    version: 1,
    exportedAt: new Date().toISOString(),
    data,
  };
}

export function downloadOdakBackup(): number {
  const payload = buildOdakBackup();
  const count = Object.keys(payload.data).length;
  const json = JSON.stringify(payload, null, 2);
  const blob = new Blob([json], { type: 'application/json;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const d = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  const stamp = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
  const a = document.createElement('a');
  a.href = url;
  a.download = `odak-backup-${stamp}.json`;
  a.click();
  URL.revokeObjectURL(url);
  return count;
}

export function importOdakBackup(rawJson: string): { ok: boolean; count: number; error?: string } {
  try {
    const parsed = JSON.parse(rawJson);
    if (!parsed || typeof parsed !== 'object') {
      return { ok: false, count: 0, error: 'invalid' };
    }
    const map: Record<string, unknown> =
      parsed.app === 'odak' && parsed.data && typeof parsed.data === 'object' ? parsed.data : parsed;

    let count = 0;
    for (const [key, value] of Object.entries(map)) {
      if (!key.startsWith(PREFIX)) continue;
      if (typeof value === 'string') {
        localStorage.setItem(key, value);
        count++;
      } else if (value !== null && value !== undefined) {
        localStorage.setItem(key, JSON.stringify(value));
        count++;
      }
    }

    if (count === 0) {
      return { ok: false, count: 0, error: 'empty' };
    }
    return { ok: true, count };
  } catch {
    return { ok: false, count: 0, error: 'parse' };
  }
}
