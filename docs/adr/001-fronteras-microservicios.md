# ADR 1: Fronteras de los microservicios
**Contexto.** Registrar, reservar y pagar cambian por motivos distintos, y la consulta de reservas recibe más carga en feriados.

**Opciones.** (a) Un solo servicio: simple, pero se escala y despliega todo junto. (b) Un servicio por tabla o acción: demasiadas llamadas. (c) Un servicio por capacidad: mascotas, reservas y pagos.

**Decisión.** Opción c. Cada servicio tiene una responsabilidad y su API. Reservas es dueño del estado de la estadía; pagos no lo modifica en la base, se lo pide a reservas.

**Consecuencias.** Reservas escala solo (HPA) y cada servicio se despliega aparte. A cambio, reservar depende de mascotas y pagar depende de reservas; si fallan, la API responde 503.

**Costo.** 6 pods en vez de 2 (200m de CPU solicitada por cada par). Caben en los mismos 2 nodos, sin costo adicional.
