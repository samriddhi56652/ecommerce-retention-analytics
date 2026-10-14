-- Average retention N months after first purchase, weighted by cohort size.
-- Excludes the Dec-2009 cohort (it mixes in older customers) and the partial Dec-2011 month.
SELECT
  month_offset,
  COUNT(*)                                               AS cohorts_measured,
  ROUND(100 * SUM(active_customers) / SUM(cohort_size), 1) AS avg_retention_pct
FROM ecom_marts.cohort_retention
WHERE NOT first_cohort_flag AND NOT partial_month AND month_offset IN (1, 2, 3, 6, 12)
GROUP BY month_offset
ORDER BY month_offset;