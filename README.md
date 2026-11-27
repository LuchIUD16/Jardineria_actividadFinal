# Jardinería: del sistema transaccional al Data Mart

Proyecto integrador de **Bases de datos II** (Ingeniería de Software y Datos, IU Digital).
Reúne todas las actividades desarrolladas sobre la base de datos *Jardinería*: modelo estrella, staging, ETL, Data Mart y pruebas de calidad de datos.

- **Autora:** Luissana Garcia Quiñonez
- **Docente:** Carolina Marquez Narvaez
- **Motor de base de datos:** MariaDB (cliente DBeaver)

## Estructura del repositorio

```
.
├── 01_AE1_Modelo_Estrella/      Actividad 1: informe del modelo estrella (PDF)
├── 02_AE2_Staging/              Actividad 2: base de datos Staging
│   ├── informe/                 Informe en PDF
│   ├── scripts/                 Creación de Jardinería y del Staging
│   ├── respaldos/               BK de jardineria y staging_jardineria
│   └── evidencia/               Capturas de pantalla
├── 03_AE3_DataMart/             Actividad 3: ETL y Data Mart
│   ├── informe/                 Informe en PDF
│   ├── scripts/                 Jardineria, Staging y ETL_DataMart_Jardineria
│   ├── respaldos/               BK de las 3 bases y BK_Jardineria.bat
│   ├── diagrama/                Diagrama del Data Mart
│   └── evidencia/               Capturas de pantalla
└── 04_Pruebas_Calidad_Datos/    Evidencia 4: pruebas de calidad de datos
    ├── 01_calidad_origen_jardineria.sql
    ├── 02_calidad_staging_jardineria.sql
    ├── 03_calidad_datamart_jardineria.sql
    ├── evidencia/               Capturas de la ejecución de las pruebas
    └── README.md                Qué mide cada prueba y cómo leer los resultados
```

Los scripts de creación de `Jardineria` y `Staging` de las actividades 2 y 3 son idénticos; se conservan en ambas carpetas para que cada actividad quede completa.

## Cómo reproducir todo (orden de ejecución)

1. `03_AE3_DataMart/scripts/Jardineria.sql` crea y carga la base de origen `jardineria`.
2. `03_AE3_DataMart/scripts/Staging_Jardineria.sql` crea y carga `staging_jardineria`.
3. `03_AE3_DataMart/scripts/ETL_DataMart_Jardineria.sql` transforma y carga `datamart_jardineria`.
4. `04_Pruebas_Calidad_Datos/01_…`, `02_…` y `03_…` ejecutan las pruebas de calidad de cada capa.

## Modelo estrella

Tabla de hechos `Fact_Ventas` (una fila por línea de pedido) y cuatro dimensiones: `Dim_Tiempo`, `Dim_Producto`, `Dim_Cliente` y `Dim_Empleado`.
