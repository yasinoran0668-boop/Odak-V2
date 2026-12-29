import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  AlignJustify,
  Archive,
  ArchiveRestore,
  ArrowRight,
  Bold,
  CheckSquare,
  Columns2,
  Download,
  Edit3,
  Eye,
  FolderOpen,
  GripVertical,
  Italic,
  Plus,
  Quote,
  Trash2,
  Undo2,
  X,
} from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import {
  defaultPalette,
  entryAt,
  inkFor,
  perforationColour,
  readableInk,
  spineColour,
  stickColour,
} from '../lib/PaletteContract';
import {
  ArchiveRetention,
  NotyNote,
  createNote,
  findNote,
  loadNotyNotes,
  loadNotyRetention,
  retentionMsFor,
  saveNotyNotes,
  saveNotyRetention,
  withArchived,
  withBody,
  withColor,
  withOrder,
  withRestored,
  withRuled,
  withTitle,
  withToggledMarkdownChecklist,
  withoutArchived,
  withoutExpiredArchived,
  withoutNote,
} from '../lib/NoteStore';
import { toggleBlockMarker } from '../lib/EditorContract';
import { addIntentionTasks } from '../lib/intentionsStore';
import { SYNC_EVENTS } from '../lib/syncEvents';
import { MarkdownView } from './MarkdownView';

interface NotyDeckProps {
  lang: 'tr' | 'en';
  compact?: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onConvertToTasks?: (text: string, remaining: string) => void;
}

const PALETTE = defaultPalette();

const RETENTION_OPTIONS: { code: ArchiveRetention; labelKey: string }[] = [
  { code: 'never', labelKey: 'Keep forever' },
  { code: '30m', labelKey: '30 minutes' },
  { code: '1d', labelKey: '1 day' },
  { code: '7d', labelKey: '7 days' },
  { code: '30d', labelKey: '30 days' },
];

function makeId(): string {
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 7)}`;
}

function formatArchiveDate(iso: string | null, lang: 'tr' | 'en', fallback: string): string {
  if (!iso) return fallback;
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return fallback;
  try {
    return new Intl.DateTimeFormat(lang === 'tr' ? 'tr-TR' : 'en-US', {
      day: '2-digit',
      month: 'short',
      hour: '2-digit',
      minute: '2-digit',
    }).format(d);
  } catch {
    return fallback;
  }
}

export const NotyDeck: React.FC<NotyDeckProps> = ({
  lang,
  compact: compactProp = false,
  theme,
  tr,
  onConvertToTasks,
}) => {
  const [isNarrow, setIsNarrow] = useState<boolean>(() =>
    typeof window !== 'undefined' ? window.innerWidth <= 600 : false
  );
  useEffect(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return;
    const mq = window.matchMedia('(max-width: 600px)');
    const onChange = () => setIsNarrow(mq.matches);
    onChange();
    mq.addEventListener?.('change', onChange);
    return () => mq.removeEventListener?.('change', onChange);
  }, []);
  const compact = compactProp || isNarrow;

  const [retention, setRetention] = useState<ArchiveRetention>(() => loadNotyRetention());
  const [notes, setNotes] = useState<NotyNote[]>(() => {
    const loaded = loadNotyNotes(lang);
    const ms = retentionMsFor(loadNotyRetention());
    return withoutExpiredArchived(loaded, Date.now(), ms);
  });
  const [selectedId, setSelectedId] = useState<string>(() => {
    const firstActive = notes.find((n) => !n.archived);
    return firstActive ? firstActive.id : '';
  });
  const [editMode, setEditMode] = useState<'edit' | 'split' | 'preview'>(compact ? 'edit' : 'split');
  useEffect(() => {
    if (compact && editMode === 'split') setEditMode('edit');
  }, [compact, editMode]);
  const [archiveOpen, setArchiveOpen] = useState(false);
  const [clearConfirmOpen, setClearConfirmOpen] = useState(false);
  const [archiveHover, setArchiveHover] = useState(false);
  const [undoArchiveId, setUndoArchiveId] = useState<string | null>(null);
  const [intentionNotice, setIntentionNotice] = useState<string>('');
  const [savedVisible, setSavedVisible] = useState(true);
  const [hasSelection, setHasSelection] = useState(false);
  const [draggedId, setDraggedId] = useState<string | null>(null);
  const [dragOverId, setDragOverId] = useState<string | null>(null);

  const editorRef = useRef<HTMLTextAreaElement>(null);
  const undoTimerRef = useRef<number | null>(null);
  const noticeTimerRef = useRef<number | null>(null);
  const savedTimerRef = useRef<number | null>(null);

  const activeNotes = useMemo(() => notes.filter((n) => !n.archived), [notes]);
  const archivedNotes = useMemo(
    () =>
      notes
        .filter((n) => n.archived)
        .slice()
        .sort((a, b) => {
          const ta = a.archivedAt ? Date.parse(a.archivedAt) : 0;
          const tb = b.archivedAt ? Date.parse(b.archivedAt) : 0;
          return tb - ta;
        }),
    [notes]
  );

  const selectedNote = useMemo(() => {
    const n = findNote(notes, selectedId);
    return n && !n.archived ? n : null;
  }, [notes, selectedId]);

  // Persist notes and retention
  useEffect(() => {
    saveNotyNotes(notes);
  }, [notes]);

  useEffect(() => {
    saveNotyRetention(retention);
  }, [retention]);

  // Reload notes & retention when cloud sync hydrates new data from another device
  useEffect(() => {
    const onNotesHydrated = () => {
      const fresh = loadNotyNotes(lang);
      setNotes((prev) => (JSON.stringify(prev) === JSON.stringify(fresh) ? prev : fresh));
    };
    const onSettingsHydrated = () => {
      setRetention(loadNotyRetention());
    };
    window.addEventListener(SYNC_EVENTS.NOTES_HYDRATED, onNotesHydrated);
    window.addEventListener(SYNC_EVENTS.SETTINGS_HYDRATED, onSettingsHydrated);
    return () => {
      window.removeEventListener(SYNC_EVENTS.NOTES_HYDRATED, onNotesHydrated);
      window.removeEventListener(SYNC_EVENTS.SETTINGS_HYDRATED, onSettingsHydrated);
    };
  }, [lang]);

  // Periodic archive auto-expiry (every 60s + on retention change)
  useEffect(() => {
    const runExpiry = () => {
      const ms = retentionMsFor(retention);
      if (ms <= 0) return;
      setNotes((prev) => {
        const next = withoutExpiredArchived(prev, Date.now(), ms);
        return next.length === prev.length ? prev : next;
      });
    };
    runExpiry();
    const timer = window.setInterval(runExpiry, 60000);
    return () => window.clearInterval(timer);
  }, [retention]);

  useEffect(() => {
    return () => {
      if (undoTimerRef.current) window.clearTimeout(undoTimerRef.current);
      if (noticeTimerRef.current) window.clearTimeout(noticeTimerRef.current);
      if (savedTimerRef.current) window.clearTimeout(savedTimerRef.current);
    };
  }, []);

  // Ensure valid selection when active notes change
  useEffect(() => {
    if (selectedId && !activeNotes.some((n) => n.id === selectedId)) {
      setSelectedId(activeNotes[0]?.id || '');
    }
  }, [activeNotes, selectedId]);

  const pulseSaved = () => {
    setSavedVisible(true);
    if (savedTimerRef.current) window.clearTimeout(savedTimerRef.current);
    savedTimerRef.current = window.setTimeout(() => setSavedVisible(true), 400);
  };

  const handleCreateNote = () => {
    const created = createNote(activeNotes, makeId(), PALETTE.length, tr('Untitled note'));
    setNotes((prev) => [...prev, created]);
    setSelectedId(created.id);
    setArchiveOpen(false);
    setClearConfirmOpen(false);
    window.requestAnimationFrame(() => editorRef.current?.focus());
  };

  const handleBodyChange = (val: string) => {
    if (!selectedNote) return;
    setNotes((prev) => withBody(prev, selectedNote.id, val));
    pulseSaved();
  };

  const handleTitleChange = (val: string) => {
    if (!selectedNote) return;
    setNotes((prev) => withTitle(prev, selectedNote.id, val, tr('Untitled note')));
    pulseSaved();
  };

  const handleColorSelect = (colorIdx: number) => {
    if (!selectedNote) return;
    setNotes((prev) => withColor(prev, selectedNote.id, colorIdx));
  };

  const handleToggleRuled = () => {
    if (!selectedNote) return;
    setNotes((prev) => withRuled(prev, selectedNote.id, !selectedNote.ruled));
  };

  const handleArchiveNote = (id: string) => {
    const iso = new Date().toISOString();
    setNotes((prev) => withArchived(prev, id, iso));
    setUndoArchiveId(id);
    if (undoTimerRef.current) window.clearTimeout(undoTimerRef.current);
    undoTimerRef.current = window.setTimeout(() => {
      setUndoArchiveId(null);
    }, 10000);
    setHasSelection(false);
  };

  const handleUndoArchive = () => {
    if (!undoArchiveId) return;
    const targetId = undoArchiveId;
    setNotes((prev) => withRestored(prev, targetId));
    setSelectedId(targetId);
    setUndoArchiveId(null);
    if (undoTimerRef.current) window.clearTimeout(undoTimerRef.current);
  };

  const handleRestoreNote = (id: string) => {
    setNotes((prev) => withRestored(prev, id));
    setSelectedId(id);
    setArchiveOpen(false);
    setClearConfirmOpen(false);
  };

  const handleDeletePermanent = (id: string) => {
    setNotes((prev) => withoutNote(prev, id));
  };

  const handleClearArchive = () => {
    setNotes((prev) => withoutArchived(prev));
    setClearConfirmOpen(false);
  };

  const handleStickDrop = (targetId: string) => {
    if (!draggedId || draggedId === targetId) {
      setDraggedId(null);
      setDragOverId(null);
      return;
    }
    const ids = activeNotes.map((n) => n.id);
    const fromIdx = ids.indexOf(draggedId);
    const toIdx = ids.indexOf(targetId);
    if (fromIdx === -1 || toIdx === -1) {
      setDraggedId(null);
      setDragOverId(null);
      return;
    }
    const reordered = ids.slice();
    const [moved] = reordered.splice(fromIdx, 1);
    reordered.splice(toIdx, 0, moved);
    setNotes((prev) => withOrder(prev, reordered));
    setDraggedId(null);
    setDragOverId(null);
  };

  const syncSelection = () => {
    const el = editorRef.current;
    setHasSelection(Boolean(el && el.selectionStart !== el.selectionEnd));
  };

  const applyInlineFormat = (marker: '**' | '*') => {
    const el = editorRef.current;
    if (!el || !selectedNote) return;
    const start = el.selectionStart;
    const end = el.selectionEnd;
    const body = selectedNote.body || '';
    const sel = body.slice(start, end);
    const alreadyWrapped = sel.startsWith(marker) && sel.endsWith(marker) && sel.length >= marker.length * 2;
    const replacement = alreadyWrapped
      ? sel.slice(marker.length, sel.length - marker.length)
      : `${marker}${sel || (marker === '**' ? tr('Bold') : tr('Italic'))}${marker}`;
    const next = body.slice(0, start) + replacement + body.slice(end);
    handleBodyChange(next);
    window.requestAnimationFrame(() => {
      el.focus();
      el.setSelectionRange(start, start + replacement.length);
      syncSelection();
    });
  };

  const applyBlockFormat = (marker: '> ' | '- [ ] ') => {
    const el = editorRef.current;
    if (!el || !selectedNote) return;
    const res = toggleBlockMarker(selectedNote.body || '', el.selectionStart, el.selectionEnd, marker);
    handleBodyChange(res.next);
    window.requestAnimationFrame(() => {
      el.focus();
      el.setSelectionRange(res.start, res.end);
      syncSelection();
    });
  };

  const handleToggleChecklistByLine = (lineIndex: number) => {
    if (!selectedNote) return;
    const lines = (selectedNote.body || '').replace(/\r\n?/g, '\n').split('\n');
    let taskIndex = -1;
    let matched = false;
    for (let i = 0; i < lines.length; i++) {
      if (/^\s*[-*+]\s+\[[ xX]\]/.test(lines[i])) {
        taskIndex += 1;
        if (i === lineIndex) {
          matched = true;
          break;
        }
      }
    }
    if (matched && taskIndex >= 0) {
      setNotes((prev) => withToggledMarkdownChecklist(prev, selectedNote.id, taskIndex));
    }
  };

  const handleExportNote = () => {
    if (!selectedNote) return;
    const title = selectedNote.title.trim() || tr('Untitled note');
    const content = `# ${title}\n\n${selectedNote.body || ''}`.trim() + '\n';
    const blob = new Blob([content], { type: 'text/markdown;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${title.replace(/[^\w\-ğüşöçıİĞÜŞÖÇ]+/g, '_') || 'note'}.md`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const handleConvert = () => {
    if (!selectedNote) return;
    const el = editorRef.current;
    const body = selectedNote.body || '';
    const hasSel = el && el.selectionStart !== el.selectionEnd;
    const picked = hasSel && el ? body.slice(el.selectionStart, el.selectionEnd) : body;
    const remaining =
      hasSel && el ? (body.slice(0, el.selectionStart) + body.slice(el.selectionEnd)).trim() : '';
    if (!picked.trim()) return;
    if (onConvertToTasks) {
      onConvertToTasks(picked, remaining);
    } else {
      const count = addIntentionTasks(picked);
      if (count > 0) {
        setIntentionNotice(tr('Added %1 items to Daily Intention', count));
        if (noticeTimerRef.current) window.clearTimeout(noticeTimerRef.current);
        noticeTimerRef.current = window.setTimeout(() => setIntentionNotice(''), 3500);
      }
    }
    if (hasSel) {
      handleBodyChange(remaining);
    }
  };

  // Build paper-matched ThemePalette for MarkdownView so checklists & quotes use the note's own ink/paper
  const paperEntry = selectedNote ? entryAt(PALETTE, selectedNote.color) : PALETTE[0];
  const paperInk = readableInk(paperEntry.paper, paperEntry.ink, inkFor(paperEntry.paper));
  const paperSpine = spineColour(paperEntry.paper);
  const paperPerf = perforationColour(paperEntry.paper);
  const paperTheme: ThemePalette = useMemo(
    () => ({
      ...theme,
      textPrimary: paperInk,
      textSecondary: rgbaFromHex(paperInk, 0.8),
      textMuted: rgbaFromHex(paperInk, 0.56),
      accentColor: paperEntry.dash,
      onAccentFg: inkFor(paperEntry.dash),
      rowAlt: rgbaFromHex(paperInk, 0.08),
      cardBorder: rgbaFromHex(paperInk, 0.2),
    }),
    [theme, paperInk, paperEntry.dash]
  );

  const ruledBgStyle: React.CSSProperties =
    selectedNote?.ruled
      ? {
          backgroundImage: `repeating-linear-gradient(to bottom, transparent 0px, transparent 27px, ${rgbaFromHex(paperInk, 0.13)} 27px, ${rgbaFromHex(paperInk, 0.13)} 28px)`,
          backgroundAttachment: 'local',
        }
      : {};

  return (
    <div
      style={{
        flex: 1,
        display: 'flex',
        flexDirection: 'column',
        gap: 8,
        minHeight: compact ? 170 : 300,
        position: 'relative',
      }}
    >
      {/* Top deck bar (compact horizontal sticks OR desktop quick actions) */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
        {compact && (
          <div style={{ flex: 1, display: 'flex', gap: 4, overflowX: 'auto', minWidth: 0 }}>
            {activeNotes.map((n) => {
              const e = entryAt(PALETTE, n.color);
              const ink = readableInk(e.paper, e.ink, inkFor(e.paper));
              const active = n.id === selectedNote?.id;
              return (
                <button
                  key={n.id}
                  type="button"
                  onClick={() => {
                    setSelectedId(n.id);
                    setArchiveOpen(false);
                  }}
                  style={{
                    padding: '4px 9px',
                    borderRadius: 6,
                    border: `1.5px solid ${active ? e.dash : rgbaFromHex(ink, 0.18)}`,
                    background: active ? e.paper : stickColour(e.paper),
                    color: ink,
                    fontSize: 10.5,
                    fontWeight: 700,
                    whiteSpace: 'nowrap',
                    cursor: 'pointer',
                    maxWidth: 120,
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {n.title}
                </button>
              );
            })}
          </div>
        )}

        {!compact && (
          <div style={{ flex: 1, display: 'flex', alignItems: 'center', gap: 6, minWidth: 0 }}>
            <button
              type="button"
              onClick={handleCreateNote}
              title={tr('New note')}
              style={{
                height: 28,
                padding: '0 10px',
                borderRadius: 7,
                border: `1px solid ${rgbaFromHex(theme.accentColor, 0.4)}`,
                background: rgbaFromHex(theme.accentColor, 0.14),
                color: theme.accentColor,
                fontSize: 11,
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                cursor: 'pointer',
              }}
            >
              <Plus size={13} />
              {tr('New note')}
            </button>
            <span style={{ fontSize: 10.5, color: theme.textMuted }}>
              {activeNotes.length} {tr('Notes').toLowerCase()}
            </span>
          </div>
        )}

        {compact && (
          <button
            type="button"
            onClick={handleCreateNote}
            title={tr('New note')}
            style={{
              width: 26,
              height: 26,
              borderRadius: 6,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              display: 'grid',
              placeItems: 'center',
              cursor: 'pointer',
            }}
          >
            <Plus size={13} />
          </button>
        )}

        <button
          type="button"
          onClick={() => {
            setArchiveOpen((o) => !o);
            setClearConfirmOpen(false);
          }}
          title={archiveOpen ? tr('Close archive') : tr('Open archive')}
          style={{
            height: compact ? 26 : 28,
            padding: compact ? '0 7px' : '0 10px',
            borderRadius: 7,
            border: `1px solid ${archiveOpen ? theme.accentColor : theme.cardBorder}`,
            background: archiveOpen ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
            color: archiveOpen ? theme.accentColor : theme.textSecondary,
            fontSize: 11,
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 5,
            cursor: 'pointer',
          }}
        >
          <FolderOpen size={13} />
          {!compact && <span>{tr('Archive')}</span>}
          {archivedNotes.length > 0 && (
            <span
              className="tabular"
              style={{
                padding: '1px 5px',
                borderRadius: 999,
                background: archiveOpen ? theme.accentColor : rgbaFromHex(theme.textPrimary, 0.12),
                color: archiveOpen ? theme.onAccentFg : theme.textPrimary,
                fontSize: 9.5,
                fontWeight: 700,
              }}
            >
              {archivedNotes.length}
            </span>
          )}
        </button>
      </div>

      {/* Main area: Archive Drawer OR Shingled Deck + Open Paper Card */}
      {archiveOpen ? (
        <div
          style={{
            flex: 1,
            borderRadius: 10,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            padding: 12,
            display: 'flex',
            flexDirection: 'column',
            gap: 10,
            minHeight: compact ? 150 : 280,
            position: 'relative',
            overflow: 'hidden',
          }}
        >
          {/* Archive Header */}
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 7 }}>
              <Archive size={15} color={theme.accentColor} />
              <span style={{ fontSize: 12.5, fontWeight: 700, color: theme.textPrimary }}>{tr('Archive')}</span>
              <span style={{ fontSize: 11, color: theme.textMuted }}>
                {archivedNotes.length === 0
                  ? tr('No archived notes')
                  : `${archivedNotes.length} ${tr('saved here')}`}
              </span>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
              <label style={{ display: 'inline-flex', alignItems: 'center', gap: 5, fontSize: 10.5, color: theme.textMuted }}>
                {!compact && <span>{tr('Archive retention:')}</span>}
                <select
                  value={retention}
                  onChange={(e) => setRetention(e.target.value as ArchiveRetention)}
                  style={{
                    height: 25,
                    borderRadius: 6,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.subCardBg,
                    color: theme.textPrimary,
                    fontSize: 10.5,
                    padding: '0 6px',
                    cursor: 'pointer',
                  }}
                >
                  {RETENTION_OPTIONS.map((opt) => (
                    <option key={opt.code} value={opt.code}>
                      {tr(opt.labelKey)}
                    </option>
                  ))}
                </select>
              </label>

              {archivedNotes.length > 0 && (
                <button
                  type="button"
                  onClick={() => setClearConfirmOpen(true)}
                  style={{
                    height: 25,
                    padding: '0 9px',
                    borderRadius: 6,
                    border: `1px solid rgba(239,68,68,0.4)`,
                    background: 'rgba(239,68,68,0.12)',
                    color: '#f87171',
                    fontSize: 10.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {tr('Clear archive')}
                </button>
              )}

              <button
                type="button"
                onClick={() => setArchiveOpen(false)}
                title={tr('Close archive')}
                style={{
                  width: 25,
                  height: 25,
                  borderRadius: 6,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.subCardBg,
                  color: theme.textSecondary,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                <X size={13} />
              </button>
            </div>
          </div>

          {/* Archived list */}
          <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 6, minHeight: 0 }}>
            {archivedNotes.length === 0 ? (
              <div
                style={{
                  flex: 1,
                  display: 'flex',
                  flexDirection: 'column',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 4,
                  color: theme.textMuted,
                  padding: 18,
                  textAlign: 'center',
                }}
              >
                <Archive size={22} style={{ opacity: 0.45 }} />
                <div style={{ fontSize: 12.5, fontWeight: 700, color: theme.textSecondary }}>{tr('Nothing in archive')}</div>
                <div style={{ fontSize: 11 }}>{tr('Archived notes can be restored here.')}</div>
              </div>
            ) : (
              archivedNotes.map((n) => {
                const entry = entryAt(PALETTE, n.color);
                return (
                  <div
                    key={n.id}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 10,
                      padding: '8px 10px',
                      borderRadius: 8,
                      background: theme.rowAlt,
                      border: `1px solid ${theme.cardBorder}`,
                    }}
                  >
                    <span
                      style={{
                        width: 10,
                        height: 10,
                        borderRadius: '50%',
                        background: entry.dash,
                        border: `2px solid ${entry.paper}`,
                        flexShrink: 0,
                      }}
                    />
                    <div style={{ flex: 1, minWidth: 0 }}>
                      <div
                        style={{
                          fontSize: 12.5,
                          fontWeight: 700,
                          color: theme.textPrimary,
                          whiteSpace: 'nowrap',
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                        }}
                      >
                        {n.title}
                      </div>
                      <div style={{ fontSize: 10.5, color: theme.textMuted }}>
                        {formatArchiveDate(n.archivedAt, lang, tr('Date unavailable'))}
                      </div>
                    </div>

                    <button
                      type="button"
                      onClick={() => handleRestoreNote(n.id)}
                      title={tr('Restore and open')}
                      style={{
                        height: 26,
                        padding: '0 9px',
                        borderRadius: 6,
                        border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
                        background: rgbaFromHex(theme.accentColor, 0.14),
                        color: theme.accentColor,
                        fontSize: 10.5,
                        fontWeight: 700,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: 4,
                        cursor: 'pointer',
                      }}
                    >
                      <ArchiveRestore size={12} />
                      {!compact && tr('Restore and open')}
                    </button>

                    <button
                      type="button"
                      onClick={() => handleDeletePermanent(n.id)}
                      title={tr('Delete permanently')}
                      style={{
                        width: 26,
                        height: 26,
                        borderRadius: 6,
                        border: '1px solid rgba(239,68,68,0.3)',
                        background: 'rgba(239,68,68,0.1)',
                        color: '#f87171',
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                        flexShrink: 0,
                      }}
                    >
                      <Trash2 size={12} />
                    </button>
                  </div>
                );
              })
            )}
          </div>

          {/* Inline ArchiveConfirmation overlay */}
          {clearConfirmOpen && (
            <div
              style={{
                position: 'absolute',
                inset: 0,
                background: 'rgba(10, 10, 14, 0.78)',
                backdropFilter: 'blur(4px)',
                display: 'grid',
                placeItems: 'center',
                padding: 16,
                zIndex: 10,
              }}
            >
              <div
                style={{
                  maxWidth: 300,
                  width: '100%',
                  borderRadius: 10,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.subCardBg,
                  padding: 16,
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 8,
                  textAlign: 'center',
                }}
              >
                <div style={{ fontSize: 13.5, fontWeight: 700, color: theme.textPrimary }}>
                  {tr('Clear all archived notes?')}
                </div>
                <div style={{ fontSize: 11.5, color: theme.textMuted }}>{tr('This cannot be undone.')}</div>
                <div style={{ display: 'flex', gap: 8, justifyContent: 'center', marginTop: 6 }}>
                  <button
                    type="button"
                    onClick={() => setClearConfirmOpen(false)}
                    style={{
                      padding: '6px 12px',
                      borderRadius: 6,
                      border: `1px solid ${theme.cardBorder}`,
                      background: theme.buttonBg,
                      color: theme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: 600,
                      cursor: 'pointer',
                    }}
                  >
                    {tr('Cancel')}
                  </button>
                  <button
                    type="button"
                    onClick={handleClearArchive}
                    style={{
                      padding: '6px 12px',
                      borderRadius: 6,
                      border: 'none',
                      background: '#dc2626',
                      color: '#ffffff',
                      fontSize: 11.5,
                      fontWeight: 700,
                      cursor: 'pointer',
                    }}
                  >
                    {tr('Clear archive')}
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>
      ) : (
        <div
          style={{
            flex: 1,
            display: 'flex',
            gap: 8,
            minHeight: compact ? 150 : 285,
            minWidth: 0,
          }}
        >
          {/* Left Shingled Vertical Stick Rail (non-compact mode) */}
          {!compact && activeNotes.length > 0 && (
            <div
              style={{
                display: 'flex',
                gap: 4,
                overflowX: 'auto',
                paddingBottom: 2,
                flexShrink: 0,
                maxWidth: selectedNote ? 220 : '100%',
              }}
            >
              {activeNotes.map((n) => {
                const entry = entryAt(PALETTE, n.color);
                const ink = readableInk(entry.paper, entry.ink, inkFor(entry.paper));
                const stickBg = stickColour(entry.paper);
                const isSelected = n.id === selectedNote?.id;
                const isDragOver = dragOverId === n.id && draggedId !== n.id;
                return (
                  <button
                    key={n.id}
                    type="button"
                    draggable
                    onDragStart={() => setDraggedId(n.id)}
                    onDragOver={(e) => {
                      e.preventDefault();
                      setDragOverId(n.id);
                    }}
                    onDragLeave={() => setDragOverId((cur) => (cur === n.id ? null : cur))}
                    onDrop={(e) => {
                      e.preventDefault();
                      handleStickDrop(n.id);
                    }}
                    onDragEnd={() => {
                      setDraggedId(null);
                      setDragOverId(null);
                    }}
                    onClick={() => setSelectedId(n.id)}
                    title={n.title}
                    style={{
                      width: 36,
                      minWidth: 36,
                      borderRadius: 9,
                      border: isDragOver
                        ? `2px dashed ${entry.dash}`
                        : `1.5px solid ${isSelected ? entry.dash : rgbaFromHex(ink, 0.2)}`,
                      background: isSelected ? entry.paper : stickBg,
                      color: ink,
                      display: 'flex',
                      flexDirection: 'column',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      padding: '8px 0',
                      cursor: 'pointer',
                      opacity: draggedId === n.id ? 0.55 : isSelected ? 1 : 0.92,
                      transform: isSelected ? 'translateY(-2px)' : 'none',
                      boxShadow: isSelected
                        ? `0 6px 14px rgba(0,0,0,0.28)`
                        : `0 2px 5px rgba(0,0,0,0.16)`,
                      transition: 'transform 140ms ease, box-shadow 140ms ease, background 140ms ease',
                      overflow: 'hidden',
                    }}
                  >
                    <GripVertical size={11} style={{ opacity: 0.45, flexShrink: 0 }} />
                    <span
                      style={{
                        writingMode: 'vertical-rl',
                        transform: 'rotate(180deg)',
                        fontSize: 10,
                        fontWeight: 800,
                        letterSpacing: '0.1em',
                        textTransform: 'uppercase',
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                        maxHeight: 205,
                        lineHeight: 1,
                      }}
                    >
                      {n.title}
                    </span>
                    <span
                      style={{
                        width: 7,
                        height: 7,
                        borderRadius: '50%',
                        background: entry.dash,
                        flexShrink: 0,
                      }}
                    />
                  </button>
                );
              })}
            </div>
          )}

          {/* Open Paper Card */}
          {selectedNote ? (
            <div
              style={{
                flex: 1,
                minWidth: 0,
                display: 'flex',
                borderRadius: 11,
                background: paperEntry.paper,
                color: paperInk,
                boxShadow: '0 10px 28px rgba(0,0,0,0.28)',
                border: `1px solid ${rgbaFromHex(paperInk, 0.16)}`,
                overflow: 'hidden',
                position: 'relative',
              }}
            >
              {/* Authentic 40px darker left title spine */}
              {!compact && (
                <div
                  style={{
                    width: 40,
                    minWidth: 40,
                    background: paperSpine,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    padding: '12px 0',
                    position: 'relative',
                    flexShrink: 0,
                  }}
                >
                  <span
                    style={{
                      writingMode: 'vertical-rl',
                      transform: 'rotate(180deg)',
                      color: rgbaFromHex(paperInk, 0.78),
                      fontSize: 11,
                      fontWeight: 800,
                      letterSpacing: '0.12em',
                      textTransform: 'uppercase',
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      maxHeight: 230,
                    }}
                  >
                    {selectedNote.title || tr('Untitled note')}
                  </span>

                  {/* Dashed perforation dots (2x6px every 11px) */}
                  <div
                    style={{
                      position: 'absolute',
                      top: 6,
                      bottom: 6,
                      right: 0,
                      width: 2,
                      backgroundImage: `repeating-linear-gradient(to bottom, ${paperPerf} 0px, ${paperPerf} 6px, transparent 6px, transparent 11px)`,
                    }}
                  />
                </div>
              )}

              {/* Paper body column */}
              <div
                style={{
                  flex: 1,
                  minWidth: 0,
                  display: 'flex',
                  flexDirection: 'column',
                  padding: compact ? 8 : 12,
                  gap: 7,
                }}
              >
                {/* Header: inline title + saved stamp + mode switcher + collapse */}
                <div style={{ display: 'flex', alignItems: 'center', gap: 6, minWidth: 0 }}>
                  <input
                    type="text"
                    value={selectedNote.title}
                    maxLength={72}
                    onChange={(e) => handleTitleChange(e.target.value)}
                    placeholder={tr('Untitled note')}
                    style={{
                      flex: 1,
                      minWidth: 0,
                      border: 'none',
                      background: 'transparent',
                      color: paperInk,
                      fontSize: compact ? 13 : 15,
                      fontWeight: 800,
                      outline: 'none',
                      padding: '1px 0',
                    }}
                  />

                  {!compact && savedVisible && (
                    <span
                      style={{
                        fontSize: 10,
                        color: rgbaFromHex(paperInk, 0.56),
                        whiteSpace: 'nowrap',
                        fontWeight: 600,
                      }}
                    >
                      {tr('Saved · just now')}
                    </span>
                  )}

                  <div style={{ display: 'flex', gap: 2 }}>
                    {[
                      { key: 'edit' as const, label: tr('Edit'), icon: Edit3 },
                      ...(!compact ? [{ key: 'split' as const, label: tr('Split'), icon: Columns2 }] : []),
                      { key: 'preview' as const, label: tr('Preview'), icon: Eye },
                    ].map((m) => {
                      const Icon = m.icon;
                      const active = editMode === m.key;
                      return (
                        <button
                          key={m.key}
                          type="button"
                          title={m.label}
                          onClick={() => setEditMode(m.key)}
                          style={{
                            width: 24,
                            height: 24,
                            borderRadius: 6,
                            border: `1px solid ${active ? paperEntry.dash : rgbaFromHex(paperInk, 0.16)}`,
                            background: active ? rgbaFromHex(paperEntry.dash, 0.18) : 'transparent',
                            color: paperInk,
                            display: 'grid',
                            placeItems: 'center',
                            cursor: 'pointer',
                          }}
                        >
                          <Icon size={12} />
                        </button>
                      );
                    })}
                  </div>

                  {!compact && (
                    <button
                      type="button"
                      onClick={() => setSelectedId('')}
                      title={tr('Collapse note')}
                      style={{
                        width: 24,
                        height: 24,
                        borderRadius: 6,
                        border: 'none',
                        background: rgbaFromHex(paperInk, 0.08),
                        color: paperInk,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <X size={13} />
                    </button>
                  )}
                </div>

                {/* Editor / Split / Preview panes */}
                <div
                  style={{
                    flex: 1,
                    minHeight: compact ? 92 : 185,
                    display: 'grid',
                    gridTemplateColumns: editMode === 'split' && !compact ? '1fr 1fr' : '1fr',
                    gap: 8,
                    position: 'relative',
                  }}
                >
                  {(editMode === 'edit' || editMode === 'split') && (
                    <div style={{ position: 'relative', display: 'flex', flexDirection: 'column', minHeight: 0 }}>
                      {/* Selection format bubble (B / I / Quote / Checklist) */}
                      {hasSelection && (
                        <div
                          onMouseDown={(e) => e.preventDefault()}
                          style={{
                            position: 'absolute',
                            top: 4,
                            right: 6,
                            zIndex: 5,
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: 2,
                            padding: '3px 4px',
                            borderRadius: 999,
                            background: paperInk,
                            color: paperEntry.paper,
                            boxShadow: '0 4px 14px rgba(0,0,0,0.28)',
                          }}
                        >
                          <button
                            type="button"
                            title={tr('Bold')}
                            onClick={() => applyInlineFormat('**')}
                            style={{
                              width: 22,
                              height: 22,
                              borderRadius: '50%',
                              border: 'none',
                              background: 'transparent',
                              color: paperEntry.paper,
                              display: 'grid',
                              placeItems: 'center',
                              cursor: 'pointer',
                            }}
                          >
                            <Bold size={12} />
                          </button>
                          <button
                            type="button"
                            title={tr('Italic')}
                            onClick={() => applyInlineFormat('*')}
                            style={{
                              width: 22,
                              height: 22,
                              borderRadius: '50%',
                              border: 'none',
                              background: 'transparent',
                              color: paperEntry.paper,
                              display: 'grid',
                              placeItems: 'center',
                              cursor: 'pointer',
                            }}
                          >
                            <Italic size={12} />
                          </button>
                          <span style={{ width: 1, height: 12, background: rgbaFromHex(paperEntry.paper, 0.25) }} />
                          <button
                            type="button"
                            title={tr('Quote')}
                            onClick={() => applyBlockFormat('> ')}
                            style={{
                              width: 22,
                              height: 22,
                              borderRadius: '50%',
                              border: 'none',
                              background: 'transparent',
                              color: paperEntry.paper,
                              display: 'grid',
                              placeItems: 'center',
                              cursor: 'pointer',
                            }}
                          >
                            <Quote size={12} />
                          </button>
                          <button
                            type="button"
                            title={tr('Checklist')}
                            onClick={() => applyBlockFormat('- [ ] ')}
                            style={{
                              width: 22,
                              height: 22,
                              borderRadius: '50%',
                              border: 'none',
                              background: 'transparent',
                              color: paperEntry.paper,
                              display: 'grid',
                              placeItems: 'center',
                              cursor: 'pointer',
                            }}
                          >
                            <CheckSquare size={12} />
                          </button>
                        </div>
                      )}

                      <textarea
                        ref={editorRef}
                        value={selectedNote.body}
                        onChange={(e) => handleBodyChange(e.target.value)}
                        onSelect={syncSelection}
                        onMouseUp={syncSelection}
                        onKeyUp={syncSelection}
                        onBlur={() => window.setTimeout(() => setHasSelection(false), 120)}
                        placeholder={tr('Start writing…')}
                        style={{
                          width: '100%',
                          height: '100%',
                          minHeight: compact ? 92 : 185,
                          resize: 'none',
                          border: `1px solid ${rgbaFromHex(paperInk, 0.14)}`,
                          borderRadius: 7,
                          backgroundColor: rgbaFromHex(paperInk, 0.03),
                          color: paperInk,
                          padding: '6px 9px',
                          fontSize: 12.5,
                          lineHeight: '28px',
                          outline: 'none',
                          fontFamily: 'inherit',
                          ...ruledBgStyle,
                        }}
                      />
                    </div>
                  )}

                  {(editMode === 'preview' || (editMode === 'split' && !compact)) && (
                    <div
                      style={{
                        borderRadius: 7,
                        border: `1px solid ${rgbaFromHex(paperInk, 0.14)}`,
                        backgroundColor: rgbaFromHex(paperInk, 0.025),
                        padding: '6px 10px',
                        overflowY: 'auto',
                        minHeight: compact ? 92 : 185,
                        ...ruledBgStyle,
                      }}
                    >
                      <MarkdownView
                        source={selectedNote.body}
                        theme={paperTheme}
                        emptyText={tr('Empty note. Switch to Edit or Split to write in Markdown.')}
                        onToggleCheckbox={handleToggleChecklistByLine}
                      />
                    </div>
                  )}
                </div>

                {/* Paper footer: 8 color dots, ruled toggle, turn into tasks, export, archive with hover pill */}
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 8,
                    flexWrap: 'wrap',
                    paddingTop: 2,
                    borderTop: `1px solid ${rgbaFromHex(paperInk, 0.12)}`,
                  }}
                >
                  {/* 8 palette dots */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
                    {PALETTE.map((entry, idx) => {
                      const active = ((selectedNote.color % PALETTE.length) + PALETTE.length) % PALETTE.length === idx;
                      return (
                        <button
                          key={entry.paper}
                          type="button"
                          onClick={() => handleColorSelect(idx)}
                          aria-label={`Color ${idx + 1}`}
                          style={{
                            width: active ? 17 : 13,
                            height: active ? 17 : 13,
                            borderRadius: '50%',
                            background: entry.dash,
                            border: active ? `2.5px solid ${paperInk}` : `1px solid ${rgbaFromHex(paperInk, 0.25)}`,
                            cursor: 'pointer',
                            padding: 0,
                            transition: 'all 120ms ease',
                          }}
                        />
                      );
                    })}

                    <button
                      type="button"
                      onClick={handleToggleRuled}
                      title={tr('Toggle ruled paper')}
                      style={{
                        width: 24,
                        height: 24,
                        marginLeft: 4,
                        borderRadius: 6,
                        border: `1px solid ${selectedNote.ruled ? paperInk : rgbaFromHex(paperInk, 0.2)}`,
                        background: selectedNote.ruled ? rgbaFromHex(paperInk, 0.12) : 'transparent',
                        color: paperInk,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <AlignJustify size={12} />
                    </button>
                  </div>

                  {/* Right actions */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
                    <button
                      type="button"
                      disabled={!selectedNote.body.trim()}
                      onClick={handleConvert}
                      title={tr('Send to Daily Intention')}
                      style={{
                        height: 24,
                        padding: '0 8px',
                        borderRadius: 6,
                        border: 'none',
                        background: paperInk,
                        color: paperEntry.paper,
                        fontSize: 10.5,
                        fontWeight: 700,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: 4,
                        cursor: selectedNote.body.trim() ? 'pointer' : 'not-allowed',
                        opacity: selectedNote.body.trim() ? 1 : 0.4,
                      }}
                    >
                      <ArrowRight size={11} />
                      {!compact && tr('Send to Daily Intention')}
                    </button>

                    {!compact && (
                      <button
                        type="button"
                        onClick={handleExportNote}
                        title={tr('Export MD')}
                        style={{
                          width: 24,
                          height: 24,
                          borderRadius: 6,
                          border: `1px solid ${rgbaFromHex(paperInk, 0.2)}`,
                          background: 'transparent',
                          color: paperInk,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: 'pointer',
                        }}
                      >
                        <Download size={12} />
                      </button>
                    )}

                    {/* Archive icon button revealing "Open archive" pill on hover */}
                    <div
                      onMouseEnter={() => setArchiveHover(true)}
                      onMouseLeave={() => setArchiveHover(false)}
                      style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
                    >
                      {!compact && archiveHover && (
                        <button
                          type="button"
                          onClick={() => {
                            setArchiveOpen(true);
                            setClearConfirmOpen(false);
                          }}
                          style={{
                            height: 24,
                            padding: '0 8px',
                            borderRadius: 999,
                            border: `1px solid ${rgbaFromHex(paperInk, 0.25)}`,
                            background: rgbaFromHex(paperInk, 0.1),
                            color: paperInk,
                            fontSize: 10,
                            fontWeight: 700,
                            cursor: 'pointer',
                            whiteSpace: 'nowrap',
                          }}
                        >
                          {tr('Open archive')}
                        </button>
                      )}
                      <button
                        type="button"
                        onClick={() => handleArchiveNote(selectedNote.id)}
                        title={tr('Archive note')}
                        style={{
                          width: 24,
                          height: 24,
                          borderRadius: 6,
                          border: `1px solid ${rgbaFromHex(paperInk, 0.2)}`,
                          background: 'transparent',
                          color: paperInk,
                          display: 'grid',
                          placeItems: 'center',
                          cursor: 'pointer',
                        }}
                      >
                        <Archive size={12} />
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          ) : activeNotes.length > 0 ? (
            <div
              style={{
                flex: 1,
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fill, minmax(150px, 1fr))',
                gap: 8,
                alignContent: 'start',
                overflowY: 'auto',
              }}
            >
              {activeNotes.map((n) => {
                const e = entryAt(PALETTE, n.color);
                const ink = readableInk(e.paper, e.ink, inkFor(e.paper));
                return (
                  <button
                    key={n.id}
                    type="button"
                    onClick={() => setSelectedId(n.id)}
                    style={{
                      textAlign: 'left',
                      borderRadius: 10,
                      border: `1.5px solid ${rgbaFromHex(ink, 0.16)}`,
                      background: e.paper,
                      color: ink,
                      padding: 10,
                      cursor: 'pointer',
                      display: 'flex',
                      flexDirection: 'column',
                      gap: 4,
                      minHeight: 96,
                      boxShadow: '0 4px 12px rgba(0,0,0,0.18)',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                      <span style={{ width: 8, height: 8, borderRadius: '50%', background: e.dash, flexShrink: 0 }} />
                      <span
                        style={{
                          fontSize: 12,
                          fontWeight: 800,
                          whiteSpace: 'nowrap',
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                        }}
                      >
                        {n.title}
                      </span>
                    </div>
                    <div
                      style={{
                        fontSize: 11,
                        lineHeight: 1.4,
                        color: rgbaFromHex(ink, 0.72),
                        overflow: 'hidden',
                        display: '-webkit-box',
                        WebkitLineClamp: 3,
                        WebkitBoxOrient: 'vertical',
                      }}
                    >
                      {n.body.trim() || tr('Start writing…')}
                    </div>
                  </button>
                );
              })}
            </div>
          ) : (
            <div
              style={{
                flex: 1,
                borderRadius: 10,
                border: `1px dashed ${theme.cardBorder}`,
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                color: theme.textMuted,
                fontSize: 12,
                padding: 16,
              }}
            >
              <span>{tr('No notes yet')}</span>
              <button
                type="button"
                onClick={handleCreateNote}
                style={{
                  padding: '6px 12px',
                  borderRadius: 7,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  fontSize: 11.5,
                  fontWeight: 700,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                  cursor: 'pointer',
                }}
              >
                <Plus size={13} />
                {tr('New note')}
              </button>
            </div>
          )}
        </div>
      )}

      {/* 10-second Archive Undo Toast */}
      {undoArchiveId && (
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '6px 10px',
            borderRadius: 7,
            background: rgbaFromHex(theme.accentColor, 0.14),
            border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
            fontSize: 11.5,
            color: theme.textPrimary,
          }}
        >
          <span>{tr('Archived')}</span>
          <button
            type="button"
            onClick={handleUndoArchive}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 4,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              borderRadius: 5,
              padding: '3px 8px',
              fontSize: 11,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            <Undo2 size={12} />
            {tr('Undo')}
          </button>
        </div>
      )}
      {intentionNotice && (
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '6px 10px',
            borderRadius: 7,
            background: rgbaFromHex(theme.accentColor, 0.14),
            border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
            fontSize: 11.5,
            color: theme.textPrimary,
            fontWeight: 600,
          }}
        >
          <span>{intentionNotice}</span>
        </div>
      )}
    </div>
  );
};
