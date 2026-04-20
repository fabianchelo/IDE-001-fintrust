-- =========================================
-- Parámetro de fecha de corte
-- =========================================
DECLARE snapshot_date DATE DEFAULT DATE '2025-04-10';

-- =========================================
-- Recrear tabla (cambio de esquema)
-- =========================================

CREATE TABLE IF NOT EXISTS analytics_fintrust.fct_portfolio_installments (
    snapshot_date DATE,

    loan_id STRING,
    customer_id STRING,
    city STRING,
    segment STRING,
    cohort DATE,
    origination_date DATE,

    installment_id STRING,
    installment_number INT64,
    due_date DATE,

    principal_due FLOAT64,
    interest_due FLOAT64,
    total_paid FLOAT64,
    last_payment_date DATE,   -- ✅ nuevo campo

    outstanding_balance FLOAT64,
    overpayment FLOAT64,

    installment_status_calc STRING,

    is_delinquent INT64,
    is_partial_payment INT64
)
PARTITION BY snapshot_date;

-- =========================================
-- Insertar datos
-- =========================================
INSERT INTO analytics_fintrust.fct_portfolio_installments

WITH payments_agg AS (
    SELECT
        installment_id,
        SUM(payment_amount) AS total_paid,
        MAX(payment_date) AS last_payment_date   -- ✅ se calcula aquí
    FROM staging_fintrust.stg_payments
    WHERE payment_status = 'CONFIRMED'
    GROUP BY installment_id
),

base AS (
    SELECT
        l.loan_id,
        l.customer_id,
        c.city,
        c.segment,
        l.origination_date,
        DATE_TRUNC(l.origination_date, MONTH) AS cohort,

        i.installment_id,
        i.installment_number,
        i.due_date,
        i.principal_due,
        i.interest_due,

        COALESCE(p.total_paid, 0) AS total_paid,
        p.last_payment_date        -- ✅ se trae al base

    FROM staging_fintrust.stg_loans l
    LEFT JOIN staging_fintrust.stg_customers c 
        ON l.customer_id = c.customer_id
    LEFT JOIN staging_fintrust.stg_installments i 
        ON l.loan_id = i.loan_id
    LEFT JOIN payments_agg p 
        ON i.installment_id = p.installment_id
)

SELECT
    snapshot_date,

    loan_id,
    customer_id,
    city,
    segment,
    cohort,
    origination_date,

    installment_id,
    installment_number,
    due_date,

    principal_due,
    interest_due,
    total_paid,
    last_payment_date,  -- ✅ ahora sí existe en la tabla final

    -- saldo corregido
    GREATEST(principal_due + interest_due - total_paid, 0) AS outstanding_balance,

    -- sobrepago
    CASE 
        WHEN total_paid > (principal_due + interest_due)
        THEN total_paid - (principal_due + interest_due)
        ELSE 0
    END AS overpayment,

    -- estado
    CASE 
        WHEN total_paid >= (principal_due + interest_due) THEN 'PAID'
        WHEN due_date < snapshot_date THEN 'DELINQUENT'
        ELSE 'DUE'
    END AS installment_status_calc,

    -- flags
    CASE 
        WHEN due_date < snapshot_date 
             AND total_paid < (principal_due + interest_due)
        THEN 1 ELSE 0 END AS is_delinquent,

    CASE 
        WHEN total_paid > 0 
             AND total_paid < (principal_due + interest_due)
        THEN 1 ELSE 0 END AS is_partial_payment

FROM base;