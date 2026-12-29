import React, { useEffect, useState } from 'react';
import { WifiOff } from 'lucide-react';

interface OfflineIndicatorProps {
  tr: (text: string) => string;
}

export const OfflineIndicator: React.FC<OfflineIndicatorProps> = ({ tr }) => {
  const [online, setOnline] = useState(typeof navigator !== 'undefined' ? navigator.onLine : true);

  useEffect(() => {
    const onOnline = () => setOnline(true);
    const onOffline = () => setOnline(false);
    window.addEventListener('online', onOnline);
    window.addEventListener('offline', onOffline);
    return () => {
      window.removeEventListener('online', onOnline);
      window.removeEventListener('offline', onOffline);
    };
  }, []);

  if (online) return null;

  return (
    <div
      style={{
        position: 'fixed',
        bottom: 14,
        left: 14,
        zIndex: 110,
        display: 'inline-flex',
        alignItems: 'center',
        gap: 7,
        padding: '6px 12px',
        borderRadius: 999,
        background: '#d97706',
        color: '#ffffff',
        fontSize: 11.5,
        fontWeight: 700,
        boxShadow: '0 8px 24px rgba(0,0,0,0.35)',
      }}
    >
      <WifiOff size={13} />
      <span>{tr('Offline mode — cached data active')}</span>
    </div>
  );
};
