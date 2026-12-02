-- Step 8b: why did order value rise? AOV = price per item x items per order.
-- Full years only (Dec-Nov), purchases only (returns excluded), same as monthly_kpis.aov.
WITH lines AS (
  SELECT
    IF(DATE(invoice_date) < DATE '2010-12-01', 'Y1', 'Y2') AS year,  -- Y1 = Dec 2009-Nov 2010
    invoice, quantity, revenue
  FROM ecom_clean.order_lines
  WHERE NOT is_return
    AND DATE(invoice_date) < DATE '2011-12-01'                      -- drop partial Dec 2011
),
yearly AS (
  SELECT
    year,
    SUM(revenue)            AS revenue,
    COUNT(DISTINCT invoice) AS orders,
    SUM(quantity)           AS units,
    COUNT(*)                AS order_lines
  FROM lines
  GROUP BY year
)
SELECT
  year,
  ROUND(revenue, 2)               AS revenue,
  orders,
  units,
  ROUND(revenue / orders, 2)      AS aov,
  ROUND(revenue / units, 3)       AS price_per_item,
  ROUND(units / orders, 1)        AS items_per_order,
  ROUND(order_lines / orders, 1)  AS lines_per_order,
  ROUND(100 * ((revenue / orders) / LAG(revenue / orders) OVER (ORDER BY year) - 1), 1)           AS aov_chg_pct,
  ROUND(100 * ((revenue / units) / LAG(revenue / units) OVER (ORDER BY year) - 1), 1)             AS price_chg_pct,
  ROUND(100 * ((units / orders) / LAG(units / orders) OVER (ORDER BY year) - 1), 1)               AS items_chg_pct,
  ROUND(100 * ((order_lines / orders) / LAG(order_lines / orders) OVER (ORDER BY year) - 1), 1)   AS lines_chg_pct
FROM yearly
ORDER BY year;
