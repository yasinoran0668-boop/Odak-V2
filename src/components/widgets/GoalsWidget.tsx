import React, { useEffect, useState } from 'react';
import { Edit3, Plus, Trash2, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import {
  GOAL_COLORS,
  GoalCountdown,
  computeGoalRemaining,
  createGoal,
  loadGoals,
  saveGoals,
} from '../../lib/goalsStore';
import { SYNC_EVENTS } from '../../lib/syncEvents';

interface GoalsWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

function defaultFutureDate(days = 30): string {
  const d = new Date();
  d.setDate(d.getDate() + days);
  const p = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export const GoalsWidget: React.FC<GoalsWidgetProps> = ({ theme, tr }) => {
  const [goals, setGoals] = useState<GoalCountdown[]>(() => loadGoals());
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [formOpen, setFormOpen] = useState(false);
  const [editId, setEditId] = useState<string | null>(null);
  const [titleDraft, setTitleDraft] = useState('');
  const [dateDraft, setDateDraft] = useState(() => defaultFutureDate(30));
  const [colorDraft, setColorDraft] = useState(GOAL_COLORS[0]);

  useEffect(() => {
    saveGoals(goals);
  }, [goals]);

  useEffect(() => {
    const onHydrated = () => {
      const fresh = loadGoals();
      setGoals((prev) => (JSON.stringify(prev) === JSON.stringify(fresh) ? prev : fresh));
    };
    window.addEventListener(SYNC_EVENTS.GOALS_HYDRATED, onHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.GOALS_HYDRATED, onHydrated);
  }, []);

  useEffect(() => {
    const id = window.setInterval(() => setNowMs(Date.now()), 1000);
    return () => window.clearInterval(id);
  }, []);

  const openAdd = () => {
    setEditId(null);
    setTitleDraft('');
    setDateDraft(defaultFutureDate(30));
    setColorDraft(GOAL_COLORS[goals.length % GOAL_COLORS.length]);
    setFormOpen(true);
  };

  const openEdit = (g: GoalCountdown) => {
    setEditId(g.id);
    setTitleDraft(g.title);
    setDateDraft(g.targetDate);
    setColorDraft(g.color);
    setFormOpen(true);
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const title = titleDraft.trim();
    if (!title || !dateDraft) return;
    if (editId) {
      setGoals((prev) =>
        prev.map((g) => (g.id === editId ? { ...g, title, targetDate: dateDraft, color: colorDraft } : g))
      );
    } else {
      setGoals((prev) => [...prev, createGoal(title, dateDraft, colorDraft)]);
    }
    setFormOpen(false);
    setEditId(null);
  };

  const handleDelete = (id: string) => {
    setGoals((prev) => prev.filter((g) => g.id !== id));
  };

  const pad = (n: number) => (n < 10 ? `0${n}` : `${n}`);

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
        overflowY: 'auto',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
        <span style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.14em', color: theme.textMuted }}>
          {tr('GOALS')}
        </span>
        <button
          type="button"
          onClick={formOpen ? () => setFormOpen(false) : openAdd}
          style={{
            height: 22,
            padding: '0 8px',
            borderRadius: 6,
            borderWidth: 1,
            borderStyle: 'solid',
            borderColor: formOpen ? theme.cardBorder : rgbaFromHex(theme.accentColor, 0.4),
            background: formOpen ? theme.buttonBg : rgbaFromHex(theme.accentColor, 0.14),
            color: formOpen ? theme.textSecondary : theme.accentColor,
            fontSize: 10,
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 4,
            cursor: 'pointer',
          }}
        >
          {formOpen ? <X size={11} /> : <Plus size={11} />}
          {formOpen ? tr('Cancel') : tr('Add goal')}
        </button>
      </div>

      {formOpen && (
        <form
          onSubmit={handleSubmit}
          style={{
            display: 'flex',
            flexDirection: 'column',
            gap: 6,
            padding: 8,
            borderRadius: 8,
            background: theme.rowAlt,
            borderWidth: 1,
            borderStyle: 'solid',
            borderColor: theme.cardBorder,
          }}
        >
          <input
            type="text"
            value={titleDraft}
            onChange={(e) => setTitleDraft(e.target.value)}
            placeholder={tr('Goal name (e.g. YKS, Midterm, Holiday)')}
            maxLength={48}
            style={{
              padding: '5px 8px',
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
          <div style={{ display: 'flex', gap: 6, alignItems: 'center', flexWrap: 'wrap' }}>
            <input
              type="date"
              value={dateDraft}
              onChange={(e) => setDateDraft(e.target.value)}
              style={{
                flex: 1,
                minWidth: 120,
                padding: '4px 8px',
                borderRadius: 6,
                borderWidth: 1,
                borderStyle: 'solid',
                borderColor: theme.cardBorder,
                background: theme.buttonBg,
                color: theme.textPrimary,
                fontSize: 11.5,
              }}
            />
            <div style={{ display: 'flex', gap: 4 }}>
              {GOAL_COLORS.map((c) => (
                <button
                  key={c}
                  type="button"
                  onClick={() => setColorDraft(c)}
                  aria-label={c}
                  style={{
                    width: 18,
                    height: 18,
                    borderRadius: '50%',
                    background: c,
                    borderWidth: 2,
                    borderStyle: 'solid',
                    borderColor: colorDraft === c ? theme.textPrimary : 'transparent',
                    cursor: 'pointer',
                  }}
                />
              ))}
            </div>
            <button
              type="submit"
              disabled={!titleDraft.trim()}
              style={{
                padding: '5px 10px',
                borderRadius: 6,
                border: 'none',
                background: theme.accentColor,
                color: theme.onAccentFg,
                fontSize: 11,
                fontWeight: 700,
                cursor: titleDraft.trim() ? 'pointer' : 'not-allowed',
                opacity: titleDraft.trim() ? 1 : 0.45,
              }}
            >
              {editId ? tr('Save') : tr('Add')}
            </button>
          </div>
        </form>
      )}

      {goals.length === 0 ? (
        <div
          style={{
            flex: 1,
            display: 'grid',
            placeItems: 'center',
            color: theme.textMuted,
            fontSize: 12,
            textAlign: 'center',
            padding: 12,
          }}
        >
          {tr('No goals yet. Add your exam, trip, or milestone countdowns.')}
        </div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6, overflowY: 'auto' }}>
          {goals.map((g) => {
            const rem = computeGoalRemaining(g.targetDate, nowMs);
            return (
              <div
                key={g.id}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 8,
                  padding: '8px 10px',
                  borderRadius: 8,
                  background: theme.rowAlt,
                  borderLeftWidth: 3,
                  borderLeftStyle: 'solid',
                  borderLeftColor: g.color,
                }}
              >
                <div style={{ minWidth: 0, flex: 1 }}>
                  <div
                    style={{
                      color: theme.textPrimary,
                      fontSize: 12.5,
                      fontWeight: 700,
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                    }}
                  >
                    {g.title}
                  </div>
                  <div style={{ color: theme.textMuted, fontSize: 10.5 }}>{g.targetDate}</div>
                </div>

                <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexShrink: 0 }}>
                  {rem.expired ? (
                    <span style={{ color: g.color, fontSize: 11, fontWeight: 700 }}>{tr('Reached!')}</span>
                  ) : (
                    <div className="tabular" style={{ textAlign: 'right', fontFamily: 'ui-monospace, SFMono-Regular, monospace' }}>
                      <div style={{ color: g.color, fontSize: 14, fontWeight: 700, lineHeight: 1.1 }}>
                        {rem.days} {tr('Days')}
                      </div>
                      <div style={{ color: theme.textMuted, fontSize: 10 }}>
                        {pad(rem.hours)}:{pad(rem.minutes)}:{pad(rem.seconds)}
                      </div>
                    </div>
                  )}

                  <div style={{ display: 'flex', gap: 2 }}>
                    <button
                      type="button"
                      onClick={() => openEdit(g)}
                      title={tr('Edit')}
                      style={{
                        width: 22,
                        height: 22,
                        borderRadius: 5,
                        border: 'none',
                        background: 'transparent',
                        color: theme.textMuted,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <Edit3 size={12} />
                    </button>
                    <button
                      type="button"
                      onClick={() => handleDelete(g.id)}
                      title={tr('Delete')}
                      style={{
                        width: 22,
                        height: 22,
                        borderRadius: 5,
                        border: 'none',
                        background: 'transparent',
                        color: theme.textMuted,
                        display: 'grid',
                        placeItems: 'center',
                        cursor: 'pointer',
                      }}
                    >
                      <Trash2 size={12} />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
