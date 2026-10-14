-- Step 7: recompute the Step 6 pandas totals in SQL; every number must match.
SELECT
  COUNT(*)                                             AS clean_rows,
  COUNTIF(is_return)                                   AS return_rows,
  ROUND(SUM(IF(NOT is_return, revenue, 0)), 2)         AS gross_revenue,
  ROUND(SUM(IF(is_return, revenue, 0)), 2)             AS returns_value,
  ROUND(SUM(revenue), 2)                               AS net_revenue,
  COUNT(DISTINCT IF(NOT is_return, invoice, NULL))     AS orders,
  COUNT(DISTINCT IF(NOT is_return, customer_id, NULL)) AS customers,
  COUNTIF(customer_id IS NULL)                         AS rows_no_customer
FROM ecom_clean.order_lines;