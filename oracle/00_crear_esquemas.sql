-- Crea un usuario (esquema) por microservicio en Oracle Autonomous Database.
-- Ejecutar conectado como ADMIN, por ejemplo:
--   sql admin@dbfullstack3_tp @oracle/00_crear_esquemas.sql
-- Las claves se piden al ejecutar (o se pasan con DEFINE antes del script).
-- Autonomous exige 12 a 30 caracteres, mayúscula, minúscula y número, sin comillas dobles.

SET VERIFY OFF
SET DEFINE ON

ACCEPT clave_usuarios   CHAR PROMPT 'Clave de BOVEDA_USUARIOS: '   HIDE
ACCEPT clave_catalogo   CHAR PROMPT 'Clave de BOVEDA_CATALOGO: '   HIDE
ACCEPT clave_pedidos    CHAR PROMPT 'Clave de BOVEDA_PEDIDOS: '    HIDE
ACCEPT clave_foro       CHAR PROMPT 'Clave de BOVEDA_FORO: '       HIDE
ACCEPT clave_moderacion CHAR PROMPT 'Clave de BOVEDA_MODERACION: ' HIDE

CREATE USER BOVEDA_USUARIOS   IDENTIFIED BY "&clave_usuarios"   QUOTA 100M ON DATA;
CREATE USER BOVEDA_CATALOGO   IDENTIFIED BY "&clave_catalogo"   QUOTA 100M ON DATA;
CREATE USER BOVEDA_PEDIDOS    IDENTIFIED BY "&clave_pedidos"    QUOTA 100M ON DATA;
CREATE USER BOVEDA_FORO       IDENTIFIED BY "&clave_foro"       QUOTA 100M ON DATA;
CREATE USER BOVEDA_MODERACION IDENTIFIED BY "&clave_moderacion" QUOTA 100M ON DATA;

-- Privilegios mínimos: conectarse y crear sus propias tablas, secuencias (IDENTITY) y vistas.
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO BOVEDA_USUARIOS;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO BOVEDA_CATALOGO;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO BOVEDA_PEDIDOS;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO BOVEDA_FORO;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW TO BOVEDA_MODERACION;

UNDEFINE clave_usuarios clave_catalogo clave_pedidos clave_foro clave_moderacion

SELECT username, account_status FROM dba_users WHERE username LIKE 'BOVEDA\_%' ESCAPE '\' ORDER BY username;
