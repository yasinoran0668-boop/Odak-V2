import React, { useMemo, useRef } from 'react';
import { Download, Printer, Sparkles, X } from 'lucide-react';
import { DailyLogMap } from '../lib/types';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import * as DailyLog from '../lib/DailyLog.js';
import * as Strings from '../lib/Strings.js';
import { SubjectDailyLog, aggregateSubjectTotals, getSubjectColor, loadExams } from '../lib/studyStore';
import { getWeekTotalQuestions, loadQuestionLog } from '../lib/questionsStore';

interface WeeklyReportModalProps {
  open: boolean;
  dailyLog: DailyLogMap;
  weeklyGoalHours: number;
  subjectLog: SubjectDailyLog;
  subjects: string[];
  lang: 'tr' | 'en';
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onClose: () => void;
}

export const WeeklyReportModal: React.FC<WeeklyReportModalProps> = ({
  open,
  dailyLog,
  weeklyGoalHours,
  subjectLog,
  subjects,
  lang,
  theme,
  tr,
  onClose,
}) => {
  const cardRef = useRef<HTMLDivElement>(null);

  const report = useMemo(() => {
    const today = new Date();
    const week = DailyLog.weekStats(dailyLog, today, 7);
    const totalHours = week.reduce((sum, d) => sum + d.hours, 0);
    const streak = DailyLog.streak(dailyLog, today, 600);
    const goalPct = Math.round((totalHours / Math.max(1, weeklyGoalHours)) * 100);
    const topSubjects = aggregateSubjectTotals(subjectLog, 7).slice(0, 5);
    const totalSubjSec = topSubjects.reduce((s, x) => s + x.seconds, 0);
    const weeklyQuestions = getWeekTotalQuestions(loadQuestionLog(), 7);
    const exams = loadExams();
    const latestExam = exams[0] || null;
    const avgNet = exams.length > 0 ? exams.reduce((s, e) => s + e.net, 0) / exams.length : 0;
    const startKey = week[0]?.key || '';
    const endKey = week[week.length - 1]?.key || '';
    return {
      week,
      totalHours,
      streak,
      goalPct,
      topSubjects,
      totalSubjSec,
      weeklyQuestions,
      latestExam,
      avgNet,
      examCount: exams.length,
      startKey,
      endKey,
    };
  }, [dailyLog, weeklyGoalHours, subjectLog]);

  if (!open) return null;

  const formatHM = (hours: number) => {
    const t = DailyLog.formatHM(hours * 3600);
    return tr('%1h %2m', t.h, t.m);
  };

  const handleDownloadPng = () => {
    const canvas = document.createElement('canvas');
    const w = 1200;
    const h = 760;
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    // Background gradient
    const bgGrad = ctx.createLinearGradient(0, 0, w, h);
    bgGrad.addColorStop(0, '#070b14');
    bgGrad.addColorStop(1, '#0e1726');
    ctx.fillStyle = bgGrad;
    ctx.fillRect(0, 0, w, h);

    // Subtle accent glow
    ctx.fillStyle = rgbaFromHex(theme.accentColor, 0.12);
    ctx.beginPath();
    ctx.arc(1050, 90, 260, 0, Math.PI * 2);
    ctx.fill();

    // Border card
    ctx.strokeStyle = 'rgba(255,255,255,0.12)';
    ctx.lineWidth = 2;
    ctx.strokeRect(28, 28, w - 56, h - 56);

    // Header
    ctx.fillStyle = theme.accentColor;
    ctx.font = 'bold 16px system-ui, -apple-system, sans-serif';
    ctx.fillText('ODAK · HAFTALIK ÇALIŞMA RAPORU', 64, 82);

    ctx.fillStyle = '#94a3b8';
    ctx.font = '600 18px system-ui, -apple-system, sans-serif';
    ctx.fillText(`${report.startKey}  →  ${report.endKey}`, 64, 114);

    // 4 Stat boxes
    const stats = [
      { label: 'TOPLAM SÜRE', value: formatHM(report.totalHours), sub: `Hedef %${report.goalPct}` },
      { label: 'GÜNLÜK SERİ', value: `${report.streak} Gün`, sub: 'Kesintisiz çalışma' },
      { label: 'ÇÖZÜLEN SORU', value: `${report.weeklyQuestions}`, sub: 'Son 7 gün toplam' },
      {
        label: 'DENEME ORT.',
        value: report.examCount > 0 ? `${report.avgNet.toFixed(1)} Net` : '—',
        sub: report.latestExam ? `Son: ${report.latestExam.net} Net` : 'Henüz kayıt yok',
      },
    ];
    const boxW = 252;
    const boxGap = 18;
    stats.forEach((st, idx) => {
      const bx = 64 + idx * (boxW + boxGap);
      const by = 148;
      ctx.fillStyle = 'rgba(255,255,255,0.045)';
      ctx.fillRect(bx, by, boxW, 116);
      ctx.strokeStyle = 'rgba(255,255,255,0.09)';
      ctx.strokeRect(bx, by, boxW, 116);

      ctx.fillStyle = '#94a3b8';
      ctx.font = 'bold 13px system-ui, sans-serif';
      ctx.fillText(st.label, bx + 18, by + 30);

      ctx.fillStyle = idx === 1 ? theme.accentColor : '#f8fafc';
      ctx.font = 'bold 30px system-ui, sans-serif';
      ctx.fillText(st.value, bx + 18, by + 72);

      ctx.fillStyle = '#cbd5e1';
      ctx.font = '500 13px system-ui, sans-serif';
      ctx.fillText(st.sub, bx + 18, by + 98);
    });

    // Left panel: 7-day bars
    ctx.fillStyle = 'rgba(255,255,255,0.035)';
    ctx.fillRect(64, 296, 580, 390);
    ctx.strokeStyle = 'rgba(255,255,255,0.09)';
    ctx.strokeRect(64, 296, 580, 390);

    ctx.fillStyle = '#cbd5e1';
    ctx.font = 'bold 15px system-ui, sans-serif';
    ctx.fillText('SON 7 GÜN DAĞILIMI', 88, 332);

    const maxBarH = Math.max(1, ...report.week.map((d) => d.hours));
    report.week.forEach((d, idx) => {
      const barAreaX = 96 + idx * 74;
      const barMaxPx = 220;
      const barH = d.hours > 0 ? Math.max(10, Math.round((d.hours / maxBarH) * barMaxPx)) : 4;
      const barY = 595 - barH;
      ctx.fillStyle = d.isToday ? theme.accentColor : rgbaFromHex(theme.accentColor, 0.6);
      ctx.fillRect(barAreaX, barY, 42, barH);

      ctx.fillStyle = '#94a3b8';
      ctx.font = 'bold 13px system-ui, sans-serif';
      ctx.fillText(Strings.weekdayShort(lang, d.weekday), barAreaX + 8, 626);

      ctx.fillStyle = '#e2e8f0';
      ctx.font = '600 12px system-ui, sans-serif';
      ctx.fillText(`${d.hours.toFixed(1)}s`, barAreaX + 4, barY - 10);
    });

    // Right panel: Top subjects
    ctx.fillStyle = 'rgba(255,255,255,0.035)';
    ctx.fillRect(668, 296, 468, 390);
    ctx.strokeStyle = 'rgba(255,255,255,0.09)';
    ctx.strokeRect(668, 296, 468, 390);

    ctx.fillStyle = '#cbd5e1';
    ctx.font = 'bold 15px system-ui, sans-serif';
    ctx.fillText('DERS ODAK DAĞILIMI', 694, 332);

    if (report.topSubjects.length === 0) {
      ctx.fillStyle = '#64748b';
      ctx.font = '500 15px system-ui, sans-serif';
      ctx.fillText('Henüz ders bazlı süre kaydı bulunmuyor.', 694, 390);
    } else {
      report.topSubjects.forEach((s, idx) => {
        const y = 374 + idx * 60;
        const pct = report.totalSubjSec > 0 ? Math.round((s.seconds / report.totalSubjSec) * 100) : 0;
        const color = getSubjectColor(s.subject, subjects);

        ctx.fillStyle = '#f8fafc';
        ctx.font = 'bold 16px system-ui, sans-serif';
        ctx.fillText(s.subject, 694, y);

        ctx.fillStyle = '#cbd5e1';
        ctx.font = '600 14px system-ui, sans-serif';
        ctx.fillText(`${formatHM(s.seconds / 3600)} · %${pct}`, 980, y);

        ctx.fillStyle = 'rgba(255,255,255,0.08)';
        ctx.fillRect(694, y + 12, 416, 10);
        ctx.fillStyle = color;
        ctx.fillRect(694, y + 12, Math.max(12, Math.round((416 * pct) / 100)), 10);
      });
    }

    const link = document.createElement('a');
    link.download = `odak-haftalik-rapor-${report.endKey || 'ozet'}.png`;
    link.href = canvas.toDataURL('image/png');
    link.click();
  };

  return (
    <div
      onClick={onClose}
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 95,
        background: 'rgba(2, 6, 23, 0.86)',
        display: 'grid',
        placeItems: 'center',
        padding: 16,
      }}
    >
      <style>{`
        @media print {
          body * { visibility: hidden !important; }
          #odak-weekly-report-print, #odak-weekly-report-print * { visibility: visible !important; }
          #odak-weekly-report-print {
            position: fixed !important;
            inset: 0 !important;
            background: #ffffff !important;
            color: #0f172a !important;
            border: none !important;
            box-shadow: none !important;
          }
          .odak-no-print { display: none !important; }
        }
      `}</style>
      <div
        id="odak-weekly-report-print"
        ref={cardRef}
        onClick={(e) => e.stopPropagation()}
        style={{
          width: '100%',
          maxWidth: 640,
          maxHeight: '90vh',
          overflowY: 'auto',
          borderRadius: 14,
          background: theme.cardBg,
          border: `1px solid ${theme.cardBorder}`,
          padding: 20,
          color: theme.textPrimary,
          display: 'flex',
          flexDirection: 'column',
          gap: 14,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10 }}>
          <div>
            <div style={{ fontSize: 10.5, fontWeight: 700, letterSpacing: '0.14em', color: theme.accentColor, display: 'inline-flex', alignItems: 'center', gap: 5 }}>
              <Sparkles size={12} />
              {tr('WEEKLY STUDY REPORT')}
            </div>
            <div style={{ fontSize: 13, color: theme.textMuted, marginTop: 2 }}>
              {report.startKey} → {report.endKey}
            </div>
          </div>
          <button
            type="button"
            className="odak-no-print"
            onClick={onClose}
            style={{
              width: 30,
              height: 30,
              borderRadius: 8,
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

        {/* Summary KPI grid */}
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(125px, 1fr))', gap: 8 }}>
          <div style={{ padding: 10, borderRadius: 9, background: theme.rowAlt }}>
            <div style={{ fontSize: 10, fontWeight: 700, color: theme.textMuted }}>{tr('TOTAL TIME')}</div>
            <div style={{ fontSize: 18, fontWeight: 800, marginTop: 2 }}>{formatHM(report.totalHours)}</div>
            <div style={{ fontSize: 10.5, color: theme.accentColor }}>%{report.goalPct}</div>
          </div>
          <div style={{ padding: 10, borderRadius: 9, background: theme.rowAlt }}>
            <div style={{ fontSize: 10, fontWeight: 700, color: theme.textMuted }}>{tr('STREAK')}</div>
            <div style={{ fontSize: 18, fontWeight: 800, marginTop: 2, color: theme.accentColor }}>
              {report.streak} {tr('days')}
            </div>
            <div style={{ fontSize: 10.5, color: theme.textMuted }}>{tr('active streak')}</div>
          </div>
          <div style={{ padding: 10, borderRadius: 9, background: theme.rowAlt }}>
            <div style={{ fontSize: 10, fontWeight: 700, color: theme.textMuted }}>{tr('SOLVED QUESTIONS')}</div>
            <div style={{ fontSize: 18, fontWeight: 800, marginTop: 2 }}>{report.weeklyQuestions}</div>
            <div style={{ fontSize: 10.5, color: theme.textMuted }}>{tr('last 7 days')}</div>
          </div>
          <div style={{ padding: 10, borderRadius: 9, background: theme.rowAlt }}>
            <div style={{ fontSize: 10, fontWeight: 700, color: theme.textMuted }}>{tr('EXAM AVG')}</div>
            <div style={{ fontSize: 18, fontWeight: 800, marginTop: 2 }}>
              {report.examCount > 0 ? `${report.avgNet.toFixed(1)}` : '—'}
            </div>
            <div style={{ fontSize: 10.5, color: theme.textMuted }}>
              {report.latestExam ? `${tr('Last')}: ${report.latestExam.net}` : tr('No data')}
            </div>
          </div>
        </div>

        {/* 7-day breakdown */}
        <div style={{ padding: 12, borderRadius: 10, background: theme.rowAlt }}>
          <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.12em', color: theme.textMuted, marginBottom: 8 }}>
            {tr('DAILY HOURS')}
          </div>
          <div style={{ display: 'flex', alignItems: 'flex-end', gap: 8, height: 100 }}>
            {report.week.map((day) => {
              const maxH = Math.max(1, ...report.week.map((d) => d.hours));
              const pct = day.hours > 0 ? Math.max(8, Math.round((day.hours / maxH) * 100)) : 4;
              return (
                <div key={day.key} style={{ flex: 1, height: '100%', display: 'flex', flexDirection: 'column', justifyContent: 'flex-end', alignItems: 'center', gap: 4 }}>
                  <span style={{ fontSize: 9.5, color: theme.textMuted }}>{day.hours.toFixed(1)}s</span>
                  <div
                    style={{
                      width: '70%',
                      height: `${pct}%`,
                      borderRadius: 4,
                      background: theme.accentColor,
                      opacity: day.isToday ? 1 : 0.65,
                    }}
                  />
                  <span style={{ fontSize: 10, fontWeight: day.isToday ? 700 : 500, color: theme.textSecondary }}>
                    {Strings.weekdayShort(lang, day.weekday)}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Top Subjects */}
        {report.topSubjects.length > 0 && (
          <div style={{ padding: 12, borderRadius: 10, background: theme.rowAlt, display: 'flex', flexDirection: 'column', gap: 7 }}>
            <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.12em', color: theme.textMuted }}>
              {tr('TOP SUBJECTS')}
            </div>
            {report.topSubjects.map((s) => {
              const pct = report.totalSubjSec > 0 ? Math.round((s.seconds / report.totalSubjSec) * 100) : 0;
              return (
                <div key={s.subject} style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12 }}>
                  <span style={{ fontWeight: 600 }}>{s.subject}</span>
                  <span style={{ fontVariantNumeric: 'tabular-nums', color: theme.textSecondary }}>
                    {formatHM(s.seconds / 3600)} (%{pct})
                  </span>
                </div>
              );
            })}
          </div>
        )}

        {/* Export buttons */}
        <div className="odak-no-print" style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => window.print()}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 6,
              padding: '7px 13px',
              borderRadius: 8,
              border: `1px solid ${theme.cardBorder}`,
              background: theme.buttonBg,
              color: theme.textPrimary,
              fontSize: 12,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            <Printer size={14} />
            {tr('Print / PDF')}
          </button>
          <button
            type="button"
            onClick={handleDownloadPng}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 6,
              padding: '7px 14px',
              borderRadius: 8,
              border: 'none',
              background: theme.accentColor,
              color: theme.onAccentFg,
              fontSize: 12,
              fontWeight: 700,
              cursor: 'pointer',
            }}
          >
            <Download size={14} />
            {tr('Download PNG')}
          </button>
        </div>
      </div>
    </div>
  );
};
