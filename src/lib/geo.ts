export interface SavedLocation {
  name: string;
  country: string;
  admin1?: string;
  latitude: number;
  longitude: number;
}

export const DEFAULT_LOCATION: SavedLocation = {
  name: 'İstanbul',
  country: 'Turkey',
  admin1: 'İstanbul',
  latitude: 41.0082,
  longitude: 28.9784,
};

export async function searchLocations(query: string, lang: 'tr' | 'en'): Promise<SavedLocation[]> {
  const q = query.trim();
  if (q.length < 2) return [];
  const url = `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(
    q
  )}&count=6&language=${lang}&format=json`;
  const res = await fetch(url);
  if (!res.ok) throw new Error('GEOCODE_FAILED');
  const data = await res.json();
  if (!Array.isArray(data?.results)) return [];
  return data.results.map((r: Record<string, unknown>) => ({
    name: String(r.name || ''),
    country: String(r.country || ''),
    admin1: typeof r.admin1 === 'string' ? r.admin1 : undefined,
    latitude: Number(r.latitude),
    longitude: Number(r.longitude),
  }));
}

export function loadSavedLocation(key: string): SavedLocation {
  try {
    const raw = localStorage.getItem(key);
    if (raw) {
      const p = JSON.parse(raw);
      if (
        p &&
        typeof p.name === 'string' &&
        typeof p.latitude === 'number' &&
        typeof p.longitude === 'number'
      ) {
        return {
          name: p.name,
          country: typeof p.country === 'string' ? p.country : '',
          admin1: typeof p.admin1 === 'string' ? p.admin1 : undefined,
          latitude: p.latitude,
          longitude: p.longitude,
        };
      }
    }
  } catch {
    // ignore
  }
  return DEFAULT_LOCATION;
}

export function saveLocation(key: string, loc: SavedLocation): void {
  try {
    localStorage.setItem(key, JSON.stringify(loc));
  } catch {
    // ignore
  }
}

export function requestBrowserCoords(): Promise<{ latitude: number; longitude: number }> {
  return new Promise((resolve, reject) => {
    if (typeof navigator === 'undefined' || !navigator.geolocation) {
      reject(new Error('NO_GEO'));
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => resolve({ latitude: pos.coords.latitude, longitude: pos.coords.longitude }),
      (err) => reject(err),
      { enableHighAccuracy: false, timeout: 8000 }
    );
  });
}
