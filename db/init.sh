#!/bin/sh
# Creates one role and one schema per microservice. Safe to run again.
# Needs PGHOST, PGUSER, PGPASSWORD, PGDATABASE and MASCOTAS_PASSWORD, RESERVAS_PASSWORD, PAGOS_PASSWORD.
set -eu
make() {
  psql -v ON_ERROR_STOP=1 -v svc="$1" -v pw="$2" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN', :'svc') WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'svc') \gexec
ALTER ROLE :"svc" PASSWORD :'pw';
ALTER ROLE :"svc" SET search_path = :"svc";
GRANT :"svc" TO CURRENT_USER;
CREATE SCHEMA IF NOT EXISTS :"svc" AUTHORIZATION :"svc";
SQL
}
make mascotas "$MASCOTAS_PASSWORD"
make reservas "$RESERVAS_PASSWORD"
make pagos "$PAGOS_PASSWORD"
