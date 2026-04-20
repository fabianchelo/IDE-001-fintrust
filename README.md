# IDE-001-fintrust: Análisis de Cartera de Créditos

## Contexto del Proyecto
Este proyecto implementa el pipeline de datos para **FinTrust**, enfocado en el análisis de comportamiento de pagos y salud de la cartera de créditos. El objetivo principal es transformar datos crudos de préstamos, clientes e instalaciones en un tablón analítico (`fct_portfolio_installments`) que permita calcular métricas de mora y recaudo.

## Estructura de Datos (BigQuery)
- **raw_fintrust:** Datos de origen (ingesta inicial).
- **staging_fintrust:** Limpieza y estandarización de tipos de datos.
- **analytics_fintrust:** Capa semántica con el tablón final particionado por `snapshot_date`.

## Instrucciones de Ejecución
1. **Ingesta:** Se ejecutan los scripts `Creacion_tablas.sql` para la creacion de los schemas y `Datos_de_muestra.sql` para alimentar las tablas
1. **Limpieza:** Ejecutar el script `limpieza_y_estandarizacion.sql` para poblar las tablas de `staging`.
2. **Transformación Core:** Ejecutar la consulta `dm_tablon_final.sql` para actualizar `fct_portfolio_installments`.
3. **Reportabilidad:** Las consultas de métricas clave (Deterioro temprano, Saldo vencido) consumen directamente de la capa `analytics` los scripts son los siguientes  `Desembolso_por_día_ciudad.sql`, `Saldo_vigente_vs_vencido_segmento.sql`, `Porcentaje_recaudo_en_mora.sql` y `Porcentaje_recaudo_en_mora.sql`.

## Decisiones Clave
- **Limpieza:** Limpieza preventiva en insumos, se realizan validaciones de null en campos que en la muestra estan corretos en caso de posteriores fallos.
- **Granularidad:** El tablón final se define a nivel de cuota (`installment_id`) por cada fecha de corte (`snapshot_date`).
- **Particionamiento:** Se utiliza `snapshot_date` como columna de partición para optimizar costos de consulta en análisis históricos.

## Arquitectura de Automatización
El proceso de actualización está automatizado mediante una **Cloud Function (v2)** en Python que actúa como orquestador ligero:
1. **Validación de Frescura:** El script verifica si existen nuevos registros en `stg_payments` que no hayan sido procesados en el último snapshot.
2. **Transformación Condicional:** Solo si hay data nueva, se ejecuta el `INSERT` en BigQuery.
3. **Programación:** Controlado por **Cloud Scheduler** para ejecuciones diarias a las 06:00 AM.

## Instrucciones de Ejecución (Despliegue)
Para desplegar el orquestador:
```bash
gcloud functions deploy fintrust-analytics-refresher \
    --gen2 --runtime=python310 --region=us-central1 \
    --entry-point=run_fintrust_pipeline --trigger-http
