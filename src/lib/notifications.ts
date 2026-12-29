// Browser Notification helper for Pomodoro phase alerts and upcoming prayer reminders.

export type NotificationPermissionState = 'default' | 'granted' | 'denied' | 'unsupported';

const sentTags = new Set<string>();

export function getNotificationPermission(): NotificationPermissionState {
  if (typeof window === 'undefined' || !('Notification' in window)) {
    return 'unsupported';
  }
  return Notification.permission;
}

export async function requestNotificationPermission(): Promise<NotificationPermissionState> {
  if (typeof window === 'undefined' || !('Notification' in window)) {
    return 'unsupported';
  }
  if (Notification.permission === 'granted') return 'granted';
  try {
    return await Notification.requestPermission();
  } catch {
    return Notification.permission;
  }
}

export function sendOdakNotification(title: string, body: string, dedupKey?: string): boolean {
  if (typeof window === 'undefined' || !('Notification' in window)) return false;
  if (Notification.permission !== 'granted') return false;
  if (dedupKey) {
    if (sentTags.has(dedupKey)) return false;
    sentTags.add(dedupKey);
    if (sentTags.size > 60) {
      const first = sentTags.values().next().value;
      if (first) sentTags.delete(first);
    }
  }
  try {
    new Notification(title, {
      body,
      icon: '/pwa-192x192.png',
      badge: '/pwa-192x192.png',
      tag: dedupKey || 'odak-alert',
    });
    return true;
  } catch {
    return false;
  }
}
