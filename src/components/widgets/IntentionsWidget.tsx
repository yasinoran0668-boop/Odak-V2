import React, { useEffect, useMemo, useState } from 'react';
import { Check, Plus, Sparkles, Star, Trash2 } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import {
  DailyIntention,
  INTENTIONS_EVENT,
  createIntentionItem,
  loadTodayIntention,
  saveIntention,
  todayKey,
} from '../../lib/intentionsStore';

interface IntentionsWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

export const IntentionsWidget: React.FC<IntentionsWidgetProps> = ({ theme, tr }) => {
  const [intention, setIntention] = useState<DailyIntention>(() => loadTodayIntention());
  const [draft, setDraft] = useState('');
  const [pinDraft, setPinDraft] = useState(false);
  const [filter, setFilter] = useState<'all' | 'open' | 'done'>('all');
  const [editingId, setEditingId] = useState<string | null>(null);
  const [editText, setEditText] = useState('');

  const commit = (updater: (prev: DailyIntention) => DailyIntention) => {
    setIntention((prev) => {
      const next = updater(prev);
      saveIntention(next);
      return next;
    });
  };

  // Sync if updated externally (e.g. from Noty "Send to Daily Intention")
  useEffect(() => {
    const onExternal = () => {
      const fresh = loadTodayIntention();
      setIntention((prev) => (JSON.stringify(prev) === JSON.stringify(fresh) ? prev : fresh));
    };
    window.addEventListener(INTENTIONS_EVENT, onExternal);
    return () => window.removeEventListener(INTENTIONS_EVENT, onExternal);
  }, []);

  // Auto-roll at midnight
  useEffect(() => {
    const id = window.setInterval(() => {
      if (todayKey() !== intention.date) {
        setIntention(loadTodayIntention());
      }
    }, 60000);
    return () => window.clearInterval(id);
  }, [intention.date]);

  const handleAddItem = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = draft.trim();
    if (!clean) return;
    const item = createIntentionItem(clean, pinDraft);
    commit((prev) => ({ ...prev, priorities: [...prev.priorities, item] }));
    setDraft('');
    setPinDraft(false);
  };

  const toggleDone = (id: string) => {
    commit((prev) => ({
      ...prev,
      priorities: prev.priorities.map((p) => (p.id === id ? { ...p, done: !p.done } : p)),
    }));
  };

  const togglePin = (id: string) => {
    commit((prev) => ({
      ...prev,
      priorities: prev.priorities.map((p) => (p.id === id ? { ...p, pinned: !p.pinned } : p)),
    }));
  };

  const removeItem = (id: string) => {
    commit((prev) => ({
      ...prev,
      priorities: prev.priorities.filter((p) => p.id !== id),
    }));
  };

  const saveEdit = (id: string) => {
    const clean = editText.trim();
    if (clean) {
      commit((prev) => ({
        ...prev,
        priorities: prev.priorities.map((p) => (p.id === id ? { ...p, text: clean.slice(0, 160) } : p)),
      }));
    }
    setEditingId(null);
  };

  const clearDone = () => {
    commit((prev) => ({
      ...prev,
      priorities: prev.priorities.filter((p) => !p.done),
    }));
  };

  const sortedItems = useMemo(() => {
    const copy = intention.priorities.slice();
    copy.sort((a, b) => {
      if (a.done !== b.done) return a.done ? 1 : -1;
      if ((a.pinned === true) !== (b.pinned === true)) return a.pinned ? -1 : 1;
      return 0;
    });
    return copy.filter((p) => {
      if (filter === 'open') return !p.done;
      if (filter === 'done') return p.done;
      return true;
    });
  }, [intention.priorities, filter]);

  const totalCount = intention.priorities.length;
  const doneCount = intention.priorities.filter((p) => p.done).length;
  const openCount = totalCount - doneCount;

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        borderWidth: 1,
        borderStyle: 'solid',
        borderColor: theme.cardBorder,
        padding: 12,
        display: 'flex',
        flexDirection: 'column',
        gap: 8,
        overflow: 'hidden',
      }}
    >
      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6, flexWrap: 'wrap' }}>
        <span
          style={{
            fontSize: 10,
            fontWeight: 700,
            letterSpacing: '0.14em',
            color: theme.textMuted,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 5,
          }}
        >
          <Sparkles size={11} color={theme.accentColor} />
          {tr('DAILY INTENTION')}
        </span>

        {totalCount > 0 && (
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
            <div style={{ display: 'inline-flex', gap: 2 }}>
              {[
                { key: 'all' as const, label: `${tr('All')} (${totalCount})` },
                { key: 'open' as const, label: `${tr('To do')} (${openCount})` },
                { key: 'done' as const, label: `${tr('Done')} (${doneCount})` },
              ].map((tab) => {
                const active = filter === tab.key;
                return (
                  <button
                    key={tab.key}
                    type="button"
                    onClick={() => setFilter(tab.key)}
                    style={{
                      height: 19,
                      padding: '0 6px',
                      borderRadius: 5,
                      border: 'none',
                      background: active ? rgbaFromHex(theme.accentColor, 0.16) : theme.rowAlt,
                      color: active ? theme.accentColor : theme.textMuted,
                      fontSize: 9.5,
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
        )}
      </div>

      {/* Main Focus */}
      <input
        type="text"
        value={intention.focus}
        onChange={(e) => commit((prev) => ({ ...prev, focus: e.target.value }))}
        placeholder={tr("Today's main focus...")}
        maxLength={160}
        style={{
          width: '100%',
          padding: '7px 10px',
          borderRadius: 8,
          borderWidth: 1,
          borderStyle: 'solid',
          borderColor: intention.focus ? rgbaFromHex(theme.accentColor, 0.35) : theme.cardBorder,
          background: intention.focus ? rgbaFromHex(theme.accentColor, 0.08) : theme.rowAlt,
          color: theme.textPrimary,
          fontSize: 12.5,
          fontWeight: 600,
          outline: 'none',
          flexShrink: 0,
        }}
      />

      {/* Quick add to-do */}
      <form onSubmit={handleAddItem} style={{ display: 'flex', gap: 5, flexShrink: 0 }}>
        <input
          type="text"
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          placeholder={tr('Add a daily to-do...')}
          maxLength={160}
          style={{
            flex: 1,
            minWidth: 0,
            padding: '5px 9px',
            borderRadius: 6,
            borderWidth: 1,
            borderStyle: 'solid',
            borderColor: theme.cardBorder,
            background: theme.buttonBg,
            color: theme.textPrimary,
            fontSize: 12,
            outline: 'none',
          }}
        />
        <button
          type="button"
          title={tr('Mark as important')}
          onClick={() => setPinDraft((v) => !v)}
          style={{
            width: 28,
            borderRadius: 6,
            borderWidth: 1,
            borderStyle: 'solid',
            borderColor: pinDraft ? theme.accentColor : theme.cardBorder,
            background: pinDraft ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
            color: pinDraft ? theme.accentColor : theme.textMuted,
            display: 'grid',
            placeItems: 'center',
            cursor: 'pointer',
            flexShrink: 0,
          }}
        >
          <Star size={12} fill={pinDraft ? theme.accentColor : 'none'} />
        </button>
        <button
          type="submit"
          disabled={!draft.trim()}
          title={tr('Add')}
          style={{
            height: 28,
            padding: '0 10px',
            borderRadius: 6,
            border: 'none',
            background: theme.accentColor,
            color: theme.onAccentFg,
            fontSize: 11,
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 3,
            cursor: draft.trim() ? 'pointer' : 'not-allowed',
            opacity: draft.trim() ? 1 : 0.45,
            flexShrink: 0,
          }}
        >
          <Plus size={12} />
          {tr('Add')}
        </button>
      </form>

      {/* Tasks list */}
      <div style={{ flex: 1, minHeight: 0, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 5 }}>
        {sortedItems.length === 0 ? (
          <div style={{ flex: 1, display: 'grid', placeItems: 'center', textAlign: 'center', color: theme.textMuted, fontSize: 11.5, padding: 10 }}>
            {totalCount === 0
              ? tr('Write your daily tasks above and tick them off as you finish.')
              : tr('No matching tasks')}
          </div>
        ) : (
          sortedItems.map((item) => {
            const isEditing = editingId === item.id;
            return (
              <div
                key={item.id}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 7,
                  padding: '5px 8px',
                  borderRadius: 7,
                  background: theme.rowAlt,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: item.pinned && !item.done ? rgbaFromHex(theme.accentColor, 0.3) : 'transparent',
                }}
              >
                <button
                  type="button"
                  onClick={() => toggleDone(item.id)}
                  aria-label={tr('Toggle priority')}
                  style={{
                    width: 17,
                    height: 17,
                    borderRadius: 5,
                    borderWidth: 1.5,
                    borderStyle: 'solid',
                    borderColor: item.done ? theme.accentColor : theme.textMuted,
                    background: item.done ? theme.accentColor : 'transparent',
                    color: theme.onAccentFg,
                    display: 'grid',
                    placeItems: 'center',
                    cursor: 'pointer',
                    flexShrink: 0,
                  }}
                >
                  {item.done && <Check size={11} strokeWidth={3} />}
                </button>

                {isEditing ? (
                  <input
                    autoFocus
                    type="text"
                    value={editText}
                    maxLength={160}
                    onChange={(e) => setEditText(e.target.value)}
                    onBlur={() => saveEdit(item.id)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') saveEdit(item.id);
                      else if (e.key === 'Escape') setEditingId(null);
                    }}
                    style={{
                      flex: 1,
                      minWidth: 0,
                      padding: '2px 5px',
                      borderRadius: 4,
                      borderWidth: 1,
                      borderStyle: 'solid',
                      borderColor: theme.accentColor,
                      background: theme.subCardBg,
                      color: theme.textPrimary,
                      fontSize: 12,
                      outline: 'none',
                    }}
                  />
                ) : (
                  <span
                    onClick={() => {
                      setEditingId(item.id);
                      setEditText(item.text);
                    }}
                    style={{
                      flex: 1,
                      minWidth: 0,
                      fontSize: 12,
                      color: item.done ? theme.textMuted : theme.textPrimary,
                      textDecoration: item.done ? 'line-through' : 'none',
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      cursor: 'text',
                    }}
                    title={item.text}
                  >
                    {item.text}
                  </span>
                )}

                {!item.done && (
                  <button
                    type="button"
                    onClick={() => togglePin(item.id)}
                    title={tr('Mark as important')}
                    style={{
                      width: 20,
                      height: 20,
                      borderRadius: 4,
                      border: 'none',
                      background: 'transparent',
                      color: item.pinned ? theme.accentColor : theme.textMuted,
                      display: 'grid',
                      placeItems: 'center',
                      cursor: 'pointer',
                      flexShrink: 0,
                    }}
                  >
                    <Star size={12} fill={item.pinned ? theme.accentColor : 'none'} />
                  </button>
                )}

                <button
                  type="button"
                  onClick={() => removeItem(item.id)}
                  title={tr('Delete')}
                  style={{
                    width: 20,
                    height: 20,
                    borderRadius: 4,
                    border: 'none',
                    background: 'transparent',
                    color: theme.textMuted,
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

      {/* Clear completed footer */}
      {doneCount > 0 && (
        <div style={{ display: 'flex', justifyContent: 'flex-end', flexShrink: 0 }}>
          <button
            type="button"
            onClick={clearDone}
            style={{
              height: 22,
              padding: '0 8px',
              borderRadius: 5,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
              background: theme.buttonBg,
              color: theme.textSecondary,
              fontSize: 10.5,
              fontWeight: 600,
              cursor: 'pointer',
            }}
          >
            {tr('Clear completed')}
          </button>
        </div>
      )}
    </div>
  );
};
