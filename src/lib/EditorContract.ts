export function isBlockSeparator(character: string): boolean {
  return character === '\u2028' || character === '\u2029' || character === '\n';
}

export function visualBlockRange(plainText: string, selectionStart: number, selectionEnd: number): { start: number; end: number } {
  const text = plainText || '';
  let start = Math.max(0, Math.min(text.length, selectionStart));
  let end = Math.max(start, Math.min(text.length, selectionEnd));
  while (start > 0 && !isBlockSeparator(text.charAt(start - 1))) {
    start -= 1;
  }
  while (end < text.length && !isBlockSeparator(text.charAt(end))) {
    end += 1;
  }
  return { start, end };
}

export function withBlockMarker(markdown: string, marker: string): string {
  const source = (markdown || '').replace(/\r\n/g, '\n').replace(/\n+$/, '');
  return source
    .split('\n')
    .map((line) => (line.trim().length === 0 ? line : `${marker}${line}`))
    .join('\n');
}

export function toggleBlockMarker(text: string, selectionStart: number, selectionEnd: number, marker: string): { next: string; start: number; end: number } {
  const range = visualBlockRange(text, selectionStart, selectionEnd);
  const block = text.slice(range.start, range.end);
  const lines = block.split('\n');
  const escaped = marker.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const prefixRe = new RegExp(`^\\s*${escaped}`);
  const allMarked = lines.every((l) => !l.trim() || prefixRe.test(l));
  const updated = lines
    .map((l) => {
      if (!l.trim()) return l;
      if (allMarked) return l.replace(prefixRe, '');
      return prefixRe.test(l) ? l : `${marker}${l}`;
    })
    .join('\n');
  const next = text.slice(0, range.start) + updated + text.slice(range.end);
  return { next, start: range.start, end: range.start + updated.length };
}
