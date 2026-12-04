# Huellitas Hotel (S13 · AP10)

Hospedaje de mascotas con 3 microservicios (mascotas, reservas, pagos) en EKS, RDS PostgreSQL, S3 + CloudFront y Terraform.

**Video:** _pendiente_ · **Informe:** [docs/informe.pdf](docs/informe.pdf) · **Caso:** [docs/caso.md](docs/caso.md) · **Diagrama:** [PNG](docs/arquitectura.png) y [draw.io](docs/arquitectura.drawio) · **Costos:** [docs/costos.md](docs/costos.md) · **ADR:** [docs/adr](docs/adr)

> Región `us-east-2`: una SCP de la cuenta bloquea `us-east-1`.

## Probar en local
```bash
docker compose up -d --build      # http://localhost:18080
BASE_URL=http://localhost:18080 bash scripts/casos-uso.sh
bash scripts/local.sh             # mismos manifiestos en minikube
```

## Crear todo en AWS
Requisitos: AWS CLI v2 (`aws login`), Terraform >= 1.11, kubectl, Docker y Bash (Git Bash en Windows). Terraform instala los charts de Helm.
```bash
cp infra/main/terraform.tfvars.example infra/main/terraform.tfvars   # tu correo
bash scripts/up.sh
```
Confirma el correo de SNS. Para el pipeline, crea en GitHub la variable de Actions `AWS_ROLE_ARN` con el valor que imprime el script. Si otro proyecto de la cuenta ya creó el proveedor OIDC de GitHub, usa `create_github_oidc = false`.

Son 3 stacks: `bootstrap` (bucket del estado), `main` (red, EKS, RDS, ECR, secretos, SNS) y `edge` (S3, CloudFront y alarma del ALB, que necesitan el ALB creado por el Ingress).

## Pruebas
```bash
export BASE_URL=$(terraform -chdir=infra/edge output -raw url)
bash scripts/casos-uso.sh && bash scripts/hpa-test.sh && bash scripts/alarma.sh && bash scripts/drain.sh
```

## Destruir todo
```bash
bash scripts/down.sh
```
Después borra la variable `AWS_ROLE_ARN`.
