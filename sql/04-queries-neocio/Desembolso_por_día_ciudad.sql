SELECT
    origination_date,
    city,
    SUM(principal_due) -- o principal_amount si lo agregas
FROM analytics_fintrust.fct_portfolio_installments
GROUP BY 1,2;