const $ = (id) => document.getElementById(id);
async function api(path, body) {
  const r = await fetch('/api/' + path, body === undefined ? {} : { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(data.error ?? 'HTTP ' + r.status);
  return data;
}
function rows(id, list) {
  $(id).replaceChildren(...list.map((cells) => {
    const tr = document.createElement('tr');
    for (const c of cells) { const td = document.createElement('td'); td.append(...(Array.isArray(c) ? c : [String(c)])); tr.append(td); }
    return tr;
  }));
}
function button(label, fn) { const b = document.createElement('button'); b.textContent = label; b.onclick = () => run(fn, label + ': listo'); return b; }
async function load() {
  const [m, r, p] = await Promise.all(['mascotas', 'reservas', 'pagos'].map((x) => api(x)));
  rows('t-mascotas', m.items.map((x) => [x.id, x.nombre, x.especie, x.dueno]));
  rows('t-reservas', r.items.map((x) => [x.id, x.mascota, x.desde + ' a ' + x.hasta, 'S/ ' + x.total.toFixed(2), x.estado,
    x.estado === 'pendiente' ? [button('Pagar', () => api('pagos', { reserva_id: x.id, metodo: 'yape' })), ' ', button('Cancelar', () => api('reservas/' + x.id + '/cancelar', {}))] : '']));
  rows('t-pagos', p.items.map((x) => [x.id, x.reserva_id, 'S/ ' + x.monto.toFixed(2), x.metodo]));
  const sel = $('f-reserva').mascota_id, keep = sel.value;
  sel.replaceChildren(...m.items.map((x) => new Option(x.nombre + ' (' + x.especie + ')', x.id)));
  if (keep) sel.value = keep;
  $('v-mascotas').textContent = m.version; $('v-reservas').textContent = r.version; $('v-pagos').textContent = p.version;
}
async function run(fn, ok) {
  try { await fn(); await load(); $('msg').textContent = ok; } catch (e) { $('msg').textContent = 'Error: ' + e.message; }
}
$('f-mascota').onsubmit = (e) => { e.preventDefault(); const d = Object.fromEntries(new FormData(e.target)); run(async () => { await api('mascotas', d); e.target.reset(); }, 'Mascota registrada'); };
$('f-reserva').onsubmit = (e) => { e.preventDefault(); const d = Object.fromEntries(new FormData(e.target)); d.mascota_id = Number(d.mascota_id); run(() => api('reservas', d), 'Reserva creada'); };
run(() => {}, '');
