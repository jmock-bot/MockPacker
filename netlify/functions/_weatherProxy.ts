/**
 * Authenticated weather proxy with an injectable auth gate and upstream fetch.
 * No provider request is sent for unauthenticated or malformed input.
 */
type AuthResult =
  | { ok: true; userId: string }
  | { ok: false; status: number; reason: 'unconfigured' | 'no_token' | 'invalid_token' };
type Authenticate = (request: Request) => Promise<AuthResult>;
type Fetch = typeof globalThis.fetch;

const json = (body: unknown, status = 200, additionalHeaders: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json',
      'x-content-type-options': 'nosniff',
      // This endpoint is authenticated; never serve its response via public cache.
      'cache-control': 'private, no-store',
      ...additionalHeaders,
    },
  });

function civilDate(value: string | null): number | null {
  if (!value || !/^\d{4}-\d{2}-\d{2}$/.test(value) || value.startsWith('0000')) return null;
  const ms = Date.parse(value + 'T00:00:00.000Z');
  return Number.isFinite(ms) && new Date(ms).toISOString().slice(0, 10) === value ? ms : null;
}
function coordinate(value: string | null, bound: number): number | null {
  if (value === null || value.trim() === '' || !/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$/.test(value)) return null;
  const n = Number(value);
  return Number.isFinite(n) && Math.abs(n) <= bound ? n : null;
}

export function makeWeatherHandler(authenticate: Authenticate, fetchUpstream: Fetch = globalThis.fetch) {
  return async (req: Request): Promise<Response> => {
    if (req.method !== 'GET') return json({ ok: false, error: 'GET only.' }, 405, { allow: 'GET' });

    let auth: AuthResult;
    try {
      auth = await authenticate(req);
    } catch {
      return json({ ok: false, error: 'Authentication service unavailable.' }, 503);
    }
    if (!auth.ok) {
      const error = auth.reason === 'unconfigured' ? 'Server is not configured.'
        : auth.reason === 'no_token' ? 'Sign in first.' : 'Session expired — sign in again.';
      return json({ ok: false, error }, auth.status);
    }

    const url = new URL(req.url);
    for (const name of ['lat', 'lon', 'start', 'end']) {
      if (url.searchParams.getAll(name).length !== 1) {
        return json({ ok: false, error: 'Provide lat, lon, start and end exactly once.' }, 400);
      }
    }
    const lat = coordinate(url.searchParams.get('lat'), 90);
    const lon = coordinate(url.searchParams.get('lon'), 180);
    const start = url.searchParams.get('start')!;
    const end = url.searchParams.get('end')!;
    const a = civilDate(start);
    const b = civilDate(end);
    const dayMS = 86_400_000;
    if (lat === null || lon === null || a === null || b === null || b < a || b - a > 15 * dayMS) {
      return json({ ok: false, error: 'Provide valid coordinates and an ordered forecast range of at most 16 days.' }, 400);
    }

    const params = new URLSearchParams({
      latitude: String(lat),
      longitude: String(lon),
      daily: 'temperature_2m_max,temperature_2m_min,precipitation_probability_max,windspeed_10m_max,weathercode',
      temperature_unit: 'fahrenheit',
      windspeed_unit: 'mph',
      timezone: 'auto',
      start_date: start,
      end_date: end,
    });
    try {
      const res = await fetchUpstream(`https://api.open-meteo.com/v1/forecast?${params}`, {
        signal: AbortSignal.timeout(8000),
      });
      if (!res.ok) return json({ ok: false, error: 'Weather provider error.' }, 502);
      return json({ ok: true, data: await res.json() });
    } catch {
      return json({ ok: false, error: 'Weather provider did not respond.' }, 504);
    }
  };
}
