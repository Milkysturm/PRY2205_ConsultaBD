/* =====================================================================
   PRY2205 - CONSULTA DE BASES DE DATOS
   Semana 8 - Actividad sumativa: "Aplicando control de acceso a bases de datos"
   Caso: DBMS COLLEGE - Biblioteca (préstamos y multas)
   Alumna: Olga Rivas
   Motor : Oracle Cloud (Autonomous Database 19c) -> usuario administrador ADMIN
           (si se usa Oracle XE local: conectarse como SYSTEM y cambiar el
            tablespace DATA por USERS)

   ORDEN DE EJECUCIÓN (una conexión en SQL Developer por cada usuario):
     1) ADMIN          -> limpieza, usuarios, roles y privilegios de sistema
     2) PRY2205_USER1  -> creación/poblamiento de tablas, sinónimos y
                          privilegios de objeto para el rol PRY2205_ROL_P
     3) PRY2205_USER2  -> CASO 2: secuencia e informe DETALLE_PRESTAMO_MENSUAL
     4) PRY2205_USER1  -> CASO 3.1: vista VW_RESUMEN_PRESTAMO_MENSUAL
                          CASO 3.2: planes de ejecución e índices
   ===================================================================== */


/* #####################################################################
   ##                     1) USUARIO: ADMIN                           ##
   ##################################################################### */

-- ---------------------------------------------------------------------
-- 1.1 Limpieza previa (permite re-ejecutar el script sin errores).
--     Los sinónimos públicos NO se borran con DROP USER ... CASCADE,
--     por eso se eliminan explícitamente.
-- ---------------------------------------------------------------------
BEGIN
    FOR s IN (SELECT synonym_name
                FROM dba_synonyms
               WHERE owner = 'PUBLIC'
                 AND table_owner = 'PRY2205_USER1') LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM ' || s.synonym_name;
    END LOOP;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP USER PRY2205_USER2 CASCADE';
EXCEPTION WHEN OTHERS THEN NULL;   -- el usuario aún no existe
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP USER PRY2205_USER1 CASCADE';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP ROLE PRY2205_ROL_D';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP ROLE PRY2205_ROL_P';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- ---------------------------------------------------------------------
-- 1.2 CASO 1 - Creación de usuarios
--     Cada usuario tiene: nombre, contraseña, tablespace por defecto,
--     tablespace temporal y cuota de almacenamiento.
-- ---------------------------------------------------------------------

-- Dueño de las tablas del modelo (owner). Necesita espacio para tablas e índices.
CREATE USER PRY2205_USER1
    IDENTIFIED BY "DbmsCollege_U1_2026"
    DEFAULT TABLESPACE DATA
    TEMPORARY TABLESPACE TEMP
    QUOTA 10M ON DATA;

-- Usuario desarrollador del CASO 2. No es dueño de tablas: solo crea una
-- secuencia, por lo que se le asigna una cuota pequeña.
CREATE USER PRY2205_USER2
    IDENTIFIED BY "DbmsCollege_U2_2026"
    DEFAULT TABLESPACE DATA
    TEMPORARY TABLESPACE TEMP
    QUOTA 5M ON DATA;

-- ---------------------------------------------------------------------
-- 1.3 CASO 1 - Privilegios INDIVIDUALES
--     Estrategia: se asignan de forma individual los privilegios que
--     solo necesita un usuario en particular (no se reutilizan en grupo).
-- ---------------------------------------------------------------------

-- Ambos usuarios necesitan conectarse a la base de datos.
GRANT CREATE SESSION TO PRY2205_USER1;
GRANT CREATE SESSION TO PRY2205_USER2;

-- Tabla 2: PRY2205_USER2 debe poder crear secuencias, procedimientos y roles.
GRANT CREATE SEQUENCE  TO PRY2205_USER2;
GRANT CREATE PROCEDURE TO PRY2205_USER2;
GRANT CREATE ROLE      TO PRY2205_USER2;

-- ---------------------------------------------------------------------
-- 1.4 CASO 1 - ROLES
--     Estrategia: se agrupan en un ROL los conjuntos de privilegios
--     relacionados, para administrarlos en bloque.
-- ---------------------------------------------------------------------

-- PRY2205_ROL_D: privilegios de SISTEMA para el dueño/desarrollador (USER1).
--   * Crear tablas (y, como dueño, crear índices sobre sus propias tablas)
--   * Crear vistas
--   * Crear sinónimos privados y públicos
CREATE ROLE PRY2205_ROL_D;
GRANT CREATE TABLE,
      CREATE VIEW,
      CREATE SYNONYM,
      CREATE PUBLIC SYNONYM
   TO PRY2205_ROL_D;

GRANT PRY2205_ROL_D TO PRY2205_USER1;

-- PRY2205_ROL_P: privilegios de OBJETO para consultar las tablas de USER1.
--   El rol se crea aquí vacío; los permisos sobre cada tabla los otorga
--   su dueño (PRY2205_USER1) en la sección 2.3, siguiendo el principio
--   de menor privilegio (solo las tablas estrictamente necesarias).
CREATE ROLE PRY2205_ROL_P;
GRANT PRY2205_ROL_P TO PRY2205_USER2;

-- Verificación de usuarios, roles y privilegios otorgados
SELECT username, default_tablespace, temporary_tablespace, account_status
  FROM dba_users
 WHERE username LIKE 'PRY2205_USER%';

SELECT grantee, privilege
  FROM dba_sys_privs
 WHERE grantee IN ('PRY2205_USER1','PRY2205_USER2','PRY2205_ROL_D')
 ORDER BY grantee, privilege;

SELECT grantee, granted_role
  FROM dba_role_privs
 WHERE grantee IN ('PRY2205_USER1','PRY2205_USER2');


/* #####################################################################
   ##                 2) USUARIO: PRY2205_USER1                       ##
   ##################################################################### */

-- ---------------------------------------------------------------------
-- 2.1 Creación y poblamiento de las tablas del modelo
--     Ejecutar AQUÍ, conectada como PRY2205_USER1, el script entregado
--     en el AVA: PRY2205_Exp3_S8_CreaEsquemaPoblado (forma B).sql
--     El script carga las fechas como texto 'DD/MM'||año, por eso antes
--     se fija el formato de fecha de la sesión.
-- ---------------------------------------------------------------------
ALTER SESSION SET NLS_DATE_FORMAT = 'DD/MM/YYYY';

-- @"PRY2205_Exp3_S8_CreaEsquemaPoblado (forma B) 1.sql"


-- ---------------------------------------------------------------------
-- 2.2 CASO 1 - Sinónimos
--
--   SINÓNIMOS PÚBLICOS: para los objetos que USER1 comparte con otros
--   usuarios (USER2 los usa en el CASO 2). Así USER2 no necesita conocer
--   el nombre real ni el esquema dueño de las tablas.
--   Solo se crean para las tablas estrictamente necesarias en el informe.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PUBLIC SYNONYM SYN_PRESTAMO          FOR PRY2205_USER1.PRESTAMO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_LIBRO             FOR PRY2205_USER1.LIBRO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_ALUMNO            FOR PRY2205_USER1.ALUMNO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_CARRERA           FOR PRY2205_USER1.CARRERA;
CREATE OR REPLACE PUBLIC SYNONYM SYN_VALOR_MULTA       FOR PRY2205_USER1.VALOR_MULTA_PRESTAMO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_REBAJA_MULTA      FOR PRY2205_USER1.REBAJA_MULTA;
CREATE OR REPLACE PUBLIC SYNONYM SYN_DETALLE_PRESTAMO  FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;

-- ---------------------------------------------------------------------
--   SINÓNIMOS PRIVADOS: para los objetos que solo usa el propio USER1
--   al construir la vista del CASO 3.1. Quedan en su esquema y nadie
--   más los ve.
-- ---------------------------------------------------------------------
CREATE OR REPLACE SYNONYM PRV_DETALLE_PRESTAMO FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;
CREATE OR REPLACE SYNONYM PRV_ALUMNO           FOR PRY2205_USER1.ALUMNO;
CREATE OR REPLACE SYNONYM PRV_CARRERA          FOR PRY2205_USER1.CARRERA;

-- ---------------------------------------------------------------------
-- 2.3 CASO 1 - Privilegios de OBJETO al rol PRY2205_ROL_P
--     El dueño de las tablas otorga al rol solo lo necesario para que
--     USER2 construya y almacene el informe del CASO 2.
--     (EJEMPLAR, EMPLEADO, EDITORIAL, AUTOR, ESCUELA, etc. NO se otorgan
--      porque el informe no las necesita.)
-- ---------------------------------------------------------------------
GRANT SELECT ON PRESTAMO             TO PRY2205_ROL_P;
GRANT SELECT ON LIBRO                TO PRY2205_ROL_P;
GRANT SELECT ON ALUMNO               TO PRY2205_ROL_P;
GRANT SELECT ON CARRERA              TO PRY2205_ROL_P;
GRANT SELECT ON VALOR_MULTA_PRESTAMO TO PRY2205_ROL_P;
GRANT SELECT ON REBAJA_MULTA         TO PRY2205_ROL_P;
-- Tabla destino del informe: consultar, insertar y borrar el periodo
-- antes de reprocesarlo (proceso mensual re-ejecutable).
GRANT SELECT, INSERT, DELETE ON DETALLE_PRESTAMO_MENSUAL TO PRY2205_ROL_P;

-- Verificación de sinónimos y privilegios de objeto
SELECT owner, synonym_name, table_owner, table_name
  FROM all_synonyms
 WHERE table_owner = 'PRY2205_USER1'
 ORDER BY owner, synonym_name;

SELECT grantee, table_name, privilege
  FROM user_tab_privs_made
 ORDER BY table_name, privilege;


/* #####################################################################
   ##                 3) USUARIO: PRY2205_USER2                       ##
   ##                    CASO 2: Creación de informe                  ##
   ##################################################################### */

-- ---------------------------------------------------------------------
-- 3.1 Secuencia para el número correlativo del informe
-- ---------------------------------------------------------------------
BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE SEQ_DET_PRESTAMO_MENSUAL';
EXCEPTION WHEN OTHERS THEN NULL;   -- la secuencia aún no existe
END;
/

CREATE SEQUENCE SEQ_DET_PRESTAMO_MENSUAL
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

-- ---------------------------------------------------------------------
-- 3.2 Se elimina el periodo actual (si ya fue procesado) para no
--     duplicar el informe al re-ejecutar el proceso.
-- ---------------------------------------------------------------------
DELETE FROM SYN_DETALLE_PRESTAMO
 WHERE fecha_proceso = TO_CHAR(SYSDATE, 'MM/YYYY');

-- ---------------------------------------------------------------------
-- 3.3 Informe Detalle Mensual de Préstamos
--   * Fecha de proceso   : mes y año de ejecución (MM/YYYY), paramétrica.
--   * Periodo analizado  : préstamos INICIADOS el mismo mes del año
--                          anterior a la ejecución (ADD_MONTHS -12).
--   * Días de atraso     : fecha_entrega - fecha_termino (0 si entregó a
--                          tiempo o si aún no devuelve el libro).
--   * Valor multa        : según tramo de VALOR_MULTA_PRESTAMO (0 si los
--                          días no caen en ningún tramo), con rebaja por
--                          carrera en convenio (REBAJA_MULTA), redondeado.
--   * Acceso a los datos : SOLO mediante los sinónimos públicos del CASO 1.
-- ---------------------------------------------------------------------
INSERT INTO SYN_DETALLE_PRESTAMO
       (correlativo, fecha_proceso, prestamoid, libro, ejemplarid,
        alumno, carrera, dias_atraso_devolucion, valor_multa)
SELECT SEQ_DET_PRESTAMO_MENSUAL.NEXTVAL,
       inf.fecha_proceso,
       inf.prestamoid,
       inf.libro,
       inf.ejemplarid,
       inf.alumno,
       inf.carrera,
       inf.dias_atraso_devolucion,
       inf.valor_multa
  FROM (SELECT TO_CHAR(SYSDATE, 'MM/YYYY')                       AS fecha_proceso,
               pr.prestamoid                                     AS prestamoid,
               l.nombre_libro                                    AS libro,
               pr.ejemplarid                                     AS ejemplarid,
               INITCAP(a.nombre) || ' ' ||
               INITCAP(a.apaterno) || ' ' ||
               INITCAP(a.amaterno)                               AS alumno,
               c.descripcion                                     AS carrera,
               pr.dias_atraso                                    AS dias_atraso_devolucion,
               ROUND(NVL(vm.valor_multa, 0)
                     * (1 - NVL((SELECT rm.porc_rebaja_multa
                                   FROM SYN_REBAJA_MULTA rm
                                  WHERE rm.carreraid = a.carreraid), 0) / 100)
                    )                                            AS valor_multa
          FROM (-- Subconsulta: préstamos del periodo con sus días de atraso
                SELECT p.prestamoid,
                       p.fecha_inicio,
                       p.libroid,
                       p.ejemplarid,
                       p.alumnoid,
                       CASE
                           WHEN p.fecha_entrega IS NOT NULL
                            AND TRUNC(p.fecha_entrega) > TRUNC(p.fecha_termino)
                           THEN ROUND(TRUNC(p.fecha_entrega) - TRUNC(p.fecha_termino))
                           ELSE 0
                       END AS dias_atraso
                  FROM SYN_PRESTAMO p
                 WHERE TRUNC(p.fecha_inicio, 'MM') = TRUNC(ADD_MONTHS(SYSDATE, -12), 'MM')
               ) pr
          JOIN SYN_LIBRO   l ON l.libroid    = pr.libroid
          JOIN SYN_ALUMNO  a ON a.alumnoid   = pr.alumnoid
          JOIN SYN_CARRERA c ON c.carreraid  = a.carreraid
          LEFT JOIN SYN_VALOR_MULTA vm
                 ON pr.dias_atraso BETWEEN vm.cant_dias_ini AND vm.cant_dias_ter
         ORDER BY pr.fecha_inicio, pr.prestamoid
       ) inf;

COMMIT;

-- Resultado del informe, ordenado por el número correlativo
SELECT correlativo             AS "CORRELATIVO",
       fecha_proceso           AS "FECHA_PROCESO",
       prestamoid              AS "PRESTAMOID",
       libro                   AS "LIBRO",
       ejemplarid              AS "EJEMPLARID",
       alumno                  AS "ALUMNO",
       carrera                 AS "CARRERA",
       dias_atraso_devolucion  AS "DIAS_ATRASO_DEVOLUCION",
       valor_multa             AS "VALOR_MULTA"
  FROM SYN_DETALLE_PRESTAMO
 WHERE fecha_proceso = TO_CHAR(SYSDATE, 'MM/YYYY')
 ORDER BY correlativo;


/* #####################################################################
   ##                 4) USUARIO: PRY2205_USER1                       ##
   ##        CASO 3: Optimización de sentencias SQL                   ##
   ##################################################################### */

-- ---------------------------------------------------------------------
-- 4.1 CASO 3.1 - Vista de solo lectura VW_RESUMEN_PRESTAMO_MENSUAL
--   * Resume por carrera la información de DETALLE_PRESTAMO_MENSUAL del
--     periodo actual (fecha de proceso = mes/año de ejecución).
--   * TOTAL_ALUMNOS_CARRERA        : alumnos matriculados en la carrera
--                                    (subconsulta sobre ALUMNO).
--   * TOTAL_ALUMNOS_SOLICITA_LIBRO : alumnos distintos que pidieron libros.
--   * TOTAL_DEVOL_EN_PLAZO         : préstamos con 0 días de atraso.
--   * TOTAL_DEVOL_FUERA_PLAZO      : préstamos con días de atraso > 0.
--   * VALOR_TOTAL_MULTA            : suma de las multas de la carrera.
--   * Correlativo asignado después de ordenar por carrera (ROWNUM sobre
--     una subconsulta ordenada). Acceso mediante sinónimos privados.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW VW_RESUMEN_PRESTAMO_MENSUAL AS
SELECT ROWNUM                          AS correlativo,
       r.fecha_proceso,
       r.carrera,
       r.total_alumnos_carrera,
       r.total_alumnos_solicita_libro,
       r.total_devol_en_plazo,
       r.total_devol_fuera_plazo,
       r.valor_total_multa
  FROM (SELECT d.fecha_proceso                                   AS fecha_proceso,
               d.carrera                                         AS carrera,
               (SELECT COUNT(al.alumnoid)
                  FROM PRV_ALUMNO al
                 WHERE al.carreraid = c.carreraid)       AS total_alumnos_carrera,
               COUNT(DISTINCT d.alumno)                          AS total_alumnos_solicita_libro,
               SUM(CASE WHEN NVL(d.dias_atraso_devolucion, 0) = 0
                        THEN 1 ELSE 0 END)                       AS total_devol_en_plazo,
               SUM(CASE WHEN NVL(d.dias_atraso_devolucion, 0) > 0
                        THEN 1 ELSE 0 END)                       AS total_devol_fuera_plazo,
               ROUND(SUM(NVL(d.valor_multa, 0)))                 AS valor_total_multa
          FROM PRV_DETALLE_PRESTAMO d
          JOIN PRV_CARRERA c
            ON c.descripcion = d.carrera
         WHERE d.fecha_proceso = TO_CHAR(SYSDATE, 'MM/YYYY')
         GROUP BY d.fecha_proceso, d.carrera, c.carreraid
         ORDER BY d.carrera ASC
       ) r
WITH READ ONLY;

-- Resultado de la vista (ordenado por carrera ascendente)
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;

-- ---------------------------------------------------------------------
-- 4.2 CASO 3.2 - Plan de ejecución ANTES de crear índices
--     (en SQL Developer también se puede ver con F10 / "Explicar plan").
--     Se observan accesos TABLE ACCESS FULL / STORAGE FULL sobre
--     DETALLE_PRESTAMO_MENSUAL, ALUMNO y CARRERA.
-- ---------------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'ANTES_INDICES' FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'ANTES_INDICES', 'TYPICAL'));

-- ---------------------------------------------------------------------
-- 4.3 CASO 3.2 - Creación de índices (USER1 es el dueño de las tablas)
-- ---------------------------------------------------------------------

-- a) Detalle mensual: la vista filtra por FECHA_PROCESO y agrupa por
--    CARRERA, leyendo además ALUMNO, DIAS_ATRASO y VALOR_MULTA.
--    Índice compuesto "cubriente": la vista se resuelve leyendo solo el
--    índice (INDEX RANGE SCAN) sin recorrer la tabla completa.
CREATE INDEX IDX_DETPREST_FECHA_CARRERA
    ON DETALLE_PRESTAMO_MENSUAL (fecha_proceso, carrera, alumno,
                                 dias_atraso_devolucion, valor_multa);

-- b) Alumno: la subconsulta cuenta alumnos por carrera
--    (columna FK sin índice -> TABLE ACCESS FULL).
CREATE INDEX IDX_ALUMNO_CARRERA
    ON ALUMNO (carreraid);

-- c) Carrera: el JOIN con el detalle se hace por DESCRIPCION.
--    Se incluye CARRERAID para no tener que ir a la tabla.
CREATE INDEX IDX_CARRERA_DESCRIPCION
    ON CARRERA (descripcion, carreraid);

-- Estadísticas actualizadas para que el optimizador considere los índices
BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'DETALLE_PRESTAMO_MENSUAL', cascade => TRUE);
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'ALUMNO',                   cascade => TRUE);
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'CARRERA',                  cascade => TRUE);
END;
/

-- ---------------------------------------------------------------------
-- 4.4 CASO 3.2 - Plan de ejecución DESPUÉS de crear índices
--     Ahora aparecen INDEX RANGE SCAN / INDEX FAST FULL SCAN sobre los
--     índices creados en lugar de los accesos FULL a las tablas.
-- ---------------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'DESPUES_INDICES' FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'DESPUES_INDICES', 'TYPICAL'));

-- Verificación de índices creados
SELECT index_name, table_name, column_name, column_position
  FROM user_ind_columns
 WHERE index_name LIKE 'IDX_%'
 ORDER BY index_name, column_position;

/* ============================ FIN DEL SCRIPT ============================ */
