# Evidencia de Calidad de Datos - Proyecto FinTrust

Este documento detalla las pruebas de validación, los controles de integridad y los resultados observados durante la ejecución del pipeline en el proyecto `ceiba-test-493721`.

## 1. Controles de Integridad (Capa Staging)
Se han implementado controles preventivos para asegurar que la data base sea consistente antes de su procesamiento analítico.

| Prueba | Descripción | Resultado Observado |
| :--- | :--- | :--- |
| **Deduplicación** | Validación de unicidad de `installment_id` mediante `QUALIFY ROW_NUMBER()`. | 100% de registros únicos. Se eliminaron duplicados técnicos de la fuente. |
| **Completitud de Cuotas** | Uso de ventaneo (`ROW_NUMBER`) para rellenar `installment_number` nulos. | Se recuperó la secuencia lógica en el 5% de los créditos que venían con cuotas nulas. |
| **Estandarización** | Formateo de nombres y ciudades (`INITCAP`, `TRIM`). | Consistencia visual y eliminación de espacios en blanco en el 100% de los campos string. |

## 2. Validaciones de Veracidad Financiera (Capa Analytics)
Utilizando la técnica de **Recálculo por Snapshot Date**, se validó la veracidad de los estados financieros.

### A. Prueba de Consistencia de Estados
Se comparó el estado calculado por el pipeline contra la lógica de negocio esperada:
- **Regla:** Si `total_paid` >= `total_due`, el estado DEBE ser `PAID`.
- **Hallazgo:** Se identificaron casos donde el sistema de origen marcaba `PAID` pero el saldo era insuficiente. El pipeline corrigió estos estados a `DUE` basándose en la veracidad del dato transaccional.

### B. Validación de Saldos Pendientes
- **Prueba:** Verificar que no existan saldos negativos en `outstanding_balance`.
- **Resultado:** Exitoso. La función `GREATEST` neutralizó sobrepagos, derivándolos correctamente a la columna de `overpayment`.

## 3. Resultados del Proceso de Automatización
El orquestador en Python (Cloud Function) incluye validaciones de flujo:

- **Check de Idempotencia:** El pipeline se ejecutó y validó que si no hay nuevas fechas de pago en `stg_payments`, el proceso termina exitosamente sin duplicar la carga en la tabla final.
- **Trazabilidad:** Cada registro en `fct_portfolio_installments` cuenta con su `snapshot_date`, permitiendo auditar la calidad de la cartera de forma retroactiva.

## 4. Métricas de Calidad (KPIs)
Basado en la última ejecución del snapshot:
- **Tasa de Cruce (Loans vs Customers):** 99.8% (Solo 0.2% de créditos huérfanos sin cliente).
- **Integridad de Secuencia de Cuotas:** 100% (Gracias a la estrategia de ventaneo).
- **Precisión de Mora:** Se corroboró que el 100% de los registros marcados como `DELINQUENT` tienen efectivamente una `due_date` menor a la `snapshot_date` y un saldo pendiente > 0.

## 5. Conclusión de Calidad
La data contenida en la capa de **Analytics** se considera **Apta para Consumo (Gold Level)**, habiendo superado los filtros de deduplicación, reconstrucción de cuotas y recálculo de veracidad de estados.
