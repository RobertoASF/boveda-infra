# boveda-infra

Infraestructura de Bóveda Mítica: docker-compose de los 7 contenedores, scripts de Oracle Autonomous Database, publicación de imágenes en Docker Hub y la colección de Postman.

## Arquitectura

```mermaid
flowchart LR
    navegador([Navegador]) -->|:80| frontend[boveda-frontend<br/>Angular + nginx]
    navegador -->|:8080 /api/**| gateway[boveda-gateway<br/>Spring Cloud Gateway]

    subgraph red [Red interna boveda-red]
        gateway -->|/api/auth, /api/usuarios, /api/roles| usuarios[ms-usuarios :8081]
        gateway -->|/api/productos, /api/ediciones| catalogo[ms-catalogo :8082]
        gateway -->|/api/pedidos| pedidos[ms-pedidos :8083]
        gateway -->|/api/foro| foro[ms-foro :8084]
        gateway -->|/api/moderacion| moderacion[ms-moderacion :8085]
        pedidos -.->|/interno/productos<br/>X-Clave-Interna| catalogo
        moderacion -.->|/interno/foro<br/>X-Clave-Interna| foro
    end

    subgraph oracle [Oracle Autonomous Database]
        e1[(BOVEDA_USUARIOS)]
        e2[(BOVEDA_CATALOGO)]
        e3[(BOVEDA_PEDIDOS)]
        e4[(BOVEDA_FORO)]
        e5[(BOVEDA_MODERACION)]
    end

    usuarios --> e1
    catalogo --> e2
    pedidos --> e3
    foro --> e4
    moderacion --> e5
```

- Solo el FrontEnd (80) y el gateway (8080) publican puertos. Los microservicios quedan en la red interna.
- Cada microservicio tiene su propio esquema y se conecta con el Wallet montado en `/wallet` como solo lectura.
- Las llamadas entre microservicios usan los endpoints `/interno/**` con la clave compartida `X-Clave-Interna`. El gateway no publica esas rutas y elimina esa cabecera de las peticiones externas.
- Cada microservicio valida el JWT que emite ms-usuarios con el secreto compartido `JWT_SECRETO`.

## Repositorios

| Repositorio | Contenido |
| --- | --- |
| [boveda-arquetipo](https://github.com/RobertoASF/boveda-arquetipo) | Arquetipo Maven de los microservicios |
| [boveda-ms-usuarios](https://github.com/RobertoASF/boveda-ms-usuarios) | Cuentas, JWT y roles |
| [boveda-ms-catalogo](https://github.com/RobertoASF/boveda-ms-catalogo) | Productos, ediciones y stock |
| [boveda-ms-pedidos](https://github.com/RobertoASF/boveda-ms-pedidos) | Checkout, pago simulado y estados |
| [boveda-ms-foro](https://github.com/RobertoASF/boveda-ms-foro) | Categorías, temas y comentarios |
| [boveda-ms-moderacion](https://github.com/RobertoASF/boveda-ms-moderacion) | Normas, reportes y sanciones |
| [boveda-gateway](https://github.com/RobertoASF/boveda-gateway) | API Gateway |
| [boveda-frontend](https://github.com/RobertoASF/boveda-frontend) | FrontEnd Angular |

Los scripts asumen que todos los repositorios están clonados en la misma carpeta, junto a `boveda-infra`.

## 1. Oracle Autonomous Database

1. Descargar el Wallet de la base (Instance Wallet) y descomprimirlo, por ejemplo en `C:\Wallet_dbfullstack3`.
2. Crear los 5 esquemas conectado como ADMIN con SQLcl. El script pide la clave de cada uno sin mostrarla:

   ```bash
   sql -cloudconfig Wallet_dbfullstack3.zip admin@dbfullstack3_tp @oracle/00_crear_esquemas.sql
   ```

   Cada usuario recibe 100 MB de cuota y solo `CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE` y `CREATE VIEW`.

3. Crear las tablas y cargar los datos de cada microservicio (`db/01_esquema.sql` y `db/02_datos.sql` de cada repo):

   ```powershell
   .\oracle\cargar_todo.ps1 -Wallet C:\Wallet_dbfullstack3
   ```

   ```bash
   TNS_ADMIN=/ruta/Wallet_dbfullstack3 ./oracle/cargar_todo.sh
   ```

   Las claves se toman de `DB_CLAVE_USUARIOS`, `DB_CLAVE_CATALOGO`, etc., o se piden por teclado.

Sin SQLcl ni sqlplus, los pasos 2 y 3 se hacen juntos con JDBC y el Wallet. Usa el driver que ya está en el repositorio Maven local (`ojdbc11` y `oraclepki` 23.26.4.0.0) y toma del `.env` las variables `WALLET_DIR`, `DB_ALIAS`, `ORACLE_ADMIN_PASSWORD` y `DB_CLAVE_*`:

```powershell
.\oracle\cargador\cargar.ps1
```

```bash
./oracle/cargador/cargar.sh
```

Se puede repetir sin riesgo: no recrea usuarios existentes ni recarga esquemas que ya tienen tablas.

`oracle/99_eliminar_esquemas.sql` borra los 5 esquemas para reiniciar la demo.

## 2. Levantar en local

```bash
cp .env.ejemplo .env      # completar claves, WALLET_DIR y DOCKERHUB_USUARIO
docker compose up -d                                                  # con las imágenes de Docker Hub
docker compose -f docker-compose.yml -f docker-compose.build.yml up -d --build   # construyendo desde los repos
docker compose ps
```

El orden de arranque lo controlan los healthchecks (`/actuator/health`): catálogo antes que pedidos, foro antes que moderación, los 5 microservicios antes que el gateway y el gateway antes que el FrontEnd.

- FrontEnd: http://localhost
- Gateway: http://localhost:8080 (por ejemplo `GET /api/productos`)

## 3. Publicar en Docker Hub

```powershell
docker login
.\scripts\publicar_imagenes.ps1 -Usuario tu_usuario -Tag 1.0.0
```

```bash
DOCKERHUB_USUARIO=tu_usuario TAG=1.0.0 ./scripts/publicar_imagenes.sh
```

Publica `tu_usuario/boveda-<repo>:1.0.0` y `:latest` para los 7 repositorios.

## 4. Despliegue en la nube (GitHub Codespaces)

Play with Docker dejó de funcionar el 1 de marzo de 2026, por eso el despliegue usa GitHub Codespaces: una máquina con Docker y una URL pública por puerto.

1. Crear un Codespace sobre este repositorio (2 núcleos, 8 GB).
2. Copiar a una carpeta fuera del repositorio `docker-compose.yml`, el Wallet y un `.env` creado desde `.env.ejemplo` con:
   - `WALLET_DIR` con la ruta del Wallet en el Codespace.
   - `FRONTEND_PUERTO=4200`.
   - `API_URL=https://<codespace>-8080.app.github.dev`.
   - `CORS_ORIGENES=https://<codespace>-4200.app.github.dev`.
3. Ejecutar `docker compose up -d --wait`.
4. En la pestaña **Puertos**, reenviar 4200 y 8080 con visibilidad **Public**.

El Codespace se apaga por inactividad. Al encenderlo de nuevo hay que revisar los contenedores con `docker compose ps` y la visibilidad de los puertos.

La base Always Free admite cerca de 30 sesiones y cada microservicio abre hasta 5. Si el stack local y el de la nube corren a la vez, algunos servicios no logran conectarse.

Cada contenedor Java usa `-Xmx256m` y un límite de 448 MB (`JAVA_OPTS`, `MEMORIA_SERVICIO`).

## 5. Postman

Importar `postman/boveda-mitica.postman_collection.json` y el entorno `postman/local.postman_environment.json` (o `dockerlab.postman_environment.json`, cambiando la IP). Ejecutar la colección completa en orden con el Collection Runner.

| Carpeta | Qué prueba |
| --- | --- |
| 01 Autenticación y usuarios | Login de las 3 cuentas demo (guarda los tokens), registro de un jugador de prueba, recuperación de clave, perfil, 400, 401 y 403 |
| 02 Catálogo | Ediciones, filtros, destacados, detalle, 404 y permisos de administración |
| 03 Pedidos | Compra completa: despacho sin dirección (400), pedido con retiro, pago simulado, pago repetido (409), estados ENVIADO y ENTREGADO, transición inválida (409) |
| 04 Foro | Categorías, búsqueda, tema del cliente, comentarios, validaciones y autoría |
| 05 Moderación | Reporte, reporte duplicado (409), cola por rol, resolución con suspensión de 1 día, contenido oculto, usuario suspendido (403), levantar la sanción |
| 06 Gateway | `/interno` bloqueado (404) y salud con `X-Correlacion-Id` |

Cada request tiene tests (`pm.test`) del código HTTP y del formato `{exito, mensaje, datos, fecha}`. La colección crea un jugador nuevo en cada ejecución (`jugador_<número>`), así que se puede repetir sin limpiar la base.

Cuentas de demostración:

| Usuario | Clave | Rol |
| --- | --- | --- |
| `admin` | `Admin#2026` | ADMIN |
| `moderador` | `Moderador#2026` | MODERADOR |
| `cliente` | `Cliente#2026` | CLIENTE |

## 6. Análisis con SonarQube

Levanto SonarQube Community en local, cambio la clave inicial de `admin` y genero un token de análisis en "My Account > Security" (tipo "Global Analysis Token"):

```bash
docker run -d --name boveda-sonarqube -p 9000:9000 sonarqube:community
```

Microservicios y gateway (JaCoCo exige 80% en `verify` y Sonar lee `target/site/jacoco/jacoco.xml`):

```bash
cd boveda-ms-usuarios
mvn -B verify sonar:sonar -Dsonar.host.url=http://localhost:9000 -Dsonar.token=TU_TOKEN
```

Arquetipo (la plantilla se mide sobre el proyecto que genera su prueba de integración):

```bash
cd boveda-arquetipo
mvn -B install
cd target/test-classes/projects/basico/project/boveda-ms-prueba
mvn -B sonar:sonar -Dsonar.host.url=http://localhost:9000 -Dsonar.token=TU_TOKEN -Dsonar.projectKey=boveda-arquetipo -Dsonar.projectName=boveda-arquetipo -Dsonar.scm.disabled=true
```

Frontend (`sonar-project.properties` lee `coverage/boveda-frontend/lcov.info`):

```bash
cd boveda-frontend
npm run test:ci
npx @sonar/scan -Dsonar.host.url=http://localhost:9000 -Dsonar.token=TU_TOKEN
```

El token se pasa solo por línea de comandos, no queda en ningún archivo del repositorio. Las exclusiones de cobertura en Sonar son las mismas de JaCoCo: clase `Aplicacion` en todos y, en los microservicios, los paquetes `config`, `dto` y `entity`.

| Proyecto | Cobertura Sonar | Quality Gate |
| --- | --- | --- |
| boveda-arquetipo | 93,8% | Passed |
| boveda-gateway | 95,8% | Passed |
| boveda-ms-usuarios | 99,6% | Passed |
| boveda-ms-catalogo | 99,1% | Passed |
| boveda-ms-pedidos | 97,2% | Passed |
| boveda-ms-foro | 98,1% | Passed |
| boveda-ms-moderacion | 97,5% | Passed |
| boveda-frontend | 97,4% | Passed |

## Variables de `.env`

| Variable | Uso |
| --- | --- |
| `DOCKERHUB_USUARIO`, `TAG` | Origen de las imágenes |
| `WALLET_DIR` | Carpeta del Wallet en el equipo, montada como `/wallet:ro` |
| `DB_ALIAS` | Alias de `tnsnames.ora` (`dbfullstack3_tp`) |
| `DB_CLAVE_USUARIOS`, `DB_CLAVE_CATALOGO`, `DB_CLAVE_PEDIDOS`, `DB_CLAVE_FORO`, `DB_CLAVE_MODERACION` | Clave de cada esquema |
| `JWT_SECRETO` | Secreto HS256 compartido (32 caracteres o más) |
| `JWT_HORAS` | Vigencia del token |
| `CLAVE_INTERNA` | Clave de las llamadas `/interno` entre microservicios |
| `GATEWAY_PUERTO`, `FRONTEND_PUERTO` | Puertos publicados |
| `API_URL` | URL del gateway que usa el navegador |
| `CORS_ORIGENES` | Orígenes permitidos por el gateway |
| `JAVA_OPTS`, `MEMORIA_SERVICIO` | Memoria de cada contenedor Java |

`.env` y el Wallet están en `.gitignore` y no se suben al repositorio.
