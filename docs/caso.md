# Caso: Huellitas Hotel

## Problema y usuarios
Huellitas Hotel es un hospedaje para perros y gatos con 10 cuartos (negocio ficticio). Las reservas se anotan en un cuaderno y por mensajes: se duplican fechas, se pierden datos de la mascota y no se sabe qué estadías están pagadas. En feriados y vacaciones la demanda sube de golpe.

- **Dueños de mascotas:** registran a su mascota, reservan fechas y pagan.
- **Recepción:** consulta mascotas, reservas y pagos, y cancela reservas pendientes.

## Casos de uso
| N.º | Caso | Servicios |
| --- | --- | --- |
| CU1 | Registrar una mascota | mascotas |
| CU2 | Reservar una estadía: valida la mascota, las fechas y los cuartos libres | reservas → mascotas |
| CU3 | Pagar una reserva (simulado) y confirmarla | pagos → reservas |
| CU4 | Cancelar una reserva pendiente | reservas |
| CU5 | Consultar el historial | los tres |

## Microservicios
| Servicio | Responsabilidad | Endpoints | Datos (esquema propio) |
| --- | --- | --- | --- |
| mascotas | Datos de las mascotas | `GET/POST /api/mascotas`, `GET /api/mascotas/:id`, `/health`, `/ready` | `mascotas.mascotas` |
| reservas | Disponibilidad y estado de la estadía | `GET/POST /api/reservas`, `GET /api/reservas/:id`, `POST /api/reservas/:id/cancelar`, `/health`, `/ready`; interno: `POST /interno/reservas/:id/confirmar` | `reservas.reservas` |
| pagos | Registro de pagos simulados | `GET/POST /api/pagos`, `/health`, `/ready` | `pagos.pagos` |

Tarifa por noche: perro S/ 45, gato S/ 35. El endpoint interno no se publica en el Ingress. El pago no pide ni guarda datos de tarjeta.
