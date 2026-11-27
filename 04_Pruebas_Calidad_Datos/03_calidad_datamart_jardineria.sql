-- =====================================================================
-- PRUEBAS DE CALIDAD DE DATOS - CAPA 3: DATA MART (datamart_jardineria)
-- Verifica la carga staging -> modelo estrella y la efectividad de las
-- transformaciones del ETL. Motor: MariaDB.
-- resultado: OK | FALLA | HALLAZGO (heredado del origen y documentado)
-- =====================================================================
SELECT t.id, t.dimension, t.prueba, t.esperado, t.obtenido,
       CASE WHEN t.obtenido = t.esperado THEN 'OK' ELSE t.si_difiere END AS resultado
FROM (
  -- ---------- COMPLETITUD: staging = data mart ----------
  SELECT 'DM-01' AS id, 'Completitud' AS dimension, 'dim_tiempo: fechas distintas de pedido vs filas' AS prueba,
         (SELECT COUNT(DISTINCT fecha_pedido) FROM staging_jardineria.stg_pedido) AS esperado,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_tiempo) AS obtenido, 'FALLA' AS si_difiere
  UNION ALL SELECT 'DM-02','Completitud','dim_producto: filas staging vs data mart',
         (SELECT COUNT(*) FROM staging_jardineria.stg_producto),(SELECT COUNT(*) FROM datamart_jardineria.dim_producto),'FALLA'
  UNION ALL SELECT 'DM-03','Completitud','dim_cliente: filas staging vs data mart',
         (SELECT COUNT(*) FROM staging_jardineria.stg_cliente),(SELECT COUNT(*) FROM datamart_jardineria.dim_cliente),'FALLA'
  UNION ALL SELECT 'DM-04','Completitud','dim_empleado (sin el miembro Desconocido): staging vs data mart',
         (SELECT COUNT(*) FROM staging_jardineria.stg_empleado),(SELECT COUNT(*) FROM datamart_jardineria.dim_empleado WHERE SK_Empleado <> -1),'FALLA'
  UNION ALL SELECT 'DM-05','Completitud','fact_ventas: lineas de pedido staging vs data mart',
         (SELECT COUNT(*) FROM staging_jardineria.stg_detalle_pedido),(SELECT COUNT(*) FROM datamart_jardineria.fact_ventas),'FALLA'
  UNION ALL SELECT 'DM-06','Completitud','existe el miembro Desconocido (SK = -1) en dim_empleado',1,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_empleado WHERE SK_Empleado = -1),'FALLA'
  UNION ALL SELECT 'DM-07','Completitud','pedidos distintos en la tabla de hechos = pedidos del origen con detalle',
         (SELECT COUNT(DISTINCT ID_pedido) FROM jardineria.detalle_pedido),(SELECT COUNT(DISTINCT ID_pedido) FROM datamart_jardineria.fact_ventas),'FALLA'
  -- ---------- EXACTITUD: control de totales origen = data mart ----------
  UNION ALL SELECT 'DM-08','Exactitud','unidades vendidas: origen vs fact_ventas',
         (SELECT SUM(cantidad) FROM jardineria.detalle_pedido),(SELECT SUM(cantidad) FROM datamart_jardineria.fact_ventas),'FALLA'
  UNION ALL SELECT 'DM-09','Exactitud','valor de ventas: origen vs fact_ventas',
         (SELECT ROUND(SUM(cantidad * precio_unidad), 2) FROM jardineria.detalle_pedido),
         (SELECT ROUND(SUM(valor_venta), 2) FROM datamart_jardineria.fact_ventas),'FALLA'
  UNION ALL SELECT 'DM-10','Exactitud','filas donde valor_venta <> cantidad x precio_unidad',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas WHERE ABS(valor_venta - cantidad * precio_unidad) > 0.005),'FALLA'
  -- ---------- INTEGRIDAD REFERENCIAL ----------
  UNION ALL SELECT 'DM-11','Integridad','ventas sin dim_tiempo',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas f LEFT JOIN datamart_jardineria.dim_tiempo d ON d.SK_Tiempo = f.SK_Tiempo WHERE d.SK_Tiempo IS NULL),'FALLA'
  UNION ALL SELECT 'DM-12','Integridad','ventas sin dim_producto',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas f LEFT JOIN datamart_jardineria.dim_producto d ON d.SK_Producto = f.SK_Producto WHERE d.SK_Producto IS NULL),'FALLA'
  UNION ALL SELECT 'DM-13','Integridad','ventas sin dim_cliente',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas f LEFT JOIN datamart_jardineria.dim_cliente d ON d.SK_Cliente = f.SK_Cliente WHERE d.SK_Cliente IS NULL),'FALLA'
  UNION ALL SELECT 'DM-14','Integridad','ventas sin dim_empleado',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas f LEFT JOIN datamart_jardineria.dim_empleado d ON d.SK_Empleado = f.SK_Empleado WHERE d.SK_Empleado IS NULL),'FALLA'
  UNION ALL SELECT 'DM-15','Integridad','ventas asignadas al miembro Desconocido de empleado',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas WHERE SK_Empleado = -1),'FALLA'
  -- ---------- UNICIDAD ----------
  UNION ALL SELECT 'DM-16','Unicidad','ID_detalle_pedido repetido en fact_ventas',0,
         (SELECT COUNT(*) FROM (SELECT ID_detalle_pedido FROM datamart_jardineria.fact_ventas GROUP BY ID_detalle_pedido HAVING COUNT(*) > 1) x),'FALLA'
  UNION ALL SELECT 'DM-17','Unicidad','llaves de negocio repetidas en las dimensiones (producto, cliente, empleado, fecha)',0,
         (SELECT COUNT(*) FROM (SELECT ID_producto FROM datamart_jardineria.dim_producto GROUP BY ID_producto HAVING COUNT(*) > 1) a)
       + (SELECT COUNT(*) FROM (SELECT ID_cliente FROM datamart_jardineria.dim_cliente GROUP BY ID_cliente HAVING COUNT(*) > 1) b)
       + (SELECT COUNT(*) FROM (SELECT ID_empleado FROM datamart_jardineria.dim_empleado GROUP BY ID_empleado HAVING COUNT(*) > 1) c)
       + (SELECT COUNT(*) FROM (SELECT fecha FROM datamart_jardineria.dim_tiempo GROUP BY fecha HAVING COUNT(*) > 1) d),'FALLA'
  UNION ALL SELECT 'DM-18','Unicidad','pares (ID_pedido, numero_linea) repetidos en fact_ventas (heredado del origen)',0,
         (SELECT COUNT(*) FROM (SELECT ID_pedido, numero_linea FROM datamart_jardineria.fact_ventas GROUP BY ID_pedido, numero_linea HAVING COUNT(*) > 1) x),'HALLAZGO'
  -- ---------- VALIDEZ ----------
  UNION ALL SELECT 'DM-19','Validez','ventas con cantidad <= 0 o precio_unidad <= 0',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas WHERE cantidad <= 0 OR precio_unidad <= 0),'FALLA'
  UNION ALL SELECT 'DM-20','Validez','estados de pedido fuera del dominio',0,
         (SELECT COUNT(*) FROM datamart_jardineria.fact_ventas WHERE estado_pedido NOT IN ('Entregado','Pendiente','Rechazado')),'FALLA'
  UNION ALL SELECT 'DM-21','Validez','dim_tiempo: SK_Tiempo distinto de anio*10000 + mes*100 + dia',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_tiempo WHERE SK_Tiempo <> anio * 10000 + mes * 100 + dia),'FALLA'
  UNION ALL SELECT 'DM-22','Validez','dim_tiempo: semestre o trimestre inconsistentes con el mes',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_tiempo
           WHERE semestre <> CASE WHEN mes <= 6 THEN 1 ELSE 2 END
              OR trimestre <> CASE WHEN mes <= 3 THEN 1 WHEN mes <= 6 THEN 2 WHEN mes <= 9 THEN 3 ELSE 4 END),'FALLA'
  UNION ALL SELECT 'DM-23','Validez','dim_tiempo: anio, mes o dia distintos de los de la fecha',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_tiempo
           WHERE anio <> CAST(SUBSTR(fecha, 1, 4) AS SIGNED)
              OR mes  <> CAST(SUBSTR(fecha, 6, 2) AS SIGNED)
              OR dia  <> CAST(SUBSTR(fecha, 9, 2) AS SIGNED)),'FALLA'
  -- ---------- EFECTIVIDAD DE LAS TRANSFORMACIONES DEL ETL ----------
  UNION ALL SELECT 'DM-24','Limpieza','nombres de producto con espacios sobrantes en el data mart',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_producto WHERE LENGTH(nombre_producto) <> LENGTH(TRIM(nombre_producto))),'FALLA'
  UNION ALL SELECT 'DM-25','Limpieza','textos con codificacion danada que sobreviven en el data mart',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_producto WHERE LOCATE(UNHEX('C383'), CAST(nombre_producto AS BINARY)) > 0 OR LOCATE(UNHEX('C382'), CAST(nombre_producto AS BINARY)) > 0)
       + (SELECT COUNT(*) FROM datamart_jardineria.dim_cliente WHERE LOCATE(UNHEX('C383'), CAST(CONCAT_WS(' ', nombre_cliente, nombre_contacto, apellido_contacto) AS BINARY)) > 0 OR LOCATE(UNHEX('C382'), CAST(CONCAT_WS(' ', nombre_cliente, nombre_contacto, apellido_contacto) AS BINARY)) > 0),'FALLA'
  UNION ALL SELECT 'DM-26','Normalizacion','paises de oficina fuera de la lista en ingles (USA, Spain, United Kingdom, France, Japan, Australia)',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_empleado WHERE SK_Empleado <> -1 AND oficina_pais NOT IN ('USA','Spain','United Kingdom','France','Japan','Australia')),'FALLA'
  UNION ALL SELECT 'DM-27','Normalizacion','emails que no estan en minuscula (sin contar el miembro Desconocido)',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_empleado WHERE SK_Empleado <> -1 AND email <> LOWER(email)),'FALLA'
  UNION ALL SELECT 'DM-28','Valores por defecto','productos con dimensiones = "Sin dato" igual a los nulos del origen',
         (SELECT COUNT(*) FROM jardineria.producto WHERE dimensiones IS NULL OR TRIM(dimensiones) = ''),
         (SELECT COUNT(*) FROM datamart_jardineria.dim_producto WHERE dimensiones = 'Sin dato'),'FALLA'
  UNION ALL SELECT 'DM-29','Valores por defecto','clientes con region = "Sin región" igual a los nulos del origen',
         (SELECT COUNT(*) FROM jardineria.cliente WHERE region IS NULL OR TRIM(region) = ''),
         (SELECT COUNT(*) FROM datamart_jardineria.dim_cliente WHERE region LIKE 'Sin reg%'),'FALLA'
  UNION ALL SELECT 'DM-30','Completitud','textos vacios en las dimensiones (nombre_producto, nombre_cliente, nombre_completo)',0,
         (SELECT COUNT(*) FROM datamart_jardineria.dim_producto WHERE TRIM(nombre_producto) = '')
       + (SELECT COUNT(*) FROM datamart_jardineria.dim_cliente WHERE TRIM(nombre_cliente) = '')
       + (SELECT COUNT(*) FROM datamart_jardineria.dim_empleado WHERE TRIM(nombre_completo) = ''),'FALLA'
  -- ---------- COHERENCIA CON LAS RESPUESTAS DEL NEGOCIO (Actividad 1) ----------
  UNION ALL SELECT 'DM-31','Negocio','unidades del producto mas vendido (informe AE1: Thymus Vulgaris, 961)',961,
         (SELECT MAX(u) FROM (SELECT SUM(cantidad) AS u FROM datamart_jardineria.fact_ventas GROUP BY SK_Producto) x),'FALLA'
  UNION ALL SELECT 'DM-32','Negocio','productos de la categoria con mas productos (informe AE1: Ornamentales, 154)',154,
         (SELECT MAX(n) FROM (SELECT COUNT(*) AS n FROM datamart_jardineria.dim_producto GROUP BY ID_categoria) x),'FALLA'
  UNION ALL SELECT 'DM-33','Negocio','anio con mayor valor de venta (informe AE1: 2008)',2008,
         (SELECT anio FROM (SELECT t.anio, SUM(f.valor_venta) AS v FROM datamart_jardineria.fact_ventas f JOIN datamart_jardineria.dim_tiempo t ON t.SK_Tiempo = f.SK_Tiempo GROUP BY t.anio ORDER BY v DESC LIMIT 1) x),'FALLA'
) t
ORDER BY t.id;
