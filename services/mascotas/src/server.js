import { app, pool, id, HttpError, start, VERSION } from './base.js';

app.get('/api/mascotas', async (_req, res) => {
  const { rows } = await pool.query('SELECT * FROM mascotas ORDER BY id DESC LIMIT 100');
  res.json({ version: VERSION, items: rows });
});

app.get('/api/mascotas/:id', async (req, res) => {
  const { rows } = await pool.query('SELECT * FROM mascotas WHERE id = $1', [id(req.params.id)]);
  if (!rows[0]) throw new HttpError(404, 'la mascota no existe');
  res.json(rows[0]);
});

app.post('/api/mascotas', async (req, res) => {
  const { nombre, especie, dueno } = req.body ?? {};
  for (const v of [nombre, dueno]) {
    if (typeof v !== 'string' || !v.trim() || v.length > 80) throw new HttpError(400, 'nombre y dueno son obligatorios');
  }
  if (!['perro', 'gato'].includes(especie)) throw new HttpError(400, 'especie debe ser perro o gato');
  const { rows } = await pool.query(
    'INSERT INTO mascotas (nombre, especie, dueno) VALUES ($1, $2, $3) RETURNING *', [nombre.trim(), especie, dueno.trim()]);
  res.status(201).json(rows[0]);
});

start(`CREATE TABLE IF NOT EXISTS mascotas (
  id SERIAL PRIMARY KEY, nombre TEXT NOT NULL, especie TEXT NOT NULL, dueno TEXT NOT NULL,
  creado TIMESTAMPTZ NOT NULL DEFAULT now())`);
