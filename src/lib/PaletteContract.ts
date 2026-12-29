export interface PaletteEntry {
  paper: string;
  dash: string;
  ink: string;
}

export function defaultPalette(): PaletteEntry[] {
  return [
    { paper: '#fce795', dash: '#e0ad08', ink: '#3a3008' },
    { paper: '#fbcfa6', dash: '#e2762a', ink: '#422413' },
    { paper: '#fac4d1', dash: '#dc4570', ink: '#40161f' },
    { paper: '#d9c7fa', dash: '#7c4dee', ink: '#2a1b44' },
    { paper: '#beddfa', dash: '#2280d6', ink: '#13293a' },
    { paper: '#b4e8d0', dash: '#0e9b6e', ink: '#0f2e23' },
    { paper: '#e3d3b4', dash: '#a37b3c', ink: '#372c18' },
    { paper: '#cbd6e2', dash: '#4e6579', ink: '#1a242e' },
  ];
}

export function hexColour(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const source = value.trim().toLowerCase();
  if (/^#[0-9a-f]{6}$/.test(source)) return source;
  if (/^#[0-9a-f]{8}$/.test(source)) return `#${source.slice(3)}`;
  if (/^#[0-9a-f]{3}$/.test(source)) {
    return `#${source[1]}${source[1]}${source[2]}${source[2]}${source[3]}${source[3]}`;
  }
  return null;
}

function component(value: number): string {
  const hex = Math.max(0, Math.min(255, Math.round(value))).toString(16);
  return hex.length === 1 ? `0${hex}` : hex;
}

export function darken(colour: string, amount: number): string {
  const normalized = hexColour(colour) || '#fce795';
  const factor = Math.max(0, Math.min(1, amount));
  const r = Math.round(parseInt(normalized.slice(1, 3), 16) * factor);
  const g = Math.round(parseInt(normalized.slice(3, 5), 16) * factor);
  const b = Math.round(parseInt(normalized.slice(5, 7), 16) * factor);
  return `#${component(r)}${component(g)}${component(b)}`;
}

function linearChannel(channel: number): number {
  const n = Math.max(0, Math.min(255, channel)) / 255;
  return n <= 0.04045 ? n / 12.92 : Math.pow((n + 0.055) / 1.055, 2.4);
}

export function relativeLuminance(colour: string): number {
  const normalized = hexColour(colour);
  if (!normalized) return 0;
  const r = linearChannel(parseInt(normalized.slice(1, 3), 16));
  const g = linearChannel(parseInt(normalized.slice(3, 5), 16));
  const b = linearChannel(parseInt(normalized.slice(5, 7), 16));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrastRatio(first: string, second: string): number {
  const l1 = relativeLuminance(first);
  const l2 = relativeLuminance(second);
  const lighter = Math.max(l1, l2);
  const darker = Math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

export function inkFor(paper: string): string {
  const darkInk = '#201d1a';
  const lightInk = '#faf8f5';
  return contrastRatio(darkInk, paper) >= contrastRatio(lightInk, paper) ? darkInk : lightInk;
}

export function readableInk(paper: string, preferredInk: string, fallbackInk: string): string {
  const fallback = hexColour(fallbackInk) || inkFor(paper);
  const preferred = hexColour(preferredInk);
  return preferred && contrastRatio(preferred, paper) >= 4.5 ? preferred : fallback;
}

export function entryAt(palette: PaletteEntry[], index: number): PaletteEntry {
  const list = palette.length > 0 ? palette : defaultPalette();
  return list[((index % list.length) + list.length) % list.length];
}

export function stickColour(paper: string): string {
  return darken(paper, 0.925);
}

export function spineColour(paper: string): string {
  return darken(paper, 0.875);
}

export function perforationColour(paper: string): string {
  return darken(paper, 0.74);
}
