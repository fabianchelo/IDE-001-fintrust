SELECT
    SUM(total_paid) AS recaudo_total,

    SUM(CASE 
        WHEN due_date < last_payment_date 
        THEN total_paid END) AS recaudo_mora

FROM analytics_fintrust.fct_portfolio_installments
WHERE last_payment_date = CURRENT_DATE;