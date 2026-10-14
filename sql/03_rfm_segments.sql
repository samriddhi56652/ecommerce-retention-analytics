-- Step 10: RFM. Score each customer 1-5 on Recency, Frequency and Monetary value,
-- then label a segment. Reference date = the day after the last order in the data.
CREATE OR REPLACE TABLE ecom_marts.rfm_segments AS
WITH customer_stats AS (
  SELECT
    customer_id,
    DATE_DIFF(DATE '2011-12-10', DATE(MAX(IF(NOT is_return, invoice_date, NULL))), DAY) AS recency_days,
    COUNT(DISTINCT IF(NOT is_return, invoice, NULL)) AS frequency,   -- purchase orders
    ROUND(SUM(revenue), 2) AS monetary                               -- net of returns
  FROM ecom_clean.order_lines
  WHERE customer_id IS NOT NULL
  GROUP BY customer_id
  HAVING COUNTIF(NOT is_return) > 0          -- at least one real purchase
),
scored AS (
  SELECT *,
    NTILE(5) OVER (ORDER BY recency_days DESC, customer_id) AS r_score,  -- most recent = 5
        CASE                                                    -- fixed thresholds: NTILE split identical
      WHEN frequency = 1 THEN 1                             -- order counts across scores (see notes)
      WHEN frequency = 2 THEN 2
      WHEN frequency <= 4 THEN 3
      WHEN frequency <= 9 THEN 4
      ELSE 5
    END AS f_score,
    NTILE(5) OVER (ORDER BY monetary, customer_id)          AS m_score   -- biggest spend = 5
  FROM customer_stats
)
SELECT *,
  CASE
    WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
    WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal'
    WHEN r_score >= 4 AND f_score <= 2 THEN 'New / Promising'
    WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
    WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost'
    ELSE 'Needs Attention'
  END AS segment
FROM scored;

-- Checkpoint: one row per customer (5,852), scores within 1-5, and the NTILE tie check:
-- how many frequency values were split across more than one f_score?
SELECT
  COUNT(*)                    AS customers,
  COUNT(DISTINCT customer_id) AS distinct_customers,
  COUNTIF(r_score NOT BETWEEN 1 AND 5 OR f_score NOT BETWEEN 1 AND 5
          OR m_score NOT BETWEEN 1 AND 5) AS bad_scores,
  COUNTIF(frequency = 1)      AS one_time_buyers,
  (SELECT COUNT(*) FROM (
     SELECT frequency FROM ecom_marts.rfm_segments
     GROUP BY frequency HAVING COUNT(DISTINCT f_score) > 1)) AS frequencies_split_across_scores
FROM ecom_marts.rfm_segments;