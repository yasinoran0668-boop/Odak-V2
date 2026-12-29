// Screen Wake Lock API manager to keep screen awake during study sessions.

interface WakeLockSentinelLike {
  released: boolean;
  release(): Promise<void>;
  addEventListener(type: string, cb: () => void): void;
}

class WakeLockManager {
  private sentinel: WakeLockSentinelLike | null = null;
  private desired = false;
  private listeners = new Set<() => void>();
  private boundVis = false;

  isSupported(): boolean {
    return typeof navigator !== 'undefined' && 'wakeLock' in navigator;
  }

  isActive(): boolean {
    return Boolean(this.sentinel && !this.sentinel.released);
  }

  isDesired(): boolean {
    return this.desired;
  }

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  private notify() {
    this.listeners.forEach((fn) => fn());
  }

  private bindVisibilityListener() {
    if (this.boundVis || typeof document === 'undefined') return;
    this.boundVis = true;
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && this.desired && !this.isActive()) {
        void this.acquire();
      }
    });
  }

  async setEnabled(enabled: boolean): Promise<boolean> {
    this.desired = enabled;
    this.bindVisibilityListener();
    if (enabled) {
      return this.acquire();
    }
    await this.release();
    return false;
  }

  async acquire(): Promise<boolean> {
    if (!this.isSupported()) {
      this.notify();
      return false;
    }
    if (this.isActive()) return true;
    try {
      const nav = navigator as unknown as {
        wakeLock: { request(type: 'screen'): Promise<WakeLockSentinelLike> };
      };
      const sentinel = await nav.wakeLock.request('screen');
      this.sentinel = sentinel;
      sentinel.addEventListener('release', () => {
        if (this.sentinel === sentinel) {
          this.sentinel = null;
          this.notify();
        }
      });
      this.notify();
      return true;
    } catch {
      this.sentinel = null;
      this.notify();
      return false;
    }
  }

  async release(): Promise<void> {
    this.desired = false;
    const s = this.sentinel;
    this.sentinel = null;
    if (s && !s.released) {
      try {
        await s.release();
      } catch {
        // ignore
      }
    }
    this.notify();
  }
}

export const wakeLockManager = new WakeLockManager();
