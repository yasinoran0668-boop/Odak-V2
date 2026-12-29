import React from 'react';

interface ErrorBoundaryState {
  hasError: boolean;
  message: string;
}

export class ErrorBoundary extends React.Component<{ children: React.ReactNode }, ErrorBoundaryState> {
  constructor(props: { children: React.ReactNode }) {
    super(props);
    this.state = { hasError: false, message: '' };
  }

  static getDerivedStateFromError(error: Error): ErrorBoundaryState {
    return {
      hasError: true,
      message: error?.message || 'Beklenmeyen bir hata oluştu.',
    };
  }

  componentDidCatch(error: Error) {
    console.error('Odak ErrorBoundary:', error);
  }

  render() {
    if (this.state.hasError) {
      return (
        <div
          style={{
            minHeight: '100vh',
            background: '#070709',
            color: '#f8fafc',
            display: 'grid',
            placeItems: 'center',
            padding: 24,
            fontFamily: 'system-ui, -apple-system, sans-serif',
          }}
        >
          <div
            style={{
              maxWidth: 420,
              width: '100%',
              borderRadius: 14,
              border: '1px solid rgba(255,255,255,0.12)',
              background: '#0f1117',
              padding: 22,
              display: 'flex',
              flexDirection: 'column',
              gap: 12,
            }}
          >
            <div style={{ fontSize: 16, fontWeight: 700 }}>Bir hata oluştu</div>
            <div style={{ fontSize: 12.5, color: '#94a3b8', lineHeight: 1.5, wordBreak: 'break-word' }}>
              {this.state.message}
            </div>
            <button
              type="button"
              onClick={() => window.location.reload()}
              style={{
                alignSelf: 'flex-start',
                padding: '8px 14px',
                borderRadius: 8,
                border: 'none',
                background: '#00E599',
                color: '#061510',
                fontSize: 12.5,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              Sayfayı Yenile
            </button>
          </div>
        </div>
      );
    }

    return this.props.children;
  }
}
