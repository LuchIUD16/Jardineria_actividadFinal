-- =====================================================================
-- PRUEBAS DE CALIDAD DE DATOS - CAPA 1: BASE DE ORIGEN (jardineria)
-- Motor: MariaDB. Ejecutar en DBeaver (Ctrl+Alt+Shift+X = ejecutar script).
-- Cada fila es una prueba. Columna resultado:
--   OK        -> obtenido = esperado
--   FALLA     -> la regla se incumple (hay que corregir)
--   HALLAZGO  -> defecto conocido del origen (se documenta, el ETL lo trata)
-- =====================================================================
SELECT t.id, t.dimension, t.prueba, t.esperado, t.obtenido,
       CASE WHEN t.obtenido = t.esperado THEN 'OK' ELSE t.si_difiere END AS resultado
FROM (
  -- ---------- INTEGRIDAD REFERENCIAL ----------
  SELECT 'ORI-01' AS id, 'Integridad' AS dimension, 'detalle_pedido sin pedido' AS prueba, 0 AS esperado,
         (SELECT COUNT(*) FROM jardineria.detalle_pedido d LEFT JOIN jardineria.pedido p ON p.ID_pedido = d.ID_pedido WHERE p.ID_pedido IS NULL) AS obtenido, 'FALLA' AS si_difiere
  UNION ALL SELECT 'ORI-02','Integridad','detalle_pedido sin producto',0,
         (SELECT COUNT(*) FROM jardineria.detalle_pedido d LEFT JOIN jardineria.producto p ON p.ID_producto = d.ID_producto WHERE p.ID_producto IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-03','Integridad','pedido sin cliente',0,
         (SELECT COUNT(*) FROM jardineria.pedido p LEFT JOIN jardineria.cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-04','Integridad','producto sin categoria',0,
         (SELECT COUNT(*) FROM jardineria.producto p LEFT JOIN jardineria.Categoria_producto c ON c.Id_Categoria = p.Categoria WHERE c.Id_Categoria IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-05','Integridad','cliente con representante inexistente',0,
         (SELECT COUNT(*) FROM jardineria.cliente c LEFT JOIN jardineria.empleado e ON e.ID_empleado = c.ID_empleado_rep_ventas WHERE c.ID_empleado_rep_ventas IS NOT NULL AND e.ID_empleado IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-06','Integridad','empleado sin oficina',0,
         (SELECT COUNT(*) FROM jardineria.empleado e LEFT JOIN jardineria.oficina o ON o.ID_oficina = e.ID_oficina WHERE o.ID_oficina IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-07','Integridad','pago sin cliente',0,
         (SELECT COUNT(*) FROM jardineria.pago g LEFT JOIN jardineria.cliente c ON c.ID_cliente = g.ID_cliente WHERE c.ID_cliente IS NULL),'FALLA'
  -- ---------- COMPLETITUD ----------
  UNION ALL SELECT 'ORI-08','Completitud','cliente sin representante de ventas (necesario para Dim_Empleado)',0,
         (SELECT COUNT(*) FROM jardineria.cliente WHERE ID_empleado_rep_ventas IS NULL),'FALLA'
  UNION ALL SELECT 'ORI-09','Completitud','pedidos sin ninguna linea de detalle (no llegan a Fact_Ventas)',0,
         (SELECT COUNT(*) FROM jardineria.pedido p LEFT JOIN jardineria.detalle_pedido d ON d.ID_pedido = p.ID_pedido WHERE d.ID_pedido IS NULL),'HALLAZGO'
  UNION ALL SELECT 'ORI-10','Completitud','productos sin dimensiones (nulo o vacio)',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE dimensiones IS NULL OR TRIM(dimensiones) = ''),'HALLAZGO'
  UNION ALL SELECT 'ORI-11','Completitud','clientes sin region (nulo o vacio)',0,
         (SELECT COUNT(*) FROM jardineria.cliente WHERE region IS NULL OR TRIM(region) = ''),'HALLAZGO'
  UNION ALL SELECT 'ORI-12','Completitud','pedidos Entregado sin fecha_entrega',0,
         (SELECT COUNT(*) FROM jardineria.pedido WHERE estado = 'Entregado' AND fecha_entrega IS NULL),'HALLAZGO'
  -- ---------- UNICIDAD ----------
  UNION ALL SELECT 'ORI-13','Unicidad','codigos de producto repetidos',0,
         (SELECT COUNT(*) FROM (SELECT CodigoProducto FROM jardineria.producto GROUP BY CodigoProducto HAVING COUNT(*) > 1) x),'FALLA'
  UNION ALL SELECT 'ORI-14','Unicidad','emails de empleado repetidos',0,
         (SELECT COUNT(*) FROM (SELECT LOWER(email) FROM jardineria.empleado GROUP BY LOWER(email) HAVING COUNT(*) > 1) x),'FALLA'
  UNION ALL SELECT 'ORI-15','Unicidad','pares (ID_pedido, numero_linea) repetidos en detalle_pedido',0,
         (SELECT COUNT(*) FROM (SELECT ID_pedido, numero_linea FROM jardineria.detalle_pedido GROUP BY ID_pedido, numero_linea HAVING COUNT(*) > 1) x),'HALLAZGO'
  UNION ALL SELECT 'ORI-16','Unicidad','nombres de producto repetidos (con distinto codigo)',0,
         (SELECT COUNT(*) FROM (SELECT nombre FROM jardineria.producto GROUP BY nombre HAVING COUNT(*) > 1) x),'HALLAZGO'
  -- ---------- VALIDEZ ----------
  UNION ALL SELECT 'ORI-17','Validez','lineas con cantidad <= 0',0,
         (SELECT COUNT(*) FROM jardineria.detalle_pedido WHERE cantidad <= 0),'FALLA'
  UNION ALL SELECT 'ORI-18','Validez','lineas con precio_unidad <= 0',0,
         (SELECT COUNT(*) FROM jardineria.detalle_pedido WHERE precio_unidad <= 0),'FALLA'
  UNION ALL SELECT 'ORI-19','Validez','productos con precio_venta <= 0',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE precio_venta <= 0),'FALLA'
  UNION ALL SELECT 'ORI-20','Validez','productos con precio_proveedor mayor que precio_venta',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE precio_proveedor > precio_venta),'FALLA'
  UNION ALL SELECT 'ORI-21','Validez','productos con stock negativo',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE cantidad_en_stock < 0),'FALLA'
  UNION ALL SELECT 'ORI-22','Validez','clientes con limite_credito nulo o negativo',0,
         (SELECT COUNT(*) FROM jardineria.cliente WHERE limite_credito IS NULL OR limite_credito < 0),'FALLA'
  UNION ALL SELECT 'ORI-23','Validez','estados de pedido fuera del dominio (Entregado, Pendiente, Rechazado)',0,
         (SELECT COUNT(*) FROM jardineria.pedido WHERE estado NOT IN ('Entregado','Pendiente','Rechazado')),'FALLA'
  UNION ALL SELECT 'ORI-24','Validez','emails de empleado sin arroba',0,
         (SELECT COUNT(*) FROM jardineria.empleado WHERE email NOT LIKE '%@%'),'FALLA'
  UNION ALL SELECT 'ORI-25','Validez','pagos con total <= 0',0,
         (SELECT COUNT(*) FROM jardineria.pago WHERE total <= 0),'FALLA'
  -- ---------- CONSISTENCIA ENTRE CAMPOS ----------
  UNION ALL SELECT 'ORI-26','Consistencia','pedidos con fecha_entrega anterior a fecha_pedido',0,
         (SELECT COUNT(*) FROM jardineria.pedido WHERE fecha_entrega < fecha_pedido),'HALLAZGO'
  UNION ALL SELECT 'ORI-27','Consistencia','pedidos con fecha_esperada anterior a fecha_pedido',0,
         (SELECT COUNT(*) FROM jardineria.pedido WHERE fecha_esperada < fecha_pedido),'HALLAZGO'
  -- ---------- CALIDAD DE TEXTO ----------
  UNION ALL SELECT 'ORI-28','Texto','nombres de producto con espacios sobrantes al inicio o al final',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE LENGTH(nombre) <> LENGTH(TRIM(nombre))),'HALLAZGO'
  UNION ALL SELECT 'ORI-29','Texto','productos con codificacion danada (secuencias tipo "Ã" o "Â")',0,
         (SELECT COUNT(*) FROM jardineria.producto WHERE LOCATE(UNHEX('C383'), CAST(nombre AS BINARY)) > 0 OR LOCATE(UNHEX('C382'), CAST(nombre AS BINARY)) > 0),'HALLAZGO'
  UNION ALL SELECT 'ORI-30','Texto','clientes con codificacion danada en nombre o contacto',0,
         (SELECT COUNT(*) FROM jardineria.cliente WHERE LOCATE(UNHEX('C383'), CAST(CONCAT_WS(' ', nombre_cliente, nombre_contacto, apellido_contacto) AS BINARY)) > 0 OR LOCATE(UNHEX('C382'), CAST(CONCAT_WS(' ', nombre_cliente, nombre_contacto, apellido_contacto) AS BINARY)) > 0),'HALLAZGO'
) t
ORDER BY t.id;
