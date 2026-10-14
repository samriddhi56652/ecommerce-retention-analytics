-- Step 8: monthly KPIs. Revenue, orders, customers, AOV, growth and running total.
CREATE OR REPLACE TABLE ecom_marts.monthly_kpis AS
WITH monthly AS (
  SELECT
    DATE_TRUNC(DATE(invoice_date), MONTH)                AS month,
    SUM(IF(NOT is_return, revenue, 0))                   AS gross_revenue,
    SUM(IF(is_return, revenue, 0))                       AS returns_value,
    SUM(revenue)                                         AS net_revenue,
    COUNT(DISTINCT IF(NOT is_return, invoice, NULL))     AS orders,
    COUNT(DISTINCT IF(NOT is_return, customer_id, NULL)) AS customers
  FROM ecom_clean.order_lines
  GROUP BY month
)
SELECT
  month,
  ROUND(gross_revenue, 2)                     AS gross_revenue,
  ROUND(returns_value, 2)                     AS returns_value,
  ROUND(net_revenue, 2)                       AS net_revenue,
  orders,
  customers,
  ROUND(SAFE_DIVIDE(gross_revenue, orders), 2) AS aov,   -- order size at checkout
  ROUND(100 * SAFE_DIVIDE(net_revenue - LAG(net_revenue) OVER (ORDER BY month),
                          LAG(net_revenue) OVER (ORDER BY month)), 1)      AS mom_growth_pct,
  ROUND(100 * SAFE_DIVIDE(net_revenue - LAG(net_revenue, 12) OVER (ORDER BY month),
                          LAG(net_revenue, 12) OVER (ORDER BY month)), 1)  AS yoy_growth_pct,
  ROUND(SUM(net_revenue) OVER (ORDER BY month), 2)                         AS running_net_revenue,
  month = DATE '2011-12-01'                    AS partial_month          -- data ends 9 Dec
FROM monthly;

-- Checkpoint: 25 months; monthly totals add back up to the Step 7 totals.
SELECT
  COUNT(*)                                 AS months,
  ROUND(SUM(net_revenue), 2)               AS total_net_revenue,   -- expect 18,927,399.07
  SUM(orders)                              AS total_orders,        -- expect 39,516
  COUNTIF(mom_growth_pct IS NULL)          AS months_without_mom,  -- expect 1 (the first)
  ROUND(SUM(gross_revenue) / SUM(orders), 2) AS overall_aov        -- expect 497.11
FROM ecom_marts.monthly_kpis;