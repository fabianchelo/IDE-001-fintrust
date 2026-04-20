SELECT
    segment,
    SUM(CASE WHEN is_delinquent = 0 THEN outstanding_balance END) AS vigente,
    SUM(CASE WHEN is_delinquent = 1 THEN outstanding_balance END) AS vencido
FROM analytics_fintrust.fct_portfolio_installments
GROUP BY segment;