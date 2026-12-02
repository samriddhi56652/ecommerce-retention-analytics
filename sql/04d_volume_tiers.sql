-- Step 8b (part 4): does the retailer charge less per unit for bigger quantities of the same product?
-- For each product, compare its median unit price on small lines (quantity < 12) with bulk lines (quantity >= 12).
-- Only products sold both ways count. Purchases only, Dec 2009-Nov 2011.
WITH lines AS (
  SELECT stock_code, quantity, price, quantity >= 12 AS bulk
  FROM ecom_clean.order_lines
  WHERE NOT is_return
    AND DATE(invoice_date) < DATE '2011-12-01'
),
per_product AS (
  SELECT
    stock_code,
    APPROX_QUANTILES(IF(NOT bulk, price, NULL), 2 IGNORE NULLS)[SAFE_OFFSET(1)] AS small_price,
    APPROX_QUANTILES(IF(bulk, price, NULL), 2 IGNORE NULLS)[SAFE_OFFSET(1)]     AS bulk_price
  FROM lines
  GROUP BY stock_code
  HAVING small_price IS NOT NULL AND bulk_price IS NOT NULL
)
SELECT
  COUNT(*)                                                     AS products_sold_small_and_bulk,
  ROUND(100 * COUNTIF(bulk_price < small_price) / COUNT(*), 1) AS pct_bulk_cheaper,
  ROUND(100 * COUNTIF(bulk_price = small_price) / COUNT(*), 1) AS pct_same_price,
  ROUND(100 * COUNTIF(bulk_price > small_price) / COUNT(*), 1) AS pct_bulk_dearer,
  ROUND(100 * (APPROX_QUANTILES(bulk_price / small_price, 2)[OFFSET(1)] - 1), 1) AS median_bulk_discount_pct
FROM per_product;
