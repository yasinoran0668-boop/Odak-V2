import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { LocateFixed, MapPin, MoonStar, RefreshCw, Search, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import {
  SavedLocation,
  loadSavedLocation,
  requestBrowserCoords,
  saveLocation,
  searchLocations,
} from '../../lib/geo';

interface PrayerTimesWidgetProps {
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

interface PrayerSchedule {
  dateKey: string;
  hijri: string;
  timings: {
    Fajr: string;
    Sunrise: string;
    Dhuhr: string;
    Asr: string;
    Maghrib: string;
    Isha: string;
  };
}

const CITY_STORAGE_KEY = 'odak_prayer_city_v1';
const CACHE_STORAGE_KEY = 'odak_prayer_cache_v1';

const PRAYER_LIST: Array<{ key: keyof PrayerSchedule['timings']; labelKey: string }> = [
  { key: 'Fajr', labelKey: 'Fajr' },
  { key: 'Sunrise', labelKey: 'Sunrise (Prayer)' },
  { key: 'Dhuhr', labelKey: 'Dhuhr' },
  { key: 'Asr', labelKey: 'Asr' },
  { key: 'Maghrib', labelKey: 'Maghrib' },
  { key: 'Isha', labelKey: 'Isha' },
];

function cleanTime(raw: unknown): string {
  const m = String(raw || '').match(/(\d{2}:\d{2})/);
  return m ? m[1] : '--:--';
}

function todayDateKey(): string {
  const d = new Date();
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

function timeToTodayDate(hhmm: string, base: Date): Date {
  const [h, m] = hhmm.split(':').map(Number);
  return new Date(base.getFullYear(), base.getMonth(), base.getDate(), h || 0, m || 0, 0, 0);
}

function formatCountdown(ms: number): string {
  const totalSec = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(totalSec / 3600);
  const m = Math.floor((totalSec % 3600) / 60);
  const s = totalSec % 60;
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${p(h)}:${p(m)}:${p(s)}`;
}

export const PrayerTimesWidget: React.FC<PrayerTimesWidgetProps> = ({ lang, theme, tr }) => {
  const [location, setLocation] = useState<SavedLocation>(() => loadSavedLocation(CITY_STORAGE_KEY));
  const [schedule, setSchedule] = useState<PrayerSchedule | null>(() => {
    try {
      const raw = localStorage.getItem(CACHE_STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (
          parsed?.schedule?.dateKey === todayDateKey() &&
          parsed?.lat === location.latitude &&
          parsed?.lon === location.longitude
        ) {
          return parsed.schedule as PrayerSchedule;
        }
      }
    } catch {
      // ignore
    }
    return null;
  });
  const [now, setNow] = useState<Date>(() => new Date());
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [searchOpen, setSearchOpen] = useState(false);
  const [query, setQuery] = useState('');
  const [results, setResults] = useState<SavedLocation[]>([]);
  const [searching, setSearching] = useState(false);

  const fetchTimings = useCallback(async (loc: SavedLocation) => {
    setLoading(true);
    setError('');
    try {
      const d = new Date();
      const dd = d.getDate() < 10 ? `0${d.getDate()}` : `${d.getDate()}`;
      const mm = d.getMonth() + 1 < 10 ? `0${d.getMonth() + 1}` : `${d.getMonth() + 1}`;
      const yyyy = d.getFullYear();
      // Method 13 = Diyanet İşleri Başkanlığı (Turkey)
      const url = `https://api.aladhan.com/v1/timings/${dd}-${mm}-${yyyy}?latitude=${loc.latitude}&longitude=${loc.longitude}&method=13`;
      const res = await fetch(url);
      if (!res.ok) throw new Error('FETCH_FAILED');
      const json = await res.json();
      const t = json?.data?.timings;
      if (!t) throw new Error('BAD_DATA');

      const hijriObj = json?.data?.date?.hijri;
      const hijri = hijriObj
        ? `${hijriObj.day} ${hijriObj.month?.en || ''} ${hijriObj.year}`
        : '';

      const next: PrayerSchedule = {
        dateKey: todayDateKey(),
        hijri,
        timings: {
          Fajr: cleanTime(t.Fajr),
          Sunrise: cleanTime(t.Sunrise),
          Dhuhr: cleanTime(t.Dhuhr),
          Asr: cleanTime(t.Asr),
          Maghrib: cleanTime(t.Maghrib),
          Isha: cleanTime(t.Isha),
        },
      };
      setSchedule(next);
      try {
        localStorage.setItem(CACHE_STORAGE_KEY, JSON.stringify({ lat: loc.latitude, lon: loc.longitude, schedule: next }));
      } catch {
        // ignore
      }
    } catch {
      setError(tr('Could not load prayer times'));
    } finally {
      setLoading(false);
    }
  }, [tr]);

  useEffect(() => {
    fetchTimings(location);
  }, [location, fetchTimings]);

  // 1-second live countdown ticker + midnight auto-refresh
  useEffect(() => {
    let lastDay = todayDateKey();
    const timer = window.setInterval(() => {
      setNow(new Date());
      const dk = todayDateKey();
      if (dk !== lastDay) {
        lastDay = dk;
        fetchTimings(location);
      }
    }, 1000);
    return () => window.clearInterval(timer);
  }, [location, fetchTimings]);

  useEffect(() => {
    if (!searchOpen || query.trim().length < 2) {
      setResults([]);
      return;
    }
    const timer = window.setTimeout(async () => {
      setSearching(true);
      try {
        const list = await searchLocations(query, lang);
        setResults(list);
      } catch {
        setResults([]);
      } finally {
        setSearching(false);
      }
    }, 320);
    return () => window.clearTimeout(timer);
  }, [query, searchOpen, lang]);

  const selectCity = (loc: SavedLocation) => {
    setLocation(loc);
    saveLocation(CITY_STORAGE_KEY, loc);
    setSearchOpen(false);
    setQuery('');
    setResults([]);
  };

  const handleUseGps = async () => {
    try {
      const coords = await requestBrowserCoords();
      selectCity({
        name: lang === 'tr' ? 'Konumum' : 'My Location',
        country: '',
        latitude: Number(coords.latitude.toFixed(4)),
        longitude: Number(coords.longitude.toFixed(4)),
      });
    } catch {
      setSearchOpen(true);
    }
  };

  const countdown = useMemo(() => {
    if (!schedule) return null;
    const points = PRAYER_LIST.map((p) => ({
      ...p,
      date: timeToTodayDate(schedule.timings[p.key], now),
      time: schedule.timings[p.key],
    }));

    const nextIdx = points.findIndex((p) => p.date.getTime() > now.getTime());
    if (nextIdx >= 0) {
      const next = points[nextIdx];
      const prev = nextIdx > 0 ? points[nextIdx - 1] : null;
      const prevMs = prev
        ? prev.date.getTime()
        : timeToTodayDate(schedule.timings.Isha, now).getTime() - 24 * 60 * 60 * 1000;
      const total = Math.max(1, next.date.getTime() - prevMs);
      const elapsed = Math.max(0, Math.min(total, now.getTime() - prevMs));
      return {
        nextKey: next.key,
        nextLabel: tr(next.labelKey),
        nextTime: next.time,
        remainingMs: next.date.getTime() - now.getTime(),
        progress: elapsed / total,
      };
    }

    // After Isha -> countdown to tomorrow's Fajr
    const tomorrowFajr = timeToTodayDate(schedule.timings.Fajr, now);
    tomorrowFajr.setDate(tomorrowFajr.getDate() + 1);
    const ishaMs = timeToTodayDate(schedule.timings.Isha, now).getTime();
    const total = Math.max(1, tomorrowFajr.getTime() - ishaMs);
    const elapsed = Math.max(0, Math.min(total, now.getTime() - ishaMs));
    return {
      nextKey: 'Fajr' as const,
      nextLabel: tr('Fajr'),
      nextTime: schedule.timings.Fajr,
      remainingMs: tomorrowFajr.getTime() - now.getTime(),
      progress: elapsed / total,
    };
  }, [schedule, now, tr]);

  const iconBtnStyle: React.CSSProperties = {
    width: 24,
    height: 24,
    borderRadius: 6,
    border: `1px solid ${theme.cardBorder}`,
    background: theme.buttonBg,
    color: theme.textSecondary,
    display: 'grid',
    placeItems: 'center',
    cursor: 'pointer',
    padding: 0,
    flexShrink: 0,
  };

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        padding: 11,
        display: 'flex',
        flexDirection: 'column',
        gap: 8,
        overflowY: 'auto',
      }}
    >
      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6, flexWrap: 'wrap' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 5, minWidth: 0 }}>
          <MoonStar size={13} color={theme.accentColor} style={{ flexShrink: 0 }} />
          <span style={{ fontSize: 10.5, fontWeight: 700, letterSpacing: '0.1em', color: theme.textMuted }}>
            {tr('PRAYER TIMES')}
          </span>
          <span style={{ fontSize: 10, color: theme.accentColor, fontWeight: 700 }}>· {tr('Diyanet')}</span>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 3, fontSize: 10.5, color: theme.textPrimary, fontWeight: 600 }}>
            <MapPin size={10} color={theme.accentColor} />
            {location.name}
          </span>
          <button type="button" title={tr('Search city...')} onClick={() => setSearchOpen((o) => !o)} style={iconBtnStyle}>
            {searchOpen ? <X size={12} /> : <Search size={12} />}
          </button>
          <button type="button" title={tr('Use my location')} onClick={handleUseGps} style={iconBtnStyle}>
            <LocateFixed size={12} />
          </button>
          <button type="button" title={tr('Retry')} onClick={() => fetchTimings(location)} style={iconBtnStyle}>
            <RefreshCw size={11} style={{ opacity: loading ? 0.5 : 1 }} />
          </button>
        </div>
      </div>

      {/* Inline City Search */}
      {searchOpen && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
          <input
            type="text"
            autoFocus
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder={tr('Search city...')}
            style={{
              width: '100%',
              padding: '5px 9px',
              borderRadius: 6,
              border: `1px solid ${theme.accentColor}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 11.5,
              outline: 'none',
            }}
          />
          {(searching || results.length > 0) && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 2, maxHeight: 110, overflowY: 'auto' }}>
              {searching ? (
                <div style={{ fontSize: 11, color: theme.textMuted, padding: 4 }}>{tr('Loading...')}</div>
              ) : (
                results.map((r, i) => (
                  <button
                    key={`${r.latitude}-${r.longitude}-${i}`}
                    type="button"
                    onClick={() => selectCity(r)}
                    style={{
                      textAlign: 'left',
                      padding: '5px 8px',
                      borderRadius: 5,
                      border: 'none',
                      background: theme.rowAlt,
                      color: theme.textPrimary,
                      fontSize: 11,
                      cursor: 'pointer',
                    }}
                  >
                    <strong>{r.name}</strong>
                    <span style={{ color: theme.textMuted }}>
                      {r.admin1 && r.admin1 !== r.name ? `, ${r.admin1}` : ''}
                      {r.country ? ` · ${r.country}` : ''}
                    </span>
                  </button>
                ))
              )}
            </div>
          )}
        </div>
      )}

      {!schedule && loading ? (
        <div style={{ flex: 1, display: 'grid', placeItems: 'center', fontSize: 12, color: theme.textMuted }}>
          {tr('Loading...')}
        </div>
      ) : error && !schedule ? (
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 6, color: theme.textMuted, fontSize: 12 }}>
          <span>{error}</span>
          <button
            type="button"
            onClick={() => fetchTimings(location)}
            style={{
              padding: '4px 10px',
              borderRadius: 6,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              fontSize: 11,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            {tr('Retry')}
          </button>
        </div>
      ) : schedule && countdown ? (
        <>
          {/* Next Prayer Countdown Banner */}
          <div
            style={{
              borderRadius: 9,
              background: rgbaFromHex(theme.accentColor, 0.12),
              border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
              padding: '9px 11px',
              display: 'flex',
              flexDirection: 'column',
              gap: 6,
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
              <div>
                <div style={{ fontSize: 9.5, fontWeight: 700, letterSpacing: '0.1em', color: theme.accentColor, textTransform: 'uppercase' }}>
                  {tr('Next prayer')}: {countdown.nextLabel} ({countdown.nextTime})
                </div>
                {schedule.hijri && (
                  <div style={{ fontSize: 9.5, color: theme.textMuted, marginTop: 1 }}>{schedule.hijri}</div>
                )}
              </div>
              <div
                className="tabular"
                style={{
                  fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                  fontSize: 'clamp(18px, 5vw, 24px)',
                  fontWeight: 800,
                  color: theme.textPrimary,
                  lineHeight: 1,
                }}
              >
                {formatCountdown(countdown.remainingMs)}
              </div>
            </div>
            <div style={{ height: 4, borderRadius: 999, background: rgbaFromHex(theme.textPrimary, 0.12), overflow: 'hidden' }}>
              <div
                style={{
                  width: `${Math.max(2, Math.min(100, countdown.progress * 100))}%`,
                  height: '100%',
                  background: theme.accentColor,
                  transition: 'width 500ms linear',
                }}
              />
            </div>
          </div>

          {/* 6 prayer times grid */}
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: 5, flex: 1 }}>
            {PRAYER_LIST.map((p) => {
              const isNext = countdown.nextKey === p.key;
              const passed = !isNext && timeToTodayDate(schedule.timings[p.key], now).getTime() < now.getTime();
              return (
                <div
                  key={p.key}
                  style={{
                    borderRadius: 7,
                    background: isNext ? rgbaFromHex(theme.accentColor, 0.18) : theme.rowAlt,
                    border: `1px solid ${isNext ? theme.accentColor : 'transparent'}`,
                    padding: '6px 5px',
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 2,
                    opacity: passed ? 0.55 : 1,
                  }}
                >
                  <span style={{ fontSize: 9.5, fontWeight: isNext ? 700 : 600, color: isNext ? theme.accentColor : theme.textMuted }}>
                    {tr(p.labelKey)}
                  </span>
                  <span
                    className="tabular"
                    style={{
                      fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
                      fontSize: 13,
                      fontWeight: 700,
                      color: theme.textPrimary,
                    }}
                  >
                    {schedule.timings[p.key]}
                  </span>
                </div>
              );
            })}
          </div>
        </>
      ) : null}
    </div>
  );
};
