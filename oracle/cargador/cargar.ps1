# Crea los esquemas y carga los datos con JDBC (sin SQLcl). Ejecutar desde boveda-infra.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..\..')
Get-Content .env | Where-Object { $_ -match '^\s*([A-Z0-9_]+)=(.*)$' } | ForEach-Object {
    [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2].Trim(), 'Process')
}
$m2 = if ($env:M2_REPO) { $env:M2_REPO } else { Join-Path $HOME '.m2\repository' }
$ojdbc = Join-Path $m2 'com\oracle\database\jdbc\ojdbc11\23.26.4.0.0\ojdbc11-23.26.4.0.0.jar'
$pki = Join-Path $m2 'com\oracle\database\security\oraclepki\23.26.4.0.0\oraclepki-23.26.4.0.0.jar'
if (-not $env:REPOS_DIR) { $env:REPOS_DIR = '..' }
java -cp "$ojdbc;$pki" oracle/cargador/CargarOracle.java
