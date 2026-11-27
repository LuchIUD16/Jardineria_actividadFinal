

-- ---------------------------------------------------------------------
-- 1. CREACION DE LA BASE DE DATOS
-- ---------------------------------------------------------------------
DROP DATABASE IF EXISTS staging_jardineria;
CREATE DATABASE staging_jardineria CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE staging_jardineria;

-- ---------------------------------------------------------------------
-- 2. ESTRUCTURA DE TABLAS (solo columnas relevantes + fecha de carga)
--    Las llaves primarias conservan el ID original del sistema fuente
--    (no son AUTO_INCREMENT) para poder rastrear cada registro.
-- ---------------------------------------------------------------------
CREATE TABLE stg_oficina (
  id_oficina   INT         NOT NULL,
  descripcion  VARCHAR(10) NOT NULL,
  ciudad       VARCHAR(30) NOT NULL,
  pais         VARCHAR(50) NOT NULL,
  region       VARCHAR(50) NULL,
  fecha_carga  DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_oficina)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_empleado (
  id_empleado  INT         NOT NULL,
  nombre       VARCHAR(50) NOT NULL,
  apellido1    VARCHAR(50) NOT NULL,
  apellido2    VARCHAR(50) NULL,
  id_oficina   INT         NOT NULL,
  id_jefe      INT         NULL,
  puesto       VARCHAR(50) NULL,
  fecha_carga  DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_empleado),
  CONSTRAINT fk_stg_emp_oficina FOREIGN KEY (id_oficina) REFERENCES stg_oficina (id_oficina),
  CONSTRAINT fk_stg_emp_jefe    FOREIGN KEY (id_jefe)    REFERENCES stg_empleado (id_empleado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_categoria_producto (
  id_categoria    INT         NOT NULL,
  desc_categoria  VARCHAR(50) NOT NULL,
  fecha_carga     DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_categoria)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_cliente (
  id_cliente              INT           NOT NULL,
  nombre_cliente          VARCHAR(50)   NOT NULL,
  ciudad                  VARCHAR(50)   NOT NULL,
  region                  VARCHAR(50)   NULL,
  pais                    VARCHAR(50)   NULL,
  id_empleado_rep_ventas  INT           NULL,
  limite_credito          DECIMAL(15,2) NULL,
  fecha_carga             DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_cliente),
  CONSTRAINT fk_stg_cli_emp FOREIGN KEY (id_empleado_rep_ventas) REFERENCES stg_empleado (id_empleado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_producto (
  id_producto        INT           NOT NULL,
  codigo_producto    VARCHAR(15)   NOT NULL,
  nombre             VARCHAR(70)   NOT NULL,
  id_categoria       INT           NOT NULL,
  proveedor          VARCHAR(50)   NULL,
  cantidad_en_stock  SMALLINT      NOT NULL,
  precio_venta       DECIMAL(15,2) NOT NULL,
  precio_proveedor   DECIMAL(15,2) NULL,
  fecha_carga        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_producto),
  CONSTRAINT fk_stg_prod_cat FOREIGN KEY (id_categoria) REFERENCES stg_categoria_producto (id_categoria)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_pedido (
  id_pedido      INT         NOT NULL,
  fecha_pedido   DATE        NOT NULL,
  fecha_esperada DATE        NOT NULL,
  fecha_entrega  DATE        NULL,
  estado         VARCHAR(15) NOT NULL,
  id_cliente     INT         NOT NULL,
  fecha_carga    DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_pedido),
  CONSTRAINT fk_stg_ped_cli FOREIGN KEY (id_cliente) REFERENCES stg_cliente (id_cliente)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_detalle_pedido (
  id_detalle_pedido  INT           NOT NULL,
  id_pedido          INT           NOT NULL,
  id_producto        INT           NOT NULL,
  cantidad           INT           NOT NULL,
  precio_unidad      DECIMAL(15,2) NOT NULL,
  numero_linea       SMALLINT      NOT NULL,
  fecha_carga        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_detalle_pedido),
  CONSTRAINT fk_stg_det_ped  FOREIGN KEY (id_pedido)   REFERENCES stg_pedido (id_pedido),
  CONSTRAINT fk_stg_det_prod FOREIGN KEY (id_producto) REFERENCES stg_producto (id_producto)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE stg_pago (
  id_pago         INT           NOT NULL,
  id_cliente      INT           NOT NULL,
  forma_pago      VARCHAR(40)   NOT NULL,
  id_transaccion  VARCHAR(50)   NOT NULL,
  fecha_pago      DATE          NOT NULL,
  total           DECIMAL(15,2) NOT NULL,
  fecha_carga     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_pago),
  CONSTRAINT fk_stg_pago_cli FOREIGN KEY (id_cliente) REFERENCES stg_cliente (id_cliente)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- 3. CARGA DESDE JARDINERIA (orden: tablas padre -> tablas hijas)
--    Transformaciones minimas: TRIM de textos y cadenas vacias -> NULL.
-- ---------------------------------------------------------------------
SET FOREIGN_KEY_CHECKS = 0;

INSERT INTO stg_oficina (id_oficina, descripcion, ciudad, pais, region)
SELECT ID_oficina, TRIM(Descripcion), TRIM(ciudad), TRIM(pais), NULLIF(TRIM(region), '')
FROM jardineria.oficina;

INSERT INTO stg_empleado (id_empleado, nombre, apellido1, apellido2, id_oficina, id_jefe, puesto)
SELECT ID_empleado, TRIM(nombre), TRIM(apellido1), NULLIF(TRIM(apellido2), ''),
       ID_oficina, ID_jefe, NULLIF(TRIM(puesto), '')
FROM jardineria.empleado;

INSERT INTO stg_categoria_producto (id_categoria, desc_categoria)
SELECT Id_Categoria, TRIM(Desc_Categoria)
FROM jardineria.Categoria_producto;

INSERT INTO stg_cliente (id_cliente, nombre_cliente, ciudad, region, pais, id_empleado_rep_ventas, limite_credito)
SELECT ID_cliente, TRIM(nombre_cliente), TRIM(ciudad), NULLIF(TRIM(region), ''),
       NULLIF(TRIM(pais), ''), ID_empleado_rep_ventas, limite_credito
FROM jardineria.cliente;

INSERT INTO stg_producto (id_producto, codigo_producto, nombre, id_categoria, proveedor,
                          cantidad_en_stock, precio_venta, precio_proveedor)
SELECT ID_producto, TRIM(CodigoProducto), TRIM(nombre), Categoria, NULLIF(TRIM(proveedor), ''),
       cantidad_en_stock, precio_venta, precio_proveedor
FROM jardineria.producto;

INSERT INTO stg_pedido (id_pedido, fecha_pedido, fecha_esperada, fecha_entrega, estado, id_cliente)
SELECT ID_pedido, fecha_pedido, fecha_esperada, fecha_entrega, TRIM(estado), ID_cliente
FROM jardineria.pedido;

INSERT INTO stg_detalle_pedido (id_detalle_pedido, id_pedido, id_producto, cantidad, precio_unidad, numero_linea)
SELECT ID_detalle_pedido, ID_pedido, ID_producto, cantidad, precio_unidad, numero_linea
FROM jardineria.detalle_pedido;

INSERT INTO stg_pago (id_pago, id_cliente, forma_pago, id_transaccion, fecha_pago, total)
SELECT ID_pago, ID_cliente, TRIM(forma_pago), TRIM(id_transaccion), fecha_pago, total
FROM jardineria.pago;

SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- 4. VALIDACION
-- ---------------------------------------------------------------------
-- 4.1 Conteo de registros origen vs. staging (diferencia debe ser 0)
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

-- 4.2 Control de totales monetarios (origen = staging)
SELECT 'pago.total' AS control,
       (SELECT SUM(total) FROM jardineria.pago) AS origen,
       (SELECT SUM(total) FROM stg_pago) AS staging
UNION ALL SELECT 'detalle (cantidad*precio)',
       (SELECT SUM(cantidad*precio_unidad) FROM jardineria.detalle_pedido),
       (SELECT SUM(cantidad*precio_unidad) FROM stg_detalle_pedido)
UNION ALL SELECT 'cliente.limite_credito',
       (SELECT SUM(limite_credito) FROM jardineria.cliente),
       (SELECT SUM(limite_credito) FROM stg_cliente);

-- 4.3 Registros huerfanos en staging (todas las consultas deben dar 0)
SELECT COUNT(*) AS empleados_sin_oficina FROM stg_empleado e
  LEFT JOIN stg_oficina o ON o.id_oficina = e.id_oficina WHERE o.id_oficina IS NULL;
SELECT COUNT(*) AS empleados_jefe_invalido FROM stg_empleado e
  LEFT JOIN stg_empleado j ON j.id_empleado = e.id_jefe WHERE e.id_jefe IS NOT NULL AND j.id_empleado IS NULL;
SELECT COUNT(*) AS clientes_rep_invalido FROM stg_cliente c
  LEFT JOIN stg_empleado e ON e.id_empleado = c.id_empleado_rep_ventas
  WHERE c.id_empleado_rep_ventas IS NOT NULL AND e.id_empleado IS NULL;
SELECT COUNT(*) AS productos_sin_categoria FROM stg_producto p
  LEFT JOIN stg_categoria_producto c ON c.id_categoria = p.id_categoria WHERE c.id_categoria IS NULL;
SELECT COUNT(*) AS pedidos_sin_cliente FROM stg_pedido p
  LEFT JOIN stg_cliente c ON c.id_cliente = p.id_cliente WHERE c.id_cliente IS NULL;
SELECT COUNT(*) AS detalles_sin_pedido FROM stg_detalle_pedido d
  LEFT JOIN stg_pedido p ON p.id_pedido = d.id_pedido WHERE p.id_pedido IS NULL;
SELECT COUNT(*) AS detalles_sin_producto FROM stg_detalle_pedido d
  LEFT JOIN stg_producto p ON p.id_producto = d.id_producto WHERE p.id_producto IS NULL;
SELECT COUNT(*) AS pagos_sin_cliente FROM stg_pago p
  LEFT JOIN stg_cliente c ON c.id_cliente = p.id_cliente WHERE c.id_cliente IS NULL;

-- 4.4 Calidad de datos
SELECT codigo_producto, COUNT(*) AS repeticiones FROM stg_producto
  GROUP BY codigo_producto HAVING COUNT(*) > 1;                    -- duplicados de codigo
SELECT COUNT(*) AS entregas_antes_del_pedido FROM stg_pedido
  WHERE fecha_entrega IS NOT NULL AND fecha_entrega < fecha_pedido;  -- fechas inconsistentes
SELECT estado, COUNT(*) AS pedidos FROM stg_pedido GROUP BY estado; -- dominio de estados

-- ---------------------------------------------------------------------
-- 5. RESPALDOS (BK) - ejecutar desde la terminal del sistema, NO en el cliente SQL
-- ---------------------------------------------------------------------
-- mysqldump -u root -p --routines --triggers --databases jardineria         > BK_jardineria.sql
-- mysqldump -u root -p --routines --triggers --databases staging_jardineria > BK_staging_jardineria.sql
-- (en instalaciones recientes de MariaDB el comando tambien se llama: mariadb-dump)
