#!/bin/bash
set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DUMP="$AQUI/mundial_venta.dump"
QUITAR="$AQUI/04_quitar_funciones.sql"
VENDER="$AQUI/vender_boleto.sql"
BASE="mundial_venta"
MINIMA=18
PUERTO="${PUERTO:-5432}"

pregunta() {
    local r
    read -r -p "$1 [s/N] " r
    [[ "$r" =~ ^[sS]$ ]]
}

for f in "$DUMP" "$QUITAR"; do
    [[ -f "$f" ]] || { echo "Falta $f"; exit 1; }
done

buscar_postgres() {
    local d v mejor="" mejor_bin=""
    for d in /Applications/Postgres.app/Contents/Versions/*/bin \
             /opt/homebrew/opt/postgresql@*/bin /usr/local/opt/postgresql@*/bin \
             /opt/homebrew/opt/postgresql/bin /usr/local/opt/postgresql/bin \
             /Library/PostgreSQL/*/bin; do
        [[ -x "$d/pg_restore" ]] || continue
        v="$("$d/pg_restore" --version | awk '{print $3}' | cut -d. -f1)"
        [[ "$v" =~ ^[0-9]+$ ]] || continue
        if (( v >= MINIMA )) && { [[ -z "$mejor" ]] || (( v > mejor )); }; then
            mejor="$v"; mejor_bin="$d"
        fi
    done
    echo "$mejor_bin"
}

echo "1/7 PostgreSQL $MINIMA o más nuevo"
BIN="$(buscar_postgres)"
if [[ -z "$BIN" ]]; then
    if command -v brew > /dev/null; then
        echo "    No hay PostgreSQL $MINIMA o más nuevo. Se instala postgresql@18 con Homebrew."
        brew install postgresql@18
        BIN="$(buscar_postgres)"
    fi
    if [[ -z "$BIN" ]]; then
        echo "No hay PostgreSQL $MINIMA o más nuevo ni Homebrew para instalarlo."
        echo "Instala Postgres.app desde https://postgresapp.com (versión 18 o más nueva), ábrelo, presiona Initialize y vuelve a correr este script."
        exit 1
    fi
fi
VER="$("$BIN/pg_restore" --version | awk '{print $3}' | cut -d. -f1)"
"$BIN/pg_restore" --version
echo "    Desde $BIN"

echo "2/7 Servidor en el puerto $PUERTO"
if ! "$BIN/pg_isready" -h localhost -p "$PUERTO" > /dev/null 2>&1; then
    case "$BIN" in
        /opt/homebrew/*|/usr/local/*)
            brew services start "postgresql@$VER" || brew services start postgresql
            ;;
        /Applications/Postgres.app/*)
            open -a Postgres
            read -r -p "    Se abrió Postgres.app. Si es la primera vez, presiona Initialize; cuando diga Running, presiona Enter aquí. " _
            ;;
        *)
            echo "    PostgreSQL no responde. Enciéndelo y vuelve a correr el script (o usa PUERTO=5433 bash restaurar_macos.sh si está en otro puerto)."
            exit 1
            ;;
    esac
    for _ in $(seq 1 30); do
        "$BIN/pg_isready" -h localhost -p "$PUERTO" > /dev/null 2>&1 && break
        sleep 1
    done
    "$BIN/pg_isready" -h localhost -p "$PUERTO" > /dev/null 2>&1 || { echo "PostgreSQL no arrancó en el puerto $PUERTO"; exit 1; }
fi
echo "    Responde en el puerto $PUERTO"

USUARIO="$(whoami)"
if ! PGCONNECT_TIMEOUT=5 "$BIN/psql" -h localhost -p "$PUERTO" -U "$USUARIO" -d postgres -Atqc "SELECT 1" > /dev/null 2>&1; then
    USUARIO="postgres"
    read -r -s -p "    Contraseña del usuario postgres de PostgreSQL: " PGPASSWORD
    echo
    export PGPASSWORD
fi
export PGHOST=localhost PGPORT="$PUERTO" PGUSER="$USUARIO"
echo "    Usuario de PostgreSQL: $USUARIO"
PSQL=("$BIN/psql" -v ON_ERROR_STOP=1)
"${PSQL[@]}" -d postgres -Atqc "SELECT 1" > /dev/null

LIBRE_GB=$(( $(df -k "$HOME" | awk 'NR == 2 {print $4}') / 1024 / 1024 ))
echo "    Espacio libre: ${LIBRE_GB} GB (se necesitan unos 10)"
if (( LIBRE_GB < 8 )); then
    pregunta "Hay poco espacio. ¿Seguir de todos modos?" || exit 1
fi

echo "3/7 Base $BASE"
if "${PSQL[@]}" -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname = '$BASE'" | grep -q 1; then
    if pregunta "Ya existe la base $BASE. ¿Borrarla y restaurarla de nuevo?"; then
        "$BIN/dropdb" --force "$BASE"
    else
        echo "Se deja la base como está."; exit 0
    fi
fi
if ! "$BIN/createdb" -E UTF8 -T template0 "$BASE"; then
    echo "    Se reintenta con el idioma en_US.UTF-8"
    "$BIN/createdb" -E UTF8 -T template0 --locale=en_US.UTF-8 "$BASE"
fi

echo "4/7 Restaurando (de 5 a 15 minutos)"
"$BIN/pg_restore" -d "$BASE" --no-owner --no-privileges --exit-on-error -j 4 "$DUMP"

echo "5/7 Totales"
TOTALES="$("${PSQL[@]}" -d "$BASE" -Atc "SELECT (SELECT count(*) FROM partido) || ' ' || (SELECT count(*) FROM cuenta) || ' ' || (SELECT count(*) FROM orden) || ' ' || (SELECT count(*) FROM detalle_orden) || ' ' || (SELECT count(*) FROM boleto)")"
echo "    partidos cuentas ordenes detalles boletos: $TOTALES"
if [[ "$TOTALES" != "104 4256968 1469119 6028257 5724550" ]]; then
    echo "Los totales no coinciden con 104 4256968 1469119 6028257 5724550"; exit 1
fi

echo "6/7 Quitando procedimientos y funciones de consulta"
"${PSQL[@]}" -q -d "$BASE" -f "$QUITAR"

echo "7/7 Prueba de venta"
if [[ -f "$VENDER" ]] && pregunta "¿Probar una venta de la final y deshacerla?"; then
    "${PSQL[@]}" -q -d "$BASE" -f "$VENDER"
    "${PSQL[@]}" -d "$BASE" -c "BEGIN; SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00'); ROLLBACK;"
    "${PSQL[@]}" -q -d "$BASE" -c "DROP FUNCTION vender_boleto; SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden)), setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden)), setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion)), setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));" > /dev/null
fi

echo
echo "Listo: la base $BASE quedó restaurada en el puerto $PUERTO."
echo "Para entrar: \"$BIN/psql\" -h localhost -p $PUERTO -U $USUARIO -d $BASE"
echo "En pgAdmin o DBeaver: host localhost, puerto $PUERTO, usuario $USUARIO, base $BASE."
