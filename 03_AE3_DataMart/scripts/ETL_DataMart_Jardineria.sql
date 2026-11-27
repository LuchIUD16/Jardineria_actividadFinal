
-- =====================================================================
SET NAMES utf8mb4;

-- =====================================================================
-- 1. PREPARACION: VERIFICACION DEL STAGING
-- =====================================================================
USE staging_jardineria;

-- 1.1 Conteo de registros origen vs. staging (la diferencia debe ser 0)
SELECT 'oficina' AS tabla,
       (SELECT COUNT(*) FROM jardineria.oficina) AS origen,
       (SELECT COUNT(*) FROM stg_oficina) AS staging
UNION ALL SELECT 'empleado',
       (SELECT COUNT(*) FROM jardineria.empleado), (SELECT COUNT(*) FROM stg_empleado)
UNION ALL SELECT 'categoria_producto',
       (SELECT COUNT(*) FROM jardineria.Categoria_producto), (SELECT COUNT(*) FROM stg_categoria_producto)
UNION ALL SELECT 'cliente',
       (SELECT COUNT(*) FROM jardineria.cliente), (SELECT COUNT(*) FROM stg_cliente)
UNION ALL SELECT 'producto',
       (SELECT COUNT(*) FROM jardineria.producto), (SELECT COUNT(*) FROM stg_producto)
UNION ALL SELECT 'pedido',
       (SELECT COUNT(*) FROM jardineria.pedido), (SELECT COUNT(*) FROM stg_pedido)
UNION ALL SELECT 'detalle_pedido',
       (SELECT COUNT(*) FROM jardineria.detalle_pedido), (SELECT COUNT(*) FROM stg_detalle_pedido)
UNION ALL SELECT 'pago',
       (SELECT COUNT(*) FROM jardineria.pago), (SELECT COUNT(*) FROM stg_pago);

-- 1.2 Columnas que exige el modelo estrella y que el staging debe tener
--     (existe = 1 si la columna esta en staging; 0 si falta)
SELECT 'stg_producto' AS tabla, 'dimensiones' AS columna_requerida, COUNT(*) AS existe
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_producto' AND COLUMN_NAME = 'dimensiones'
UNION ALL SELECT 'stg_cliente', 'nombre_contacto', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_cliente' AND COLUMN_NAME = 'nombre_contacto'
UNION ALL SELECT 'stg_cliente', 'apellido_contacto', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_cliente' AND COLUMN_NAME = 'apellido_contacto'
UNION ALL SELECT 'stg_empleado', 'email', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_empleado' AND COLUMN_NAME = 'email';

-- =====================================================================
-- 2. EXTRACCION COMPLEMENTARIA: AJUSTE DEL STAGING
--    El staging de la entrega anterior no traia 4 columnas que el modelo
--    estrella si necesita (dimensiones, nombre_contacto,
--    apellido_contacto y email). Se agregan y se cargan desde el origen.
--    Es seguro ejecutarlo mas de una vez.
-- =====================================================================
ALTER TABLE stg_producto ADD COLUMN IF NOT EXISTS dimensiones VARCHAR(25) NULL AFTER id_categoria;
ALTER TABLE stg_cliente  ADD COLUMN IF NOT EXISTS nombre_contacto VARCHAR(30) NULL AFTER nombre_cliente;
ALTER TABLE stg_cliente  ADD COLUMN IF NOT EXISTS apellido_contacto VARCHAR(30) NULL AFTER nombre_contacto;
ALTER TABLE stg_empleado ADD COLUMN IF NOT EXISTS email VARCHAR(100) NULL AFTER apellido2;

UPDATE stg_producto s
  JOIN jardineria.producto p ON p.ID_producto = s.id_producto
   SET s.dimensiones = NULLIF(TRIM(p.dimensiones), '');

UPDATE stg_cliente s
  JOIN jardineria.cliente c ON c.ID_cliente = s.id_cliente
   SET s.nombre_contacto   = NULLIF(TRIM(c.nombre_contacto), ''),
       s.apellido_contacto = NULLIF(TRIM(c.apellido_contacto), '');

UPDATE stg_empleado s
  JOIN jardineria.empleado e ON e.ID_empleado = s.id_empleado
   SET s.email = NULLIF(TRIM(e.email), '');

-- 2.1 Verificacion: las 4 columnas ya existen (existe = 1) ...
SELECT 'stg_producto' AS tabla, 'dimensiones' AS columna_requerida, COUNT(*) AS existe
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_producto' AND COLUMN_NAME = 'dimensiones'
UNION ALL SELECT 'stg_cliente', 'nombre_contacto', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_cliente' AND COLUMN_NAME = 'nombre_contacto'
UNION ALL SELECT 'stg_cliente', 'apellido_contacto', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_cliente' AND COLUMN_NAME = 'apellido_contacto'
UNION ALL SELECT 'stg_empleado', 'email', COUNT(*)
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = 'staging_jardineria' AND TABLE_NAME = 'stg_empleado' AND COLUMN_NAME = 'email';

-- 2.2 ... y quedaron cargadas (nulos esperados: dimensiones = 62, los demas = 0)
SELECT (SELECT COUNT(*) FROM stg_producto WHERE dimensiones IS NULL)      AS productos_sin_dimensiones,
       (SELECT COUNT(*) FROM stg_cliente  WHERE nombre_contacto IS NULL)  AS clientes_sin_contacto,
       (SELECT COUNT(*) FROM stg_empleado WHERE email IS NULL)            AS empleados_sin_email;

-- =====================================================================
-- 3. TRANSFORMACION (STAGING -> FORMATO DEL MODELO ESTRELLA)
--    Las reglas de limpieza, normalizacion y enriquecimiento se
--    escriben como vistas vw_etl_* sobre el staging; asi el staging
--    conserva el dato casi crudo y cada transformacion se puede revisar.
-- =====================================================================

-- 3.1 LIMPIEZA: funcion que corrige texto con codificacion danada
--     (el origen trae 'Ã§' en lugar de 'ç', 'Âª' en lugar de 'ª' y 'Ã“' en
--     lugar de 'Ó'). Se reemplazan los bytes exactos y luego se aplica TRIM.
DROP FUNCTION IF EXISTS fn_limpiar_texto;
CREATE FUNCTION fn_limpiar_texto(t VARCHAR(255) CHARACTER SET utf8mb4)
RETURNS VARCHAR(255) CHARACTER SET utf8mb4
DETERMINISTIC
RETURN TRIM(CONVERT(
         REPLACE(REPLACE(REPLACE(CAST(t AS BINARY),
           UNHEX('C382C2AA'),   UNHEX('C2AA')),
           UNHEX('C383E2809C'), UNHEX('C393')),
           UNHEX('C383C2A7'),   UNHEX('C3A7'))
       USING utf8mb4));

-- 3.2 Dim_Tiempo: calendario derivado de las fechas de los pedidos (ENRIQUECIMIENTO)
CREATE OR REPLACE VIEW vw_etl_dim_tiempo AS
SELECT CAST(DATE_FORMAT(f.fecha, '%Y%m%d') AS UNSIGNED) AS SK_Tiempo,
       f.fecha                                          AS fecha,
       YEAR(f.fecha)                                    AS anio,
       IF(MONTH(f.fecha) <= 6, 1, 2)                    AS semestre,
       QUARTER(f.fecha)                                 AS trimestre,
       MONTH(f.fecha)                                   AS mes,
       ELT(MONTH(f.fecha), 'Enero','Febrero','Marzo','Abril','Mayo','Junio',
                           'Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre') AS nombre_mes,
       DAY(f.fecha)                                     AS dia,
       ELT(WEEKDAY(f.fecha) + 1, 'Lunes','Martes','Miércoles','Jueves',
                                 'Viernes','Sábado','Domingo')                              AS dia_semana
FROM (SELECT DISTINCT fecha_pedido AS fecha FROM stg_pedido) f;

-- 3.3 Dim_Producto: producto + categoria desnormalizada (LIMPIEZA y valores por defecto)
CREATE OR REPLACE VIEW vw_etl_dim_producto AS
SELECT p.id_producto                                   AS ID_producto,
       TRIM(p.codigo_producto)                         AS codigo_producto,
       fn_limpiar_texto(p.nombre)                      AS nombre_producto,
       COALESCE(p.dimensiones, 'Sin dato')             AS dimensiones,
       COALESCE(fn_limpiar_texto(p.proveedor), 'Sin proveedor') AS proveedor,
       p.precio_venta                                  AS precio_venta,
       p.precio_proveedor                              AS precio_proveedor,
       p.id_categoria                                  AS ID_categoria,
       fn_limpiar_texto(c.desc_categoria)              AS desc_categoria
FROM stg_producto p
JOIN stg_categoria_producto c ON c.id_categoria = p.id_categoria;

-- 3.4 Dim_Cliente: limpieza de texto y valores por defecto para nulos
CREATE OR REPLACE VIEW vw_etl_dim_cliente AS
SELECT c.id_cliente                                          AS ID_cliente,
       fn_limpiar_texto(c.nombre_cliente)                    AS nombre_cliente,
       COALESCE(fn_limpiar_texto(c.nombre_contacto), 'Sin dato')   AS nombre_contacto,
       COALESCE(fn_limpiar_texto(c.apellido_contacto), 'Sin dato') AS apellido_contacto,
       fn_limpiar_texto(c.ciudad)                            AS ciudad,
       COALESCE(fn_limpiar_texto(c.region), 'Sin región')    AS region,
       COALESCE(fn_limpiar_texto(c.pais), 'Sin país')        AS pais,
       c.limite_credito                                      AS limite_credito
FROM stg_cliente c;

-- 3.5 Dim_Empleado: nombre completo (ENRIQUECIMIENTO), email en minuscula y
--     pais de la oficina en ingles para ser consistente con Dim_Cliente (NORMALIZACION)
CREATE OR REPLACE VIEW vw_etl_dim_empleado AS
SELECT e.id_empleado                                         AS ID_empleado,
       CONCAT_WS(' ', fn_limpiar_texto(e.nombre),
                      fn_limpiar_texto(e.apellido1),
                      fn_limpiar_texto(e.apellido2))         AS nombre_completo,
       COALESCE(fn_limpiar_texto(e.puesto), 'Sin puesto')    AS puesto,
       COALESCE(LOWER(e.email), 'Sin dato')                  AS email,
       fn_limpiar_texto(o.ciudad)                            AS oficina_ciudad,
       CASE fn_limpiar_texto(o.pais)
            WHEN 'EEUU'       THEN 'USA'
            WHEN 'España'     THEN 'Spain'
            WHEN 'Inglaterra' THEN 'United Kingdom'
            WHEN 'Francia'    THEN 'France'
            WHEN 'Japón'      THEN 'Japan'
            ELSE fn_limpiar_texto(o.pais)
       END                                                   AS oficina_pais
FROM stg_empleado e
JOIN stg_oficina o ON o.id_oficina = e.id_oficina;

-- 3.6 Fact_Ventas: una fila por linea de pedido; valor_venta se CALCULA aqui
CREATE OR REPLACE VIEW vw_etl_fact_ventas AS
SELECT d.id_detalle_pedido                                   AS ID_detalle_pedido,
       CAST(DATE_FORMAT(p.fecha_pedido, '%Y%m%d') AS UNSIGNED) AS SK_Tiempo,
       d.id_producto                                         AS ID_producto,
       p.id_cliente                                          AS ID_cliente,
       c.id_empleado_rep_ventas                              AS ID_empleado,
       d.id_pedido                                           AS ID_pedido,
       d.numero_linea                                        AS numero_linea,
       TRIM(p.estado)                                        AS estado_pedido,
       d.cantidad                                            AS cantidad,
       d.precio_unidad                                       AS precio_unidad,
       ROUND(d.cantidad * d.precio_unidad, 2)                AS valor_venta
FROM stg_detalle_pedido d
JOIN stg_pedido  p ON p.id_pedido  = d.id_pedido
JOIN stg_cliente c ON c.id_cliente = p.id_cliente;

-- =====================================================================
-- 4. CREACION DEL DATA MART (modelo estrella de la Actividad 1)
-- =====================================================================
DROP DATABASE IF EXISTS datamart_jardineria;
CREATE DATABASE datamart_jardineria CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE datamart_jardineria;

CREATE TABLE dim_tiempo (
  SK_Tiempo   INT          NOT NULL,              -- formato AAAAMMDD
  fecha       DATE         NOT NULL,
  anio        SMALLINT     NOT NULL,
  semestre    TINYINT      NOT NULL,
  trimestre   TINYINT      NOT NULL,
  mes         TINYINT      NOT NULL,
  nombre_mes  VARCHAR(15)  NOT NULL,
  dia         TINYINT      NOT NULL,
  dia_semana  VARCHAR(15)  NOT NULL,
  PRIMARY KEY (SK_Tiempo),
  UNIQUE KEY uq_dim_tiempo_fecha (fecha)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE dim_producto (
  SK_Producto       INT           NOT NULL AUTO_INCREMENT,
  ID_producto       INT           NOT NULL,        -- llave de negocio
  codigo_producto   VARCHAR(15)   NOT NULL,
  nombre_producto   VARCHAR(70)   NOT NULL,
  dimensiones       VARCHAR(25)   NOT NULL,
  proveedor         VARCHAR(50)   NOT NULL,
  precio_venta      DECIMAL(15,2) NOT NULL,
  precio_proveedor  DECIMAL(15,2) NULL,
  ID_categoria      INT           NOT NULL,
  desc_categoria    VARCHAR(50)   NOT NULL,
  PRIMARY KEY (SK_Producto),
  UNIQUE KEY uq_dim_producto_id (ID_producto)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE dim_cliente (
  SK_Cliente         INT           NOT NULL AUTO_INCREMENT,
  ID_cliente         INT           NOT NULL,       -- llave de negocio
  nombre_cliente     VARCHAR(50)   NOT NULL,
  nombre_contacto    VARCHAR(30)   NOT NULL,
  apellido_contacto  VARCHAR(30)   NOT NULL,
  ciudad             VARCHAR(50)   NOT NULL,
  region             VARCHAR(50)   NOT NULL,
  pais               VARCHAR(50)   NOT NULL,
  limite_credito     DECIMAL(15,2) NULL,
  PRIMARY KEY (SK_Cliente),
  UNIQUE KEY uq_dim_cliente_id (ID_cliente)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE dim_empleado (
  SK_Empleado     INT          NOT NULL AUTO_INCREMENT,
  ID_empleado     INT          NOT NULL,           -- llave de negocio
  nombre_completo VARCHAR(152) NOT NULL,
  puesto          VARCHAR(50)  NOT NULL,
  email           VARCHAR(100) NOT NULL,
  oficina_ciudad  VARCHAR(30)  NOT NULL,
  oficina_pais    VARCHAR(50)  NOT NULL,
  PRIMARY KEY (SK_Empleado),
  UNIQUE KEY uq_dim_empleado_id (ID_empleado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE fact_ventas (
  ID_detalle_pedido INT           NOT NULL,        -- dimension degenerada, PK
  SK_Tiempo         INT           NOT NULL,
  SK_Producto       INT           NOT NULL,
  SK_Cliente        INT           NOT NULL,
  SK_Empleado       INT           NOT NULL,
  ID_pedido         INT           NOT NULL,        -- dimension degenerada
  numero_linea      SMALLINT      NOT NULL,        -- dimension degenerada
  estado_pedido     VARCHAR(15)   NOT NULL,        -- dimension degenerada
  cantidad          INT           NOT NULL,        -- medida aditiva
  precio_unidad     DECIMAL(15,2) NOT NULL,        -- medida no aditiva
  valor_venta       DECIMAL(15,2) NOT NULL,        -- medida aditiva (cantidad x precio)
  PRIMARY KEY (ID_detalle_pedido),
  CONSTRAINT fk_fact_tiempo   FOREIGN KEY (SK_Tiempo)   REFERENCES dim_tiempo   (SK_Tiempo),
  CONSTRAINT fk_fact_producto FOREIGN KEY (SK_Producto) REFERENCES dim_producto (SK_Producto),
  CONSTRAINT fk_fact_cliente  FOREIGN KEY (SK_Cliente)  REFERENCES dim_cliente  (SK_Cliente),
  CONSTRAINT fk_fact_empleado FOREIGN KEY (SK_Empleado) REFERENCES dim_empleado (SK_Empleado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
-- 5. CARGA (orden: dimensiones primero, hechos al final)
-- =====================================================================
INSERT INTO dim_tiempo (SK_Tiempo, fecha, anio, semestre, trimestre, mes, nombre_mes, dia, dia_semana)
SELECT SK_Tiempo, fecha, anio, semestre, trimestre, mes, nombre_mes, dia, dia_semana
FROM staging_jardineria.vw_etl_dim_tiempo
ORDER BY SK_Tiempo;

INSERT INTO dim_producto (ID_producto, codigo_producto, nombre_producto, dimensiones, proveedor,
                          precio_venta, precio_proveedor, ID_categoria, desc_categoria)
SELECT ID_producto, codigo_producto, nombre_producto, dimensiones, proveedor,
       precio_venta, precio_proveedor, ID_categoria, desc_categoria
FROM staging_jardineria.vw_etl_dim_producto
ORDER BY ID_producto;

INSERT INTO dim_cliente (ID_cliente, nombre_cliente, nombre_contacto, apellido_contacto,
                         ciudad, region, pais, limite_credito)
SELECT ID_cliente, nombre_cliente, nombre_contacto, apellido_contacto,
       ciudad, region, pais, limite_credito
FROM staging_jardineria.vw_etl_dim_cliente
ORDER BY ID_cliente;

INSERT INTO dim_empleado (ID_empleado, nombre_completo, puesto, email, oficina_ciudad, oficina_pais)
SELECT ID_empleado, nombre_completo, puesto, email, oficina_ciudad, oficina_pais
FROM staging_jardineria.vw_etl_dim_empleado
ORDER BY ID_empleado;

-- Miembro "Desconocido": recibe las ventas cuyo cliente no tenga representante asignado
-- (hoy ninguna, pero evita perder filas si el origen cambia). Se usa -1 porque 0 en una
-- columna AUTO_INCREMENT haria que MariaDB genere el siguiente numero.
INSERT INTO dim_empleado (SK_Empleado, ID_empleado, nombre_completo, puesto, email, oficina_ciudad, oficina_pais)
VALUES (-1, -1, 'Desconocido', 'Desconocido', 'Sin dato', 'Desconocido', 'Desconocido');

INSERT INTO fact_ventas (ID_detalle_pedido, SK_Tiempo, SK_Producto, SK_Cliente, SK_Empleado,
                         ID_pedido, numero_linea, estado_pedido, cantidad, precio_unidad, valor_venta)
SELECT v.ID_detalle_pedido, dt.SK_Tiempo, dp.SK_Producto, dc.SK_Cliente,
       COALESCE(de.SK_Empleado, -1),
       v.ID_pedido, v.numero_linea, v.estado_pedido, v.cantidad, v.precio_unidad, v.valor_venta
FROM staging_jardineria.vw_etl_fact_ventas v
JOIN dim_tiempo   dt ON dt.SK_Tiempo   = v.SK_Tiempo
JOIN dim_producto dp ON dp.ID_producto = v.ID_producto
JOIN dim_cliente  dc ON dc.ID_cliente  = v.ID_cliente
LEFT JOIN dim_empleado de ON de.ID_empleado = v.ID_empleado
ORDER BY v.ID_detalle_pedido;

-- =====================================================================
-- 6. VALIDACION DE LA CARGA
-- =====================================================================
-- 6.1 Conteo staging vs. data mart (diferencia debe ser 0)
SELECT 'dim_tiempo (fechas distintas de pedido)' AS tabla,
       (SELECT COUNT(DISTINCT fecha_pedido) FROM staging_jardineria.stg_pedido) AS staging,
       (SELECT COUNT(*) FROM dim_tiempo) AS data_mart
UNION ALL SELECT 'dim_producto',
       (SELECT COUNT(*) FROM staging_jardineria.stg_producto), (SELECT COUNT(*) FROM dim_producto)
UNION ALL SELECT 'dim_cliente',
       (SELECT COUNT(*) FROM staging_jardineria.stg_cliente), (SELECT COUNT(*) FROM dim_cliente)
UNION ALL SELECT 'dim_empleado (sin el miembro Desconocido)',
       (SELECT COUNT(*) FROM staging_jardineria.stg_empleado),
       (SELECT COUNT(*) FROM dim_empleado WHERE SK_Empleado <> -1)
UNION ALL SELECT 'fact_ventas (lineas de pedido)',
       (SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido), (SELECT COUNT(*) FROM fact_ventas);

-- 6.2 Control de totales: origen = data mart
SELECT 'unidades vendidas' AS control,
       (SELECT SUM(cantidad) FROM jardineria.detalle_pedido) AS origen,
       (SELECT SUM(cantidad) FROM fact_ventas) AS data_mart
UNION ALL SELECT 'valor de ventas (cantidad x precio)',
       (SELECT SUM(cantidad * precio_unidad) FROM jardineria.detalle_pedido),
       (SELECT SUM(valor_venta) FROM fact_ventas);

-- 6.3 Integridad referencial: ventas sin dimension (todas deben dar 0)
SELECT COUNT(*) AS ventas_sin_tiempo   FROM fact_ventas f LEFT JOIN dim_tiempo   d ON d.SK_Tiempo   = f.SK_Tiempo   WHERE d.SK_Tiempo   IS NULL;
SELECT COUNT(*) AS ventas_sin_producto FROM fact_ventas f LEFT JOIN dim_producto d ON d.SK_Producto = f.SK_Producto WHERE d.SK_Producto IS NULL;
SELECT COUNT(*) AS ventas_sin_cliente  FROM fact_ventas f LEFT JOIN dim_cliente  d ON d.SK_Cliente  = f.SK_Cliente  WHERE d.SK_Cliente  IS NULL;
SELECT COUNT(*) AS ventas_sin_empleado FROM fact_ventas f LEFT JOIN dim_empleado d ON d.SK_Empleado = f.SK_Empleado WHERE d.SK_Empleado IS NULL;

-- 6.4 Calidad de datos y efecto de las transformaciones
-- a) Textos corregidos por la limpieza (antes -> despues): 2 productos
SELECT s.nombre AS antes, d.nombre_producto AS despues
FROM staging_jardineria.stg_producto s
JOIN dim_producto d ON d.ID_producto = s.id_producto
WHERE s.nombre COLLATE utf8mb4_bin <> d.nombre_producto COLLATE utf8mb4_bin;
-- b) ... y 1 contacto de cliente
SELECT s.nombre_contacto AS antes, d.nombre_contacto AS despues
FROM staging_jardineria.stg_cliente s
JOIN dim_cliente d ON d.ID_cliente = s.id_cliente
WHERE s.nombre_contacto COLLATE utf8mb4_bin <> d.nombre_contacto COLLATE utf8mb4_bin;
-- c) Textos con espacios sobrantes en el data mart (debe dar 0)
SELECT COUNT(*) AS nombres_con_espacios_sobrantes
FROM dim_producto WHERE CHAR_LENGTH(nombre_producto) <> CHAR_LENGTH(TRIM(nombre_producto));
-- d) Normalizacion del pais de la oficina (deben quedar 6 valores, todos en ingles)
SELECT oficina_pais, COUNT(*) AS empleados FROM dim_empleado GROUP BY oficina_pais ORDER BY oficina_pais;
-- e) Valores por defecto aplicados a nulos: dimensiones = 62, region = 5
SELECT (SELECT COUNT(*) FROM dim_producto WHERE dimensiones = 'Sin dato') AS productos_sin_dimensiones,
       (SELECT COUNT(*) FROM dim_cliente  WHERE region = 'Sin región')    AS clientes_sin_region;
-- f) Dominio de estados de pedido en el data mart
SELECT estado_pedido, COUNT(*) AS lineas, SUM(cantidad) AS unidades, SUM(valor_venta) AS valor
FROM fact_ventas GROUP BY estado_pedido ORDER BY estado_pedido;
-- g) Hallazgo del origen: pedidos que no tienen ninguna linea de detalle (13), por eso no
--    aparecen en la tabla de hechos
SELECT COUNT(*) AS pedidos_sin_detalle
FROM staging_jardineria.stg_pedido p
LEFT JOIN staging_jardineria.stg_detalle_pedido d ON d.id_pedido = p.id_pedido
WHERE d.id_pedido IS NULL;

-- =====================================================================
-- 7. ANALISIS DE NEGOCIO SOBRE EL DATA MART
-- =====================================================================
-- 7.1 Producto mas vendido (unidades)  -> Thymus Vulgaris, 961
SELECT p.nombre_producto, SUM(f.cantidad) AS unidades_vendidas
FROM fact_ventas f
JOIN dim_producto p ON p.SK_Producto = f.SK_Producto
GROUP BY p.SK_Producto, p.nombre_producto
ORDER BY unidades_vendidas DESC
LIMIT 1;

-- 7.2 Top 5 de productos por unidades
SELECT p.nombre_producto, SUM(f.cantidad) AS unidades_vendidas
FROM fact_ventas f
JOIN dim_producto p ON p.SK_Producto = f.SK_Producto
GROUP BY p.SK_Producto, p.nombre_producto
ORDER BY unidades_vendidas DESC
LIMIT 5;

-- 7.3 Top 5 de productos por valor de venta -> el primero es Trachycarpus Fortunei, 73.510
SELECT p.nombre_producto, SUM(f.valor_venta) AS valor_vendido
FROM fact_ventas f
JOIN dim_producto p ON p.SK_Producto = f.SK_Producto
GROUP BY p.SK_Producto, p.nombre_producto
ORDER BY valor_vendido DESC
LIMIT 5;

-- 7.4 Categoria con mas productos (catalogo completo) -> Ornamentales, 154 de 276
SELECT desc_categoria, COUNT(*) AS num_productos
FROM dim_producto
GROUP BY desc_categoria
ORDER BY num_productos DESC;

-- 7.5 Ventas por anio -> por valor gana 2008 (118.558); por unidades y pedidos gana 2009
SELECT t.anio,
       SUM(f.valor_venta)           AS valor_ventas,
       SUM(f.cantidad)              AS unidades,
       COUNT(DISTINCT f.ID_pedido)  AS pedidos
FROM fact_ventas f
JOIN dim_tiempo t ON t.SK_Tiempo = f.SK_Tiempo
GROUP BY t.anio
ORDER BY valor_ventas DESC;

-- 7.6 Ventas por anio sin contar pedidos rechazados
SELECT t.anio, SUM(f.valor_venta) AS valor_ventas, SUM(f.cantidad) AS unidades
FROM fact_ventas f
JOIN dim_tiempo t ON t.SK_Tiempo = f.SK_Tiempo
WHERE f.estado_pedido <> 'Rechazado'
GROUP BY t.anio
ORDER BY valor_ventas DESC;

-- 7.7 Top 5 de clientes por valor comprado
SELECT c.nombre_cliente, c.pais, SUM(f.valor_venta) AS valor_comprado
FROM fact_ventas f
JOIN dim_cliente c ON c.SK_Cliente = f.SK_Cliente
GROUP BY c.SK_Cliente, c.nombre_cliente, c.pais
ORDER BY valor_comprado DESC
LIMIT 5;

-- 7.8 Ventas por pais del cliente
SELECT c.pais, SUM(f.valor_venta) AS valor_ventas, SUM(f.cantidad) AS unidades
FROM fact_ventas f
JOIN dim_cliente c ON c.SK_Cliente = f.SK_Cliente
GROUP BY c.pais
ORDER BY valor_ventas DESC;

-- 7.9 Top 5 de representantes de ventas por valor vendido
SELECT e.nombre_completo, e.oficina_ciudad, SUM(f.valor_venta) AS valor_vendido
FROM fact_ventas f
JOIN dim_empleado e ON e.SK_Empleado = f.SK_Empleado
GROUP BY e.SK_Empleado, e.nombre_completo, e.oficina_ciudad
ORDER BY valor_vendido DESC
LIMIT 5;

-- =====================================================================
-- 8. RESPALDOS (BK) - ejecutar desde la terminal del sistema, NO en el cliente SQL
--    Hacerlos DESPUES de ejecutar este script (el staging ahora tiene
--    4 columnas nuevas, 5 vistas y una funcion).
-- =====================================================================
-- mariadb-dump -u root -p --routines --triggers --databases jardineria --result-file=BK_jardineria.sql
-- mariadb-dump -u root -p --routines --triggers --databases staging_jardineria --result-file=BK_staging_jardineria.sql
-- mariadb-dump -u root -p --routines --triggers --databases datamart_jardineria --result-file=BK_datamart_jardineria.sql
-- (usar --result-file en vez de > evita que PowerShell guarde el archivo en UTF-16)
-- (si el comando mariadb-dump no existe en tu instalacion, usa mysqldump con los mismos parametros)
