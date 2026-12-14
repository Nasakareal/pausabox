const EVENTS = new Set([
  'app_open',
  'game_open',
  'game_complete',
  'rewarded_completed',
  'interstitial_shown',
  'interstitial_unavailable',
]);

function bearer(request) {
  const value = request.headers.get('authorization') || '';
  return value.startsWith('Bearer ') ? value.slice(7) : '';
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

async function hashInstall(value, salt) {
  const bytes = new TextEncoder().encode(`${salt}:${value}`);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

async function ingest(request, env) {
  if (!env.INGEST_TOKEN || bearer(request) !== env.INGEST_TOKEN) {
    return json({ error: 'unauthorized' }, 401);
  }
  let body;
  try {
    body = await request.json();
  } catch (_) {
    return json({ error: 'invalid_json' }, 400);
  }
  const event = String(body.event || '');
  const game = body.game == null ? null : String(body.game);
  const installId = String(body.installId || '');
  const platform = String(body.platform || 'unknown');
  const occurred = new Date(String(body.occurredAt || ''));
  if (
    !EVENTS.has(event) ||
    installId.length < 24 ||
    installId.length > 64 ||
    (game && !/^[a-z0-9_]{1,40}$/.test(game)) ||
    !/^[a-z]{2,20}$/.test(platform) ||
    Number.isNaN(occurred.valueOf()) ||
    Math.abs(Date.now() - occurred.valueOf()) > 7 * 86400000
  ) {
    return json({ error: 'invalid_event' }, 422);
  }
  const installHash = await hashInstall(installId, env.INSTALL_SALT || '');
  await env.DB.prepare(
    `INSERT INTO analytics_events
      (occurred_at, event, game, install_hash, platform)
     VALUES (?, ?, ?, ?, ?)`,
  )
    .bind(occurred.toISOString(), event, game, installHash, platform)
    .run();
  return json({ accepted: true }, 202);
}

async function dashboard(request, env) {
  if (!env.DASHBOARD_TOKEN || bearer(request) !== env.DASHBOARD_TOKEN) {
    return json({ error: 'unauthorized' }, 401);
  }
  const since = new Date(Date.now() - 28 * 86400000).toISOString();
  const [games, events, audience] = await Promise.all([
    env.DB.prepare(
      `SELECT game, COUNT(*) count FROM analytics_events
       WHERE occurred_at >= ? AND event = 'game_open' AND game IS NOT NULL
       GROUP BY game ORDER BY count DESC`,
    ).bind(since).all(),
    env.DB.prepare(
      `SELECT event, COUNT(*) count FROM analytics_events
       WHERE occurred_at >= ? GROUP BY event`,
    ).bind(since).all(),
    env.DB.prepare(
      `SELECT COUNT(DISTINCT install_hash) installs FROM analytics_events
       WHERE occurred_at >= ?`,
    ).bind(since).first(),
  ]);
  return json({
    periodDays: 28,
    activeInstalls: audience?.installs || 0,
    games: Object.fromEntries(games.results.map((row) => [row.game, row.count])),
    events: Object.fromEntries(events.results.map((row) => [row.event, row.count])),
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'POST' && url.pathname === '/events') {
      return ingest(request, env);
    }
    if (request.method === 'GET' && url.pathname === '/dashboard') {
      return dashboard(request, env);
    }
    return json({ error: 'not_found' }, 404);
  },
};
