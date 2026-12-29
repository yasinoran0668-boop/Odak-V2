import crypto from 'node:crypto';
import path from 'node:path';
import express from 'express';
import cookieParser from 'cookie-parser';
import {
  SESSION_COOKIE_NAME,
  STATE_COOKIE_NAME,
  consumeOAuthState,
  createOAuthState,
  deleteSpotifySession,
  getRedirectUri,
  getSpotifySession,
  isAllowedRequestOrigin,
  renderOAuthCallbackHtml,
  saveSpotifySession,
  updateSpotifySessionTokens,
} from './server/oauthHelpers.ts';

const SPOTIFY_AUTHORIZE_URL = 'https://accounts.spotify.com/authorize';
const SPOTIFY_TOKEN_URL = 'https://accounts.spotify.com/api/token';
const SPOTIFY_API_BASE = 'https://api.spotify.com/v1';
const SPOTIFY_SCOPES = [
  'streaming',
  'user-read-email',
  'user-read-private',
  'user-read-playback-state',
  'user-modify-playback-state',
  'playlist-read-private',
  'playlist-read-collaborative',
  'user-library-read',
].join(' ');

const YOUTUBE_ALLOWED_HOSTS = new Set([
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'youtu.be',
  'music.youtube.com',
]);

const SPOTIFY_DEVICE_RE = /^[a-zA-Z0-9_-]{1,128}$/;
const SPOTIFY_CONTEXT_URI_RE = /^spotify:(playlist|album|artist|show):[a-zA-Z0-9]{10,40}$/;
const SPOTIFY_TRACK_URI_RE = /^spotify:(track|episode):[a-zA-Z0-9]{10,40}$/;

const app = express();
app.set('trust proxy', 1);
app.use(express.json());
app.use(cookieParser());

const BASE_COOKIE_OPTIONS = {
  httpOnly: true,
  secure: true,
  sameSite: 'none' as const,
  path: '/',
};

const STATE_COOKIE_BASE = {
  httpOnly: true,
  secure: true,
  sameSite: 'none' as const,
  path: '/auth/callback',
};

function getSpotifyCreds(): { clientId: string; clientSecret: string } {
  return {
    clientId: (process.env['SPOTIFY_CLIENT_ID'] || '').trim(),
    clientSecret: (process.env['SPOTIFY_CLIENT_SECRET'] || '').trim(),
  };
}

function getBasicAuthHeader(clientId: string, clientSecret: string): string {
  return `Basic ${Buffer.from(`${clientId}:${clientSecret}`, 'utf8').toString('base64')}`;
}

async function getValidSpotifyAccessToken(sessionId: string | undefined): Promise<string | null> {
  const entry = getSpotifySession(sessionId);
  if (!entry || !sessionId) return null;

  if (Date.now() < entry.tokenExpiresAt - 60_000) {
    return entry.accessToken;
  }

  // Refresh expired access token using refresh_token
  const { clientId, clientSecret } = getSpotifyCreds();
  if (!clientId || !clientSecret || !entry.refreshToken) {
    return null;
  }

  try {
    const resp = await fetch(SPOTIFY_TOKEN_URL, {
      method: 'POST',
      headers: {
        Authorization: getBasicAuthHeader(clientId, clientSecret),
        'Content-Type': 'application/x-www-form-urlencoded',
        Accept: 'application/json',
      },
      body: new URLSearchParams({
        grant_type: 'refresh_token',
        refresh_token: entry.refreshToken,
      }),
    });
    if (!resp.ok) {
      if (resp.status === 400 || resp.status === 401) {
        deleteSpotifySession(sessionId);
      }
      return null;
    }
    const data = (await resp.json()) as {
      access_token?: string;
      expires_in?: number;
      refresh_token?: string;
    };
    if (!data.access_token) return null;
    updateSpotifySessionTokens(
      sessionId,
      data.access_token,
      Number(data.expires_in) || 3600,
      data.refresh_token,
    );
    return data.access_token;
  } catch {
    return null;
  }
}

function requireOrigin(req: express.Request, res: express.Response): boolean {
  if (!isAllowedRequestOrigin(req.headers.origin)) {
    res.status(403).json({ error: 'Forbidden origin' });
    return false;
  }
  return true;
}

// 1. Generate Spotify Authorization URL
app.get(['/api/auth/url', '/api/spotify/auth/url'], (_req, res) => {
  const { clientId, clientSecret } = getSpotifyCreds();
  if (!clientId || !clientSecret) {
    res.status(500).json({
      error: 'SPOTIFY_CLIENT_ID veya SPOTIFY_CLIENT_SECRET Settings > Secrets içinde tanımlı değil.',
    });
    return;
  }

  const { state, nonce } = createOAuthState();
  res.cookie(STATE_COOKIE_NAME, nonce, {
    ...STATE_COOKIE_BASE,
    maxAge: 10 * 60 * 1000,
  });

  const params = new URLSearchParams({
    client_id: clientId,
    response_type: 'code',
    redirect_uri: getRedirectUri('/auth/callback'),
    scope: SPOTIFY_SCOPES,
    state,
    show_dialog: 'true',
  });
  res.json({ url: `${SPOTIFY_AUTHORIZE_URL}?${params.toString()}` });
});

// 2. OAuth Callback (with & without trailing slash)
app.get(['/auth/callback', '/auth/callback/'], async (req, res) => {
  const error = typeof req.query['error'] === 'string' ? req.query['error'] : undefined;
  const code = typeof req.query['code'] === 'string' ? req.query['code'] : undefined;
  const state = typeof req.query['state'] === 'string' ? req.query['state'] : undefined;
  const stateNonce = req.cookies?.[STATE_COOKIE_NAME] as string | undefined;

  res.clearCookie(STATE_COOKIE_NAME, STATE_COOKIE_BASE);

  if (error || !code || !consumeOAuthState(state, stateNonce)) {
    res.status(400).type('html').send(renderOAuthCallbackHtml(false, error || 'Invalid OAuth state'));
    return;
  }

  const { clientId, clientSecret } = getSpotifyCreds();
  if (!clientId || !clientSecret) {
    res.status(500).type('html').send(renderOAuthCallbackHtml(false, 'Spotify credentials not configured'));
    return;
  }

  try {
    const tokenResp = await fetch(SPOTIFY_TOKEN_URL, {
      method: 'POST',
      headers: {
        Authorization: getBasicAuthHeader(clientId, clientSecret),
        Accept: 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: new URLSearchParams({
        grant_type: 'authorization_code',
        code,
        redirect_uri: getRedirectUri('/auth/callback'),
      }),
    });

    const tokenData = (await tokenResp.json()) as {
      access_token?: string;
      refresh_token?: string;
      expires_in?: number;
      error?: string;
      error_description?: string;
    };

    if (!tokenResp.ok || !tokenData.access_token) {
      throw new Error(tokenData.error_description || tokenData.error || 'Token exchange failed');
    }

    const sessionId = crypto.randomBytes(32).toString('hex');
    saveSpotifySession(
      sessionId,
      tokenData.access_token,
      tokenData.refresh_token || '',
      Number(tokenData.expires_in) || 3600,
    );

    res.cookie(SESSION_COOKIE_NAME, sessionId, {
      ...BASE_COOKIE_OPTIONS,
      maxAge: 14 * 24 * 60 * 60 * 1000,
    });
    res.type('html').send(renderOAuthCallbackHtml(true));
  } catch (err) {
    console.error('Spotify OAuth callback error:', err);
    res.status(500).type('html').send(renderOAuthCallbackHtml(false, 'Token exchange failed'));
  }
});

// 3. Connection status & Spotify profile summary
app.get('/api/auth/status', async (req, res) => {
  const { clientId, clientSecret } = getSpotifyCreds();
  const configured = Boolean(clientId && clientSecret);
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);

  if (!token) {
    res.json({ configured, connected: false, user: null });
    return;
  }

  try {
    const meResp = await fetch(`${SPOTIFY_API_BASE}/me`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!meResp.ok) {
      res.json({ configured, connected: true, user: null });
      return;
    }
    const me = (await meResp.json()) as {
      id?: string;
      display_name?: string;
      product?: string;
      images?: Array<{ url?: string }>;
    };
    res.json({
      configured,
      connected: true,
      user: {
        id: me.id || '',
        displayName: me.display_name || 'Spotify',
        product: me.product || 'open',
        image: me.images?.[0]?.url || '',
      },
    });
  } catch {
    res.json({ configured, connected: true, user: null });
  }
});

// 4. Logout (CSRF-origin verified)
app.post('/api/auth/logout', (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  deleteSpotifySession(sid);
  res.clearCookie(SESSION_COOKIE_NAME, BASE_COOKIE_OPTIONS);
  res.json({ ok: true });
});

// 5. Ephemeral SDK token for Spotify Web Playback SDK (authenticated via HttpOnly session cookie)
app.get('/api/spotify/sdk-token', async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated with Spotify' });
    return;
  }
  res.json({ token });
});

// 6. User playlists
app.get('/api/spotify/playlists', async (req, res) => {
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/playlists?limit=30`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!resp.ok) {
      res.status(resp.status).json({ error: 'Failed to load Spotify playlists' });
      return;
    }
    const data = (await resp.json()) as {
      items?: Array<{
        id: string;
        name: string;
        uri: string;
        images?: Array<{ url: string }>;
        tracks?: { total?: number };
        owner?: { display_name?: string };
      }>;
    };
    const playlists = (data.items || [])
      .filter((p) => p && p.id && p.uri)
      .map((p) => ({
        id: p.id,
        name: p.name || 'Playlist',
        uri: p.uri,
        image: p.images?.[0]?.url || '',
        tracksTotal: p.tracks?.total || 0,
        owner: p.owner?.display_name || '',
      }));
    res.json({ playlists });
  } catch {
    res.status(500).json({ error: 'Spotify request failed' });
  }
});

// 6b. Tracks inside a Spotify playlist (strict playlistId validation)
const SPOTIFY_PLAYLIST_ID_RE = /^[a-zA-Z0-9]{10,40}$/;

app.get('/api/spotify/playlist-tracks', async (req, res) => {
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const playlistId = typeof req.query['playlistId'] === 'string' ? req.query['playlistId'].trim() : '';
  if (!SPOTIFY_PLAYLIST_ID_RE.test(playlistId)) {
    res.status(400).json({ error: 'Invalid playlistId' });
    return;
  }

  try {
    const fields = 'items(track(id,name,uri,duration_ms,artists(name),album(name,images)))';
    const url = `${SPOTIFY_API_BASE}/playlists/${encodeURIComponent(playlistId)}/tracks?limit=50&fields=${encodeURIComponent(fields)}`;
    const resp = await fetch(url, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!resp.ok) {
      res.status(resp.status).json({ error: 'Failed to load playlist tracks' });
      return;
    }
    const data = (await resp.json()) as {
      items?: Array<{
        track?: {
          id?: string | null;
          name?: string;
          uri?: string;
          duration_ms?: number;
          artists?: Array<{ name?: string }>;
          album?: { name?: string; images?: Array<{ url?: string }> };
        } | null;
      }>;
    };
    const tracks = (data.items || [])
      .map((item) => item?.track)
      .filter((t): t is NonNullable<typeof t> => Boolean(t && t.uri && SPOTIFY_TRACK_URI_RE.test(t.uri)))
      .map((t) => ({
        id: t.id || t.uri || '',
        name: (t.name || 'Track').slice(0, 140),
        uri: t.uri || '',
        artists: (t.artists || []).map((a) => a.name).filter(Boolean).join(', ').slice(0, 120),
        durationMs: Number(t.duration_ms) || 0,
        albumImage: t.album?.images?.[0]?.url || '',
      }));
    res.json({ tracks });
  } catch {
    res.status(500).json({ error: 'Spotify playlist tracks request failed' });
  }
});

// 7. Spotify Connect devices
app.get('/api/spotify/devices', async (req, res) => {
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/devices`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!resp.ok) {
      res.status(resp.status).json({ error: 'Failed to load devices' });
      return;
    }
    const data = (await resp.json()) as {
      devices?: Array<{
        id: string | null;
        name: string;
        type: string;
        is_active: boolean;
        volume_percent: number | null;
      }>;
    };
    res.json({ devices: data.devices || [] });
  } catch {
    res.status(500).json({ error: 'Spotify devices request failed' });
  }
});

// 8. Current Spotify playback state
app.get('/api/spotify/playback', async (req, res) => {
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (resp.status === 204) {
      res.json({ active: false });
      return;
    }
    if (!resp.ok) {
      res.status(resp.status).json({ error: 'Failed to load playback state' });
      return;
    }
    const data = (await resp.json()) as {
      is_playing?: boolean;
      progress_ms?: number;
      device?: { id?: string; name?: string; volume_percent?: number };
      item?: {
        id?: string;
        name?: string;
        duration_ms?: number;
        artists?: Array<{ name?: string }>;
        album?: { name?: string; images?: Array<{ url?: string }> };
      } | null;
    };
    res.json({
      active: Boolean(data.item),
      isPlaying: Boolean(data.is_playing),
      progressMs: Number(data.progress_ms) || 0,
      durationMs: Number(data.item?.duration_ms) || 0,
      title: data.item?.name || '',
      artist: (data.item?.artists || []).map((a) => a.name).filter(Boolean).join(', '),
      album: data.item?.album?.name || '',
      artwork: data.item?.album?.images?.[0]?.url || '',
      deviceId: data.device?.id || '',
      deviceName: data.device?.name || '',
      volumePercent: typeof data.device?.volume_percent === 'number' ? data.device.volume_percent : null,
    });
  } catch {
    res.status(500).json({ error: 'Spotify playback request failed' });
  }
});

// 9. Spotify playback mutations (Origin-checked)
app.post('/api/spotify/play', async (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const body = (req.body || {}) as {
    deviceId?: unknown;
    contextUri?: unknown;
    trackUri?: unknown;
    uris?: unknown;
  };

  const deviceId =
    typeof body.deviceId === 'string' && SPOTIFY_DEVICE_RE.test(body.deviceId)
      ? body.deviceId
      : undefined;

  const payload: Record<string, unknown> = {};
  if (typeof body.contextUri === 'string') {
    if (!SPOTIFY_CONTEXT_URI_RE.test(body.contextUri)) {
      res.status(400).json({ error: 'Invalid Spotify contextUri' });
      return;
    }
    payload.context_uri = body.contextUri;
    if (typeof body.trackUri === 'string' && body.trackUri.length > 0) {
      if (!SPOTIFY_TRACK_URI_RE.test(body.trackUri)) {
        res.status(400).json({ error: 'Invalid Spotify trackUri' });
        return;
      }
      payload.offset = { uri: body.trackUri };
    }
  } else if (Array.isArray(body.uris)) {
    const validUris = body.uris.filter(
      (u): u is string => typeof u === 'string' && SPOTIFY_TRACK_URI_RE.test(u),
    );
    if (validUris.length === 0) {
      res.status(400).json({ error: 'Invalid Spotify uris' });
      return;
    }
    payload.uris = validUris.slice(0, 50);
  }

  const qs = deviceId ? `?device_id=${encodeURIComponent(deviceId)}` : '';
  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/play${qs}`, {
      method: 'PUT',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: Object.keys(payload).length > 0 ? JSON.stringify(payload) : undefined,
    });
    if (resp.status === 204 || resp.ok) {
      res.json({ ok: true });
      return;
    }
    const errText = await resp.text().catch(() => '');
    res.status(resp.status).json({ error: errText || 'Spotify play failed' });
  } catch {
    res.status(500).json({ error: 'Spotify play request failed' });
  }
});

app.post('/api/spotify/pause', async (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const rawDeviceId = (req.body as { deviceId?: unknown } | undefined)?.deviceId;
  const deviceId =
    typeof rawDeviceId === 'string' && SPOTIFY_DEVICE_RE.test(rawDeviceId) ? rawDeviceId : undefined;
  const qs = deviceId ? `?device_id=${encodeURIComponent(deviceId)}` : '';

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/pause${qs}`, {
      method: 'PUT',
      headers: { Authorization: `Bearer ${token}` },
    });
    if (resp.status === 204 || resp.ok) {
      res.json({ ok: true });
      return;
    }
    res.status(resp.status).json({ error: 'Spotify pause failed' });
  } catch {
    res.status(500).json({ error: 'Spotify pause request failed' });
  }
});

app.post('/api/spotify/next', async (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  const rawDeviceId = (req.body as { deviceId?: unknown } | undefined)?.deviceId;
  const deviceId =
    typeof rawDeviceId === 'string' && SPOTIFY_DEVICE_RE.test(rawDeviceId) ? rawDeviceId : undefined;
  const qs = deviceId ? `?device_id=${encodeURIComponent(deviceId)}` : '';

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/next${qs}`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
    });
    if (resp.status === 204 || resp.ok) {
      res.json({ ok: true });
      return;
    }
    res.status(resp.status).json({ error: 'Spotify next failed' });
  } catch {
    res.status(500).json({ error: 'Spotify next request failed' });
  }
});

app.post('/api/spotify/previous', async (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  const rawDeviceId = (req.body as { deviceId?: unknown } | undefined)?.deviceId;
  const deviceId =
    typeof rawDeviceId === 'string' && SPOTIFY_DEVICE_RE.test(rawDeviceId) ? rawDeviceId : undefined;
  const qs = deviceId ? `?device_id=${encodeURIComponent(deviceId)}` : '';

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/previous${qs}`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
    });
    if (resp.status === 204 || resp.ok) {
      res.json({ ok: true });
      return;
    }
    res.status(resp.status).json({ error: 'Spotify previous failed' });
  } catch {
    res.status(500).json({ error: 'Spotify previous request failed' });
  }
});

app.post('/api/spotify/volume', async (req, res) => {
  if (!requireOrigin(req, res)) return;
  const sid = req.cookies?.[SESSION_COOKIE_NAME] as string | undefined;
  const token = await getValidSpotifyAccessToken(sid);
  if (!token) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }
  const body = (req.body || {}) as { volumePercent?: unknown; deviceId?: unknown };
  const vol = Math.max(0, Math.min(100, Math.round(Number(body.volumePercent) || 0)));
  const deviceId =
    typeof body.deviceId === 'string' && SPOTIFY_DEVICE_RE.test(body.deviceId)
      ? body.deviceId
      : undefined;
  const qs = `?volume_percent=${vol}${deviceId ? `&device_id=${encodeURIComponent(deviceId)}` : ''}`;

  try {
    const resp = await fetch(`${SPOTIFY_API_BASE}/me/player/volume${qs}`, {
      method: 'PUT',
      headers: { Authorization: `Bearer ${token}` },
    });
    if (resp.status === 204 || resp.ok) {
      res.json({ ok: true });
      return;
    }
    res.status(resp.status).json({ error: 'Spotify volume failed' });
  } catch {
    res.status(500).json({ error: 'Spotify volume request failed' });
  }
});

// 10. Strict SSRF-allowlisted YouTube oEmbed metadata lookup
app.get('/api/youtube/oembed', async (req, res) => {
  const rawUrl = typeof req.query['url'] === 'string' ? req.query['url'].trim() : '';
  if (!rawUrl || rawUrl.length > 500) {
    res.status(400).json({ error: 'Invalid YouTube URL' });
    return;
  }
  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    res.status(400).json({ error: 'Invalid YouTube URL' });
    return;
  }
  if (parsed.protocol !== 'https:' || !YOUTUBE_ALLOWED_HOSTS.has(parsed.hostname.toLowerCase())) {
    res.status(400).json({ error: 'Only YouTube HTTPS URLs are allowed' });
    return;
  }

  try {
    const oembedUrl = `https://www.youtube.com/oembed?url=${encodeURIComponent(parsed.toString())}&format=json`;
    const resp = await fetch(oembedUrl);
    if (!resp.ok) {
      res.status(resp.status).json({ error: 'Could not fetch YouTube metadata' });
      return;
    }
    const data = (await resp.json()) as {
      title?: string;
      author_name?: string;
      thumbnail_url?: string;
    };
    res.json({
      title: String(data.title || '').slice(0, 140),
      author: String(data.author_name || '').slice(0, 80),
      thumbnail: String(data.thumbnail_url || '').slice(0, 300),
    });
  } catch {
    res.status(500).json({ error: 'YouTube metadata request failed' });
  }
});

async function startServer() {
  const port = Number(process.env['PORT'] || 3000);
  if (process.env['NODE_ENV'] !== 'production') {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: { middlewareMode: true, hmr: false, ws: false },
      appType: 'spa',
    });
    // HMR is disabled behind AI Studio's reverse proxy; serve a clean /@vite/client
    // shim supporting CSS style injection without opening a WebSocket connection.
    app.get('/@vite/client', (_req, res) => {
      res.type('application/javascript').send(`
const sheetsMap = new Map();
export function updateStyle(id, content) {
  let style = sheetsMap.get(id);
  if (!style) {
    style = document.createElement('style');
    style.setAttribute('type', 'text/css');
    style.setAttribute('data-vite-dev-id', id);
    style.textContent = content;
    document.head.appendChild(style);
    sheetsMap.set(id, style);
  } else {
    style.textContent = content;
  }
}
export function removeStyle(id) {
  const style = sheetsMap.get(id);
  if (style) {
    document.head.removeChild(style);
    sheetsMap.delete(id);
  }
}
export function createHotContext() {
  return {
    data: {},
    accept() {},
    acceptExports() {},
    dispose() {},
    prune() {},
    decline() {},
    invalidate() {},
    on() {},
    off() {},
    send() {},
  };
}
export function injectQuery(url) { return url; }
export class ErrorOverlay {}
`);
    });
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve('dist');
    app.use(express.static(distPath));
    app.get(/.*/, (_req, res) => {
      res.sendFile(path.join(distPath, 'index.html'));
    });
  }

  app.listen(port, '0.0.0.0', () => {
    console.log(`Odak server listening on http://0.0.0.0:${port}`);
  });
}

startServer();
