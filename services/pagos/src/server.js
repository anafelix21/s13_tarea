import { app, pool, id, call, HttpError, start, VERSION } from './base.js';

const RESERVAS_URL = process.env.RESERVAS_URL;

app.get('/api/pagos', async (_req, res) => {
  const { rows } = await pool.query('SELECT id, reserva_id, monto::float, metodo, creado FROM pagos ORDER BY id DESC LIMIT 100');
  res.json({ version: VERSION, items: rows });
});

// Simulated payment: no card data is requested or stored
app.post('/api/pagos', async (req, res) => {
  const { reserva_id, metodo } = req.body ?? {};
  const rid = id(reserva_id);
  if (!['yape', 'efectivo', 'tarjeta'].includes(metodo)) throw new HttpError(400, 'metodo debe ser yape, efectivo o tarjeta');
  // Confirm first (idempotent), then record: a retry after a failure never charges twice
  const reserva = await call(`${RESERVAS_URL}/interno/reservas/${rid}/confirmar`, { method: 'POST' });
  const { rows } = await pool.query(
    `INSERT INTO pagos (reserva_id, monto, metodo) VALUES ($1, $2, $3)
     ON CONFLICT (reserva_id) DO NOTHING RETURNING id, reserva_id, monto::float, metodo, creado`, [rid, reserva.total, metodo]);
  if (!rows[0]) throw new HttpError(409, 'la reserva ya esta pagada');
  res.status(201).json(rows[0]);
});

start(`CREATE TABLE IF NOT EXISTS pagos (
  id SERIAL PRIMARY KEY, reserva_id INT NOT NULL UNIQUE, monto NUMERIC(10,2) NOT NULL, metodo TEXT NOT NULL,
  creado TIMESTAMPTZ NOT NULL DEFAULT now())`);
