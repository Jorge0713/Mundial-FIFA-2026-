param(
    [Parameter(Mandatory = $true)]
    [string]$Destino
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$env:PGCLIENTENCODING = 'UTF8'

$bin = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\pg_dump.exe' -ErrorAction SilentlyContinue |
    Sort-Object { [int]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
if (-not $bin) { throw 'No se encontro PostgreSQL en C:\Program Files\PostgreSQL' }
$dir = $bin.DirectoryName
Write-Host "PostgreSQL: $dir"

$carpeta = Join-Path $Destino 'mundial'
if (Test-Path $carpeta) { Get-ChildItem $carpeta | Remove-Item -Recurse -Force }
New-Item -ItemType Directory -Force $carpeta | Out-Null
$dump = Join-Path $carpeta 'mundial.dump'

Write-Host '1/4 Revisando la base mundial_venta...'
$ordenes = & "$dir\psql.exe" -U postgres -h localhost -d mundial_venta -Atc 'SELECT count(*) FROM orden'
if ($LASTEXITCODE -ne 0) { throw 'No se pudo leer la base mundial_venta' }
Write-Host "    Ordenes: $ordenes (deben ser 1530274)"
if ($ordenes -ne '1530274') { throw 'La base no esta completa: recargala antes de generar el dump' }

Write-Host "2/4 Generando el dump en $dump (1 o 2 minutos)..."
& "$dir\pg_dump.exe" -U postgres -h localhost -Fc --no-owner --no-privileges -f $dump mundial_venta
if ($LASTEXITCODE -ne 0) { throw 'pg_dump fallo' }

Write-Host '3/4 Revisando el dump...'
$tablas = (& "$dir\pg_restore.exe" -l $dump | Select-String 'TABLE DATA').Count
if ($LASTEXITCODE -ne 0 -or $tablas -ne 38) { throw "El dump trae $tablas tablas con datos y deben ser 38" }
Write-Host "    Tablas con datos: $tablas"

Write-Host '4/4 Copiando los scripts...'
Copy-Item (Join-Path $repo 'esquema\04_quitar_funciones.sql') $carpeta -Force
Copy-Item (Join-Path $PSScriptRoot 'restaurar_windows.ps1') $carpeta -Force
foreach ($script in 'restaurar_ubuntu.sh', 'restaurar_macos.sh') {
    $sh = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $script)) -replace "`r`n", "`n"
    [IO.File]::WriteAllText((Join-Path $carpeta $script), $sh, (New-Object Text.UTF8Encoding $false))
}

Get-ChildItem $carpeta | Select-Object Name, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } } | Format-Table -AutoSize
Write-Host "Listo. Expulsa la USB y, dentro de la carpeta mundial, corre en Windows: powershell -ExecutionPolicy Bypass -File restaurar_windows.ps1 / en Ubuntu: bash restaurar_ubuntu.sh / en Mac: bash restaurar_macos.sh"
