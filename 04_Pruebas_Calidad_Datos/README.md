# Pruebas de calidad de datos

Tres scripts SQL (MariaDB), uno por capa del flujo **origen → staging → Data Mart**. Cada script devuelve una tabla con una fila por prueba:

| Columna | Significado |
|---|---|
| `id` | Código de la prueba (ORI-, STG-, DM-) |
| `dimension` | Dimensión de calidad evaluada |
| `prueba` | Qué se verifica |
| `esperado` / `obtenido` | Valor que debería dar y valor real |
| `resultado` | `OK`, `FALLA` o `HALLAZGO` |

`FALLA` indica una regla que se incumple y debe corregirse. `HALLAZGO` indica un defecto ya conocido del origen que el ETL trata o que se documenta.

## Dimensiones de calidad evaluadas

- **Completitud:** los conteos coinciden entre capas y no faltan datos requeridos.
- **Exactitud:** los totales (unidades, valor de ventas, pagos) son iguales en origen, staging y Data Mart.
- **Integridad referencial:** no hay registros huérfanos en ninguna relación.
- **Unicidad:** no hay llaves repetidas.
- **Validez:** cantidades, precios, estados y fechas están dentro de su dominio.
- **Consistencia:** coherencia entre campos (por ejemplo, fechas de entrega).
- **Limpieza y normalización:** el ETL eliminó espacios sobrantes y texto con codificación dañada, y unificó países y correos.
- **Negocio:** el Data Mart reproduce las respuestas del informe de la Actividad 1.

## Cómo ejecutarlas

Con las tres bases creadas (ver el README principal), abrir cada script en DBeaver y ejecutarlo completo (Ctrl+Alt+Shift+X). Guardar una captura del resultado en `evidencia/`.

## Hallazgos del origen documentados

| Prueba | Hallazgo | Cantidad |
|---|---|---|
| ORI-09 | Pedidos sin ninguna línea de detalle (no llegan a `Fact_Ventas`) | 13 |
| ORI-10 | Productos sin dimensiones | 62 |
| ORI-11 | Clientes sin región | 5 |
| ORI-12 | Pedidos *Entregado* sin fecha de entrega (IDs 24, 64 y 75) | 3 |
| ORI-15 | Pares (`ID_pedido`, `numero_linea`) repetidos en `detalle_pedido` | 15 |
| ORI-16 | Nombres de producto repetidos con distinto código | 41 |
| ORI-26 | Pedidos con fecha de entrega anterior a la del pedido | 3 |
| ORI-27 | Pedidos con fecha esperada anterior a la del pedido | 4 |
| ORI-28 | Nombres de producto con espacios sobrantes (los corrige el ETL) | 47 |
| ORI-29 | Productos con codificación dañada (los corrige el ETL) | 2 |
| ORI-30 | Clientes con codificación dañada (los corrige el ETL) | 1 |
| DM-18 | Pares repetidos heredados que llegan a `Fact_Ventas` | 15 |
