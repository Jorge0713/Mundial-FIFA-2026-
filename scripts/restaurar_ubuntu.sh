#!/usr/bin/env bash
set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DUMP="$AQUI/mundial_venta.dump"
QUITAR="$AQUI/04_quitar_funciones.sql"
VENDER="$AQUI/vender_boleto.sql"
BASE="mundial_venta"
MINIMA=18
TMP="/tmp/mundial_restaurar"

version_instalada() {
    local d v mejor=""
    for d in /usr/lib/postgresql/*/bin/pg_restore; do
        [[ -x "$d" ]] || continue
        v="$(basename "$(dirname "$(dirname "$d")")")"
        [[ "$v" =~ ^[0-9]+$ ]] && (( v >= MINIMA )) && { [[ -z "$mejor" ]] || (( v > mejor )); } && mejor="$v"
    done
    echo "$mejor"
}

pregunta() {
    local r
    read -r -p "$1 [s/N] " r
    [[ "$r" =~ ^[sS]$ ]]
}

for f in "$DUMP" "$QUITAR"; do
    [[ -f "$f" ]] || { echo "Falta $f"; exit 1; }
done

echo "1/7 PostgreSQL $MINIMA o más nuevo"
VER="$(version_instalada)"
if [[ -z "$VER" ]]; then
    echo "    No hay PostgreSQL $MINIMA o más nuevo. Se instala el 18 del repositorio oficial de PostgreSQL (apt.postgresql.org)."
    sudo apt-get update
    sudo apt-get install -y curl ca-certificates postgresql-common
    sudo install -d /usr/share/postgresql-common/pgdg
    sudo curl -fsSL -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc
    . /etc/os-release
    echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" \
        | sudo tee /etc/apt/sources.list.d/pgdg.list > /dev/null
    sudo apt-get update
    sudo apt-get install -y postgresql-18
    VER="$(version_instalada)"
    [[ -n "$VER" ]] || { echo "No se pudo instalar PostgreSQL 18"; exit 1; }
fi
BIN="/usr/lib/postgresql/$VER/bin"
"$BIN/pg_restore" --version

echo "2/7 Servidor"
CLUSTER="$(pg_lsclusters -h | awk -v v="$VER" '$1 == v {print $2; exit}')"
if [[ -z "$CLUSTER" ]]; then
    echo "    No hay un clúster de PostgreSQL $VER. Se crea $VER/main."
    sudo pg_createcluster "$VER" main --start
    CLUSTER="main"
fi
if [[ "$(pg_lsclusters -h | awk -v v="$VER" -v c="$CLUSTER" '$1 == v && $2 == c {print $4}')" != online ]]; then
    sudo pg_ctlcluster "$VER" "$CLUSTER" start
fi
PUERTO="$(pg_lsclusters -h | awk -v v="$VER" -v c="$CLUSTER" '$1 == v && $2 == c {print $3}')"
echo "    PostgreSQL $VER ($CLUSTER) en el puerto $PUERTO"
PSQL=(sudo -u postgres "$BIN/psql" -p "$PUERTO" -v ON_ERROR_STOP=1)

LIBRE_GB=$(( $(df --output=avail -k /var/lib/postgresql | tail -1) / 1024 / 1024 ))
echo "    Espacio libre: ${LIBRE_GB} GB (se necesitan unos 10)"
if (( LIBRE_GB < 8 )); then
    pregunta "Hay poco espacio. ¿Seguir de todos modos?" || exit 1
fi

echo "3/7 Base $BASE"
if "${PSQL[@]}" -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname = '$BASE'" | grep -q 1; then
    if pregunta "Ya existe la base $BASE. ¿Borrarla y restaurarla de nuevo?"; then
        sudo -u postgres "$BIN/dropdb" -p "$PUERTO" --force "$BASE"
    else
        echo "Se deja la base como está."; exit 0
    fi
fi
if ! sudo -u postgres "$BIN/createdb" -p "$PUERTO" -E UTF8 -T template0 "$BASE"; then
    echo "    Se reintenta con el idioma C.UTF-8"
    sudo -u postgres "$BIN/createdb" -p "$PUERTO" -E UTF8 -T template0 --locale=C.UTF-8 "$BASE"
fi

echo "4/7 Restaurando (de 5 a 15 minutos)"
mkdir -p "$TMP"
cp "$DUMP" "$TMP/mundial_venta.dump"
chmod -R a+rX "$TMP"
sudo -u postgres "$BIN/pg_restore" -p "$PUERTO" -d "$BASE" --no-owner --no-privileges --exit-on-error -j 4 "$TMP/mundial_venta.dump"
rm -rf "$TMP"

echo "5/7 Totales"
TOTALES="$("${PSQL[@]}" -d "$BASE" -Atc "SELECT (SELECT count(*) FROM partido) || ' ' || (SELECT count(*) FROM cuenta) || ' ' || (SELECT count(*) FROM orden) || ' ' || (SELECT count(*) FROM detalle_orden) || ' ' || (SELECT count(*) FROM boleto)")"
echo "    partidos cuentas ordenes detalles boletos: $TOTALES"
if [[ "$TOTALES" != "104 4256968 1469119 6028257 5724550" ]]; then
    echo "Los totales no coinciden con 104 4256968 1469119 6028257 5724550"; exit 1
fi

echo "6/7 Quitando procedimientos y funciones de consulta"
"${PSQL[@]}" -q -d "$BASE" < "$QUITAR"

echo "7/7 Prueba de venta"
if [[ -f "$VENDER" ]] && pregunta "¿Probar una venta de la final y deshacerla?"; then
    "${PSQL[@]}" -q -d "$BASE" < "$VENDER"
    "${PSQL[@]}" -d "$BASE" -c "BEGIN; SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00'); ROLLBACK;"
    "${PSQL[@]}" -q -d "$BASE" -c "DROP FUNCTION vender_boleto; SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden)), setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden)), setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion)), setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));" > /dev/null
fi

if pregunta "¿Ponerle contraseña a postgres para entrar con pgAdmin o DBeaver?"; then
    sudo -u postgres "$BIN/psql" -p "$PUERTO" -c "\password postgres"
fi

echo
echo "Listo: la base $BASE quedó restaurada en el puerto $PUERTO."
echo "Para entrar: sudo -u postgres psql -p $PUERTO -d $BASE"
