import React, { useEffect, useRef, useState } from 'react';
import { ArrowRight, Check, Edit3, Plus, Star, Trash2, Undo2 } from 'lucide-react';
import { TodoList } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import * as Todos from '../lib/Todos.js';

interface TodoViewProps {
  lists: TodoList[];
  activeId: string;
  undoVisible: boolean;
  undoText: string;
  compact?: boolean;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onAdd: (text: string, pinned: boolean) => void;
  onToggle: (id: string) => void;
  onPin: (id: string) => void;
  onEdit: (id: string, text: string) => void;
  onRemove: (id: string) => void;
  onClearDone: () => void;
  onUndo: () => void;
  onSelectList: (id: string) => void;
  onAddList: (name: string) => void;
  onRenameList: (id: string, name: string) => void;
  onRemoveList: (id: string) => void;
  onNotesChange: (text: string) => void;
  onConvert: (text: string, remaining: string) => void;
}

export const TodoView: React.FC<TodoViewProps> = ({
  lists,
  activeId,
  undoVisible,
  undoText,
  compact = false,
  theme,
  tr,
  onAdd,
  onToggle,
  onPin,
  onEdit,
  onRemove,
  onClearDone,
  onUndo,
  onSelectList,
  onAddList,
  onRenameList,
  onRemoveList,
  onNotesChange,
  onConvert,
}) => {
  const [view, setView] = useState<'open' | 'done' | 'notes'>('open');
  const [newTaskText, setNewTaskText] = useState('');
  const [pinNew, setPinNew] = useState(false);
  const [nameMode, setNameMode] = useState<'' | 'new' | 'rename'>('');
  const [nameDraft, setNameDraft] = useState('');
  const [editingId, setEditingId] = useState<string | null>(null);
  const [editDraft, setEditDraft] = useState('');
  const notesRef = useRef<HTMLTextAreaElement>(null);

  const currentList = Todos.listById(lists, activeId) || lists[0] || null;
  const openTasks = currentList ? Todos.openTasks(currentList.tasks) : [];
  const doneTasks = currentList ? Todos.doneTasks(currentList.tasks) : [];
  const shown = view === 'done' ? doneTasks : openTasks;
  const [notesDraft, setNotesDraft] = useState(currentList?.notes || '');

  useEffect(() => {
    setNotesDraft(currentList?.notes || '');
  }, [currentList?.id]);

  const commitName = (e?: React.FormEvent) => {
    e?.preventDefault();
    const n = nameDraft.trim();
    if (n) {
      if (nameMode === 'new') {
        onAddList(n);
        setView('open');
      } else if (nameMode === 'rename' && currentList) {
        onRenameList(currentList.id, n);
      }
    }
    setNameMode('');
    setNameDraft('');
  };

  const handleSubmitTask = (e: React.FormEvent) => {
    e.preventDefault();
    const t = newTaskText.trim();
    if (!t) return;
    onAdd(t, pinNew);
    setNewTaskText('');
    setPinNew(false);
  };

  const handleConvert = () => {
    const el = notesRef.current;
    if (!el) return;
    const hasSel = el.selectionStart !== el.selectionEnd;
    const selected = hasSel ? notesDraft.slice(el.selectionStart, el.selectionEnd) : notesDraft;
    const remaining = hasSel
      ? (notesDraft.slice(0, el.selectionStart) + notesDraft.slice(el.selectionEnd)).trim()
      : '';
    onConvert(selected, remaining);
    setNotesDraft(remaining);
    setView('open');
  };

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        padding: compact ? 8 : 12,
        display: 'flex',
        flexDirection: 'column',
        gap: 8,
        minHeight: compact ? 160 : 300,
      }}
    >
      {/* List selector row */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 5, flexWrap: 'wrap' }}>
        <div style={{ flex: 1, display: 'flex', gap: 4, overflowX: 'auto', paddingBottom: 2 }}>
          {lists.map((l) => {
            const active = l.id === currentList?.id;
            const openCount = l.tasks.filter((t) => !t.done).length;
            return (
              <button
                key={l.id}
                type="button"
                onClick={() => onSelectList(l.id)}
                style={{
                  padding: '4px 10px',
                  borderRadius: 6,
                  border: `1px solid ${active ? theme.accentColor : theme.cardBorder}`,
                  background: active ? rgbaFromHex(theme.accentColor, 0.16) : theme.buttonBg,
                  color: active ? theme.accentColor : theme.textSecondary,
                  fontSize: 11,
                  fontWeight: 700,
                  cursor: 'pointer',
                  whiteSpace: 'nowrap',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                }}
              >
                <span>{l.name}</span>
                {openCount > 0 && <span style={{ opacity: 0.7, fontSize: 10 }}>{openCount}</span>}
              </button>
            );
          })}
        </div>

        <button
          type="button"
          title={tr('New list')}
          onClick={() => {
            setNameMode('new');
            setNameDraft('');
          }}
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

        {!compact && currentList && (
          <>
            <button
              type="button"
              title={tr('Rename list')}
              onClick={() => {
                setNameMode('rename');
                setNameDraft(currentList.name);
              }}
              style={{
                width: 26,
                height: 26,
                borderRadius: 6,
                border: `1px solid ${theme.cardBorder}`,
                background: theme.buttonBg,
                color: theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <Edit3 size={12} />
            </button>
            <button
              type="button"
              title={tr('Delete list')}
              onClick={() => onRemoveList(currentList.id)}
              style={{
                width: 26,
                height: 26,
                borderRadius: 6,
                border: `1px solid ${theme.cardBorder}`,
                background: theme.buttonBg,
                color: theme.textSecondary,
                display: 'grid',
                placeItems: 'center',
                cursor: 'pointer',
              }}
            >
              <Trash2 size={12} />
            </button>
          </>
        )}
      </div>

      {/* Inline list create / rename */}
      {nameMode && (
        <form onSubmit={commitName} style={{ display: 'flex', gap: 6 }}>
          <input
            type="text"
            autoFocus
            maxLength={40}
            value={nameDraft}
            onChange={(e) => setNameDraft(e.target.value)}
            placeholder={tr('List name')}
            style={{
              flex: 1,
              padding: '5px 9px',
              borderRadius: 6,
              border: `1px solid ${theme.accentColor}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 12,
              outline: 'none',
            }}
          />
          <button
            type="submit"
            style={{
              padding: '5px 10px',
              borderRadius: 6,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              fontSize: 11,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            {tr('OK')}
          </button>
          <button
            type="button"
            onClick={() => setNameMode('')}
            style={{
              padding: '5px 10px',
              borderRadius: 6,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textSecondary,
              fontSize: 11,
              cursor: 'pointer',
            }}
          >
            {tr('Cancel')}
          </button>
        </form>
      )}

      {/* Sub-view switch: To do / Done / Notes */}
      <div style={{ display: 'flex', gap: 4 }}>
        {[
          { key: 'open' as const, label: `${tr('To do')} (${openTasks.length})` },
          { key: 'done' as const, label: `${tr('Done')} (${doneTasks.length})` },
          { key: 'notes' as const, label: tr('Notes') },
        ].map((tab) => {
          const active = view === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setView(tab.key)}
              style={{
                flex: 1,
                height: 26,
                borderRadius: 6,
                border: 'none',
                background: active ? rgbaFromHex(theme.accentColor, 0.16) : theme.rowAlt,
                color: active ? theme.accentColor : theme.textSecondary,
                fontSize: 10.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              {tab.label}
            </button>
          );
        })}
      </div>

      {/* Add task row (in open view) */}
      {view === 'open' && (
        <form onSubmit={handleSubmitTask} style={{ display: 'flex', gap: 6 }}>
          <input
            type="text"
            value={newTaskText}
            onChange={(e) => setNewTaskText(e.target.value)}
            placeholder={tr('Add a task')}
            maxLength={500}
            style={{
              flex: 1,
              minWidth: 0,
              padding: '6px 10px',
              borderRadius: 6,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 12,
              outline: 'none',
            }}
          />
          <button
            type="button"
            title={tr('Mark as important')}
            onClick={() => setPinNew((p) => !p)}
            style={{
              width: 30,
              borderRadius: 6,
              border: `1px solid ${pinNew ? theme.accentColor : theme.cardBorder}`,
              background: pinNew ? rgbaFromHex(theme.accentColor, 0.18) : theme.buttonBg,
              color: pinNew ? theme.accentColor : theme.textMuted,
              display: 'grid',
              placeItems: 'center',
              cursor: 'pointer',
            }}
          >
            <Star size={13} fill={pinNew ? theme.accentColor : 'none'} />
          </button>
          <button
            type="submit"
            disabled={!newTaskText.trim()}
            style={{
              padding: '0 12px',
              borderRadius: 6,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              fontSize: 11,
              fontWeight: 700,
              cursor: newTaskText.trim() ? 'pointer' : 'not-allowed',
              opacity: newTaskText.trim() ? 1 : 0.45,
            }}
          >
            {tr('Add')}
          </button>
        </form>
      )}

      {/* Body */}
      {view === 'notes' ? (
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 6, minHeight: 0 }}>
          <textarea
            ref={notesRef}
            value={notesDraft}
            onChange={(e) => {
              const v = e.target.value;
              setNotesDraft(v);
              onNotesChange(v);
            }}
            placeholder={tr('Write long notes, plans and summaries here. They are saved automatically.')}
            style={{
              flex: 1,
              width: '100%',
              resize: 'none',
              borderRadius: 8,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              padding: 10,
              fontSize: 12.5,
              lineHeight: 1.55,
              outline: 'none',
              fontFamily: 'inherit',
            }}
          />
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
            <span style={{ color: theme.textMuted, fontSize: 10.5 }}>
              {tr('Select some lines to turn only those into tasks. Blank lines separate multi-line tasks.')}
            </span>
            <button
              type="button"
              disabled={!notesDraft.trim()}
              onClick={handleConvert}
              style={{
                padding: '6px 12px',
                borderRadius: 6,
                border: 'none',
                background: theme.accentColor,
                color: theme.onAccentFg,
                fontSize: 11,
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                cursor: notesDraft.trim() ? 'pointer' : 'not-allowed',
                opacity: notesDraft.trim() ? 1 : 0.45,
              }}
            >
              <ArrowRight size={13} />
              {tr('Turn into tasks')}
            </button>
          </div>
        </div>
      ) : (
        <div style={{ flex: 1, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 4, minHeight: 0 }}>
          {shown.length === 0 ? (
            <div style={{ flex: 1, display: 'grid', placeItems: 'center', color: theme.textMuted, fontSize: 12, textAlign: 'center', padding: 12 }}>
              {view === 'done' ? tr('No finished tasks yet') : tr('Nothing to do. Add a task above.')}
            </div>
          ) : (
            shown.map((task) => {
              const isEditing = editingId === task.id;
              return (
                <div
                  key={task.id}
                  style={{
                    display: 'flex',
                    alignItems: 'flex-start',
                    gap: 8,
                    padding: '6px 8px',
                    borderRadius: 7,
                    background: theme.rowAlt,
                    border: `1px solid ${task.pin && !task.done ? rgbaFromHex(theme.accentColor, 0.3) : 'transparent'}`,
                  }}
                >
                  <button
                    type="button"
                    onClick={() => onToggle(task.id)}
                    aria-label="Toggle task"
                    style={{
                      width: 17,
                      height: 17,
                      marginTop: 1,
                      borderRadius: 4,
                      border: `1.5px solid ${task.done ? theme.accentColor : theme.textMuted}`,
                      background: task.done ? theme.accentColor : 'transparent',
                      color: theme.onAccentFg,
                      display: 'grid',
                      placeItems: 'center',
                      cursor: 'pointer',
                      flexShrink: 0,
                    }}
                  >
                    {task.done && <Check size={11} strokeWidth={3} />}
                  </button>

                  {isEditing ? (
                    <input
                      autoFocus
                      type="text"
                      value={editDraft}
                      onChange={(e) => setEditDraft(e.target.value)}
                      onBlur={() => {
                        onEdit(task.id, editDraft);
                        setEditingId(null);
                      }}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') {
                          onEdit(task.id, editDraft);
                          setEditingId(null);
                        } else if (e.key === 'Escape') {
                          setEditingId(null);
                        }
                      }}
                      style={{
                        flex: 1,
                        padding: '2px 6px',
                        borderRadius: 4,
                        border: `1px solid ${theme.accentColor}`,
                        background: theme.subCardBg,
                        color: theme.textPrimary,
                        fontSize: 12.5,
                        outline: 'none',
                      }}
                    />
                  ) : (
                    <div
                      onClick={() => {
                        setEditingId(task.id);
                        setEditDraft(task.t);
                      }}
                      style={{
                        flex: 1,
                        color: task.done ? theme.textMuted : theme.textPrimary,
                        textDecoration: task.done ? 'line-through' : 'none',
                        fontSize: 12.5,
                        lineHeight: 1.4,
                        whiteSpace: 'pre-wrap',
                        wordBreak: 'break-word',
                        cursor: 'text',
                      }}
                    >
                      {task.t}
                    </div>
                  )}

                  {!task.done && (
                    <button
                      type="button"
                      title={tr('Mark as important')}
                      onClick={() => onPin(task.id)}
                      style={{
                        border: 'none',
                        background: 'transparent',
                        color: task.pin ? theme.accentColor : theme.textMuted,
                        cursor: 'pointer',
                        padding: 2,
                      }}
                    >
                      <Star size={13} fill={task.pin ? theme.accentColor : 'none'} />
                    </button>
                  )}

                  <button
                    type="button"
                    title={tr('Delete task')}
                    onClick={() => onRemove(task.id)}
                    style={{
                      border: 'none',
                      background: 'transparent',
                      color: theme.textMuted,
                      cursor: 'pointer',
                      padding: 2,
                    }}
                  >
                    <Trash2 size={13} />
                  </button>
                </div>
              );
            })
          )}
        </div>
      )}

      {/* Footer: clear done or undo banner */}
      {undoVisible ? (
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
          <span>{undoText}</span>
          <button
            type="button"
            onClick={onUndo}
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
      ) : view === 'done' && doneTasks.length > 0 ? (
        <button
          type="button"
          onClick={onClearDone}
          style={{
            alignSelf: 'flex-end',
            padding: '4px 10px',
            borderRadius: 6,
            border: `1px solid ${theme.cardBorder}`,
            background: theme.buttonBg,
            color: theme.textSecondary,
            fontSize: 11,
            fontWeight: 600,
            cursor: 'pointer',
          }}
        >
          {tr('Clear finished tasks')}
        </button>
      ) : null}
    </div>
  );
};
