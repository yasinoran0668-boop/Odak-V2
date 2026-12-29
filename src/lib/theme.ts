import { ThemeMode } from './types';

export interface ThemePalette {
  mode: ThemeMode;
  isSystem: boolean;
  isOcean: boolean;
  pageBg: string;
  cardBg: string;
  cardBorder: string;
  cardBorderHover: string;
  specularGlint: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  subCardBg: string;
  subCardHover: string;
  dangerBg: string;
  dangerBgHover: string;
  successBg: string;
  successBgHover: string;
  buttonBg: string;
  buttonBgHover: string;
  buttonFg: string;
  onAccentFg: string;
  onDangerFg: string;
  rowAlt: string;
  livePillBg: string;
  livePillBorder: string;
  accentColor: string;
  flipCardBg: string;
  flipTextColor: string;
}

function hexToRgb(hex: string): { r: number; g: number; b: number } {
  const clean = hex.replace('#', '');
  const full = clean.length === 3 ? clean.split('').map((c) => c + c).join('') : clean.padEnd(6, '0').slice(0, 6);
  const num = parseInt(full, 16);
  return { r: (num >> 16) & 255, g: (num >> 8) & 255, b: num & 255 };
}

export function safeHexColor(raw: string): string {
  const t = (raw || '').trim();
  return /^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})$/.test(t) ? t : '#00E599';
}

export function rgbaFromHex(hex: string, alpha: number): string {
  const { r, g, b } = hexToRgb(safeHexColor(hex));
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

export function buildTheme(mode: ThemeMode, accentInput: string, translucency = 0.88): ThemePalette {
  const accent = safeHexColor(accentInput);
  const { r, g, b } = hexToRgb(accent);
  const lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
  const onAccentFg = lum > 0.55 ? '#0A0A0A' : '#FFFFFF';
  const alpha = Math.max(0.2, Math.min(1, translucency || 0.88));
  const isSystem = mode === 'system';
  const isOcean = mode === 'ocean';

  if (isSystem) {
    return {
      mode,
      isSystem: true,
      isOcean: false,
      pageBg: 'radial-gradient(circle at 20% 20%, #e2e8f0, #f1f5f9 60%, #e5e7eb)',
      cardBg: `rgba(255, 255, 255, ${alpha})`,
      cardBorder: 'rgba(15, 23, 42, 0.12)',
      cardBorderHover: 'rgba(15, 23, 42, 0.25)',
      specularGlint: `rgba(${r}, ${g}, ${b}, 0.35)`,
      textPrimary: '#0F172A',
      textSecondary: 'rgba(15, 23, 42, 0.72)',
      textMuted: 'rgba(15, 23, 42, 0.48)',
      subCardBg: 'rgba(248, 250, 252, 0.95)',
      subCardHover: `rgba(${r}, ${g}, ${b}, 0.12)`,
      dangerBg: 'rgba(220, 38, 38, 0.9)',
      dangerBgHover: 'rgba(185, 28, 28, 0.95)',
      successBg: `rgba(${r}, ${g}, ${b}, 0.88)`,
      successBgHover: `rgba(${r}, ${g}, ${b}, 0.96)`,
      buttonBg: 'rgba(15, 23, 42, 0.07)',
      buttonBgHover: 'rgba(15, 23, 42, 0.13)',
      buttonFg: '#0F172A',
      onAccentFg,
      onDangerFg: '#FFFFFF',
      rowAlt: 'rgba(15, 23, 42, 0.06)',
      livePillBg: `rgba(${r}, ${g}, ${b}, 0.14)`,
      livePillBorder: `rgba(${r}, ${g}, ${b}, 0.35)`,
      accentColor: accent,
      flipCardBg: '#1e293b',
      flipTextColor: '#f8fafc',
    };
  }

  if (isOcean) {
    return {
      mode,
      isSystem: false,
      isOcean: true,
      pageBg: 'radial-gradient(ellipse at 50% 100%, rgba(13, 140, 166, 0.32), #070d1f 55%, #040814)',
      cardBg: `rgba(11, 19, 48, ${alpha})`,
      cardBorder: 'rgba(140, 178, 255, 0.18)',
      cardBorderHover: 'rgba(89, 178, 255, 0.55)',
      specularGlint: 'rgba(140, 217, 255, 0.6)',
      textPrimary: '#EAF1FF',
      textSecondary: '#A9B8D6',
      textMuted: '#6F82A8',
      subCardBg: 'rgba(178, 204, 255, 0.07)',
      subCardHover: 'rgba(102, 166, 255, 0.18)',
      dangerBg: 'rgba(204, 51, 51, 0.82)',
      dangerBgHover: 'rgba(230, 76, 76, 0.92)',
      successBg: `rgba(${r}, ${g}, ${b}, 0.82)`,
      successBgHover: `rgba(${r}, ${g}, ${b}, 0.96)`,
      buttonBg: 'rgba(178, 204, 255, 0.09)',
      buttonBgHover: 'rgba(178, 204, 255, 0.17)',
      buttonFg: '#FFFFFF',
      onAccentFg,
      onDangerFg: '#FFFFFF',
      rowAlt: 'rgba(178, 204, 255, 0.06)',
      livePillBg: `rgba(${r}, ${g}, ${b}, 0.12)`,
      livePillBorder: `rgba(${r}, ${g}, ${b}, 0.3)`,
      accentColor: accent,
      flipCardBg: 'rgba(16, 30, 68, 0.92)',
      flipTextColor: '#EAF1FF',
    };
  }

  // Obsidian (default)
  return {
    mode: 'obsidian',
    isSystem: false,
    isOcean: false,
    pageBg: 'radial-gradient(ellipse at 50% 0%, #141417 0%, #070709 65%, #000000 100%)',
    cardBg: `rgba(8, 8, 10, ${alpha})`,
    cardBorder: 'rgba(255, 255, 255, 0.09)',
    cardBorderHover: 'rgba(255, 255, 255, 0.18)',
    specularGlint: 'rgba(255, 255, 255, 0.45)',
    textPrimary: '#EDEDED',
    textSecondary: '#A1A1AA',
    textMuted: '#71717A',
    subCardBg: 'rgba(15, 15, 17, 0.88)',
    subCardHover: 'rgba(30, 30, 32, 0.96)',
    dangerBg: 'rgba(204, 51, 51, 0.8)',
    dangerBgHover: 'rgba(230, 76, 76, 0.92)',
    successBg: `rgba(${r}, ${g}, ${b}, 0.82)`,
    successBgHover: `rgba(${r}, ${g}, ${b}, 0.96)`,
    buttonBg: 'rgba(30, 30, 32, 0.8)',
    buttonBgHover: 'rgba(51, 51, 54, 0.9)',
    buttonFg: '#FFFFFF',
    onAccentFg,
    onDangerFg: '#FFFFFF',
    rowAlt: 'rgba(255, 255, 255, 0.045)',
    livePillBg: `rgba(${r}, ${g}, ${b}, 0.12)`,
    livePillBorder: `rgba(${r}, ${g}, ${b}, 0.3)`,
    accentColor: accent,
    flipCardBg: '#222226',
    flipTextColor: '#FFFFFF',
  };
}

export const ACCENT_PRESETS = [
  { name: 'Emerald', hex: '#00E599' },
  { name: 'Cyan', hex: '#50E3C2' },
  { name: 'Blue', hex: '#0070F3' },
  { name: 'Purple', hex: '#7928CA' },
  { name: 'Amber', hex: '#F5A623' },
  { name: 'Crimson', hex: '#FF0080' },
  { name: 'White', hex: '#FFFFFF' },
];
