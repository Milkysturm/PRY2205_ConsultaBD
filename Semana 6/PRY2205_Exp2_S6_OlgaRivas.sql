/* ────────────────────────────────────────────────
   PRY2205 - Consulta de Bases de Datos
   Experiencia 2 - Semana 6 - Actividad sumativa
   "Insertando, eliminando y manipulando datos"
   Caso de negocio: BANK OF BONK (tarjeta BCARD)

   Autora   : Olga Rivas
   Usuario  : PRY2205_S6  (conexión PRY2205_ACTIVIDAD_S6)

   Criterios generales de la solución:
     - Todas las fechas se obtienen desde SYSDATE (sin fechas fijas).
       * Año anterior    : EXTRACT(YEAR FROM SYSDATE) - 1
       * Últimos 10 años : EXTRACT(YEAR FROM SYSDATE) - 10 .. - 1
     - Los formatos numéricos y de fecha reciben sus parámetros NLS
       dentro de TO_CHAR, para que el resultado sea el mismo sin
       importar la configuración regional de SQL Developer.
     - Los valores calculados se redondean a enteros con ROUND.
     - Los componentes de nombre se limpian con TRIM, porque algunos
       datos del esquema traen espacios sobrantes (ej. 'ALBERTO ').
     ────────────────────────────────────────────────────────────────*/


/* ────────────────────────────────────────────────────────────────────────
   CASO 1: REPORTERÍA DE CLIENTES
   ──────────────────────────────────────────────────────────────────────── */

SELECT
    -- Nombre: primer nombre + apellidos con inicial mayúscula.
    -- NVL2 evita espacios sobrantes si el apellido materno es nulo.
    INITCAP(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)
            || NVL2(TRIM(c.apmaterno), ' ' || TRIM(c.apmaterno), NULL))
                                                        AS "Nombre Cliente",

    -- RUT con separador de miles, guion y DV en mayúscula
    TO_CHAR(c.numrun, '99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')
        || '-' || UPPER(c.dvrun)                        AS "RUT Cliente",

    -- Fecha de inscripción en formato MES-AÑO (ej. SEP-2006)
    TO_CHAR(c.fecha_inscripcion, 'MON-YYYY',
            'NLS_DATE_LANGUAGE=SPANISH')                AS "Fecha Inscripción",

    -- Zona según la región de residencia del cliente
    CASE
        WHEN c.cod_region IN (1, 2, 3, 4, 15)         THEN 'Zona Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16)     THEN 'Zona Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14)      THEN 'Zona Sur'
        ELSE 'Sin Clasificar'
    END                                                 AS "Zona cliente",

    tcl.nombre_tipo_cliente                             AS "Tipo cliente",

    -- Cantidad de transacciones de la tarjeta en el año anterior
    COUNT(ttc.nro_transaccion)                          AS "Transacciones",

    tc.nro_tarjeta                                      AS "Número tarjeta",

    TO_CHAR(tc.cupo_compra, '$99G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''')            AS "Cupo compra",

    TO_CHAR(tc.cupo_disp_compra, '$99G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''')            AS "Cupo disponible",

    -- % disponible = cupo disponible / cupo total * 100.
    -- NULLIF evita la división por cero y NVL deja 0 en ese caso.
    ROUND(NVL(tc.cupo_disp_compra / NULLIF(tc.cupo_compra, 0), 0) * 100)
                                                        AS "Disponibilidad %"
FROM cliente c
    JOIN tarjeta_cliente tc
        ON tc.numrun = c.numrun
    JOIN tipo_cliente tcl
        ON tcl.cod_tipo_cliente = c.cod_tipo_cliente
    JOIN transaccion_tarjeta_cliente ttc
        ON ttc.nro_tarjeta = tc.nro_tarjeta
-- Solo se cuentan las transacciones del año calendario anterior
WHERE EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
  -- Tarjetas que cumplen AMBAS condiciones (operador SET INTERSECT)
  AND tc.nro_tarjeta IN (
        -- Conjunto A: tarjetas con la cantidad mínima de transacciones
        SELECT t1.nro_tarjeta
        FROM transaccion_tarjeta_cliente t1
        WHERE EXTRACT(YEAR FROM t1.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
        GROUP BY t1.nro_tarjeta
        HAVING COUNT(t1.nro_transaccion) >= &cantidad_minima_transacciones
        INTERSECT
        -- Conjunto B: tarjetas con al menos un Avance o Súper Avance.
        -- Se compara en mayúsculas y con LIKE para no depender de la
        -- tilde de "Súper" (evita problemas de codificación).
        SELECT t2.nro_tarjeta
        FROM transaccion_tarjeta_cliente t2
            JOIN tipo_transaccion_tarjeta tpt
                ON tpt.cod_tptran_tarjeta = t2.cod_tptran_tarjeta
        WHERE EXTRACT(YEAR FROM t2.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
          AND UPPER(tpt.nombre_tptran_tarjeta) LIKE '%AVANCE EN EFECTIVO%'
      )
GROUP BY c.numrun, c.dvrun, c.pnombre, c.appaterno, c.apmaterno,
         c.fecha_inscripcion, c.cod_region, tcl.nombre_tipo_cliente,
         tc.nro_tarjeta, tc.cupo_compra, tc.cupo_disp_compra
ORDER BY "Transacciones" DESC,
         "Zona cliente"  ASC,
         "Nombre Cliente" ASC;


/* ──────────────────────────────────────────────────────────────────────
   CASO 2: RESUMEN DE COMPRA
   ──────────────────────────────────────────────────────────────────────*/

-- Limpieza previa del resumen
DELETE FROM resumen_compra_avance_puntos;

-- Carga del resumen
INSERT INTO resumen_compra_avance_puntos
    (run_cliente, nombre_cliente, monto_compras_avances,
     categorizacion_cliente, puntos)
SELECT
    -- RUN con separador de miles, cero a la izquierda, guion y DV en minúscula
    TO_CHAR(c.numrun, 'FM09G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')
        || '-' || LOWER(c.dvrun)                        AS run_cliente,

    -- Nombre completo tipo título; los componentes nulos se omiten (NVL2)
    INITCAP(TRIM(c.pnombre)
            || NVL2(TRIM(c.snombre),   ' ' || TRIM(c.snombre),   NULL)
            || ' ' || TRIM(c.appaterno)
            || NVL2(TRIM(c.apmaterno), ' ' || TRIM(c.apmaterno), NULL))
                                                        AS nombre_cliente,

    -- Monto acumulado del año anterior (0 si no hay transacciones)
    TO_CHAR(NVL(SUM(ttc.monto_total_transaccion), 0), '$999G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''')            AS monto_compras_avances,

    -- Categorización según el monto acumulado
    CASE
        WHEN NVL(SUM(ttc.monto_total_transaccion), 0) <=    99999 THEN 'SIN CATEGORIA'
        WHEN NVL(SUM(ttc.monto_total_transaccion), 0) <=  1000000 THEN 'BRONCE'
        WHEN NVL(SUM(ttc.monto_total_transaccion), 0) <=  4000000 THEN 'PLATA'
        WHEN NVL(SUM(ttc.monto_total_transaccion), 0) <=  8000000 THEN 'SILVER'
        WHEN NVL(SUM(ttc.monto_total_transaccion), 0) <= 15000000 THEN 'GOLD'
        ELSE 'PLATINUM'
    END                                                 AS categorizacion_cliente,

    0                                                   AS puntos
FROM cliente c
    JOIN tarjeta_cliente tc
        ON tc.numrun = c.numrun
    LEFT JOIN transaccion_tarjeta_cliente ttc
        ON  ttc.nro_tarjeta = tc.nro_tarjeta
        AND EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
-- Periodo de inscripción: 10 años calendario anteriores al actual
WHERE EXTRACT(YEAR FROM c.fecha_inscripcion)
      BETWEEN EXTRACT(YEAR FROM SYSDATE) - 10
          AND EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY c.numrun, c.dvrun, c.pnombre, c.snombre, c.appaterno, c.apmaterno;

COMMIT;

-- Verificación del resumen, ordenado por nombre del cliente
SELECT run_cliente,
       nombre_cliente,
       monto_compras_avances,
       categorizacion_cliente,
       puntos
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;


/* ────────────────────────────────────────────────────────────────────────
   CASO 3: CÁLCULO DE PUNTOS
   ──────────────────────────────────────────────────────────────────────── */

UPDATE resumen_compra_avance_puntos r
SET r.puntos = (
        SELECT ROUND(NVL(SUM(ttc.monto_total_transaccion), 0) / 10000 * 250)
        FROM tarjeta_cliente tc
            JOIN transaccion_tarjeta_cliente ttc
                ON ttc.nro_tarjeta = tc.nro_tarjeta
        -- Correlación con la fila del resumen que se está actualizando
        WHERE tc.numrun = TO_NUMBER(REPLACE(SUBSTR(r.run_cliente, 1,
                                    INSTR(r.run_cliente, '-') - 1), '.', ''))
          AND EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
    )
WHERE r.categorizacion_cliente <> 'SIN CATEGORIA'
  -- Clientes con al menos una tarjeta de cupo de compra >= $1.000.000
  AND TO_NUMBER(REPLACE(SUBSTR(r.run_cliente, 1,
                INSTR(r.run_cliente, '-') - 1), '.', '')) IN (
        SELECT tc2.numrun
        FROM tarjeta_cliente tc2
        GROUP BY tc2.numrun
        HAVING MAX(tc2.cupo_compra) >= 1000000
      );

COMMIT;

-- Verificación de los puntos actualizados, ordenado por nombre del cliente
SELECT run_cliente,
       nombre_cliente,
       monto_compras_avances,
       categorizacion_cliente,
       puntos
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;
