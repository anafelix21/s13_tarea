# ADR 2: Base de datos y reparto de datos
**Contexto.** Las reservas necesitan transacciones para no vender dos veces un cuarto. El presupuesto es de créditos gratuitos.

**Opciones.** (a) Una instancia RDS por servicio: aislamiento total, triple costo. (b) Una instancia con un esquema y un usuario por servicio. (c) DynamoDB: sin servidor, pero la consulta de fechas cruzadas es más difícil.

**Decisión.** Opción b: RDS PostgreSQL db.t4g.micro Single-AZ, privada. Cada usuario solo accede a su esquema.

**Consecuencias.** PostgreSQL rechaza que un servicio lea tablas de otro («permission denied for schema mascotas», comprobado). Comparten CPU y punto de falla: sin Multi-AZ, una caída afecta a los tres. Reservas guarda una copia del nombre de la mascota, que puede quedar desactualizada.

**Costo.** Unos 14 USD al mes frente a unos 42 con tres instancias.
