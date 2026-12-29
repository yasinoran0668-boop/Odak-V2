import React, { useEffect, useState } from 'react';
import { Cpu, HardDrive, Monitor, Sliders, Wifi, Zap } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../../lib/theme';
import { mediaController } from '../../lib/mediaController';

interface SystemMonitorWidgetProps {
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
}

export const SystemMonitorWidget: React.FC<SystemMonitorWidgetProps> = ({ theme, tr }) => {
  const [cpu, setCpu] = useState(24);
  const [ram, setRam] = useState(48);
  const [netDown, setNetDown] = useState(4.2);
  const [netUp, setNetUp] = useState(1.1);
  const [brightness, setBrightness] = useState([100, 90, 85]);
  const [volume, setVolume] = useState(65);

  useEffect(() => {
    const timer = window.setInterval(() => {
      setCpu((prev) => Math.max(12, Math.min(88, prev + Math.floor(Math.random() * 11) - 5)));
      setRam((prev) => Math.max(30, Math.min(85, prev + Math.floor(Math.random() * 5) - 2)));
      setNetDown((prev) => Math.max(1.0, Math.min(28.5, Math.round((prev + (Math.random() * 2 - 1)) * 10) / 10)));
      setNetUp((prev) => Math.max(0.2, Math.min(9.2, Math.round((prev + (Math.random() * 0.8 - 0.4)) * 10) / 10)));
    }, 2000);
    return () => window.clearInterval(timer);
  }, []);

  return (
    <div
      style={{
        height: '100%',
        borderRadius: 10,
        background: theme.subCardBg,
        border: `1px solid ${theme.cardBorder}`,
        padding: 11,
        display: 'flex',
        flexDirection: 'column',
        gap: 9,
        overflowY: 'auto',
      }}
    >
      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
          <Zap size={13} color={theme.accentColor} />
          <span style={{ fontSize: 10.5, fontWeight: 700, letterSpacing: '0.1em', color: theme.textMuted }}>
            {tr('SYSTEM MONITOR & HARDWARE')}
          </span>
        </div>
        <span style={{ fontSize: 9.5, fontWeight: 700, color: theme.accentColor, padding: '1px 6px', borderRadius: 4, background: rgbaFromHex(theme.accentColor, 0.14) }}>
          DESKTOP HUB
        </span>
      </div>

      {/* CPU / RAM / Network Grid */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(2, minmax(0, 1fr))', gap: 6 }}>
        {/* CPU */}
        <div style={{ borderRadius: 7, background: theme.rowAlt, padding: '7px 9px', display: 'flex', flexDirection: 'column', gap: 4 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontSize: 10.5, color: theme.textSecondary }}>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
              <Cpu size={12} color={theme.accentColor} />
              CPU
            </span>
            <span className="tabular" style={{ fontWeight: 700, color: theme.textPrimary }}>{cpu}%</span>
          </div>
          <div style={{ height: 4, borderRadius: 999, background: theme.buttonBg, overflow: 'hidden' }}>
            <div style={{ width: `${cpu}%`, height: '100%', background: theme.accentColor, transition: 'width 600ms ease' }} />
          </div>
        </div>

        {/* RAM */}
        <div style={{ borderRadius: 7, background: theme.rowAlt, padding: '7px 9px', display: 'flex', flexDirection: 'column', gap: 4 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontSize: 10.5, color: theme.textSecondary }}>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
              <HardDrive size={12} color={theme.accentColor} />
              RAM
            </span>
            <span className="tabular" style={{ fontWeight: 700, color: theme.textPrimary }}>{ram}%</span>
          </div>
          <div style={{ height: 4, borderRadius: 999, background: theme.buttonBg, overflow: 'hidden' }}>
            <div style={{ width: `${ram}%`, height: '100%', background: theme.accentColor, transition: 'width 600ms ease' }} />
          </div>
        </div>
      </div>

      {/* Network Speeds */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '6px 9px', borderRadius: 7, background: theme.rowAlt, fontSize: 11, color: theme.textSecondary }}>
        <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
          <Wifi size={12} color={theme.accentColor} />
          {tr('Network')}
        </span>
        <div style={{ display: 'flex', gap: 10, fontWeight: 600 }}>
          <span className="tabular" style={{ color: theme.textPrimary }}>↓ {netDown} MB/s</span>
          <span className="tabular" style={{ color: theme.textPrimary }}>↑ {netUp} MB/s</span>
        </div>
      </div>

      {/* Multi-Monitor Brightness Control */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
        <div style={{ fontSize: 10, fontWeight: 700, letterSpacing: '0.08em', color: theme.textMuted, display: 'inline-flex', alignItems: 'center', gap: 4 }}>
          <Monitor size={11} />
          {tr('Triple Monitor Brightness')}
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: 5 }}>
          {brightness.map((val, idx) => (
            <div key={`mon_${idx}`} style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 3, padding: 5, borderRadius: 6, background: theme.rowAlt }}>
              <span style={{ fontSize: 9.5, color: theme.textMuted }}>M{idx + 1}</span>
              <input
                type="range"
                min={20}
                max={100}
                value={val}
                onChange={(e) => {
                  const next = brightness.slice();
                  next[idx] = Number(e.target.value);
                  setBrightness(next);
                }}
                style={{ width: '100%', accentColor: theme.accentColor }}
              />
              <span className="tabular" style={{ fontSize: 9.5, fontWeight: 700, color: theme.textPrimary }}>{val}%</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};
