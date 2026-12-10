param(
    [string]$Base = 'mundial_venta',
    [int]$Puerto = 5432
)

$ErrorActionPreference = 'Stop'
$aqui = $PSScriptRoot
$dump = Join-Path $aqui 'mundial_venta.dump'
$quitar = Join-Path $aqui '04_quitar_funciones.sql'
$vender = Join-Path $aqui 'vender_boleto.sql'
$env:PGCLIENTENCODING = 'UTF8'
$env:PGOPTIONS = '-c client_min_messages=warning'

function Pregunta($texto) {
    $r = Read-Host "$texto [s/N]"
    return $r -match '^[sS]$'
}

foreach ($f in $dump, $quitar) {
    if (-not (Test-Path $f)) { throw "Falta $f" }
}

Write-Host '1/7 PostgreSQL 18 o mas nuevo'
$bin = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\pg_restore.exe' -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Parent.Name -match '^\d+$' -and [int]$_.Directory.Parent.Name -ge 18 } |
    Sort-Object { [int]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
if (-not $bin) {
    throw 'No hay PostgreSQL 18 o mas nuevo en C:\Program Files\PostgreSQL. Instalalo desde https://www.postgresql.org/download/windows/ y vuelve a correr el script.'
}
$dir = $bin.DirectoryName
& "$dir\pg_restore.exe" --version

Write-Host "2/7 Servidor en el puerto $Puerto"
& "$dir\pg_isready.exe" -h localhost -p $Puerto | Out-Null
if ($LASTEXITCODE -ne 0) { throw "PostgreSQL no responde en el puerto $Puerto. Revisa en Servicios que postgresql-x64 este iniciado, o usa -Puerto." }
$conexion = @('-h', 'localhost', '-p', "$Puerto", '-U', 'postgres')
$ErrorActionPreference = 'Continue'
& "$dir\psql.exe" @conexion -w -d postgres -Atqc 'SELECT 1' 2>$null | Out-Null
$sinClave = $LASTEXITCODE -ne 0
$ErrorActionPreference = 'Stop'
if ($sinClave) {
    $s = Read-Host 'Contrasena del usuario postgres de PostgreSQL' -AsSecureString
    $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
    & "$dir\psql.exe" @conexion -w -d postgres -Atqc 'SELECT 1' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo entrar con esa contrasena' }
}
$datos = (& "$dir\psql.exe" @conexion -w -d postgres -Atc 'SHOW data_directory')
$libre = [math]::Floor((Get-PSDrive ($datos.Substring(0, 1))).Free / 1GB)
Write-Host "    Espacio libre en $($datos.Substring(0, 2)): $libre GB (se necesitan unos 10)"
if ($libre -lt 8 -and -not (Pregunta 'Hay poco espacio. Seguir de todos modos?')) { exit 1 }

Write-Host "3/7 Base $Base"
$existe = & "$dir\psql.exe" @conexion -w -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname = '$Base'"
if ($existe -eq '1') {
    if (Pregunta "Ya existe la base $Base. Borrarla y restaurarla de nuevo?") {
        & "$dir\dropdb.exe" @conexion -w --force $Base
        if ($LASTEXITCODE -ne 0) { throw 'dropdb fallo' }
    } else {
        Write-Host 'Se deja la base como esta.'; exit 0
    }
}
$ErrorActionPreference = 'Continue'
& "$dir\createdb.exe" @conexion -w -E UTF8 -T template0 $Base 2>$null
$fallo = $LASTEXITCODE -ne 0
$ErrorActionPreference = 'Stop'
if ($fallo) {
    Write-Host '    Se reintenta desde template1'
    & "$dir\createdb.exe" @conexion -w -T template1 $Base
    if ($LASTEXITCODE -ne 0) { throw 'createdb fallo' }
}

Write-Host '4/7 Restaurando (de 5 a 15 minutos)'
& "$dir\pg_restore.exe" @conexion -w -d $Base --no-owner --no-privileges --exit-on-error -j 4 $dump
if ($LASTEXITCODE -ne 0) { throw 'pg_restore fallo' }

Write-Host '5/7 Totales'
$totales = & "$dir\psql.exe" @conexion -w -d $Base -Atc "SELECT (SELECT count(*) FROM partido) || ' ' || (SELECT count(*) FROM cuenta) || ' ' || (SELECT count(*) FROM orden) || ' ' || (SELECT count(*) FROM detalle_orden) || ' ' || (SELECT count(*) FROM boleto)"
Write-Host "    partidos cuentas ordenes detalles boletos: $totales"
if ($totales -ne '104 4256968 1469119 6028257 5724550') { throw 'Los totales no coinciden con 104 4256968 1469119 6028257 5724550' }

Write-Host '6/7 Quitando procedimientos y funciones de consulta'
& "$dir\psql.exe" @conexion -w -q -v ON_ERROR_STOP=1 -d $Base -f $quitar
if ($LASTEXITCODE -ne 0) { throw '04_quitar_funciones.sql fallo' }

Write-Host '7/7 Prueba de venta'
if ((Test-Path $vender) -and (Pregunta 'Probar una venta de la final y deshacerla?')) {
    & "$dir\psql.exe" @conexion -w -q -v ON_ERROR_STOP=1 -d $Base -f $vender
    & "$dir\psql.exe" @conexion -w -v ON_ERROR_STOP=1 -d $Base -c "BEGIN; SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00'); ROLLBACK;"
    if ($LASTEXITCODE -ne 0) { throw 'La venta de prueba fallo' }
    & "$dir\psql.exe" @conexion -w -q -v ON_ERROR_STOP=1 -d $Base -c "DROP FUNCTION vender_boleto; SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden)), setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden)), setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion)), setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));" | Out-Null
}

Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
Write-Host ''
Write-Host "Listo: la base $Base quedo restaurada en el puerto $Puerto."
Write-Host "En pgAdmin o DBeaver: host localhost, puerto $Puerto, usuario postgres, base $Base."
