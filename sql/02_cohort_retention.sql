-- Step 9: cohort retention. Of the customers whose first purchase was in month X,
-- what share bought again 1, 2, 3 ... months later?
CREATE OR REPLACE TABLE ecom_marts.cohort_retention AS
WITH purchases AS (       -- known customers, purchases only (cleaning rules 5 and 6)
  SELECT customer_id, DATE_TRUNC(DATE(invoice_date), MONTH) AS activity_month
  FROM ecom_clean.order_lines
  WHERE NOT is_return AND customer_id IS NOT NULL
),
first_purchase AS (       -- each customer's cohort = month of their first purchase
  SELECT customer_id, MIN(activity_month) AS cohort_month
  FROM purchases
  GROUP BY customer_id
),
activity AS (             -- one row per customer per month they bought anything
  SELECT DISTINCT
    p.customer_id,
    f.cohort_month,
    DATE_DIFF(p.activity_month, f.cohort_month, MONTH) AS month_offset
  FROM purchases AS p
  JOIN first_purchase AS f USING (customer_id)
),
counts AS (
  SELECT cohort_month, month_offset, COUNT(*) AS active_customers
  FROM activity
  GROUP BY cohort_month, month_offset
),
sized AS (                -- cohort size = active customers in month 0
  SELECT *,
    FIRST_VALUE(active_customers) OVER (PARTITION BY cohort_month ORDER BY month_offset) AS cohort_size
  FROM counts
)
SELECT
  cohort_month,
  month_offset,
  DATE_ADD(cohort_month, INTERVAL month_offset MONTH) AS activity_month,
  active_customers,
  cohort_size,
  ROUND(100 * active_customers / cohort_size, 1) AS retention_pct,
  cohort_month = DATE '2009-12-01' AS first_cohort_flag,  -- also holds customers from before the data starts
  DATE_ADD(cohort_month, INTERVAL month_offset MONTH) = DATE '2011-12-01' AS partial_month  -- data ends 9 Dec
FROM sized;

-- Checkpoint: month 0 = 100% for every cohort, no negative offsets,
-- and cohort sizes add up to all known purchasing customers (5,852).
SELECT
  COUNT(DISTINCT cohort_month)                       AS cohorts,
  COUNTIF(month_offset = 0 AND retention_pct != 100) AS cohorts_not_100_at_month0,
  COUNTIF(month_offset < 0)                          AS negative_offsets,
  SUM(IF(month_offset = 0, cohort_size, 0))          AS total_customers
FROM ecom_marts.cohort_retention;