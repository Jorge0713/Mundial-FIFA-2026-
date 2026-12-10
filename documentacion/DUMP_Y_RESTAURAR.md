# Pasar la base a otra máquina con pg_dump

Esta guía sirve para llevar la base `mundial_venta` completa a otra computadora, por ejemplo la del profe, sin correr el scraper ni los 15 a 30 minutos de carga desde los seeds. Si en cambio quieres cargarla desde cero con los scripts del repo, usa [CARGAR_BD_LOCAL.md](../CARGAR_BD_LOCAL.md). Para llevarla a una PC con Ubuntu usa [DUMP_UBUNTU.md](DUMP_UBUNTU.md); a una Mac, [DUMP_MACOS.md](DUMP_MACOS.md).

## Forma rápida: con los scripts

Un `.ps1` es un script de PowerShell, que es la consola de Windows. Hay dos, uno para cada PC.

**1. En tu PC: generar el dump y llenar la USB.** Conecta la USB, abre PowerShell en la carpeta del proyecto y corre esto, cambiando `E:\` por la letra de tu USB:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\generar_dump.ps1 -Destino E:\
```

Deja en `E:\mundial` el dump, `04_quitar_funciones.sql`, `vender_boleto.sql` y los tres scripts de restauración: Windows, Ubuntu y Mac. Expulsa la USB al terminar.

**2. En la otra PC con Windows: cargar la base.** Necesita PostgreSQL 18 o más nuevo instalado con el instalador de [postgresql.org](https://www.postgresql.org/download/windows/). Conecta la USB y abre la carpeta `mundial` en el Explorador. Haz clic en la barra de direcciones, escribe `powershell` y presiona `Enter`; se abre PowerShell en esa carpeta. Después corre:

```powershell
powershell -ExecutionPolicy Bypass -File restaurar_windows.ps1
```

El script:
1. Busca PostgreSQL 18 o más nuevo en `C:\Program Files\PostgreSQL` y usa el más nuevo.
2. Revisa que el servidor responda en el puerto 5432 y pide la contraseña de `postgres`, la que se puso al instalar PostgreSQL.
3. Crea la base. Si ya existe, pregunta antes de borrarla.
4. Restaura el dump, de 5 a 15 minutos.
5. Revisa los totales: 104 partidos, 4,256,968 cuentas, 1,469,119 órdenes, 6,028,257 detalles y 5,724,550 boletos.
6. Corre `04_quitar_funciones.sql` y muestra las 11 funciones y los 9 triggers que quedan.
7. Pregunta si quieres probar una venta, que se deshace sola.

Si PostgreSQL usa otro puerto, agrega `-Puerto 5433` al comando. Si algo falla, el script se detiene con el error. Si prefieres hacerlo a mano, sigue las partes 1 y 2.

## Qué vas a llevar

| Archivo | Qué es | Peso |
|---|---|---|
| `mundial_venta.dump` | La base completa, comprimida | unos 350 MB |
| `esquema/04_quitar_funciones.sql` | Deja la base como la pide el profe: sin procedimientos ni funciones de consulta, con los triggers | 2 KB |
| `consultas/vender_boleto.sql` | La función de venta de ejemplo ([VENTA_EXAMEN.md](VENTA_EXAMEN.md)) | 5 KB |

## Por qué los triggers no estorban

`pg_restore` carga la base en tres partes:

1. **Antes de los datos:** tipos, tablas y funciones, incluidas las funciones de los triggers. Se crean pero no se ejecutan.
2. **Los datos:** con `COPY`. Los triggers todavía no existen, así que no se dispara ninguno.
3. **Después de los datos:** llaves primarias, `UNIQUE`, llaves foráneas, índices y al final los triggers. Si un dato estuviera mal, aquí fallaría una llave.

Los triggers empiezan a revisar desde la primera venta nueva. Las secuencias también van en el dump, así que los folios siguen donde iban.

---

## Parte 1. En tu máquina: generar el dump

Ya hay un dump probado de la versión final: `C:\Users\jorge\Mundial\mundial_venta.dump` (10/12/2026, 371 MB). Se restauró en una base aparte: 104 partidos, 4,256,968 cuentas, 1,469,119 órdenes, 6,028,257 detalles y 5,724,550 boletos. Después de `04_quitar_funciones.sql` quedaron 11 funciones y 9 triggers, y `vender_boleto` vendió. Si la base no ha cambiado desde entonces, puedes llevar ese y saltarte esta parte.

**1. Abre PowerShell y deja `psql` y `pg_dump` a la mano.** Ajusta la ruta si tu versión no es la 18.

```powershell
$env:PGCLIENTENCODING = "UTF8"; $env:Path += ";C:\Program Files\PostgreSQL\18\bin"
```

**2. Revisa que la base esté completa.** Debe dar 1469119 órdenes:

```powershell
psql -U postgres -d mundial_venta -c "SELECT count(*) FROM orden"
```

**3. Genera el dump.** Te pide la contraseña de `postgres`. Tarda unos 3 a 6 minutos.

```powershell
pg_dump -U postgres -Fc --no-owner --no-privileges -f mundial_venta.dump mundial_venta
```

- `-Fc`: formato comprimido de PostgreSQL. Se restaura con `pg_restore`, no con `psql`.
- `--no-owner --no-privileges`: no guarda dueños ni permisos (por ejemplo los de `rafa`). Así no falla en una máquina donde esos usuarios no existen.
- El dump lleva todas las funciones. Las quitas allá, después de restaurar, para no tocar tu base.

**4. Revisa que el dump sirve.** Esto lista su contenido sin restaurar nada; deben salir las 38 tablas:

```powershell
pg_restore -l mundial_venta.dump | Select-String "TABLE DATA" | Measure-Object
```

**5. Copia a la USB** `mundial_venta.dump`, `esquema/04_quitar_funciones.sql` y `consultas/vender_boleto.sql`.

No uses los dumps viejos de la carpeta `Mundial` (`mundial_venta_precio.dump`, por ejemplo): son de antes de las correcciones del 08/12/2026.

---

## Parte 2. En la máquina del profe: restaurar

**Antes de empezar:**
- **Versión de PostgreSQL:** la tuya es la 18.6. Lo seguro es que la del profe sea la 18 o más nueva. Revísala con `psql --version`. Con la 16 o la 17 suele restaurar con algunos avisos sin importancia; más vieja puede fallar.
- **Espacio:** unos 10 GB libres. La base ocupa 4.5 GB, más lo temporal mientras crea los índices.
- **Tiempo:** de 10 a 20 minutos.

**1. Prepara la consola** (ajusta la ruta a su versión):

```powershell
$env:PGCLIENTENCODING = "UTF8"; $env:Path += ";C:\Program Files\PostgreSQL\18\bin"
```

**2. Entra a la carpeta donde copiaste los archivos**, por ejemplo:

```powershell
cd E:\mundial
```

**3. Crea la base vacía.** No uses `pg_restore -C`: tu base está en `Spanish_Mexico.utf8`, y si su Windows no tiene ese idioma, `-C` falla. Con `createdb` toma el de su máquina.

```powershell
createdb -U postgres -E UTF8 -T template0 mundial_venta
```

**4. Restaura.** `-j 4` usa 4 procesos en paralelo; si la máquina es lenta, quítalo.

```powershell
pg_restore -U postgres -d mundial_venta --no-owner --no-privileges -j 4 mundial_venta.dump
```

Si al final dice `errors ignored on restore: N`, revisa los mensajes. Los avisos de parámetros desconocidos (`transaction_timeout`, por ejemplo) solo pasan en versiones más viejas y no afectan.

**5. Comprueba los totales:**

```powershell
psql -U postgres -d mundial_venta -c "SELECT (SELECT count(*) FROM partido) AS partidos, (SELECT count(*) FROM cuenta) AS cuentas, (SELECT count(*) FROM orden) AS ordenes, (SELECT count(*) FROM detalle_orden) AS detalles, (SELECT count(*) FROM boleto) AS boletos"
```

Debe dar:

| partidos | cuentas | ordenes | detalles | boletos |
|---:|---:|---:|---:|---:|
| 104 | 4256968 | 1469119 | 6028257 | 5724550 |

**6. (Opcional) Corre las validaciones antes de quitar funciones.** Necesitas el repo en esa máquina. Son 93 reglas, tardan unos 8 minutos y todas deben dar 0. Después del paso 7, una regla falla porque usa `validar_bloques_partido`.

```powershell
psql -U postgres -d mundial_venta -f pruebas/validaciones.sql
```

**7. Quita los procedimientos y las funciones de consulta:**

```powershell
psql -U postgres -d mundial_venta -f 04_quitar_funciones.sql
```

Al final muestra dos listas:
- **Las 11 funciones que se quedan:** las 9 de los triggers, más `paquete_completo` y `dueno_boleto`.
- **Los 9 triggers.**

Si salen esas dos listas, la base quedó lista.

**8. (Opcional) Prueba una venta sin guardarla:**

```powershell
psql -U postgres -d mundial_venta -f vender_boleto.sql
```

```powershell
psql -U postgres -d mundial_venta -c "BEGIN; SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00'); ROLLBACK;"
```

Debe regresar un folio `FWC26-...`. El `ROLLBACK` deshace la venta, pero las secuencias avanzan. Para regresarlas:

```powershell
psql -U postgres -d mundial_venta -c "SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden)); SELECT setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden)); SELECT setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion)); SELECT setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));"
```

---

## Si algo falla

| Mensaje | Causa | Qué hacer |
|---|---|---|
| `role "rafa" does not exist` | El dump se hizo sin `--no-privileges` | Ignóralo, o rehaz el dump con `--no-owner --no-privileges` |
| `invalid locale name: "Spanish_Mexico.utf8"` | Se usó `pg_restore -C` | Crea la base con `createdb` (paso 3) y restaura con `-d` |
| `database "mundial_venta" already exists` | Ya había una base con ese nombre | `dropdb -U postgres mundial_venta` y repite desde el paso 3 (borra la base anterior) |
| `unsupported version (1.xx) in file header` | Su `pg_restore` es más viejo que tu `pg_dump` | Instala PostgreSQL 18 en su máquina, o restaura desde los seeds con [CARGAR_BD_LOCAL.md](../CARGAR_BD_LOCAL.md) |
| `could not extend file` / `No space left on device` | Falta disco | Libera espacio (10 GB) y repite desde el paso 3 |
| `no se pudo abrir el archivo «base/4/1247»` al crear la base | A esa instalación le falta un archivo de `template0` (pasa en la máquina de Jorge) | Crea la base con `createdb -U postgres -T template1 mundial_venta` y sigue con el paso 4 (probado el 10/12/2026: restaura igual) |
| `psql` o `pg_restore` no se reconoce | Falta la carpeta `bin` en el Path | Repite el paso 1 con la ruta de su versión |
