#!/usr/bin/env bash
# Crea los esquemas y carga los datos con JDBC (sin SQLcl). Ejecutar desde boveda-infra.
set -euo pipefail
cd "$(dirname "$0")/../.."
# Lee el .env de forma literal: los valores pueden tener espacios o símbolos.
while IFS= read -r linea || [ -n "$linea" ]; do
  linea="${linea%$'\r'}"
  [[ "$linea" =~ ^[[:space:]]*([A-Z0-9_]+)=(.*)$ ]] && export "${BASH_REMATCH[1]}=${BASH_REMATCH[2]}"
done < .env
M2="${M2_REPO:-$HOME/.m2/repository}"
OJDBC="$M2/com/oracle/database/jdbc/ojdbc11/23.26.4.0.0/ojdbc11-23.26.4.0.0.jar"
PKI="$M2/com/oracle/database/security/oraclepki/23.26.4.0.0/oraclepki-23.26.4.0.0.jar"
SEP=":"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) SEP=";"; OJDBC="$(cygpath -w "$OJDBC")"; PKI="$(cygpath -w "$PKI")";;
esac
REPOS_DIR="${REPOS_DIR:-..}" java -cp "$OJDBC$SEP$PKI" oracle/cargador/CargarOracle.java
