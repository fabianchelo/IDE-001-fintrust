--------------------------------------------------------------------------------
-- CAPA STAGING: LIMPIEZA Y ESTANDARIZACIÓN
--------------------------------------------------------------------------------
-- Creacion de schema staging
CREATE SCHEMA IF NOT EXISTS staging_fintrust;

-- Staging de Clientes: Estandarización de textos y fechas
CREATE OR REPLACE TABLE staging_fintrust.stg_customers
AS
SELECT
  TRIM(customer_id) AS customer_id,
  COALESCE(INITCAP(TRIM(full_name)), 'N/A') AS full_name,
  COALESCE(INITCAP(TRIM(city)), 'UNKNOWN') AS city,
  COALESCE(UPPER(TRIM(segment)), 'UNKNOWN') AS segment,
  COALESCE(monthly_income, 0) AS monthly_income,
  -- Limpieza de fechas: Asegurar que no sean nulas o futuras
  COALESCE(created_at, CURRENT_DATE()) AS created_at
FROM raw_fintrust.customers;

-- Staging de Préstamos: Limpieza de montos, tasas y fechas
CREATE OR REPLACE TABLE staging_fintrust.stg_loans
AS
SELECT
  TRIM(loan_id) AS loan_id,
  TRIM(l.customer_id) AS customer_id,
  COALESCE(origination_date, created_at)
    AS origination_date,  -- En caso null, se consume la fecha de customer
  COALESCE(principal_amount, 0) AS principal_amount,
  CASE
    WHEN annual_rate BETWEEN 0.0 AND 1.0 THEN COALESCE(annual_rate, 0)
    ELSE 0
    END
    AS annual_rate,
  COALESCE(term_months, 0) AS term_months,
  COALESCE(UPPER(TRIM(loan_status)), 'UNKNOWN') AS loan_status,
  COALESCE(UPPER(TRIM(product_type)), 'UNKNOWN') AS product_type
FROM raw_fintrust.loans l
LEFT JOIN raw_fintrust.customers c
  ON l.customer_id = c.customer_id;

-- Staging de Cuotas: Limpieza de fechas de vencimiento
CREATE OR REPLACE TABLE staging_fintrust.stg_installments
AS
SELECT
  TRIM(installment_id) AS installment_id,
  TRIM(loan_id) AS loan_id,
  COALESCE(
    installment_number,
    ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY due_date))
    AS installment_number,  -- En caso de null, se asigna un numero de cuota ordenando por prestamo
  COALESCE(due_date, CURRENT_DATE()) AS due_date,
  COALESCE(principal_due, 0) AS principal_due,
  COALESCE(interest_due, 0) AS interest_due,
  COALESCE(UPPER(TRIM(installment_status)), 'UNKNOWN') AS installment_status
FROM raw_fintrust.installments;

-- Staging de Pagos: Estandarización de fechas de pago y carga
CREATE OR REPLACE TABLE staging_fintrust.stg_payments
AS
SELECT
  TRIM(payment_id) AS payment_id,
  TRIM(loan_id) AS loan_id,
  TRIM(installment_id) AS installment_id,
  COALESCE(payment_date, DATE(loaded_at))
    AS payment_date,  -- loaded_at a fecha de carga si no hay fecha de pago
  COALESCE(payment_amount, 0) AS payment_amount,
  COALESCE(UPPER(TRIM(payment_channel)), 'UNKNOWN') AS payment_channel,
  COALESCE(UPPER(TRIM(payment_status)), 'UNKNOWN') AS payment_status,
  COALESCE(loaded_at, CURRENT_TIMESTAMP()) AS loaded_at
FROM raw_fintrust.payments;

