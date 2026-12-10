DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS pagar(integer, integer, timestamp, varchar, char, boolean, integer);
DROP PROCEDURE IF EXISTS liberar_orden(integer, estado_orden);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);

DROP FUNCTION IF EXISTS validar_bloques_partido(integer);
DROP FUNCTION IF EXISTS cronologia_partido(integer);
DROP FUNCTION IF EXISTS ficha_partido(integer);
DROP FUNCTION IF EXISTS estadisticas_partido(integer);
DROP FUNCTION IF EXISTS power_ranking_partido(integer);
DROP FUNCTION IF EXISTS power_ranking_guardametas_partido(integer);
DROP FUNCTION IF EXISTS alineacion_partido(integer, boolean);
DROP FUNCTION IF EXISTS clasificacion_grupo(char);
DROP FUNCTION IF EXISTS power_ranking_torneo(varchar);
DROP FUNCTION IF EXISTS power_ranking_guardametas_torneo(varchar);
DROP FUNCTION IF EXISTS estadisticas_equipo_torneo(varchar);
DROP FUNCTION IF EXISTS valores_partido(integer);
DROP FUNCTION IF EXISTS goles_seleccion(integer, integer);
DROP FUNCTION IF EXISTS minuto_evento(integer, smallint);
DROP FUNCTION IF EXISTS nombre_fifa(varchar, varchar);

SELECT p.proname AS se_queda, CASE p.prokind WHEN 'p' THEN 'procedimiento' ELSE 'funcion' END AS tipo
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY p.proname;

SELECT tgname AS trigger, tgrelid::regclass AS tabla, tgfoid::regproc AS funcion
FROM pg_trigger
WHERE NOT tgisinternal
ORDER BY tgrelid::regclass::text, tgname;
