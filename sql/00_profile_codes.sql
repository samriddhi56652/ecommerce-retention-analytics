-- Step 5b: which stock codes don't look like products (products start with 5 digits)?
SELECT stock_code,
       ANY_VALUE(description) AS example_description,
       COUNT(*) AS row_count,
       ROUND(SUM(quantity * price), 2) AS total_value
FROM ecom_raw.online_retail
WHERE NOT REGEXP_CONTAINS(stock_code, r'^\d{5}')
GROUP BY stock_code
ORDER BY row_count DESC
LIMIT 40;