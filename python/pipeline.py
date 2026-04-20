import functions_framework
from google.cloud import bigquery

@functions_framework.http
def run_fintrust_pipeline(request):
    # Parámetros de configuración
    project_id = "ceiba-test-493721"
    client = bigquery.Client(project=project_id)

    # 1. Validación preventiva: ¿Hay datos nuevos en staging_fintrust.stg_payments?
    # Comparamos la fecha de pagos contra el último snapshot procesado
    check_sql = f"""
    SELECT 
        (SELECT MAX(payment_date) FROM `{project_id}.staging_fintrust.stg_payments`) > 
        (SELECT COALESCE(MAX(snapshot_date), '1900-01-01') FROM `{project_id}.analytics_fintrust.fct_portfolio_installments`)
        as has_new_data
    """
    
    check_job = client.query(check_sql)
    results = check_job.result()
    has_new_data = next(results).has_new_data

    if not has_new_data:
        return "No se detectó nueva data en staging. Proceso omitido para optimizar costos.", 200

    # 2. Si hay nueva data, ejecutamos la transformación con el recálculo de veracidad de estados
    sql_transform = f"""
    INSERT INTO `{project_id}.analytics_fintrust.fct_portfolio_installments`
    WITH payments_agg AS (
        SELECT
            installment_id,
            SUM(payment_amount) AS total_paid,
            MAX(payment_date) AS last_payment_date
        FROM `{project_id}.staging_fintrust.stg_payments`
        GROUP BY installment_id
    ),
    base AS (
        SELECT
            l.loan_id,
            i.installment_id,
            i.principal_due,
            i.interest_due,
            i.due_date,
            COALESCE(p.total_paid, 0) AS total_paid,
            CURRENT_DATE() AS snapshot_date
        FROM `{project_id}.staging_fintrust.stg_loans` l
        JOIN `{project_id}.staging_fintrust.stg_installments` i ON l.loan_id = i.loan_id
        LEFT JOIN payments_agg p ON i.installment_id = p.installment_id
    )
    SELECT 
        *,
        -- Recálculo de veracidad de estado basado en snapshot_date
        CASE 
            WHEN total_paid >= (principal_due + interest_due) THEN 'PAID'
            WHEN due_date < snapshot_date THEN 'DELINQUENT'
            ELSE 'DUE'
        END AS installment_status_calc,
        -- Control de saldos negativos
        GREATEST(principal_due + interest_due - total_paid, 0) AS outstanding_balance
    FROM base
    """

    try:
        client.query(sql_transform).result()
        return "Actualización exitosa: Nueva data de FinTrust procesada correctamente.", 200
    except Exception as e:
        return f"Error en la transformación de BigQuery: {str(e)}", 500
