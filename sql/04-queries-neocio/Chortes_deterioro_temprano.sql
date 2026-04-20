SELECT
    cohort,

    COUNT(DISTINCT loan_id) AS total_loans,

    COUNT(DISTINCT CASE 
        WHEN installment_number <= 2 
             AND is_delinquent = 1 
        THEN loan_id 
    END) AS loans_con_mora_temprana,

    SAFE_DIVIDE(
        COUNT(DISTINCT CASE 
            WHEN installment_number <= 2 
                 AND is_delinquent = 1 
            THEN loan_id 
        END),
        COUNT(DISTINCT loan_id)
    ) AS pct_deterioro_temprano

FROM analytics_fintrust.fct_portfolio_installments
GROUP BY cohort
ORDER BY pct_deterioro_temprano DESC;