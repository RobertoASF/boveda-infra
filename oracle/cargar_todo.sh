#!/usr/bin/env bash
# Ejecuta db/01_esquema.sql y db/02_datos.sql de cada microservicio conectándose a su esquema.
# Requiere SQLcl (sql) o SQL*Plus (sqlplus) y el Wallet descomprimido.
# Uso: TNS_ADMIN=/ruta/al/wallet DB_ALIAS=dbfullstack3_tp ./oracle/cargar_todo.sh
# Las claves se leen de DB_CLAVE_USUARIOS, DB_CLAVE_CATALOGO, ... o se piden por teclado.
set -euo pipefail

BASE="$(cd "$(dirname "$0")/../.." && pwd)"
DB_ALIAS="${DB_ALIAS:-dbfullstack3_tp}"
: "${TNS_ADMIN:?Define TNS_ADMIN con la ruta del Wallet}"
export TNS_ADMIN

if command -v sql >/dev/null 2>&1; then CLIENTE=sql
elif command -v sqlplus >/dev/null 2>&1; then CLIENTE=sqlplus
else echo "No encontré SQLcl (sql) ni SQL*Plus (sqlplus) en el PATH" >&2; exit 1
fi

for servicio in usuarios catalogo pedidos foro moderacion; do
  esquema="BOVEDA_${servicio^^}"
  variable="DB_CLAVE_${servicio^^}"
  clave="${!variable:-}"
  if [ -z "$clave" ]; then
    read -r -s -p "Clave de $esquema: " clave; echo
  fi
  carpeta="$BASE/boveda-ms-$servicio/db"
  echo "== $esquema"
  for script in 01_esquema.sql 02_datos.sql; do
    [ -f "$carpeta/$script" ] || continue
    echo "   $script"
    # La clave viaja por la entrada estándar, no por la línea de comandos.
    printf 'WHENEVER SQLERROR EXIT FAILURE\nSET DEFINE OFF\n@"%s"\nEXIT\n' "$carpeta/$script" \
      | "$CLIENTE" -S -L "$esquema/\"$clave\"@$DB_ALIAS" >/dev/null \
      || { echo "Falló $script en $esquema" >&2; exit 1; }
  done
done
echo "Carga terminada."
