# Registro de créditos (AP10)

| Sesión | Fecha | Horas encendido | Créditos al inicio | Créditos al final | Nota |
| --- | --- | --- | --- | --- | --- |
| 0 | 2026-12-03 | 0 (AP10) | 120 USD | 120 USD | Desarrollo local. AP7 estaba encendida; su consumo aún no aparecía |
| 1 | PENDIENTE | | | | Despliegue y video |

Consulta: `aws freetier get-account-plan-state --region us-east-1`

## Estimación 24/7 (730 h, tarifas referenciales por confirmar en AWS Pricing Calculator)
| Recurso | USD/mes |
| --- | --- |
| EKS (0,10/h) | 73,00 |
| 2 nodos c7i-flex.large (0,0848/h) | 123,81 |
| NAT Gateway (0,045/h) | 32,85 |
| ALB (0,0225/h) y 1 LCU | 22,27 |
| RDS db.t4g.micro (0,016/h) y 20 GB gp3 (0,115/GB) | 13,98 |
| 3 IPv4 públicas | 10,95 |
| EBS de los nodos, 40 GB gp3 | 3,20 |
| 4 secretos (0,40) | 1,60 |
| CloudFront, S3, ECR, SNS y alarmas (bajo uso) | 1,00 |
| **Total, sin tráfico** | **282,66** |
