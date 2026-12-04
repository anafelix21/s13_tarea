# ADR 3: Comunicación y exposición
**Contexto.** El usuario necesita saber al instante si su reserva o su pago fue aceptado, y el frontend está en S3.

**Opciones.** (a) REST síncrono por Service de Kubernetes. (b) Eventos con SQS: más tolerante a fallas, pero la confirmación llega después. (c) Publicar cada servicio con su propio balanceador: más caro.

**Decisión.** REST entre servicios con límite de 3 s. Un solo ALB por rutas y CloudFront delante: `/` a S3 (OAC) y `/api/*` al ALB. El grupo de seguridad del ALB solo acepta a CloudFront.

**Consecuencias.** Un dominio y HTTPS sin CORS. Si reservas cae, pagar falla con 503 (no se cobra). Pagar es reintentable: la confirmación es idempotente y hay un solo pago por reserva. El tramo CloudFront–ALB va por HTTP; con dominio propio se usaría ACM.

**Costo.** Un ALB (unos 22 USD al mes) en lugar de tres.
