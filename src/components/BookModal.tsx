import React, { useEffect, useMemo, useRef, useState } from 'react';
import { BookOpen, Check, ImagePlus, Plus, RotateCw, Search, Trash2, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { sanitizeBookUrl } from '../lib/storage';
import { loadSubjects } from '../lib/studyStore';
import { SYNC_EVENTS } from '../lib/syncEvents';
import {
  WrongQuestionEntry,
  compressQuestionPhoto,
  createWrongQuestion,
  deleteWrongQuestionImage,
  loadWrongQuestionImage,
  loadWrongQuestions,
  saveWrongQuestionImage,
  saveWrongQuestions,
} from '../lib/wrongQuestionsStore';

interface BookModalProps {
  open: boolean;
  bookUrl: string;
  customHtml: string;
  customHtmlName: string;
  subjects?: string[];
  activeSubject?: string;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onClose: () => void;
}

export const BookModal: React.FC<BookModalProps> = ({
  open,
  bookUrl,
  customHtml,
  customHtmlName,
  subjects: subjectsProp,
  activeSubject,
  theme,
  tr,
  onClose,
}) => {
  const [mode, setMode] = useState<'notebook' | 'html'>('notebook');
  const [items, setItems] = useState<WrongQuestionEntry[]>(() => loadWrongQuestions());
  const [thumbs, setThumbs] = useState<Record<string, string>>({});
  const [filterSubject, setFilterSubject] = useState<string>('ALL');
  const [filterStatus, setFilterStatus] = useState<'all' | 'pending' | 'mastered'>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [showAddForm, setShowAddForm] = useState(false);
  const [selectedId, setSelectedId] = useState<string | null>(null);

  // Add form state
  const subjects = subjectsProp && subjectsProp.length > 0 ? subjectsProp : loadSubjects();
  const [draftSubject, setDraftSubject] = useState(activeSubject || subjects[0] || 'Matematik');
  const [draftTopic, setDraftTopic] = useState('');
  const [draftSource, setDraftSource] = useState('');
  const [draftNote, setDraftNote] = useState('');
  const [draftPhoto, setDraftPhoto] = useState<string | null>(null);
  const [photoBusy, setPhotoBusy] = useState(false);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    if (!open) return;
    setItems(loadWrongQuestions());
  }, [open]);

  useEffect(() => {
    if (activeSubject) setDraftSubject(activeSubject);
  }, [activeSubject]);

  useEffect(() => {
    const onHydrated = () => setItems(loadWrongQuestions());
    window.addEventListener(SYNC_EVENTS.WRONG_QUESTIONS_HYDRATED, onHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.WRONG_QUESTIONS_HYDRATED, onHydrated);
  }, []);

  // Lazily load IndexedDB thumbnails for visible entries
  useEffect(() => {
    if (!open || mode !== 'notebook') return;
    let cancelled = false;
    (async () => {
      for (const item of items) {
        if (cancelled) break;
        if (thumbs[item.id]) continue;
        const img = await loadWrongQuestionImage(item.id);
        if (img && !cancelled) {
          setThumbs((prev) => ({ ...prev, [item.id]: img }));
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [open, mode, items, thumbs]);

  const filteredItems = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return items.filter((item) => {
      if (filterSubject !== 'ALL' && item.subject !== filterSubject) return false;
      if (filterStatus !== 'all' && item.status !== filterStatus) return false;
      if (q) {
        const hay = `${item.subject} ${item.topic} ${item.source} ${item.note}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [items, filterSubject, filterStatus, searchQuery]);

  const selectedEntry = useMemo(
    () => items.find((i) => i.id === selectedId) || null,
    [items, selectedId]
  );

  if (!open) return null;

  const safeUrl = sanitizeBookUrl(bookUrl);
  const usingCustomFile = Boolean(customHtml);

  const handlePhotoChange = async (file: File | null) => {
    if (!file) return;
    setPhotoBusy(true);
    try {
      const dataUrl = await compressQuestionPhoto(file, 1280, 0.82);
      setDraftPhoto(dataUrl);
    } catch {
      // ignore invalid image
    } finally {
      setPhotoBusy(false);
    }
  };

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!draftTopic.trim()) return;
    const entry = createWrongQuestion({
      subject: draftSubject || subjects[0] || 'Matematik',
      topic: draftTopic,
      source: draftSource,
      note: draftNote,
    });
    if (draftPhoto) {
      await saveWrongQuestionImage(entry.id, draftPhoto);
      setThumbs((prev) => ({ ...prev, [entry.id]: draftPhoto }));
    }
    const next = [entry, ...items];
    setItems(next);
    saveWrongQuestions(next);
    setDraftTopic('');
    setDraftSource('');
    setDraftNote('');
    setDraftPhoto(null);
    setShowAddForm(false);
  };

  const handleToggleStatus = (id: string) => {
    const next = items.map((item) =>
      item.id === id
        ? {
            ...item,
            status: (item.status === 'mastered' ? 'pending' : 'mastered') as 'pending' | 'mastered',
          }
        : item
    );
    setItems(next);
    saveWrongQuestions(next);
  };

  const handleReviewBump = (id: string) => {
    const next = items.map((item) =>
      item.id === id ? { ...item, reviewCount: item.reviewCount + 1 } : item
    );
    setItems(next);
    saveWrongQuestions(next);
  };

  const handleDelete = async (id: string) => {
    await deleteWrongQuestionImage(id);
    const next = items.filter((item) => item.id !== id);
    setItems(next);
    saveWrongQuestions(next);
    setThumbs((prev) => {
      const copy = { ...prev };
      delete copy[id];
      return copy;
    });
    if (selectedId === id) setSelectedId(null);
  };

  const pendingCount = items.filter((i) => i.status === 'pending').length;
  const masteredCount = items.filter((i) => i.status === 'mastered').length;

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 90,
        background: 'rgba(2, 6, 23, 0.94)',
        display: 'flex',
        flexDirection: 'column',
      }}
    >
      {/* Top Bar */}
      <div
        style={{
          minHeight: 46,
          padding: '6px 14px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 10,
          flexWrap: 'wrap',
          background: theme.cardBg,
          borderBottom: `1px solid ${theme.cardBorder}`,
          color: theme.textPrimary,
          flexShrink: 0,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0 }}>
          <BookOpen size={15} color={theme.accentColor} style={{ flexShrink: 0 }} />
          <span style={{ fontSize: 13, fontWeight: 700, whiteSpace: 'nowrap' }}>
            {tr('Wrong Questions Notebook')}
          </span>
          <div
            style={{
              display: 'inline-flex',
              padding: 2,
              borderRadius: 7,
              background: theme.rowAlt,
              border: `1px solid ${theme.cardBorder}`,
            }}
          >
            {[
              { id: 'notebook' as const, label: `${tr('My Notebook')} (${items.length})` },
              {
                id: 'html' as const,
                label: usingCustomFile && customHtmlName ? `HTML · ${customHtmlName}` : tr('HTML Book'),
              },
            ].map((tab) => {
              const active = mode === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setMode(tab.id)}
                  style={{
                    height: 24,
                    padding: '0 9px',
                    borderRadius: 5,
                    border: 'none',
                    background: active ? theme.accentColor : 'transparent',
                    color: active ? theme.onAccentFg : theme.textSecondary,
                    fontSize: 11,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  {tab.label}
                </button>
              );
            })}
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          {mode === 'notebook' && (
            <button
              type="button"
              onClick={() => setShowAddForm((v) => !v)}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                padding: '5px 11px',
                borderRadius: 7,
                border: 'none',
                background: theme.accentColor,
                color: theme.onAccentFg,
                fontSize: 11.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              <Plus size={14} />
              {tr('Add Wrong Question')}
            </button>
          )}
          <button
            type="button"
            onClick={onClose}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 5,
              padding: '5px 10px',
              borderRadius: 7,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 11.5,
              fontWeight: 700,
              cursor: 'pointer',
              flexShrink: 0,
            }}
          >
            <X size={14} />
            {tr('Close')}
          </button>
        </div>
      </div>

      {mode === 'html' ? (
        usingCustomFile ? (
          <iframe
            title="Yanlış Sorular Kitabım"
            srcDoc={customHtml}
            sandbox="allow-scripts allow-same-origin allow-forms allow-downloads allow-modals allow-popups"
            style={{ flex: 1, width: '100%', border: 'none', background: '#0b1120' }}
          />
        ) : (
          <iframe
            title="Yanlış Sorular Kitabım"
            src={safeUrl}
            style={{ flex: 1, width: '100%', border: 'none', background: '#0b1120' }}
          />
        )
      ) : (
        <div
          style={{
            flex: 1,
            minHeight: 0,
            overflowY: 'auto',
            padding: '16px 20px',
            maxWidth: 1100,
            width: '100%',
            margin: '0 auto',
            display: 'flex',
            flexDirection: 'column',
            gap: 14,
          }}
        >
          {/* Add Wrong Question Form */}
          {showAddForm && (
            <form
              onSubmit={handleCreate}
              style={{
                padding: 14,
                borderRadius: 12,
                background: theme.cardBg,
                border: `1px solid ${rgbaFromHex(theme.accentColor, 0.35)}`,
                display: 'flex',
                flexDirection: 'column',
                gap: 10,
              }}
            >
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))', gap: 8 }}>
                <select
                  value={draftSubject}
                  onChange={(e) => setDraftSubject(e.target.value)}
                  style={{
                    padding: '7px 10px',
                    borderRadius: 7,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 12.5,
                    outline: 'none',
                  }}
                >
                  {subjects.map((s) => (
                    <option key={s} value={s} style={{ background: '#0f172a', color: '#f8fafc' }}>
                      {s}
                    </option>
                  ))}
                </select>
                <input
                  type="text"
                  required
                  value={draftTopic}
                  onChange={(e) => setDraftTopic(e.target.value)}
                  placeholder={tr('Topic (e.g. Limit & Continuity)')}
                  maxLength={100}
                  style={{
                    padding: '7px 10px',
                    borderRadius: 7,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 12.5,
                    outline: 'none',
                  }}
                />
                <input
                  type="text"
                  value={draftSource}
                  onChange={(e) => setDraftSource(e.target.value)}
                  placeholder={tr('Source / Book / Exam (optional)')}
                  maxLength={80}
                  style={{
                    padding: '7px 10px',
                    borderRadius: 7,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 12.5,
                    outline: 'none',
                  }}
                />
              </div>

              <textarea
                rows={3}
                value={draftNote}
                onChange={(e) => setDraftNote(e.target.value)}
                placeholder={tr('Solution key, mistake reason, or formula reminder...')}
                maxLength={2000}
                style={{
                  width: '100%',
                  padding: '8px 10px',
                  borderRadius: 7,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textPrimary,
                  fontSize: 12.5,
                  outline: 'none',
                  resize: 'vertical',
                }}
              />

              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 10 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="image/*"
                    style={{ display: 'none' }}
                    onChange={(e) => void handlePhotoChange(e.target.files?.[0] || null)}
                  />
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: 6,
                      padding: '6px 10px',
                      borderRadius: 7,
                      border: `1px solid ${theme.cardBorder}`,
                      background: theme.buttonBg,
                      color: theme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: 600,
                      cursor: 'pointer',
                    }}
                  >
                    <ImagePlus size={14} color={theme.accentColor} />
                    {photoBusy ? tr('Compressing...') : draftPhoto ? tr('Change Photo') : tr('Attach Photo')}
                  </button>
                  {draftPhoto && (
                    <img
                      src={draftPhoto}
                      alt="Önizleme"
                      style={{ height: 34, width: 48, objectFit: 'cover', borderRadius: 5, border: `1px solid ${theme.cardBorder}` }}
                    />
                  )}
                </div>

                <div style={{ display: 'flex', gap: 8 }}>
                  <button
                    type="button"
                    onClick={() => setShowAddForm(false)}
                    style={{
                      padding: '6px 12px',
                      borderRadius: 7,
                      border: `1px solid ${theme.cardBorder}`,
                      background: theme.buttonBg,
                      color: theme.textSecondary,
                      fontSize: 11.5,
                      fontWeight: 600,
                      cursor: 'pointer',
                    }}
                  >
                    {tr('Cancel')}
                  </button>
                  <button
                    type="submit"
                    disabled={!draftTopic.trim()}
                    style={{
                      padding: '6px 14px',
                      borderRadius: 7,
                      border: 'none',
                      background: theme.accentColor,
                      color: theme.onAccentFg,
                      fontSize: 11.5,
                      fontWeight: 700,
                      cursor: draftTopic.trim() ? 'pointer' : 'not-allowed',
                    }}
                  >
                    {tr('Save Question')}
                  </button>
                </div>
              </div>
            </form>
          )}

          {/* Search & Filters */}
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 8 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8, flex: 1, minWidth: 220 }}>
              <div
                style={{
                  flex: 1,
                  display: 'flex',
                  alignItems: 'center',
                  gap: 7,
                  padding: '6px 10px',
                  borderRadius: 8,
                  background: theme.cardBg,
                  border: `1px solid ${theme.cardBorder}`,
                }}
              >
                <Search size={13} color={theme.textMuted} />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder={tr('Search topic, source or note...')}
                  style={{
                    flex: 1,
                    background: 'transparent',
                    border: 'none',
                    color: theme.textPrimary,
                    fontSize: 12,
                    outline: 'none',
                  }}
                />
              </div>
              <select
                value={filterSubject}
                onChange={(e) => setFilterSubject(e.target.value)}
                style={{
                  padding: '6px 9px',
                  borderRadius: 8,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.cardBg,
                  color: theme.textPrimary,
                  fontSize: 12,
                  outline: 'none',
                }}
              >
                <option value="ALL" style={{ background: '#0f172a', color: '#f8fafc' }}>
                  {tr('All Subjects')}
                </option>
                {subjects.map((s) => (
                  <option key={s} value={s} style={{ background: '#0f172a', color: '#f8fafc' }}>
                    {s}
                  </option>
                ))}
              </select>
            </div>

            <div style={{ display: 'inline-flex', gap: 4 }}>
              {[
                { key: 'all' as const, label: `${tr('All')} (${items.length})` },
                { key: 'pending' as const, label: `${tr('To Review')} (${pendingCount})` },
                { key: 'mastered' as const, label: `${tr('Mastered')} (${masteredCount})` },
              ].map((st) => {
                const active = filterStatus === st.key;
                return (
                  <button
                    key={st.key}
                    type="button"
                    onClick={() => setFilterStatus(st.key)}
                    style={{
                      padding: '5px 10px',
                      borderRadius: 7,
                      border: `1px solid ${active ? rgbaFromHex(theme.accentColor, 0.45) : theme.cardBorder}`,
                      background: active ? rgbaFromHex(theme.accentColor, 0.14) : theme.cardBg,
                      color: active ? theme.accentColor : theme.textSecondary,
                      fontSize: 11,
                      fontWeight: 700,
                      cursor: 'pointer',
                    }}
                  >
                    {st.label}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Cards Grid */}
          {filteredItems.length === 0 ? (
            <div
              style={{
                flex: 1,
                minHeight: 240,
                borderRadius: 12,
                background: theme.cardBg,
                border: `1px dashed ${theme.cardBorder}`,
                display: 'grid',
                placeItems: 'center',
                textAlign: 'center',
                padding: 24,
                color: theme.textMuted,
                fontSize: 13,
              }}
            >
              <div>
                <div style={{ fontWeight: 700, color: theme.textSecondary, marginBottom: 4 }}>
                  {items.length === 0 ? tr('Your Wrong Questions Notebook is empty') : tr('No matching questions found')}
                </div>
                <div>{tr('Save questions you missed with notes and photos to review them anytime.')}</div>
              </div>
            </div>
          ) : (
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))',
                gap: 12,
              }}
            >
              {filteredItems.map((entry) => {
                const img = thumbs[entry.id];
                const isMastered = entry.status === 'mastered';
                return (
                  <div
                    key={entry.id}
                    onClick={() => setSelectedId(entry.id)}
                    style={{
                      borderRadius: 11,
                      background: theme.cardBg,
                      border: `1px solid ${isMastered ? theme.cardBorder : rgbaFromHex('#F5A623', 0.35)}`,
                      padding: 12,
                      display: 'flex',
                      flexDirection: 'column',
                      gap: 8,
                      cursor: 'pointer',
                    }}
                  >
                    {img && (
                      <img
                        src={img}
                        alt={entry.topic}
                        style={{
                          width: '100%',
                          height: 130,
                          objectFit: 'cover',
                          borderRadius: 7,
                          border: `1px solid ${theme.cardBorder}`,
                        }}
                      />
                    )}
                    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
                      <span style={{ fontSize: 10.5, fontWeight: 700, color: theme.accentColor }}>
                        {entry.subject}
                      </span>
                      <span
                        style={{
                          fontSize: 10,
                          fontWeight: 700,
                          color: isMastered ? theme.accentColor : '#F5A623',
                        }}
                      >
                        {isMastered ? tr('Mastered') : tr('To Review')}
                      </span>
                    </div>
                    <div style={{ fontSize: 13.5, fontWeight: 700, color: theme.textPrimary }}>
                      {entry.topic}
                    </div>
                    {entry.note && (
                      <div
                        style={{
                          fontSize: 11.5,
                          color: theme.textSecondary,
                          lineHeight: 1.4,
                          display: '-webkit-box',
                          WebkitLineClamp: 2,
                          WebkitBoxOrient: 'vertical',
                          overflow: 'hidden',
                        }}
                      >
                        {entry.note}
                      </div>
                    )}
                    <div
                      style={{
                        marginTop: 'auto',
                        paddingTop: 6,
                        borderTop: `1px solid ${theme.cardBorder}`,
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                        fontSize: 10.5,
                        color: theme.textMuted,
                      }}
                    >
                      <span>{entry.source || entry.date}</span>
                      <span>
                        {entry.reviewCount} {tr('reviews')}
                      </span>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* Detail Modal */}
      {selectedEntry && (
        <div
          onClick={() => setSelectedId(null)}
          style={{
            position: 'fixed',
            inset: 0,
            zIndex: 100,
            background: 'rgba(2, 6, 23, 0.85)',
            display: 'grid',
            placeItems: 'center',
            padding: 16,
          }}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            style={{
              width: '100%',
              maxWidth: 680,
              maxHeight: '88vh',
              overflowY: 'auto',
              borderRadius: 14,
              background: theme.cardBg,
              border: `1px solid ${theme.cardBorder}`,
              padding: 18,
              color: theme.textPrimary,
              display: 'flex',
              flexDirection: 'column',
              gap: 12,
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10 }}>
              <div>
                <div style={{ fontSize: 11, fontWeight: 700, color: theme.accentColor }}>
                  {selectedEntry.subject} · {selectedEntry.date}
                </div>
                <h3 style={{ margin: 0, fontSize: 16, fontWeight: 800 }}>{selectedEntry.topic}</h3>
                {selectedEntry.source && (
                  <div style={{ fontSize: 11.5, color: theme.textMuted }}>{selectedEntry.source}</div>
                )}
              </div>
              <button
                type="button"
                onClick={() => setSelectedId(null)}
                style={{
                  width: 30,
                  height: 30,
                  borderRadius: 7,
                  border: `1px solid ${theme.cardBorder}`,
                  background: theme.buttonBg,
                  color: theme.textPrimary,
                  display: 'grid',
                  placeItems: 'center',
                  cursor: 'pointer',
                }}
              >
                <X size={15} />
              </button>
            </div>

            {thumbs[selectedEntry.id] && (
              <img
                src={thumbs[selectedEntry.id]}
                alt={selectedEntry.topic}
                style={{
                  width: '100%',
                  maxHeight: '46vh',
                  objectFit: 'contain',
                  borderRadius: 9,
                  background: '#050814',
                  border: `1px solid ${theme.cardBorder}`,
                }}
              />
            )}

            {selectedEntry.note && (
              <div
                style={{
                  padding: 12,
                  borderRadius: 9,
                  background: theme.rowAlt,
                  fontSize: 12.5,
                  lineHeight: 1.55,
                  whiteSpace: 'pre-wrap',
                }}
              >
                {selectedEntry.note}
              </div>
            )}

            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 8 }}>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  type="button"
                  onClick={() => handleReviewBump(selectedEntry.id)}
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    padding: '6px 11px',
                    borderRadius: 7,
                    border: `1px solid ${theme.cardBorder}`,
                    background: theme.buttonBg,
                    color: theme.textPrimary,
                    fontSize: 11.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  <RotateCw size={13} />
                  {tr('Reviewed')} ({selectedEntry.reviewCount})
                </button>
                <button
                  type="button"
                  onClick={() => handleToggleStatus(selectedEntry.id)}
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 5,
                    padding: '6px 11px',
                    borderRadius: 7,
                    border: 'none',
                    background:
                      selectedEntry.status === 'mastered'
                        ? theme.buttonBg
                        : theme.accentColor,
                    color:
                      selectedEntry.status === 'mastered'
                        ? theme.textPrimary
                        : theme.onAccentFg,
                    fontSize: 11.5,
                    fontWeight: 700,
                    cursor: 'pointer',
                  }}
                >
                  <Check size={13} />
                  {selectedEntry.status === 'mastered' ? tr('Mark To Review') : tr('Mark Mastered')}
                </button>
              </div>
              <button
                type="button"
                onClick={() => void handleDelete(selectedEntry.id)}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                  padding: '6px 10px',
                  borderRadius: 7,
                  border: `1px solid rgba(239,68,68,0.4)`,
                  background: 'rgba(239,68,68,0.12)',
                  color: '#fca5a5',
                  fontSize: 11.5,
                  fontWeight: 700,
                  cursor: 'pointer',
                }}
              >
                <Trash2 size={13} />
                {tr('Delete')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

