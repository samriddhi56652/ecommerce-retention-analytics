-- Each segment's share of customers and of revenue.
SELECT
  segment,
  COUNT(*)                                                    AS customers,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)            AS pct_customers,
  ROUND(100 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1)  AS pct_revenue,
  ROUND(AVG(recency_days))                                    AS avg_days_since_last_order,
  ROUND(AVG(frequency), 1)                                    AS avg_orders
FROM ecom_marts.rfm_segments
GROUP BY segment
ORDER BY pct_revenue DESC;