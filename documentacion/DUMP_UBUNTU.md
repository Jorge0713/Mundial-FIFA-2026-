# Llevar la base a una PC con Ubuntu

Esta guía lleva `mundial_venta` de tu PC con Windows a una PC con Ubuntu, en una USB, con `pg_dump` y `pg_restore`. No necesitas el repo ni el scraper en la PC de Ubuntu. Para restaurar en otra PC con Windows usa [DUMP_Y_RESTAURAR.md](DUMP_Y_RESTAURAR.md).

## Forma rápida: con los scripts

Son dos comandos, uno en cada PC. Los scripts hacen los mismos pasos que la versión a mano de abajo y se detienen si algo no cuadra.

**1. En Windows**, con la USB conectada (cambia `E:\` por la letra de tu USB), desde la carpeta del proyecto:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\generar_dump.ps1 -Destino E:\
```

Revisa que la base tenga las 1,469,119 órdenes y genera el dump directo en `E:\mundial`, junto con los tres scripts que Ubuntu necesita: `04_quitar_funciones.sql`, `vender_boleto.sql` y `restaurar_ubuntu.sh`. Si `pg_dump` pide la contraseña, es la de `postgres`. Al terminar, expulsa la USB.

**2. En Ubuntu**, abre la carpeta `mundial` de la USB, haz clic derecho y elige **Abrir en una terminal**, y escribe:

```bash
bash restaurar_ubuntu.sh
```

El script:
1. Usa la versión de PostgreSQL que ya tenga la PC si es la 18 o más nueva (la 19 sirve). Solo si no hay ninguna o es más vieja, instala la 18 del repositorio oficial (pide la contraseña de tu usuario de Ubuntu).
2. Busca en qué puerto está esa versión y la enciende si está apagada.
3. Crea la base. Si ya existe, pregunta antes de borrarla.
4. Restaura el dump, de 5 a 15 minutos.
5. Revisa los totales: 104 partidos, 4,256,968 cuentas, 1,469,119 órdenes, 6,028,257 detalles y 5,724,550 boletos.
6. Corre `04_quitar_funciones.sql` y muestra las 11 funciones y los 9 triggers que quedan.
7. Pregunta si quieres probar una venta (se deshace sola) y si quieres ponerle contraseña a `postgres` para pgAdmin o DBeaver.

Si algún paso falla, el script se detiene y muestra el error; búscalo en la tabla [Si algo falla](#si-algo-falla). Si prefieres hacerlo a mano, sigue las partes 1 a 3.

## Lo que vas a llevar en la USB

| Archivo | Qué es | Peso |
|---|---|---|
| `mundial_venta.dump` | La base completa, comprimida | unos 375 MB |
| `04_quitar_funciones.sql` | Quita los procedimientos y las funciones de consulta; deja los 9 triggers y sus 11 funciones | 2 KB |
| `vender_boleto.sql` | La función de venta de ejemplo ([VENTA_EXAMEN.md](VENTA_EXAMEN.md)) | 5 KB |

Cualquier USB sirve, incluso en FAT32: ningún archivo pasa de 4 GB.

## Antes de empezar

- **PostgreSQL 18 o más nuevo en Ubuntu.** El dump se hizo con PostgreSQL 18.6. Una versión más nueva, como la 19, lo restaura sin cambios: `pg_restore` lee dumps de versiones anteriores. Lo que no funciona es al revés: la 16 o la 17 no leen un dump de la 18. Si la PC tiene una versión anterior a la 18, la 18 se instala del repositorio oficial de PostgreSQL (paso 2 de la Parte 2).
- **Espacio en Ubuntu:** unos 10 GB libres. La base ocupa 4.5 GB, más lo temporal mientras crea los índices.
- **Internet en Ubuntu:** solo para instalar PostgreSQL.
- **Tiempo:** unos 15 minutos de instalación y unos 5 a 15 de restauración.

---

## Parte 1. En tu PC con Windows: generar el dump

**1. Abre PowerShell y deja los programas de PostgreSQL a la mano:**

```powershell
$env:PGCLIENTENCODING = "UTF8"; $env:Path += ";C:\Program Files\PostgreSQL\18\bin"
```

**2. Entra a la carpeta del proyecto:**

```powershell
cd C:\Users\jorge\Mundial\Mundial-FIFA-2026-
```

**3. Revisa que la base esté completa.** Debe dar 1469119:

```powershell
psql -U postgres -d mundial_venta -c "SELECT count(*) FROM orden"
```

**4. Genera el dump** en la carpeta `Mundial`. Te pide la contraseña de `postgres` y tarda 1 o 2 minutos.

```powershell
pg_dump -U postgres -Fc --no-owner --no-privileges -f C:\Users\jorge\Mundial\mundial_venta.dump mundial_venta
```

- `-Fc`: formato comprimido de PostgreSQL. Se restaura con `pg_restore`, no con `psql`.
- `--no-owner --no-privileges`: no guarda dueños ni permisos (por ejemplo, los de `rafa`). En Ubuntu esos usuarios no existen y la restauración fallaría.

Si no cambiaste la base desde el 10/12/2026 a las 09:25, ya tienes ese dump y te puedes saltar este paso.

**5. Revisa que el dump sirve.** Lista su contenido sin restaurar nada; debe dar 38, una por tabla:

```powershell
pg_restore -l C:\Users\jorge\Mundial\mundial_venta.dump | Select-String "TABLE DATA" | Measure-Object
```

**6. Copia los tres archivos a la USB.** Cambia `E:` por la letra de tu USB:

```powershell
New-Item -ItemType Directory -Force E:\mundial
```

```powershell
Copy-Item C:\Users\jorge\Mundial\mundial_venta.dump, esquema\04_quitar_funciones.sql, consultas\vender_boleto.sql E:\mundial\
```

**7. Expulsa la USB** desde el Explorador de archivos antes de sacarla. Si la sacas sin expulsarla, el dump puede quedar incompleto.

---

## Parte 2. En la PC con Ubuntu: restaurar

Todo se escribe en la Terminal (`Ctrl` + `Alt` + `T`). Los comandos con `sudo` piden la contraseña de tu usuario de Ubuntu; al escribirla no se ve nada, es normal.

**1. Revisa si ya hay PostgreSQL instalado:**

```bash
psql --version
```

- Si dice 18 o más (por ejemplo `psql (PostgreSQL) 19.1`), salta al paso 3 y usa esa versión.
- Si dice otra versión o `orden no encontrada` (`command not found`), sigue con el paso 2.

**2. Solo si la versión es menor que 18 o no hay PostgreSQL: instala la 18** desde el repositorio oficial de PostgreSQL (apt.postgresql.org):

```bash
sudo apt update
```

```bash
sudo apt install -y postgresql-common
```

```bash
sudo /usr/share/postgresql-common/pgdg/apt.postgresql.org.sh
```

Ese último comando agrega el repositorio; cuando pregunte, presiona `Enter`.

```bash
sudo apt install -y postgresql-18
```

**3. Revisa en qué puerto está tu versión** (aquí el ejemplo es la 19):

```bash
pg_lsclusters
```

Ejemplo de salida:

```
Ver Cluster Port Status Owner    Data directory              Log file
19  main    5432 online postgres /var/lib/postgresql/19/main /var/log/postgresql/postgresql-19-main.log
```

- Si la fila de tu versión dice `5432`, usa los comandos tal como están.
- Si hay dos versiones, cada una tiene su puerto (por ejemplo, la otra en `5433`). Usa el de la 18 o más nueva y agrega `-p <puerto>` a **cada** comando de `createdb`, `pg_restore` y `psql` de esta guía, justo después del nombre del programa.
- Si dice `down`, enciéndela con `sudo pg_ctlcluster 19 main start` (cambia 19 por tu versión).

**4. Copia los archivos de la USB a una carpeta que pueda leer PostgreSQL.** Conecta la USB y abre su carpeta en el explorador de archivos para que Ubuntu la monte. Después revisa cómo se llama:

```bash
ls /media/$USER
```

Sale el nombre de la USB, por ejemplo `KINGSTON`. Cópiala a `/tmp/mundial` (cambia `KINGSTON` por el nombre que te salió):

```bash
mkdir -p /tmp/mundial && cp /media/$USER/KINGSTON/mundial/* /tmp/mundial/ && chmod -R a+rX /tmp/mundial
```

```bash
ls -lh /tmp/mundial
```

Deben salir los tres archivos y el dump debe pesar unos 358M. El `chmod` es necesario porque los comandos de abajo corren como el usuario `postgres`, y ese usuario no puede leer la carpeta de la USB.

**5. Crea la base vacía:**

```bash
sudo -u postgres createdb -E UTF8 -T template0 mundial_venta
```

No uses `pg_restore -C`: tu base de Windows está en el idioma `Spanish_Mexico.utf8`, que en Ubuntu no existe. Con `createdb` toma el idioma de Ubuntu.

**6. Restaura.** `-j 4` usa 4 procesos en paralelo; si la PC es lenta, quítalo.

```bash
sudo -u postgres pg_restore -d mundial_venta --no-owner --no-privileges -j 4 /tmp/mundial/mundial_venta.dump
```

Si termina sin mensajes, salió bien. Si al final dice `errors ignored on restore: N`, revisa los mensajes de arriba con la tabla de [Si algo falla](#si-algo-falla).

**7. Comprueba los totales:**

```bash
sudo -u postgres psql -d mundial_venta -c "SELECT (SELECT count(*) FROM partido) AS partidos, (SELECT count(*) FROM cuenta) AS cuentas, (SELECT count(*) FROM orden) AS ordenes, (SELECT count(*) FROM detalle_orden) AS detalles, (SELECT count(*) FROM boleto) AS boletos"
```

Debe dar:

| partidos | cuentas | ordenes | detalles | boletos |
|---:|---:|---:|---:|---:|
| 104 | 4256968 | 1469119 | 6028257 | 5724550 |

**8. Quita los procedimientos y las funciones de consulta:**

```bash
sudo -u postgres psql -d mundial_venta -f /tmp/mundial/04_quitar_funciones.sql
```

Al final muestra dos listas:
- **Las 11 funciones que se quedan:** las 9 de los triggers, más `paquete_completo` y `dueno_boleto`.
- **Los 9 triggers.**

Si salen esas dos listas, la base quedó lista.

**9. (Opcional) Prueba una venta sin guardarla.** Primero crea la función:

```bash
sudo -u postgres psql -d mundial_venta -f /tmp/mundial/vender_boleto.sql
```

Después vende un boleto de la final y deshaz la venta:

```bash
sudo -u postgres psql -d mundial_venta -c "BEGIN; SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00'); ROLLBACK;"
```

Debe regresar un folio `FWC26-...`. La fecha va como parámetro porque la venta es simulada: con la fecha de hoy los triggers la rechazan, porque las fases de venta ya cerraron y los partidos ya se jugaron. El `ROLLBACK` deshace la venta, pero los contadores de folios avanzan; para regresarlos:

```bash
sudo -u postgres psql -d mundial_venta -c "SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden)), setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden)), setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion)), setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));"
```

---

## Parte 3. Entrar a la base desde Ubuntu

**Desde la terminal**, como el usuario `postgres`:

```bash
sudo -u postgres psql -d mundial_venta
```

Para salir escribe `\q`.

**Desde pgAdmin, DBeaver u otro programa**, `postgres` necesita contraseña. Ponle una:

```bash
sudo -u postgres psql -c "\password postgres"
```

Escribe la contraseña dos veces y conéctate con:

| Campo | Valor |
|---|---|
| Host | `localhost` |
| Puerto | `5432` (o el que dio `pg_lsclusters`) |
| Base | `mundial_venta` |
| Usuario | `postgres` |
| Contraseña | la que pusiste |

Cuando ya no necesites los archivos copiados, bórralos con `rm -r /tmp/mundial`. Ubuntu también los borra solo al reiniciar.

---

## Si algo falla

| Mensaje | Causa | Qué hacer |
|---|---|---|
| `unsupported version (1.16) in file header` | `pg_restore` es de una versión anterior a la 18 | Usa una versión 18 o más nueva (paso 1). Si hay dos versiones, usa el puerto de la más nueva (paso 3) |
| `could not open input file ... Permission denied` | El usuario `postgres` no puede leer el archivo | Copia a `/tmp/mundial` y corre el `chmod` del paso 4 |
| `database "mundial_venta" already exists` | Ya había una base con ese nombre | `sudo -u postgres dropdb mundial_venta` (borra esa base) y repite desde el paso 5 |
| `encoding "UTF8" does not match locale` | El idioma de Ubuntu no es UTF-8 | Crea la base con `sudo -u postgres createdb -E UTF8 -T template0 --locale=C.UTF-8 mundial_venta` |
| `role "rafa" does not exist` | El dump se hizo sin `--no-owner --no-privileges` | Ignóralo, o rehaz el dump con esas opciones (paso 4 de la Parte 1) |
| `could not connect to server` / `Connection refused` | PostgreSQL está apagado o en otro puerto | Revisa con `pg_lsclusters` (paso 3) |
| `No space left on device` | Falta disco | Revisa con `df -h`, libera 10 GB y repite desde el paso 5 |
| `cp: cannot stat '/media/...'` | El nombre de la USB o la carpeta no coincide | Revisa con `ls /media/$USER` y `ls /media/$USER/<NOMBRE>` |

Una diferencia sin importancia: los textos se ordenan con el idioma de Ubuntu y no con el de Windows, así que un `ORDER BY` de nombres con acentos puede salir en un orden un poco distinto. Los datos son los mismos.
