#!/usr/bin/env bash
# Construye y publica en Docker Hub las 7 imágenes desde los repositorios hermanos.
# Uso: DOCKERHUB_USUARIO=usuario [TAG=1.0.0] ./scripts/publicar_imagenes.sh
# Antes: docker login
set -euo pipefail

: "${DOCKERHUB_USUARIO:?Define DOCKERHUB_USUARIO}"
TAG="${TAG:-1.0.0}"
BASE="$(cd "$(dirname "$0")/../.." && pwd)"
REPOS=(boveda-ms-usuarios boveda-ms-catalogo boveda-ms-pedidos boveda-ms-foro boveda-ms-moderacion boveda-gateway boveda-frontend)

for repo in "${REPOS[@]}"; do
  imagen="$DOCKERHUB_USUARIO/$repo"
  echo "== $imagen:$TAG"
  docker build -t "$imagen:$TAG" -t "$imagen:latest" "$BASE/$repo"
  docker push "$imagen:$TAG"
  docker push "$imagen:latest"
done
echo "Imágenes publicadas con el tag $TAG."
