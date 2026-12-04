import { app, pool, id, call, HttpError, start, VERSION } from './base.js';

const MASCOTAS_URL = process.env.MASCOTAS_URL;
const CUARTOS = Number(process.env.CUARTOS ?? 10);
const TARIFA = { perro: 45, gato: 35 }; // soles per night
const COLS = `id, mascota_id, mascota, to_char(desde, 'YYYY-MM-DD') AS desde, to_char(hasta, 'YYYY-MM-DD') AS hasta,
  noches, total::float, estado`;

async function find(rid) {
  const { rows } = await pool.query(`SELECT ${COLS} FROM reservas WHERE id = $1`, [rid]);
  if (!rows[0]) throw new HttpError(404, 'la reserva no existe');
  return rows[0];
}

async function changeState(rid, from, to) {
  const { rows } = await pool.query(
    `UPDATE reservas SET estado = $3 WHERE id = $1 AND estado = $2 RETURNING ${COLS}`, [rid, from, to]);
  if (rows[0]) return rows[0];
  const current = await find(rid);
  throw new HttpError(409, `la reserva esta ${current.estado}`);
}

function date(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new HttpError(400, 'fecha invalida (AAAA-MM-DD)');
  const d = new Date(`${value}T00:00:00Z`);
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== value) throw new HttpError(400, 'fecha invalida');
  return d;
}

app.get('/api/reservas', async (_req, res) => {
  const { rows } = await pool.query(`SELECT ${COLS} FROM reservas ORDER BY id DESC LIMIT 100`);
  res.json({ version: VERSION, items: rows });
});

app.get('/api/reservas/:id', async (req, res) => res.json(await find(id(req.params.id))));

app.post('/api/reservas', async (req, res) => {
  const { mascota_id, desde, hasta } = req.body ?? {};
  const noches = (date(hasta) - date(desde)) / 86400000;
  if (noches < 1 || noches > 60) throw new HttpError(400, 'la estadia debe durar de 1 a 60 noches');
  const mascota = await call(`${MASCOTAS_URL}/api/mascotas/${id(mascota_id)}`);

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SELECT pg_advisory_xact_lock(42)'); // two requests must not take the last room
    const busy = await client.query(
      `SELECT count(*)::int AS n, count(*) FILTER (WHERE mascota_id = $3)::int AS misma
       FROM reservas WHERE estado <> 'cancelada' AND desde < $2 AND hasta > $1`, [desde, hasta, mascota.id]);
    if (busy.rows[0].misma > 0) throw new HttpError(409, 'la mascota ya tiene una reserva en esas fechas');
    if (busy.rows[0].n >= CUARTOS) throw new HttpError(409, 'no hay cuartos disponibles');
    const { rows } = await client.query(
      `INSERT INTO reservas (mascota_id, mascota, desde, hasta, noches, total)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING ${COLS}`,
      [mascota.id, mascota.nombre, desde, hasta, noches, noches * TARIFA[mascota.especie]]);
    await client.query('COMMIT');
    res.status(201).json(rows[0]);
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
});

app.post('/api/reservas/:id/cancelar', async (req, res) => res.json(await changeState(id(req.params.id), 'pendiente', 'cancelada')));

// Not published by the Ingress: only the pagos service uses it
app.post('/interno/reservas/:id/confirmar', async (req, res) => {
  const rid = id(req.params.id);
  const current = await find(rid);
  res.json(current.estado === 'confirmada' ? current : await changeState(rid, 'pendiente', 'confirmada'));
});

start(`CREATE TABLE IF NOT EXISTS reservas (
  id SERIAL PRIMARY KEY, mascota_id INT NOT NULL, mascota TEXT NOT NULL, desde DATE NOT NULL, hasta DATE NOT NULL,
  noches INT NOT NULL, total NUMERIC(10,2) NOT NULL, estado TEXT NOT NULL DEFAULT 'pendiente',
  creado TIMESTAMPTZ NOT NULL DEFAULT now())`);
