# Llevar la base a una Mac

La USB se prepara igual que para Ubuntu: en tu PC con Windows corres `scripts\generar_dump.ps1` (ver [DUMP_UBUNTU.md](DUMP_UBUNTU.md#forma-rápida-con-los-scripts)). Ese script deja en la carpeta `mundial` de la USB el dump y `restaurar_macos.sh`.

## Antes de empezar

- **PostgreSQL 18 o más nuevo en la Mac.** El dump se hizo con la 18.6; la 19 también sirve. Si la Mac no tiene PostgreSQL, hay dos formas de instalarlo:
  - **Postgres.app** ([postgresapp.com](https://postgresapp.com)): se descarga, se arrastra a Aplicaciones, se abre y se presiona **Initialize**. Es la más sencilla.
  - **Homebrew**: si la Mac ya tiene Homebrew, el script instala `postgresql@18` solo.
- **Espacio:** unos 10 GB libres.
- **Tiempo:** de 5 a 15 minutos de restauración.

## Pasos

**1. Conecta la USB.** En el Finder aparece en la barra lateral con su nombre, por ejemplo `KINGSTON`.

**2. Abre la Terminal en la carpeta de la USB.** Abre la carpeta `mundial` de la USB, haz clic derecho sobre ella y elige **Servicios → Nueva terminal en la carpeta**. Si no aparece, abre **Terminal** (Cmd + espacio, escribe `Terminal`) y escribe, cambiando `KINGSTON` por el nombre de tu USB:

```bash
cd /Volumes/KINGSTON/mundial
```

**3. Corre el script:**

```bash
bash restaurar_macos.sh
```

El script:
1. Busca PostgreSQL 18 o más nuevo (Postgres.app, Homebrew o el instalador de EDB) y usa el más nuevo. Si no hay ninguno y está Homebrew, instala `postgresql@18`.
2. Revisa que el servidor responda en el puerto 5432. Si está apagado, lo enciende con Homebrew o abre Postgres.app.
3. Entra con tu usuario de la Mac, que es como lo dejan Postgres.app y Homebrew. Si no puede, pide la contraseña del usuario `postgres`, como lo deja el instalador de EDB.
4. Crea la base. Si ya existe, pregunta antes de borrarla.
5. Restaura el dump y revisa los totales: 104 partidos, 4,256,968 cuentas, 1,530,274 órdenes, 6,028,542 detalles y 5,724,550 boletos.
6. Corre `04_quitar_funciones.sql` y muestra las 12 funciones y los 10 triggers que quedan.
7. Pregunta si quieres probar una venta, que se deshace sola.

Al final te dice con qué usuario y puerto conectarte desde pgAdmin o DBeaver.

**4. Expulsa la USB** en el Finder (el botón ⏏ junto a su nombre) antes de sacarla.

## Si algo falla

| Mensaje | Qué hacer |
|---|---|
| `No hay PostgreSQL 18 o más nuevo ni Homebrew` | Instala Postgres.app, ábrelo, presiona **Initialize** y vuelve a correr el script |
| `PostgreSQL no arrancó en el puerto 5432` | Abre Postgres.app y revisa que diga **Running**. Si usa otro puerto: `PUERTO=5433 bash restaurar_macos.sh` |
| `unsupported version (1.16) in file header` | La versión es anterior a la 18: instala una más nueva |
| `No such file or directory` en `cd /Volumes/...` | Revisa el nombre de la USB con `ls /Volumes` |
| La Mac pregunta si la Terminal puede acceder a un volumen extraíble | Presiona **Permitir** |
