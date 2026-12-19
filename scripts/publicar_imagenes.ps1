# Construye y publica en Docker Hub las 7 imágenes desde los repositorios hermanos.
# Uso: .\scripts\publicar_imagenes.ps1 -Usuario usuario [-Tag 1.0.0]
# Antes: docker login
param(
    [string]$Usuario = $env:DOCKERHUB_USUARIO,
    [string]$Tag = '1.0.0'
)
$ErrorActionPreference = 'Stop'
if (-not $Usuario) { throw 'Indica -Usuario o define DOCKERHUB_USUARIO' }
$base = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$repos = 'boveda-ms-usuarios', 'boveda-ms-catalogo', 'boveda-ms-pedidos', 'boveda-ms-foro',
         'boveda-ms-moderacion', 'boveda-gateway', 'boveda-frontend'

foreach ($repo in $repos) {
    $imagen = "$Usuario/$repo"
    Write-Host "== ${imagen}:$Tag"
    docker build -t "${imagen}:$Tag" -t "${imagen}:latest" (Join-Path $base $repo)
    if ($LASTEXITCODE -ne 0) { throw "Falló la construcción de $repo" }
    foreach ($etiqueta in $Tag, 'latest') {
        docker push "${imagen}:$etiqueta"
        if ($LASTEXITCODE -ne 0) { throw "Falló la publicación de ${imagen}:$etiqueta" }
    }
}
Write-Host "Imágenes publicadas con el tag $Tag."
