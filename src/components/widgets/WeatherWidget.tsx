import React, { useCallback, useEffect, useState } from 'react';
import {
  Cloud,
  CloudDrizzle,
  CloudFog,
  CloudLightning,
  CloudRain,
  CloudSnow,
  CloudSun,
  Droplets,
  Gauge,
  LocateFixed,
  MapPin,
  RefreshCw,
  Search,
  Sun,
  Sunrise,
  Sunset,
  Wind,
  X,
} from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import {
  SavedLocation,
  loadSavedLocation,
  requestBrowserCoords,
  saveLocation,
  searchLocations,
} from '../../lib/geo';

interface WeatherWidgetProps {
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

interface WeatherData {
  fetchedAt: number;
  current: {
    temp: number;
    feelsLike: number;
    humidity: number;
    pressure: number;
    windSpeed: number;
    windDir: number;
    cloudCover: number;
    precipitation: number;
    weatherCode: number;
    isDay: boolean;
  };
  today: {
    max: number;
    min: number;
    uvMax: number;
    precipProb: number;
    sunrise: string;
    sunset: string;
  };
  hourly: Array<{
    time: string;
    temp: number;
    code: number;
    precipProb: number;
  }>;
  daily: Array<{
    date: string;
    code: number;
    min: number;
    max: number;
    precipProb: number;
  }>;
}

const CITY_STORAGE_KEY = 'odak_weather_city_v1';
const CACHE_STORAGE_KEY = 'odak_weather_cache_v1';

function wmoInfo(code: number, lang: 'tr' | 'en'): { label: string; kind: 'sun' | 'partly' | 'cloud' | 'fog' | 'drizzle' | 'rain' | 'snow' | 'storm' } {
  if (code === 0) return { label: lang === 'tr' ? 'Açık' : 'Clear', kind: 'sun' };
  if (code === 1 || code === 2) return { label: lang === 'tr' ? 'Az bulutlu' : 'Partly cloudy', kind: 'partly' };
  if (code === 3) return { label: lang === 'tr' ? 'Kapalı' : 'Overcast', kind: 'cloud' };
  if (code === 45 || code === 48) return { label: lang === 'tr' ? 'Sisli' : 'Foggy', kind: 'fog' };
  if (code >= 51 && code <= 57) return { label: lang === 'tr' ? 'Çisenti' : 'Drizzle', kind: 'drizzle' };
  if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) return { label: lang === 'tr' ? 'Yağmurlu' : 'Rain', kind: 'rain' };
  if ((code >= 71 && code <= 77) || code === 85 || code === 86) return { label: lang === 'tr' ? 'Karlı' : 'Snow', kind: 'snow' };
  if (code >= 95) return { label: lang === 'tr' ? 'Fırtınalı' : 'Thunderstorm', kind: 'storm' };
  return { label: lang === 'tr' ? 'Değişken' : 'Variable', kind: 'partly' };
}

function WeatherIcon({ code, size = 18, color }: { code: number; size?: number; color?: string }) {
  const { kind } = wmoInfo(code, 'en');
  switch (kind) {
    case 'sun':
      return <Sun size={size} color={color} />;
    case 'partly':
      return <CloudSun size={size} color={color} />;
    case 'fog':
      return <CloudFog size={size} color={color} />;
    case 'drizzle':
      return <CloudDrizzle size={size} color={color} />;
    case 'rain':
      return <CloudRain size={size} color={color} />;
    case 'snow':
      return <CloudSnow size={size} color={color} />;
    case 'storm':
      return <CloudLightning size={size} color={color} />;
    default:
      return <Cloud size={size} color={color} />;
  }
}

function windCompass(deg: number, lang: 'tr' | 'en'): string {
  const trDirs = ['K', 'KD', 'D', 'GD', 'G', 'GB', 'B', 'KB'];
  const enDirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  const idx = Math.round(((deg % 360) + 360) % 360 / 45) % 8;
  return (lang === 'tr' ? trDirs : enDirs)[idx];
}

function formatTimeHHMM(iso: string): string {
  const t = iso.split('T')[1];
  return t ? t.slice(0, 5) : '--:--';
}

function formatDayShort(dateStr: string, lang: 'tr' | 'en'): string {
  const parts = dateStr.split('-').map(Number);
  if (parts.length !== 3) return dateStr;
  const d = new Date(parts[0], parts[1] - 1, parts[2]);
  return new Intl.DateTimeFormat(lang === 'tr' ? 'tr-TR' : 'en-US', { weekday: 'short' }).format(d);
}

export const WeatherWidget: React.FC<WeatherWidgetProps> = ({ lang, theme, tr }) => {
  const [location, setLocation] = useState<SavedLocation>(() => loadSavedLocation(CITY_STORAGE_KEY));
  const [data, setData] = useState<WeatherData | null>(() => {
    try {
      const raw = localStorage.getItem(CACHE_STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed?.data?.current && parsed?.lat === location.latitude && parsed?.lon === location.longitude) {
          return parsed.data as WeatherData;
        }
      }
    } catch {
      // ignore
    }
    return null;
  });
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [tab, setTab] = useState<'summary' | 'details'>('summary');
  const [searchOpen, setSearchOpen] = useState(false);
  const [query, setQuery] = useState('');
  const [results, setResults] = useState<SavedLocation[]>([]);
  const [searching, setSearching] = useState(false);

  const fetchWeather = useCallback(async (loc: SavedLocation) => {
    setLoading(true);
    setError('');
    try {
      const url =
        `https://api.open-meteo.com/v1/forecast?latitude=${loc.latitude}&longitude=${loc.longitude}` +
        `&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,surface_pressure,wind_speed_10m,wind_direction_10m` +
        `&hourly=temperature_2m,weather_code,precipitation_probability` +
        `&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max` +
        `&timezone=auto&forecast_days=7`;
      const res = await fetch(url);
      if (!res.ok) throw new Error('FETCH_FAILED');
      const json = await res.json();

      const nowIso = String(json.current?.time || '');
      const hourlyTimes: string[] = Array.isArray(json.hourly?.time) ? json.hourly.time : [];
      let startIdx = hourlyTimes.findIndex((t) => t >= nowIso.slice(0, 13));
      if (startIdx < 0) startIdx = 0;

      const hourly = hourlyTimes.slice(startIdx, startIdx + 12).map((t, offset) => ({
        time: formatTimeHHMM(t),
        temp: Math.round(Number(json.hourly?.temperature_2m?.[startIdx + offset] ?? 0)),
        code: Number(json.hourly?.weather_code?.[startIdx + offset] ?? 0),
        precipProb: Number(json.hourly?.precipitation_probability?.[startIdx + offset] ?? 0),
      }));

      const dailyDates: string[] = Array.isArray(json.daily?.time) ? json.daily.time : [];
      const daily = dailyDates.map((d, i) => ({
        date: d,
        code: Number(json.daily?.weather_code?.[i] ?? 0),
        min: Math.round(Number(json.daily?.temperature_2m_min?.[i] ?? 0)),
        max: Math.round(Number(json.daily?.temperature_2m_max?.[i] ?? 0)),
        precipProb: Number(json.daily?.precipitation_probability_max?.[i] ?? 0),
      }));

      const next: WeatherData = {
        fetchedAt: Date.now(),
        current: {
          temp: Math.round(Number(json.current?.temperature_2m ?? 0)),
          feelsLike: Math.round(Number(json.current?.apparent_temperature ?? 0)),
          humidity: Math.round(Number(json.current?.relative_humidity_2m ?? 0)),
          pressure: Math.round(Number(json.current?.surface_pressure ?? 0)),
          windSpeed: Math.round(Number(json.current?.wind_speed_10m ?? 0)),
          windDir: Number(json.current?.wind_direction_10m ?? 0),
          cloudCover: Math.round(Number(json.current?.cloud_cover ?? 0)),
          precipitation: Number(json.current?.precipitation ?? 0),
          weatherCode: Number(json.current?.weather_code ?? 0),
          isDay: Number(json.current?.is_day ?? 1) === 1,
        },
        today: {
          max: daily[0]?.max ?? 0,
          min: daily[0]?.min ?? 0,
          uvMax: Number(json.daily?.uv_index_max?.[0] ?? 0),
          precipProb: daily[0]?.precipProb ?? 0,
          sunrise: formatTimeHHMM(String(json.daily?.sunrise?.[0] || '')),
          sunset: formatTimeHHMM(String(json.daily?.sunset?.[0] || '')),
        },
        hourly,
        daily,
      };
      setData(next);
      try {
        localStorage.setItem(CACHE_STORAGE_KEY, JSON.stringify({ lat: loc.latitude, lon: loc.longitude, data: next }));
      } catch {
        // ignore
      }
    } catch {
      setError(tr('Could not load weather'));
    } finally {
      setLoading(false);
    }
  }, [tr]);

  useEffect(() => {
    fetchWeather(location);
    const id = window.setInterval(() => fetchWeather(location), 15 * 60 * 1000);
    return () => window.clearInterval(id);
  }, [location, fetchWeather]);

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
      const loc: SavedLocation = {
        name: lang === 'tr' ? 'Konumum' : 'My Location',
        country: '',
        latitude: Number(coords.latitude.toFixed(4)),
        longitude: Number(coords.longitude.toFixed(4)),
      };
      selectCity(loc);
    } catch {
      setSearchOpen(true);
    }
  };

  const info = data ? wmoInfo(data.current.weatherCode, lang) : null;
  const allMin = data ? Math.min(...data.daily.map((d) => d.min)) : 0;
  const allMax = data ? Math.max(...data.daily.map((d) => d.max)) : 1;
  const rangeSpan = Math.max(1, allMax - allMin);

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
          <MapPin size={12} color={theme.accentColor} style={{ flexShrink: 0 }} />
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
            {location.name}
          </span>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
          <div style={{ display: 'inline-flex', background: theme.rowAlt, borderRadius: 6, padding: 2, gap: 2 }}>
            {(['summary', 'details'] as const).map((k) => {
              const active = tab === k;
              return (
                <button
                  key={k}
                  type="button"
                  onClick={() => setTab(k)}
                  style={{
                    height: 20,
                    padding: '0 7px',
                    borderRadius: 4,
                    border: 'none',
                    background: active ? rgbaFromHex(theme.accentColor, 0.2) : 'transparent',
                    color: active ? theme.accentColor : theme.textMuted,
                    fontSize: 9.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {k === 'summary' ? tr('Summary') : tr('Details')}
                </button>
              );
            })}
          </div>
          <button type="button" title={tr('Search city...')} onClick={() => setSearchOpen((o) => !o)} style={iconBtnStyle}>
            {searchOpen ? <X size={12} /> : <Search size={12} />}
          </button>
          <button type="button" title={tr('Use my location')} onClick={handleUseGps} style={iconBtnStyle}>
            <LocateFixed size={12} />
          </button>
          <button type="button" title={tr('Retry')} onClick={() => fetchWeather(location)} style={iconBtnStyle}>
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

      {/* Content */}
      {!data && loading ? (
        <div style={{ flex: 1, display: 'grid', placeItems: 'center', fontSize: 12, color: theme.textMuted }}>
          {tr('Loading...')}
        </div>
      ) : error && !data ? (
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 6, color: theme.textMuted, fontSize: 12 }}>
          <span>{error}</span>
          <button
            type="button"
            onClick={() => fetchWeather(location)}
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
      ) : data ? (
        tab === 'summary' ? (
          <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 8, minHeight: 0 }}>
            {/* Current hero */}
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                <WeatherIcon code={data.current.weatherCode} size={32} color={theme.accentColor} />
                <div>
                  <div className="tabular" style={{ fontSize: 'clamp(22px, 6vw, 30px)', fontWeight: 800, lineHeight: 1, color: theme.textPrimary }}>
                    {data.current.temp}°C
                  </div>
                  <div style={{ fontSize: 11, color: theme.textSecondary, marginTop: 2 }}>{info?.label}</div>
                </div>
              </div>
              <div style={{ textAlign: 'right', fontSize: 10.5, color: theme.textMuted, lineHeight: 1.45 }}>
                <div>
                  {tr('Feels like')}: <strong style={{ color: theme.textPrimary }}>{data.current.feelsLike}°</strong>
                </div>
                <div className="tabular">
                  ↑{data.today.max}° &nbsp; ↓{data.today.min}°
                </div>
              </div>
            </div>

            {/* Key metrics strip */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: 5 }}>
              {[
                { icon: Droplets, label: tr('Humidity'), value: `%${data.current.humidity}` },
                { icon: Wind, label: tr('Wind'), value: `${data.current.windSpeed} km/s` },
                { icon: CloudRain, label: tr('Precipitation'), value: `%${data.today.precipProb}` },
              ].map((m) => {
                const Icon = m.icon;
                return (
                  <div
                    key={m.label}
                    style={{
                      borderRadius: 7,
                      background: theme.rowAlt,
                      padding: '6px 5px',
                      display: 'flex',
                      flexDirection: 'column',
                      alignItems: 'center',
                      gap: 2,
                      minWidth: 0,
                    }}
                  >
                    <Icon size={12} color={theme.accentColor} />
                    <span className="tabular" style={{ fontSize: 11, fontWeight: 700, color: theme.textPrimary, whiteSpace: 'nowrap' }}>
                      {m.value}
                    </span>
                    <span style={{ fontSize: 9, color: theme.textMuted, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis', maxWidth: '100%' }}>
                      {m.label}
                    </span>
                  </div>
                );
              })}
            </div>

            {/* Hourly next 12h */}
            <div style={{ display: 'flex', gap: 5, overflowX: 'auto', paddingBottom: 2 }}>
              {data.hourly.map((h, i) => (
                <div
                  key={`${h.time}-${i}`}
                  style={{
                    minWidth: 44,
                    borderRadius: 7,
                    background: i === 0 ? rgbaFromHex(theme.accentColor, 0.14) : theme.rowAlt,
                    border: `1px solid ${i === 0 ? rgbaFromHex(theme.accentColor, 0.35) : 'transparent'}`,
                    padding: '5px 4px',
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    gap: 3,
                    flexShrink: 0,
                  }}
                >
                  <span className="tabular" style={{ fontSize: 9.5, color: theme.textMuted }}>{h.time}</span>
                  <WeatherIcon code={h.code} size={14} color={theme.textPrimary} />
                  <span className="tabular" style={{ fontSize: 11, fontWeight: 700, color: theme.textPrimary }}>{h.temp}°</span>
                  {h.precipProb > 0 && (
                    <span className="tabular" style={{ fontSize: 8.5, color: theme.accentColor }}>%{h.precipProb}</span>
                  )}
                </div>
              ))}
            </div>
          </div>
        ) : (
          <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 8, minHeight: 0, overflowY: 'auto' }}>
            {/* Detailed current metrics */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(105px, 1fr))', gap: 5 }}>
              {[
                { icon: Gauge, label: tr('Pressure'), value: `${data.current.pressure} hPa` },
                { icon: Wind, label: tr('Wind'), value: `${data.current.windSpeed} km/s ${windCompass(data.current.windDir, lang)}` },
                { icon: Cloud, label: tr('Cloud cover'), value: `%${data.current.cloudCover}` },
                { icon: Sun, label: tr('UV Index'), value: `${data.today.uvMax.toFixed(1)}` },
                { icon: Sunrise, label: tr('Sunrise'), value: data.today.sunrise },
                { icon: Sunset, label: tr('Sunset'), value: data.today.sunset },
              ].map((m) => {
                const Icon = m.icon;
                return (
                  <div
                    key={m.label}
                    style={{
                      borderRadius: 7,
                      background: theme.rowAlt,
                      padding: '6px 8px',
                      display: 'flex',
                      alignItems: 'center',
                      gap: 6,
                    }}
                  >
                    <Icon size={13} color={theme.accentColor} style={{ flexShrink: 0 }} />
                    <div style={{ minWidth: 0 }}>
                      <div style={{ fontSize: 9, color: theme.textMuted }}>{m.label}</div>
                      <div className="tabular" style={{ fontSize: 11, fontWeight: 700, color: theme.textPrimary, whiteSpace: 'nowrap' }}>
                        {m.value}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* 7-day forecast */}
            <div style={{ fontSize: 9.5, fontWeight: 700, letterSpacing: '0.1em', color: theme.textMuted, textTransform: 'uppercase' }}>
              {tr('7-Day Forecast')}
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              {data.daily.map((d, idx) => {
                const leftPct = ((d.min - allMin) / rangeSpan) * 100;
                const widthPct = Math.max(8, ((d.max - d.min) / rangeSpan) * 100);
                return (
                  <div
                    key={d.date}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 8,
                      padding: '4px 6px',
                      borderRadius: 6,
                      background: idx === 0 ? rgbaFromHex(theme.accentColor, 0.1) : theme.rowAlt,
                      fontSize: 11,
                    }}
                  >
                    <span style={{ width: 34, fontWeight: idx === 0 ? 700 : 600, color: theme.textPrimary }}>
                      {idx === 0 ? tr('Today') : formatDayShort(d.date, lang)}
                    </span>
                    <WeatherIcon code={d.code} size={14} color={theme.accentColor} />
                    <span className="tabular" style={{ width: 28, fontSize: 9.5, color: theme.accentColor, textAlign: 'right' }}>
                      {d.precipProb > 0 ? `%${d.precipProb}` : ''}
                    </span>
                    <span className="tabular" style={{ width: 24, textAlign: 'right', color: theme.textMuted }}>
                      {d.min}°
                    </span>
                    <div style={{ flex: 1, height: 5, borderRadius: 999, background: rgbaFromHex(theme.textPrimary, 0.1), position: 'relative', overflow: 'hidden' }}>
                      <div
                        style={{
                          position: 'absolute',
                          top: 0,
                          bottom: 0,
                          left: `${leftPct}%`,
                          width: `${widthPct}%`,
                          borderRadius: 999,
                          background: theme.accentColor,
                        }}
                      />
                    </div>
                    <span className="tabular" style={{ width: 24, fontWeight: 700, color: theme.textPrimary }}>
                      {d.max}°
                    </span>
                  </div>
                );
              })}
            </div>
          </div>
        )
      ) : null}
    </div>
  );
};
