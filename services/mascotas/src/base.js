import express from 'express';
import pg from 'pg';

export const VERSION = process.env.APP_VERSION ?? 'dev';

export const pool = new pg.Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT ?? 5432),
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  // RDS requires TLS; Compose and minikube use a plain local PostgreSQL
  ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false,
  max: 5,
  connectionTimeoutMillis: 2000,
});
pool.on('error', (err) => log('error', { msg: 'idle db client', err: err.message }));

export function log(level, data) {
  console.log(JSON.stringify({ level, service: process.env.SERVICE, ...data }));
}

export class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

export const app = express();
app.use(express.json({ limit: '10kb' }));
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    if (req.path.startsWith('/api') || req.path.startsWith('/interno')) {
      log('info', { method: req.method, path: req.path, status: res.statusCode, ms: Date.now() - start });
    }
  });
  next();
});

let migrated = false;
let warm = false;
app.get('/health', (_req, res) => res.json({ status: 'ok', version: VERSION }));
app.get('/ready', async (_req, res) => {
  try {
    if (!migrated || !warm) throw new Error('starting');
    await pool.query('SELECT 1');
    res.json({ status: 'ready' });
  } catch (err) {
    res.status(503).json({ status: 'not ready', reason: err.message });
  }
});

export function id(value) {
  const n = Number(value);
  if (!Number.isInteger(n) || n < 1 || n > 2147483647) throw new HttpError(400, 'id invalido');
  return n;
}

// Calls another microservice through its Kubernetes Service
export async function call(url, options = {}) {
  let res;
  try {
    res = await fetch(url, { signal: AbortSignal.timeout(3000), ...options });
  } catch (err) {
    throw new HttpError(503, `servicio no disponible: ${err.message}`);
  }
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw new HttpError(res.status < 500 ? res.status : 502, body.error ?? 'error del servicio');
  return body;
}

export function start(migration) {
  app.use((err, _req, res, _next) => {
    const status = err.status ?? 500;
    if (status >= 500) log('error', { msg: err.message });
    res.status(status).json({ error: status === 500 ? 'error interno' : err.message });
  });
  const port = Number(process.env.PORT ?? 8080);
  const server = app.listen(port, async () => {
    log('info', { msg: 'listening' });
    // The first fetch of a process is slow under a CPU limit: pay for it before being Ready
    await fetch(`http://127.0.0.1:${port}/health`).catch(() => {});
    warm = true;
  });

  (async () => {
    while (!migrated) {
      const client = await pool.connect().catch((err) => { log('warn', { msg: 'db not ready', err: err.message }); });
      if (client) {
        try {
          await client.query('BEGIN');
          await client.query('SELECT pg_advisory_xact_lock(hashtext(current_user))');
          await client.query(migration);
          await client.query('COMMIT');
          migrated = true;
          log('info', { msg: 'database ready' });
        } catch (err) {
          await client.query('ROLLBACK').catch(() => {});
          log('warn', { msg: 'migration failed', err: err.message });
        } finally {
          client.release();
        }
      }
      if (!migrated) await new Promise((r) => setTimeout(r, 2000));
    }
  })();

  process.on('SIGTERM', () => {
    server.close(async () => { await pool.end().catch(() => {}); process.exit(0); });
    setTimeout(() => process.exit(1), 10000).unref();
  });
}
