--Creación perfil owner
CREATE USER PRY2205_USER1 IDENTIFIED BY "User1_Pry2205*1"
    DEFAULT TABLESPACE DATA
    TEMPORARY TABLESPACE TEMP
    QUOTA UNLIMITED ON DATA;
    
--Rol para PRY2205_USER1
CREATE ROLE PRY2205_ROL_D;

--Creación perfil consulta
CREATE USER PRY2205_USER2 IDENTIFIED BY "User2_Pry2205*2"
    DEFAULT TABLESPACE DATA
    TEMPORARY TABLESPACE TEMP
    QUOTA UNLIMITED ON DATA;
    
--Rol para PRY2205_USER2
CREATE ROLE PRY2205_ROL_P;

--Permitir a PRY2205_ROL_D crear tablas, vistas y sinónimos. 
GRANT CREATE SESSION    TO PRY2205_ROL_D;
GRANT CREATE TABLE      TO PRY2205_ROL_D;
GRANT CREATE VIEW       TO PRY2205_ROL_D;
GRANT CREATE SYNONYM    TO PRY2205_ROL_D;
GRANT CREATE PUBLIC SYNONYM    TO PRY2205_ROL_D;

--Permitir a PRY2205_ROL_P crear vistas, perfiles y usuarios
GRANT CREATE SESSION    TO PRY2205_ROL_P;
GRANT CREATE VIEW       TO PRY2205_ROL_P;
GRANT CREATE PROFILE    TO PRY2205_ROL_P;
GRANT CREATE USER       TO PRY2205_ROL_P;

--Asignar rol por defecto a PRY2205_USER1
GRANT PRY2205_ROL_D TO PRY2205_USER1;
ALTER USER PRY2205_USER1 DEFAULT ROLE PRY2205_ROL_D;

--Asignar rol por defecto a PRY2205_USER2
GRANT PRY2205_ROL_P TO PRY2205_USER2;
ALTER USER PRY2205_USER2 DEFAULT ROLE PRY2205_ROL_P;

--Usuario PRY2205_USER1

--Sinónimos Privados para el uso propio del owner
CREATE OR REPLACE SYNONYM s_bono_consulta        FOR PRY2205_USER1.BONO_CONSULTA;
CREATE OR REPLACE SYNONYM s_paciente             FOR PRY2205_USER1.PACIENTE;
CREATE OR REPLACE SYNONYM s_medico               FOR PRY2205_USER1.MEDICO;
CREATE OR REPLACE SYNONYM s_cargo                FOR PRY2205_USER1.CARGO;
CREATE OR REPLACE SYNONYM s_salud                FOR PRY2205_USER1.SALUD;
CREATE OR REPLACE SYNONYM s_sistema_salud        FOR PRY2205_USER1.SISTEMA_SALUD;
CREATE OR REPLACE SYNONYM s_especialidad_medica  FOR PRY2205_USER1.ESPECIALIDAD_MEDICA;
CREATE OR REPLACE SYNONYM s_det_especialidad_med FOR PRY2205_USER1.DET_ESPECIALIDAD_MED;
CREATE OR REPLACE SYNONYM s_unidad_consulta      FOR PRY2205_USER1.UNIDAD_CONSULTA;
CREATE OR REPLACE SYNONYM s_pagos                FOR PRY2205_USER1.PAGOS;
CREATE OR REPLACE SYNONYM s_pct_descto_adulto    FOR PRY2205_USER1.PCT_DESCTO_ADULTO_MAYOR;
CREATE OR REPLACE SYNONYM s_cant_bonos_pac       FOR PRY2205_USER1.CANT_BONOS_PACIENTES_ANNIO;

--Sinónimos públicos para que PRY2205_USER2 acceda sin conocer los nombres reales
CREATE OR REPLACE PUBLIC SYNONYM syn_bono_consulta        FOR PRY2205_USER1.BONO_CONSULTA;
CREATE OR REPLACE PUBLIC SYNONYM syn_paciente             FOR PRY2205_USER1.PACIENTE;
CREATE OR REPLACE PUBLIC SYNONYM syn_medico               FOR PRY2205_USER1.MEDICO;
CREATE OR REPLACE PUBLIC SYNONYM syn_cargo                FOR PRY2205_USER1.CARGO;
CREATE OR REPLACE PUBLIC SYNONYM syn_salud                FOR PRY2205_USER1.SALUD;
CREATE OR REPLACE PUBLIC SYNONYM syn_sistema_salud        FOR PRY2205_USER1.SISTEMA_SALUD;
CREATE OR REPLACE PUBLIC SYNONYM syn_especialidad_medica  FOR PRY2205_USER1.ESPECIALIDAD_MEDICA;
CREATE OR REPLACE PUBLIC SYNONYM syn_det_especialidad_med FOR PRY2205_USER1.DET_ESPECIALIDAD_MED;
CREATE OR REPLACE PUBLIC SYNONYM syn_unidad_consulta      FOR PRY2205_USER1.UNIDAD_CONSULTA;
CREATE OR REPLACE PUBLIC SYNONYM syn_pagos                FOR PRY2205_USER1.PAGOS;
CREATE OR REPLACE PUBLIC SYNONYM syn_pct_descto_adulto    FOR PRY2205_USER1.PCT_DESCTO_ADULTO_MAYOR;
CREATE OR REPLACE PUBLIC SYNONYM syn_cant_bonos_pac       FOR PRY2205_USER1.CANT_BONOS_PACIENTES_ANNIO;

--Como ADMIN se entregan permisos SELECT sobre los objetos necesarios a PRY2205_USER2
GRANT SELECT ON PRY2205_USER1.BONO_CONSULTA        TO PRY2205_USER2;
GRANT SELECT ON PRY2205_USER1.PACIENTE             TO PRY2205_USER2;
GRANT SELECT ON PRY2205_USER1.SALUD                TO PRY2205_USER2;
GRANT SELECT ON PRY2205_USER1.SISTEMA_SALUD        TO PRY2205_USER2;

--Como PRY2205_USER2 se crea la vista VW_RECALCULO_COSTOS (Lectura)
CREATE OR REPLACE VIEW VW_RECALCULO_COSTOS AS
SELECT
    TO_CHAR(b.fecha_bono, 'DD/MM/YYYY')                 AS "FECHA BONO",
    b.pac_run || '-' || p.dv_run                        AS "RUT PACIENTE",
    INITCAP(p.pnombre)  || ' ' ||
    NVL(INITCAP(p.snombre) || ' ', '') ||
    INITCAP(p.apaterno) || ' ' ||
    NVL(INITCAP(p.amaterno), '')                        AS "NOMBRE PACIENTE",
    ss.descripcion                                      AS "SISTEMA SALUD",
    b.hr_consulta                                       AS "HORA CONSULTA",
    ROUND(b.costo)                                      AS "COSTO ORIGINAL",
    ROUND(
        CASE
            WHEN b.costo BETWEEN 15000 AND 25000 THEN b.costo * 1.15
            WHEN b.costo > 25000                 THEN b.costo * 1.20
            ELSE b.costo
        END
    )                                                   AS "COSTO REAJUSTADO"
FROM
    syn_bono_consulta  b
    JOIN syn_paciente   p  ON b.pac_run    = p.pac_run
    JOIN syn_salud      s  ON p.sal_id     = s.sal_id
    JOIN syn_sistema_salud ss ON s.tipo_sal_id = ss.tipo_sal_id
WHERE
    -- Año anterior al de ejecución (paramétrico, sin fechas fijas)
    EXTRACT(YEAR FROM b.fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1
    -- Solo después de las 17:15 hrs
    AND TO_NUMBER(SUBSTR(b.hr_consulta, 1, 2)) * 60
      + TO_NUMBER(SUBSTR(b.hr_consulta, 4, 2)) > (17 * 60 + 15)
    -- Solo Isapre y Fonasa (mediante subconsulta)
    AND p.sal_id IN (
        SELECT s2.sal_id
        FROM syn_salud s2
        JOIN syn_sistema_salud ss2 ON s2.tipo_sal_id = ss2.tipo_sal_id
        WHERE UPPER(ss2.descripcion) IN ('ISAPRE', 'FONASA')
    )
ORDER BY
    b.fecha_bono ASC,
    b.pac_run    ASC
WITH READ ONLY;

SELECT * FROM VW_RECALCULO_COSTOS;


--Como User1 se crea vista VW_AUM_MEDICO_X_CARGO (Editable)
CREATE OR REPLACE VIEW VW_AUM_MEDICO_X_CARGO AS
SELECT
    m.rut_med || '-' || m.dv_run                        AS "RUT MÉDICO",
    INITCAP(m.pnombre)  || ' ' ||
    NVL(INITCAP(m.snombre) || ' ', '') ||
    INITCAP(m.apaterno) || ' ' ||
    NVL(INITCAP(m.amaterno), '')                        AS "NOMBRE MÉDICO",
    INITCAP(c.nombre)                                   AS "CARGO",
    ROUND(m.sueldo_base)                                AS "SUELDO ACTUAL",
    ROUND(m.sueldo_base * 1.15)                         AS "SUELDO AUMENTADO",
    TO_CHAR(m.fecha_contrato, 'DD/MM/YYYY')             AS "FECHA CONTRATO"
FROM
    s_medico m
    JOIN s_cargo c ON m.car_id = c.car_id
WHERE
    UPPER(TRANSLATE(c.nombre, 
        'ÁÉÍÓÚÜáéíóúü', 
        'AEIOUUaeiouu')) LIKE '%ATEN%ON%'
ORDER BY
    ROUND(m.sueldo_base * 1.15) DESC;
    
SELECT * FROM VW_AUM_MEDICO_X_CARGO;

/* test
SELECT car_id, nombre, UPPER(nombre) AS nombre_upper
FROM s_cargo
ORDER BY car_id;
*/

--Como User1 vemos el plan de ejecución antes del índice
EXPLAIN PLAN FOR
    SELECT m.rut_med, m.dv_run, m.pnombre, m.apaterno,
           c.nombre, m.sueldo_base
    FROM s_medico m
    JOIN s_cargo c ON m.car_id = c.car_id
    WHERE UPPER(TRANSLATE(c.nombre, 'ÁÉÍÓÚÜ', 'AEIOUU')) LIKE '%ATENCION%';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Índice basado en función sobre CARGO.nombre (optimiza el WHERE)
CREATE INDEX idx_cargo_nombre_upper
    ON PRY2205_USER1.CARGO(
        UPPER(TRANSLATE(nombre, 'ÁÉÍÓÚÜ', 'AEIOUU'))
    );

-- Índice B-Tree sobre FK en MEDICO (optimiza el JOIN con CARGO)
CREATE INDEX idx_medico_car_id
    ON PRY2205_USER1.MEDICO(car_id);

-- Índice B-Tree sobre sueldo_base (optimiza el ORDER BY DESC)
CREATE INDEX idx_medico_sueldo_base
    ON PRY2205_USER1.MEDICO(sueldo_base DESC);
    
--Como User1 volvemos a ver el plan de ejecución después del índice
EXPLAIN PLAN FOR
    SELECT m.rut_med, m.dv_run, m.pnombre, m.apaterno,
           c.nombre, m.sueldo_base
    FROM s_medico m
    JOIN s_cargo c ON m.car_id = c.car_id
    WHERE UPPER(TRANSLATE(c.nombre, 'ÁÉÍÓÚÜ', 'AEIOUU')) LIKE '%ATENCION%';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);