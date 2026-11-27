-- =====================================================================
-- PRUEBAS DE CALIDAD DE DATOS - CAPA 2: STAGING (staging_jardineria)
-- Verifica que la extraccion origen -> staging no perdio, duplico ni
-- altero datos. Motor: MariaDB.
-- resultado: OK | FALLA | HALLAZGO (ver 01_calidad_origen_jardineria.sql)
-- =====================================================================
SELECT t.id, t.dimension, t.prueba, t.esperado, t.obtenido,
       CASE WHEN t.obtenido = t.esperado THEN 'OK' ELSE t.si_difiere END AS resultado
FROM (
  -- ---------- COMPLETITUD: conteo origen = staging ----------
  SELECT 'STG-01' AS id, 'Completitud' AS dimension, 'oficina: filas origen vs staging' AS prueba,
         (SELECT COUNT(*) FROM jardineria.oficina) AS esperado,
         (SELECT COUNT(*) FROM staging_jardineria.stg_oficina) AS obtenido, 'FALLA' AS si_difiere
  UNION ALL SELECT 'STG-02','Completitud','empleado: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.empleado),(SELECT COUNT(*) FROM staging_jardineria.stg_empleado),'FALLA'
  UNION ALL SELECT 'STG-03','Completitud','categoria_producto: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.Categoria_producto),(SELECT COUNT(*) FROM staging_jardineria.stg_categoria_producto),'FALLA'
  UNION ALL SELECT 'STG-04','Completitud','cliente: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.cliente),(SELECT COUNT(*) FROM staging_jardineria.stg_cliente),'FALLA'
  UNION ALL SELECT 'STG-05','Completitud','producto: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.producto),(SELECT COUNT(*) FROM staging_jardineria.stg_producto),'FALLA'
  UNION ALL SELECT 'STG-06','Completitud','pedido: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.pedido),(SELECT COUNT(*) FROM staging_jardineria.stg_pedido),'FALLA'
  UNION ALL SELECT 'STG-07','Completitud','detalle_pedido: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.detalle_pedido),(SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido),'FALLA'
  UNION ALL SELECT 'STG-08','Completitud','pago: filas origen vs staging',
         (SELECT COUNT(*) FROM jardineria.pago),(SELECT COUNT(*) FROM staging_jardineria.stg_pago),'FALLA'
  -- ---------- EXACTITUD: control de totales ----------
  UNION ALL SELECT 'STG-09','Exactitud','unidades vendidas: origen vs staging',
         (SELECT SUM(cantidad) FROM jardineria.detalle_pedido),(SELECT SUM(cantidad) FROM staging_jardineria.stg_detalle_pedido),'FALLA'
  UNION ALL SELECT 'STG-10','Exactitud','valor de ventas (cantidad x precio, 2 decimales): origen vs staging',
         (SELECT ROUND(SUM(cantidad * precio_unidad), 2) FROM jardineria.detalle_pedido),
         (SELECT ROUND(SUM(cantidad * precio_unidad), 2) FROM staging_jardineria.stg_detalle_pedido),'FALLA'
  UNION ALL SELECT 'STG-11','Exactitud','total de pagos: origen vs staging',
         (SELECT ROUND(SUM(total), 2) FROM jardineria.pago),(SELECT ROUND(SUM(total), 2) FROM staging_jardineria.stg_pago),'FALLA'
  UNION ALL SELECT 'STG-12','Exactitud','limite de credito total de clientes: origen vs staging',
         (SELECT ROUND(SUM(limite_credito), 2) FROM jardineria.cliente),(SELECT ROUND(SUM(limite_credito), 2) FROM staging_jardineria.stg_cliente),'FALLA'
  -- ---------- INTEGRIDAD REFERENCIAL EN STAGING ----------
  UNION ALL SELECT 'STG-13','Integridad','stg_detalle_pedido sin pedido',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido d LEFT JOIN staging_jardineria.stg_pedido p ON p.id_pedido = d.id_pedido WHERE p.id_pedido IS NULL),'FALLA'
  UNION ALL SELECT 'STG-14','Integridad','stg_detalle_pedido sin producto',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido d LEFT JOIN staging_jardineria.stg_producto p ON p.id_producto = d.id_producto WHERE p.id_producto IS NULL),'FALLA'
  UNION ALL SELECT 'STG-15','Integridad','stg_pedido sin cliente',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_pedido p LEFT JOIN staging_jardineria.stg_cliente c ON c.id_cliente = p.id_cliente WHERE c.id_cliente IS NULL),'FALLA'
  UNION ALL SELECT 'STG-16','Integridad','stg_producto sin categoria',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_producto p LEFT JOIN staging_jardineria.stg_categoria_producto c ON c.id_categoria = p.id_categoria WHERE c.id_categoria IS NULL),'FALLA'
  UNION ALL SELECT 'STG-17','Integridad','stg_cliente con representante inexistente',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_cliente c LEFT JOIN staging_jardineria.stg_empleado e ON e.id_empleado = c.id_empleado_rep_ventas WHERE c.id_empleado_rep_ventas IS NOT NULL AND e.id_empleado IS NULL),'FALLA'
  -- ---------- UNICIDAD ----------
  UNION ALL SELECT 'STG-18','Unicidad','id_detalle_pedido repetido en stg_detalle_pedido',0,
         (SELECT COUNT(*) FROM (SELECT id_detalle_pedido FROM staging_jardineria.stg_detalle_pedido GROUP BY id_detalle_pedido HAVING COUNT(*) > 1) x),'FALLA'
  UNION ALL SELECT 'STG-19','Unicidad','id_producto repetido en stg_producto',0,
         (SELECT COUNT(*) FROM (SELECT id_producto FROM staging_jardineria.stg_producto GROUP BY id_producto HAVING COUNT(*) > 1) x),'FALLA'
  UNION ALL SELECT 'STG-20','Unicidad','id_cliente repetido en stg_cliente',0,
         (SELECT COUNT(*) FROM (SELECT id_cliente FROM staging_jardineria.stg_cliente GROUP BY id_cliente HAVING COUNT(*) > 1) x),'FALLA'
  -- ---------- COLUMNAS COMPLEMENTARIAS (ajuste de la Evidencia 3) ----------
  UNION ALL SELECT 'STG-21','Completitud','productos sin dimensiones: staging igual al origen',
         (SELECT COUNT(*) FROM jardineria.producto WHERE dimensiones IS NULL OR TRIM(dimensiones) = ''),
         (SELECT COUNT(*) FROM staging_jardineria.stg_producto WHERE dimensiones IS NULL),'FALLA'
  UNION ALL SELECT 'STG-22','Completitud','clientes sin nombre_contacto: staging igual al origen',
         (SELECT COUNT(*) FROM jardineria.cliente WHERE nombre_contacto IS NULL OR TRIM(nombre_contacto) = ''),
         (SELECT COUNT(*) FROM staging_jardineria.stg_cliente WHERE nombre_contacto IS NULL),'FALLA'
  UNION ALL SELECT 'STG-23','Completitud','empleados sin email: staging igual al origen',
         (SELECT COUNT(*) FROM jardineria.empleado WHERE email IS NULL OR TRIM(email) = ''),
         (SELECT COUNT(*) FROM staging_jardineria.stg_empleado WHERE email IS NULL),'FALLA'
  -- ---------- TRAZABILIDAD ----------
  UNION ALL SELECT 'STG-24','Trazabilidad','filas de stg_detalle_pedido sin fecha_carga',0,
         (SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido WHERE fecha_carga IS NULL),'FALLA'
) t
ORDER BY t.id;
