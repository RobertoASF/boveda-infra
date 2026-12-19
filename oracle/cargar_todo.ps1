# Ejecuta db/01_esquema.sql y db/02_datos.sql de cada microservicio conectándose a su esquema.
# Requiere SQLcl (sql) o SQL*Plus (sqlplus) y el Wallet descomprimido.
# Uso: .\oracle\cargar_todo.ps1 -Wallet C:\Wallet_dbfullstack3 [-Alias dbfullstack3_tp]
# Las claves se leen de $env:DB_CLAVE_USUARIOS, ... o se piden por teclado.
param(
    [Parameter(Mandatory = $true)][string]$Wallet,
    [string]$Alias = 'dbfullstack3_tp'
)
$ErrorActionPreference = 'Stop'
$base = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$env:TNS_ADMIN = $Wallet

$cliente = @('sql', 'sqlplus') | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue } | Select-Object -First 1
if (-not $cliente) { throw 'No encontré SQLcl (sql) ni SQL*Plus (sqlplus) en el PATH' }

foreach ($servicio in 'usuarios', 'catalogo', 'pedidos', 'foro', 'moderacion') {
    $esquema = "BOVEDA_$($servicio.ToUpper())"
    $clave = [Environment]::GetEnvironmentVariable("DB_CLAVE_$($servicio.ToUpper())")
    if (-not $clave) {
        $segura = Read-Host "Clave de $esquema" -AsSecureString
        $clave = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($segura))
    }
    $carpeta = Join-Path $base "boveda-ms-$servicio\db"
    Write-Host "== $esquema"
    foreach ($script in '01_esquema.sql', '02_datos.sql') {
        $ruta = Join-Path $carpeta $script
        if (-not (Test-Path $ruta)) { continue }
        Write-Host "   $script"
        $entrada = "WHENEVER SQLERROR EXIT FAILURE`nSET DEFINE OFF`n@`"$ruta`"`nEXIT`n"
        $entrada | & $cliente -S -L "$esquema/`"$clave`"@$Alias" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Falló $script en $esquema" }
    }
}
Write-Host 'Carga terminada.'
