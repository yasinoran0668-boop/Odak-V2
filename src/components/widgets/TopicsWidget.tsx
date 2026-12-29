import React, { useEffect, useMemo, useState } from 'react';
import { CalendarPlus, Check, Layers, Plus, RotateCw, Trash2 } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import { SYNC_EVENTS } from '../../lib/syncEvents';
import {
  REVIEW_INTERVALS_DAYS,
  TopicItem,
  advanceTopicReview,
  completeTopicAndSchedule,
  createTopic,
  isTopicDueToday,
  loadTopics,
  saveTopics,
  todayDateKey,
} from '../../lib/topicsStore';

interface TopicsWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  subjects: string[];
  activeSubject: string;
  onAddCalendarEvent?: (dateKey: string, title: string) => void;
}

export const TopicsWidget: React.FC<TopicsWidgetProps> = ({
  theme,
  tr,
  subjects,
  activeSubject,
  onAddCalendarEvent,
}) => {
  const [topics, setTopics] = useState<TopicItem[]>(() => loadTopics());
  const [selectedSubject, setSelectedSubject] = useState<string>(activeSubject || subjects[0] || 'Matematik');
  const [viewFilter, setViewFilter] = useState<'all' | 'due'>('all');
  const [draftTitle, setDraftTitle] = useState('');
  const [addedToCalId, setAddedToCalId] = useState<string | null>(null);

  useEffect(() => {
    if (activeSubject && subjects.includes(activeSubject)) {
      setSelectedSubject(activeSubject);
    }
  }, [activeSubject, subjects]);

  useEffect(() => {
    const onHydrated = () => setTopics(loadTopics());
    window.addEventListener(SYNC_EVENTS.TOPICS_HYDRATED, onHydrated);
    return () => window.removeEventListener(SYNC_EVENTS.TOPICS_HYDRATED, onHydrated);
  }, []);

  const commit = (updater: (prev: TopicItem[]) => TopicItem[]) => {
    setTopics((prev) => {
      const next = updater(prev);
      saveTopics(next);
      return next;
    });
  };

  const handleAdd = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = draftTitle.trim();
    if (!clean) return;
    const item = createTopic(selectedSubject || subjects[0] || 'Matematik', clean);
    commit((prev) => [item, ...prev]);
    setDraftTitle('');
  };

  const today = todayDateKey(0);
  const dueTopics = useMemo(() => topics.filter((t) => isTopicDueToday(t, today)), [topics, today]);

  const visibleTopics = useMemo(() => {
    if (viewFilter === 'due') return dueTopics;
    return topics.filter((t) => t.subject === selectedSubject);
  }, [topics, dueTopics, viewFilter, selectedSubject]);

  const subjectDoneCount = useMemo(
    () => topics.filter((t) => t.subject === selectedSubject && t.completed).length,
    [topics, selectedSubject]
  );
  const subjectTotalCount = useMemo(
    () => topics.filter((t) => t.subject === selectedSubject).length,
    [topics, selectedSubject]
  );

  const stageLabel = (t: TopicItem): string => {
    if (!t.completed) return '';
    if (t.reviewStage >= REVIEW_INTERVALS_DAYS.length || !t.nextReviewDate) {
      return tr('Mastered');
    }
    const interval = REVIEW_INTERVALS_DAYS[t.reviewStage] || 14;
    return `+${interval}${tr('d')} · ${t.nextReviewDate.slice(5)}`;
  };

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
          <Layers size={11} color={theme.accentColor} />
          {tr('TOPIC TRACKER')}
        </span>

        <div style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
          <button
            type="button"
            onClick={() => setViewFilter('all')}
            style={{
              height: 20,
              padding: '0 7px',
              borderRadius: 5,
              border: 'none',
              background: viewFilter === 'all' ? rgbaFromHex(theme.accentColor, 0.16) : theme.rowAlt,
              color: viewFilter === 'all' ? theme.accentColor : theme.textMuted,
              fontSize: 9.5,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            {tr('Syllabus')} ({subjectDoneCount}/{subjectTotalCount})
          </button>
          <button
            type="button"
            onClick={() => setViewFilter('due')}
            style={{
              height: 20,
              padding: '0 7px',
              borderRadius: 5,
              border: 'none',
              background:
                viewFilter === 'due'
                  ? rgbaFromHex(theme.accentColor, 0.16)
                  : dueTopics.length > 0
                    ? rgbaFromHex('#F5A623', 0.16)
                    : theme.rowAlt,
              color:
                viewFilter === 'due'
                  ? theme.accentColor
                  : dueTopics.length > 0
                    ? '#F5A623'
                    : theme.textMuted,
              fontSize: 9.5,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            {tr('Review Due')} ({dueTopics.length})
          </button>
        </div>
      </div>

      {/* Subject select + add form */}
      {viewFilter === 'all' && (
        <form onSubmit={handleAdd} style={{ display: 'flex', gap: 5, flexShrink: 0 }}>
          <select
            value={selectedSubject}
            onChange={(e) => setSelectedSubject(e.target.value)}
            style={{
              maxWidth: 112,
              padding: '5px 7px',
              borderRadius: 6,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 11.5,
              fontWeight: 600,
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
            value={draftTitle}
            onChange={(e) => setDraftTitle(e.target.value)}
            placeholder={tr('Add topic title...')}
            maxLength={120}
            style={{
              flex: 1,
              minWidth: 0,
              padding: '5px 9px',
              borderRadius: 6,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 12,
              outline: 'none',
            }}
          />
          <button
            type="submit"
            disabled={!draftTitle.trim()}
            style={{
              height: 28,
              padding: '0 9px',
              borderRadius: 6,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              fontSize: 11,
              fontWeight: 700,
              display: 'inline-flex',
              alignItems: 'center',
              gap: 3,
              cursor: draftTitle.trim() ? 'pointer' : 'not-allowed',
              opacity: draftTitle.trim() ? 1 : 0.45,
              flexShrink: 0,
            }}
          >
            <Plus size={12} />
            {tr('Add')}
          </button>
        </form>
      )}

      {/* Topics list */}
      <div style={{ flex: 1, minHeight: 0, overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: 5 }}>
        {visibleTopics.length === 0 ? (
          <div style={{ flex: 1, display: 'grid', placeItems: 'center', textAlign: 'center', color: theme.textMuted, fontSize: 11.5, padding: 10 }}>
            {viewFilter === 'due'
              ? tr('No spaced-repetition reviews due today.')
              : tr('Add syllabus topics to track progress and 1-3-7-14 day reviews.')}
          </div>
        ) : (
          visibleTopics.map((topic) => {
            const due = isTopicDueToday(topic, today);
            return (
              <div
                key={topic.id}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 7,
                  padding: '6px 8px',
                  borderRadius: 7,
                  background: theme.rowAlt,
                  border: `1px solid ${due ? rgbaFromHex('#F5A623', 0.35) : 'transparent'}`,
                }}
              >
                <button
                  type="button"
                  onClick={() => commit((prev) => prev.map((t) => (t.id === topic.id ? completeTopicAndSchedule(t) : t)))}
                  title={topic.completed ? tr('Mark incomplete') : tr('Complete & schedule 1-3-7-14d review')}
                  style={{
                    width: 17,
                    height: 17,
                    borderRadius: 5,
                    borderWidth: 1.5,
                    borderStyle: 'solid',
                    borderColor: topic.completed ? theme.accentColor : theme.textMuted,
                    background: topic.completed ? theme.accentColor : 'transparent',
                    color: theme.onAccentFg,
                    display: 'grid',
                    placeItems: 'center',
                    cursor: 'pointer',
                    flexShrink: 0,
                  }}
                >
                  {topic.completed && <Check size={11} strokeWidth={3} />}
                </button>

                <div style={{ flex: 1, minWidth: 0 }}>
                  <div
                    style={{
                      fontSize: 12,
                      fontWeight: 600,
                      color: theme.textPrimary,
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                    }}
                    title={topic.title}
                  >
                    {viewFilter === 'due' ? `${topic.subject} · ${topic.title}` : topic.title}
                  </div>
                  {topic.completed && (
                    <div
                      style={{
                        fontSize: 10,
                        color: due ? '#F5A623' : theme.textMuted,
                        fontWeight: due ? 700 : 500,
                      }}
                    >
                      {stageLabel(topic)}
                    </div>
                  )}
                </div>

                {topic.completed && topic.reviewStage < REVIEW_INTERVALS_DAYS.length && (
                  <button
                    type="button"
                    onClick={() => commit((prev) => prev.map((t) => (t.id === topic.id ? advanceTopicReview(t) : t)))}
                    title={tr('Mark reviewed and advance interval')}
                    style={{
                      height: 22,
                      padding: '0 7px',
                      borderRadius: 5,
                      border: `1px solid ${due ? rgbaFromHex('#F5A623', 0.45) : theme.cardBorder}`,
                      background: due ? rgbaFromHex('#F5A623', 0.16) : theme.buttonBg,
                      color: due ? '#F5A623' : theme.textSecondary,
                      fontSize: 10,
                      fontWeight: 700,
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: 3,
                      cursor: 'pointer',
                      flexShrink: 0,
                    }}
                  >
                    <RotateCw size={10} />
                    {tr('Review')}
                  </button>
                )}

                {onAddCalendarEvent && topic.nextReviewDate && (
                  <button
                    type="button"
                    onClick={() => {
                      onAddCalendarEvent(topic.nextReviewDate, `Tekrar: ${topic.subject} - ${topic.title}`);
                      setAddedToCalId(topic.id);
                      window.setTimeout(() => setAddedToCalId((cur) => (cur === topic.id ? null : cur)), 1800);
                    }}
                    title={tr('Add review to calendar')}
                    style={{
                      width: 22,
                      height: 22,
                      borderRadius: 5,
                      border: 'none',
                      background: addedToCalId === topic.id ? rgbaFromHex(theme.accentColor, 0.18) : 'transparent',
                      color: addedToCalId === topic.id ? theme.accentColor : theme.textMuted,
                      display: 'grid',
                      placeItems: 'center',
                      cursor: 'pointer',
                      flexShrink: 0,
                    }}
                  >
                    <CalendarPlus size={12} />
                  </button>
                )}

                <button
                  type="button"
                  onClick={() => commit((prev) => prev.filter((t) => t.id !== topic.id))}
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
    </div>
  );
};
