-- Step 5a: count each data problem in the raw table (one row per check).
WITH r AS (SELECT * FROM ecom_raw.online_retail)
SELECT check_name, value FROM (
  SELECT 1 AS ord, 'total rows' AS check_name, FORMAT("%'d", COUNT(*)) AS value FROM r
  UNION ALL SELECT 2, 'date range', CONCAT(CAST(DATE(MIN(invoice_date)) AS STRING), ' to ', CAST(DATE(MAX(invoice_date)) AS STRING)) FROM r
  UNION ALL SELECT 3, 'missing customer_id', FORMAT("%'d (%.1f%%)", COUNTIF(customer_id IS NULL), 100 * COUNTIF(customer_id IS NULL) / COUNT(*)) FROM r
  UNION ALL SELECT 4, 'cancelled invoices (start with C)', FORMAT("%'d", COUNTIF(STARTS_WITH(invoice, 'C'))) FROM r
  UNION ALL SELECT 5, 'other non-numeric invoices', FORMAT("%'d", COUNTIF(NOT STARTS_WITH(invoice, 'C') AND NOT REGEXP_CONTAINS(invoice, r'^\d+$'))) FROM r
  UNION ALL SELECT 6, 'quantity <= 0, not cancelled', FORMAT("%'d", COUNTIF(quantity <= 0 AND NOT STARTS_WITH(invoice, 'C'))) FROM r
  UNION ALL SELECT 7, 'price = 0', FORMAT("%'d", COUNTIF(price = 0)) FROM r
  UNION ALL SELECT 8, 'price < 0', FORMAT("%'d", COUNTIF(price < 0)) FROM r
  UNION ALL SELECT 9, 'stock code not starting with 5 digits', FORMAT("%'d", COUNTIF(NOT REGEXP_CONTAINS(stock_code, r'^\d{5}'))) FROM r
  UNION ALL SELECT 10, 'exact duplicate rows (extra copies)', FORMAT("%'d", COUNT(*) - COUNT(DISTINCT TO_JSON_STRING(r))) FROM r
  UNION ALL SELECT 11, 'distinct customers', FORMAT("%'d", COUNT(DISTINCT customer_id)) FROM r
  UNION ALL SELECT 12, 'distinct countries', FORMAT("%'d", COUNT(DISTINCT country)) FROM r
)
ORDER BY ord;