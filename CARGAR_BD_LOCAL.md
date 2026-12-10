# Cargar la base del Mundial en local

## Antes de empezar

- **Programas:** PostgreSQL 18 (sirve el 16 o más nuevo) y Git.
- **Espacio:** unos 10 GB libres. La base pesa 4.5 GB, más el repo y los archivos temporales.
- **Tiempo:** entre 15 y 30 minutos de carga y 8 de validaciones.
- **Mapas:** la carpeta `Estadios` con los PNG de la FIFA no está en el repo. Pídanla aparte para la revisión de bloques.

## Paso a paso (PowerShell)

**1. Bajar el repo.** Si es la primera vez:

```powershell
git clone https://github.com/Jorge0713/Mundial-FIFA-2026-.git
```

Si ya lo tienen, actualícenlo. `main` debe quedar en el commit `f578e7f` o uno más nuevo:

```powershell
git pull origin main
```

**2. Entrar a la carpeta del repo.** Es importante: el script de carga usa rutas relativas.

```powershell
cd Mundial-FIFA-2026-
```

**3. Preparar la consola.** Esto evita errores con los acentos y deja `psql` a la mano. Ajusten la ruta si su versión no es la 18.

```powershell
$env:PGCLIENTENCODING = "UTF8"; $env:Path += ";C:\Program Files\PostgreSQL\18\bin"
```

**4. Crear la base.** Les va a pedir la contraseña de su usuario `postgres`.

```powershell
createdb -U postgres mundial_venta
```

**5. Cargar todo.** Tarda entre 15 y 30 minutos; no cierren la consola. Si aparece un `ERROR`, la carga se detiene ahí: manden la última línea que salga.

```powershell
psql -U postgres -d mundial_venta -v ON_ERROR_STOP=1 -q -f datos_semilla/00_cargar_todo.sql
```

**6. Validar.** Tarda unos 8 minutos. Las 93 reglas deben salir con 0 violaciones y `OK`.

```powershell
psql -U postgres -d mundial_venta -f pruebas/validaciones.sql
```

**7. Comprobar los totales.**

```powershell
psql -U postgres -d mundial_venta -c "select (select count(*) from cuenta) cuentas, (select count(*) from asiento) asientos, (select count(*) from orden) ordenes, (select count(*) from boleto) boletos"
```

Debe salir: 4,256,968 cuentas, 6,828,969 asientos, 1,469,119 órdenes y 5,724,550 boletos.

## Revisar los bloques contra el mapa del estadio

Abran el mapa del estadio en la carpeta `Estadios` (por ejemplo `FWC26_Mexico-City_Map.png`). En la consulta, cambien el nombre del estadio en la línea marcada con `-- cambiar aquí` y córranla. Sale **una fila por bloque y categoría**, en orden, para irlos palomeando contra el mapa.

```sql
SELECT bc.partido_id,
       e.nombre_fifa AS estadio,
       c.nombre AS categoria,
       bc.nombre AS bloque,
       count(DISTINCT a.fila) AS filas,
       (array_agg(a.fila ORDER BY a.asiento_id))[1] AS primera_fila,
       (array_agg(a.fila ORDER BY a.asiento_id DESC))[1] AS ultima_fila,
       count(*) AS asientos,
       count(*) FILTER (WHERE a.accesible) AS accesibles
FROM bloque_categoria bc
JOIN partido p ON p.partido_id = bc.partido_id
JOIN estadio e ON e.estadio_id = p.estadio_id
JOIN categoria c ON c.categoria_id = bc.categoria_id
JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
WHERE bc.partido_id = (SELECT min(p2.partido_id)
                       FROM partido p2
                       JOIN estadio e2 ON e2.estadio_id = p2.estadio_id
                       WHERE e2.nombre_fifa = 'Estadio Ciudad de México')   -- cambiar aquí
GROUP BY bc.partido_id, e.nombre_fifa, c.categoria_id, c.nombre, c.hospitalidad, bc.nombre
ORDER BY c.hospitalidad,
         substring(bc.nombre FROM '^[^0-9]*'),
         substring(bc.nombre FROM '[0-9]+')::bigint NULLS LAST,
         bc.nombre,
         min(a.asiento_id);
```

**Nombres de estadio que acepta:** Estadio Atlanta, Estadio BC Place Vancouver, Estadio Boston, Estadio Ciudad de México, Estadio Dallas, Estadio de la Bahía de San Francisco, Estadio de Seattle, Estadio de Toronto, Estadio Filadelfia, Estadio Guadalajara, Estadio Houston, Estadio Kansas City, Estadio Los Angeles, Estadio Miami, Estadio Monterrey, Estadio Nueva York/Nueva Jersey.

**Cómo leer el resultado:**

- **Colores del mapa:**

  | Categoría | Color |
  |---|---|
  | Categoría 1 | Dorado |
  | Categoría 2 | Rojo |
  | Categoría 3 | Azul |
  | Categoría 4 | Verde |

- **Delantera:** son las primeras 5 filas (A a E) de los bloques de Categoría 1 a 3 que tienen 15 filas o más. No es otro color del mapa: es el mismo bloque partido en dos, por eso ese bloque sale dos veces.
- **Un bloque en dos colores:** si sale en dos categorías normales, revisen que en el mapa ese bloque tenga los dos colores. Por ejemplo, en Filadelfia los bloques azules del 200 tienen una tira roja al frente.
- **accesibles:** cuántos asientos del bloque son accesibles. Comparen con los íconos de silla de ruedas del mapa.
- **Hospitalidad (Pitchside Lounge, VIP, Trophy Lounge, Champions Club y FIFA Pavilion):** son las suites y los palcos de las franjas grises, con 16 lugares cada uno. El mapa no dice a qué categoría pertenece cada suite, así que ese reparto es inventado; ahí solo revisen que los nombres existan.
- **Si algo no cuadra:** anoten el estadio, el bloque y qué dice el mapa.

## Pasar la base a otra máquina

Para llevar la base ya cargada a otra computadora con `pg_dump`, ver [documentacion/DUMP_Y_RESTAURAR.md](documentacion/DUMP_Y_RESTAURAR.md).
