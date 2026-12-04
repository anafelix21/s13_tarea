#!/usr/bin/env bash
# End-to-end check of every use case. Usage: BASE_URL=http://localhost:18080 scripts/casos-uso.sh
set -uo pipefail
B=${BASE_URL:?}; FAIL=0
req() { # expected method path [body]
  OUT=$(curl -s -m 15 -w '\n%{http_code}' -X "$2" -H 'content-type: application/json' ${4:+-d "$4"} "$B$3")
  CODE=${OUT##*$'\n'}; BODY=${OUT%$'\n'*}
  [ "$CODE" = "$1" ] && R=OK || { R=FALLA; FAIL=1; }
  echo "[$R] $2 $3 -> $CODE (esperado $1)  $(echo "$BODY" | cut -c1-150)"
}
id() { echo "$BODY" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2; }
echo "== CU1 Registrar mascota"; req 201 POST /api/mascotas '{"nombre":"Firulais","especie":"perro","dueno":"Rosa Quispe"}'; M=$(id)
req 400 POST /api/mascotas '{"nombre":"X","especie":"loro","dueno":"Y"}'
echo "== CU2 Reservar (reservas -> mascotas)"; req 201 POST /api/reservas "{\"mascota_id\":$M,\"desde\":\"2027-01-10\",\"hasta\":\"2027-01-13\"}"; R1=$(id)
req 409 POST /api/reservas "{\"mascota_id\":$M,\"desde\":\"2027-01-12\",\"hasta\":\"2027-01-14\"}"
req 404 POST /api/reservas '{"mascota_id":999999,"desde":"2027-01-10","hasta":"2027-01-13"}'
echo "== CU3 Pagar (pagos -> reservas)"; req 201 POST /api/pagos "{\"reserva_id\":$R1,\"metodo\":\"yape\"}"
req 409 POST /api/pagos "{\"reserva_id\":$R1,\"metodo\":\"yape\"}"
req 200 GET /api/reservas/$R1
echo "== CU4 Cancelar reserva"; req 201 POST /api/reservas "{\"mascota_id\":$M,\"desde\":\"2027-02-01\",\"hasta\":\"2027-02-03\"}"; R2=$(id)
req 200 POST /api/reservas/$R2/cancelar '{}'
req 409 POST /api/pagos "{\"reserva_id\":$R2,\"metodo\":\"efectivo\"}"
echo "== CU5 Consultar historial"; req 200 GET /api/mascotas; req 200 GET /api/reservas; req 200 GET /api/pagos
[ $FAIL = 0 ] && echo "RESULTADO: todos los casos OK" || { echo "RESULTADO: hay fallas"; exit 1; }
