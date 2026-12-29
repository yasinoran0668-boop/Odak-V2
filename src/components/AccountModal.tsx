import React, { useState } from 'react';
import { CheckCircle2, Cloud, CloudOff, LogIn, LogOut, RefreshCw, ShieldCheck, X } from 'lucide-react';
import { ThemePalette, rgbaFromHex } from '../lib/theme';
import { CloudSyncSnapshot, cloudSync } from '../lib/cloudSync';

interface AccountModalProps {
  open: boolean;
  syncState: CloudSyncSnapshot;
  theme: ThemePalette;
  tr: (text: string, a?: string | number, b?: string | number) => string;
  onClose: () => void;
}

export const AccountModal: React.FC<AccountModalProps> = ({ open, syncState, theme, tr, onClose }) => {
  const [busy, setBusy] = useState(false);
  const [localError, setLocalError] = useState('');

  if (!open) return null;

  const { user, status, lastSyncedAt, errorMessage } = syncState;

  const handleSignIn = async () => {
    setBusy(true);
    setLocalError('');
    try {
      await cloudSync.signInWithGoogle();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      if (!msg.toLowerCase().includes('popup-closed')) {
        setLocalError(msg);
      }
    } finally {
      setBusy(false);
    }
  };

  const handleSyncNow = async () => {
    setBusy(true);
    setLocalError('');
    try {
      await cloudSync.syncNow();
    } catch (err) {
      setLocalError(err instanceof Error ? err.message : String(err));
    } finally {
      setBusy(false);
    }
  };

  const handleSignOut = async () => {
    setBusy(true);
    setLocalError('');
    try {
      await cloudSync.signOutUser();
    } catch (err) {
      setLocalError(err instanceof Error ? err.message : String(err));
    } finally {
      setBusy(false);
    }
  };

  const statusLabel =
    status === 'synced'
      ? tr('Synced across devices')
      : status === 'syncing'
        ? tr('Syncing...')
        : status === 'connecting'
          ? tr('Connecting...')
          : status === 'offline'
            ? tr('Offline mode — saved locally')
            : status === 'error'
              ? tr('Sync error')
              : '';

  const formattedLastSync = lastSyncedAt
    ? new Intl.DateTimeFormat(undefined, { hour: '2-digit', minute: '2-digit', second: '2-digit' }).format(
        new Date(lastSyncedAt)
      )
    : null;

  const userInitial = (user?.displayName || user?.email || 'O').trim().charAt(0).toUpperCase();

  return (
    <div
      onClick={onClose}
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 95,
        background: 'rgba(0, 0, 0, 0.68)',
        backdropFilter: 'blur(6px)',
        display: 'grid',
        placeItems: 'center',
        padding: 16,
      }}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        style={{
          width: '100%',
          maxWidth: 440,
          borderRadius: 14,
          background: theme.cardBg,
          borderWidth: 1,
          borderStyle: 'solid',
          borderColor: theme.cardBorderHover,
          boxShadow: '0 24px 60px rgba(0, 0, 0, 0.65)',
          overflow: 'hidden',
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '14px 18px',
            borderBottom: `1px solid ${theme.cardBorder}`,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <Cloud size={16} color={theme.accentColor} />
            <span style={{ color: theme.textPrimary, fontSize: 14.5, fontWeight: 700 }}>{tr('Cloud Sync')}</span>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label={tr('Close')}
            style={{
              width: 30,
              height: 30,
              borderRadius: 8,
              borderWidth: 1,
              borderStyle: 'solid',
              borderColor: theme.cardBorder,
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

        <div style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 14 }}>
          {!user ? (
            <>
              <p style={{ margin: 0, fontSize: 12.5, lineHeight: 1.55, color: theme.textSecondary }}>
                {tr(
                  'Sign in with the same Google account on your phone and computer to automatically sync study hours, notes, daily intentions, goals, exams, and settings.'
                )}
              </p>

              <div
                style={{
                  borderRadius: 10,
                  background: theme.subCardBg,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                  padding: '10px 12px',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 8,
                  fontSize: 11.5,
                  color: theme.textMuted,
                  lineHeight: 1.45,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'flex-start', gap: 8 }}>
                  <CloudOff size={14} color={theme.accentColor} style={{ flexShrink: 0, marginTop: 1 }} />
                  <span>
                    {tr(
                      'Works offline too: changes made without internet are saved on your device and synced automatically once connected.'
                    )}
                  </span>
                </div>
                <div style={{ display: 'flex', alignItems: 'flex-start', gap: 8 }}>
                  <ShieldCheck size={14} color={theme.accentColor} style={{ flexShrink: 0, marginTop: 1 }} />
                  <span>{tr('Your local notes and study logs are preserved and merged on sign-in.')}</span>
                </div>
              </div>

              <button
                type="button"
                disabled={busy}
                onClick={() => void handleSignIn()}
                style={{
                  height: 40,
                  borderRadius: 9,
                  border: 'none',
                  background: theme.accentColor,
                  color: theme.onAccentFg,
                  fontSize: 13,
                  fontWeight: 700,
                  display: 'inline-flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 8,
                  cursor: busy ? 'wait' : 'pointer',
                  opacity: busy ? 0.7 : 1,
                }}
              >
                <LogIn size={15} />
                {tr('Sign in with Google')}
              </button>
            </>
          ) : (
            <>
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 12,
                  padding: 12,
                  borderRadius: 10,
                  background: theme.subCardBg,
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor: theme.cardBorder,
                }}
              >
                {user.photoURL ? (
                  <img
                    src={user.photoURL}
                    alt={user.displayName || 'User'}
                    referrerPolicy="no-referrer"
                    style={{ width: 40, height: 40, borderRadius: '50%', objectFit: 'cover', flexShrink: 0 }}
                  />
                ) : (
                  <div
                    style={{
                      width: 40,
                      height: 40,
                      borderRadius: '50%',
                      background: rgbaFromHex(theme.accentColor, 0.2),
                      color: theme.accentColor,
                      display: 'grid',
                      placeItems: 'center',
                      fontSize: 16,
                      fontWeight: 800,
                      flexShrink: 0,
                    }}
                  >
                    {userInitial}
                  </div>
                )}
                <div style={{ minWidth: 0, flex: 1 }}>
                  <div style={{ fontSize: 10, color: theme.textMuted, fontWeight: 700, letterSpacing: '0.08em' }}>
                    {tr('Signed in as')}
                  </div>
                  <div
                    style={{
                      fontSize: 13.5,
                      fontWeight: 700,
                      color: theme.textPrimary,
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                    }}
                  >
                    {user.displayName || user.email}
                  </div>
                  {user.displayName && user.email && (
                    <div
                      style={{
                        fontSize: 11,
                        color: theme.textSecondary,
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                      }}
                    >
                      {user.email}
                    </div>
                  )}
                </div>
              </div>

              <div
                style={{
                  borderRadius: 10,
                  padding: '10px 12px',
                  background:
                    status === 'error'
                      ? 'rgba(239, 68, 68, 0.12)'
                      : status === 'offline'
                        ? 'rgba(245, 158, 11, 0.12)'
                        : rgbaFromHex(theme.accentColor, 0.1),
                  borderWidth: 1,
                  borderStyle: 'solid',
                  borderColor:
                    status === 'error'
                      ? 'rgba(239, 68, 68, 0.35)'
                      : status === 'offline'
                        ? 'rgba(245, 158, 11, 0.35)'
                        : rgbaFromHex(theme.accentColor, 0.3),
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 10,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
                  {status === 'offline' ? (
                    <CloudOff size={15} color="#fbbf24" />
                  ) : (
                    <CheckCircle2 size={15} color={status === 'error' ? '#f87171' : theme.accentColor} />
                  )}
                  <div style={{ minWidth: 0 }}>
                    <div style={{ fontSize: 12, fontWeight: 700, color: theme.textPrimary }}>{statusLabel}</div>
                    {formattedLastSync && (
                      <div style={{ fontSize: 10.5, color: theme.textMuted }}>
                        {tr('Last synced:')} {formattedLastSync}
                      </div>
                    )}
                  </div>
                </div>
              </div>

              <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                <button
                  type="button"
                  disabled={busy}
                  onClick={() => void handleSyncNow()}
                  style={{
                    flex: 1,
                    minWidth: 130,
                    height: 36,
                    borderRadius: 8,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: rgbaFromHex(theme.accentColor, 0.4),
                    background: rgbaFromHex(theme.accentColor, 0.15),
                    color: theme.accentColor,
                    fontSize: 12,
                    fontWeight: 700,
                    display: 'inline-flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 6,
                    cursor: busy ? 'wait' : 'pointer',
                  }}
                >
                  <RefreshCw size={13} />
                  {tr('Sync now')}
                </button>
                <button
                  type="button"
                  disabled={busy}
                  onClick={() => void handleSignOut()}
                  style={{
                    height: 36,
                    padding: '0 14px',
                    borderRadius: 8,
                    borderWidth: 1,
                    borderStyle: 'solid',
                    borderColor: theme.cardBorder,
                    background: theme.buttonBg,
                    color: theme.textSecondary,
                    fontSize: 12,
                    fontWeight: 600,
                    display: 'inline-flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 6,
                    cursor: busy ? 'wait' : 'pointer',
                  }}
                >
                  <LogOut size={13} />
                  {tr('Sign out')}
                </button>
              </div>
            </>
          )}

          {(localError || errorMessage) && (
            <div style={{ fontSize: 11.5, color: '#f87171', lineHeight: 1.45, wordBreak: 'break-word' }}>
              {localError || errorMessage}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
