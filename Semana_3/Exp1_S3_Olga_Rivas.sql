/* ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   PRY2205 - CONSULTA DE BASES DE DATOS
   Semana 3 - Actividad sumativa: "Aplicando funciones de agrupación"
   Caso: Empresa ASOCIADOS (modelo forma B)
   Usuario / conexión: PRY2205_S3 / PRY2205_ACTIVIDAD_S3
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   Notas generales:
   - Los montos se redondean a enteros con ROUND.
   - Los montos se formatean con TO_CHAR y el formato '$9G999G999'.
   - No se usan fechas fijas: la antigüedad se calcula con SYSDATE.
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ */

/* ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   CASO 1: ANÁLISIS DE PROPIEDADES
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   Informe resumido por tipo de propiedad con:
     - cantidad de propiedades, arriendo máximo, promedio y mínimo
     - clasificación según el arriendo máximo del tipo:
         hasta $1.000.000 -> ESTÁNDAR | sobre $1.000.000 -> PREMIUM
     - total de gastos comunes del tipo (los nulos se cuentan como 0)
   Solo se muestran los tipos cuyo total de gasto común supera el monto
   ingresado por el operador (&VALOR_TOTAL_GASTO_COMUN). Ejemplo: 100000.
   Orden: total gasto común descendente.
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ */
SELECT
    UPPER(p.id_tipo_propiedad)                              AS tipo,
    COUNT(p.nro_propiedad)                                  AS total_propiedades,
    LPAD(TO_CHAR(MAX(p.valor_arriendo), '$9G999G999'), 12)  AS max_arriendo,
    LPAD(TO_CHAR(ROUND(AVG(p.valor_arriendo)), '$9G999G999'), 12)  AS promedio_arriendo,
    LPAD(TO_CHAR(MIN(p.valor_arriendo), '$9G999G999'), 12)  AS min_arriendo,
    -- Clasificación obligatoria según el valor máximo de arriendo del tipo
    CASE
        WHEN MAX(p.valor_arriendo) <= 1000000 THEN 'ESTÁNDAR'
        ELSE 'PREMIUM'
    END                                                     AS clasificacion,
    -- NVL: las propiedades sin gasto común registrado suman 0
    LPAD(TO_CHAR(SUM(NVL(p.valor_gasto_comun, 0)), '$9G999G999'), 12)  AS total_gastos_comunes
FROM propiedad p
GROUP BY p.id_tipo_propiedad
-- Restricción de grupos: se evalúa DESPUÉS de agrupar, por eso va en HAVING
HAVING SUM(NVL(p.valor_gasto_comun, 0)) > &VALOR_TOTAL_GASTO_COMUN
-- Se ordena por el valor numérico (no por el texto formateado)
ORDER BY SUM(NVL(p.valor_gasto_comun, 0)) DESC;


/* ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   CASO 2: ANÁLISIS DE ANTIGÜEDAD DE EMPLEADOS
   ----------------------------------------------------------------------------
   Empleados de la categoría "Ejecutivo de Arriendo" (id_categoria_emp = 3),
   con más de 5 años de antigüedad y que NO pertenecen a la sucursal
   ingresada por el operador (&CODIGO_SUCURSAL). Ejemplo: 30 (Providencia).
     - Clasificación de sueldo: > $2.000.000 -> ALTO | <= $2.000.000 -> MEDIO
     - Bono de antigüedad sobre el sueldo:
         5 a 10 años -> 5%  | 11 a 20 años -> 10% | más de 20 años -> 15%
   Años de antigüedad = años completos entre la fecha de ingreso y SYSDATE.
   Orden: sueldo descendente.
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ */
SELECT
    UPPER(e.nombre_emp || ' ' || e.appaterno_emp)           AS "Nombre Empleado",
    LPAD(TO_CHAR(e.sueldo_emp, '$9G999G999'), 15)  AS "Sueldo con Formato",
    CASE
        WHEN e.sueldo_emp > 2000000 THEN 'ALTO'
        ELSE 'MEDIO'
    END                                                     AS "Clasificación Sueldo",
    TO_CHAR(TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12))
                                                            AS "Años Antigüedad",
    -- Texto del bono: porcentaje (alineado a 2 dígitos) + monto redondeado
    'Corresponde bono '
    || LPAD(CASE
                WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) BETWEEN 5 AND 10 THEN 5
                WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) BETWEEN 11 AND 20 THEN 10
                WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) > 20 THEN 15
                ELSE 0
            END, 2)
    || '%:'
    || LPAD(TO_CHAR(ROUND(e.sueldo_emp *
               CASE
                   WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) BETWEEN 5 AND 10 THEN 0.05
                   WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) BETWEEN 11 AND 20 THEN 0.10
                   WHEN TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) > 20 THEN 0.15
                   ELSE 0
               END),
            'FM$9G999G999'), 13)
                                                            AS "BONO"
FROM empleado e
-- NVL: un empleado sin categoría registrada nunca se considera ejecutivo
WHERE NVL(e.id_categoria_emp, 0) = 3
  AND e.id_sucursal <> &CODIGO_SUCURSAL
  AND TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecing_emp) / 12) > 5
ORDER BY e.sueldo_emp DESC;


/* ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   CASO 3: LISTA DE CLIENTES
   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   Cantidad de clientes y renta promedio por clasificación de renta:
     PREMIUM >= $1.000.000 | ALTA $600.000 - $999.999
     MEDIA $300.000 - $599.999 | BAJA < $300.000
   Estado del teléfono del segmento (se evalúa el celular, porque el
   teléfono fijo es obligatorio en la tabla CLIENTE):
     - "Clientes Sin Teléfono": ningún cliente del grupo tiene celular
     - "Clientes con Teléfono": al menos 1 cliente del grupo tiene celular
   Solo se muestran los grupos con renta promedio sobre $200.000.
   ============================================================================ */
SELECT
    CASE
        WHEN c.renta_cli >= 1000000 THEN 'PREMIUM'
        WHEN c.renta_cli >= 600000  THEN 'ALTA'
        WHEN c.renta_cli >= 300000  THEN 'MEDIA'
        ELSE 'BAJA'
    END                                                     AS clasificacion_renta,
    COUNT(c.numrut_cli)                                     AS cantidad_clientes,
    LPAD(TO_CHAR(ROUND(AVG(c.renta_cli)), '$9G999G999'), 12)  AS renta_promedio,
    -- NVL2 devuelve 1 si el cliente tiene celular y 0 si es nulo;
    -- la suma indica cuántos clientes del grupo tienen celular.
    CASE
        WHEN SUM(NVL2(c.celular_cli, 1, 0)) = 0 THEN 'Clientes Sin Teléfono'
        ELSE 'Clientes con Teléfono'
    END                                                     AS estado_telefono
FROM cliente c
-- En GROUP BY se repite la expresión completa (Oracle no permite el alias)
GROUP BY
    CASE
        WHEN c.renta_cli >= 1000000 THEN 'PREMIUM'
        WHEN c.renta_cli >= 600000  THEN 'ALTA'
        WHEN c.renta_cli >= 300000  THEN 'MEDIA'
        ELSE 'BAJA'
    END
HAVING AVG(c.renta_cli) > 200000
-- Orden de mayor a menor segmento de renta
ORDER BY MIN(c.renta_cli) DESC;
