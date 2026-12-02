-- Step 8b (part 3): robustness check. This retailer sells in volume tiers (bigger quantities, lower unit price),
-- so a quantity-weighted average price rises when customers order smaller quantities, even if the price list
-- doesn't change. Here each product's price is its MEDIAN listed unit price across order lines (one vote per line,
-- not per unit), which is much less affected by how many units each line had.
WITH lines AS (
  SELECT
    IF(DATE(invoice_date) < DATE '2010-12-01', 'Y1', 'Y2') AS year,
    stock_code, quantity, price
  FROM ecom_clean.order_lines
  WHERE NOT is_return
    AND DATE(invoice_date) < DATE '2011-12-01'
),
product_year AS (
  SELECT
    stock_code, year,
    SUM(quantity)                                  AS units,
    SUM(quantity) / COUNT(*)                       AS units_per_line,
    APPROX_QUANTILES(price, 2)[OFFSET(1)]          AS median_price
  FROM lines
  GROUP BY stock_code, year
),
both_years AS (
  SELECT
    y1.units           AS units_y1,
    y1.median_price    AS price_y1,
    y2.median_price    AS price_y2,
    y1.units_per_line  AS upl_y1,
    y2.units_per_line  AS upl_y2
  FROM product_year AS y1
  JOIN product_year AS y2
    ON y1.stock_code = y2.stock_code
  WHERE y1.year = 'Y1' AND y2.year = 'Y2'
)
SELECT
  COUNT(*)                                                                    AS products_in_both_years,
  ROUND(100 * (SUM(price_y2 * units_y1) / SUM(price_y1 * units_y1) - 1), 1)  AS median_price_chg_pct,
  ROUND(100 * COUNTIF(price_y2 > price_y1) / COUNT(*), 1)                    AS pct_products_price_up,
  ROUND(100 * COUNTIF(price_y2 < price_y1) / COUNT(*), 1)                    AS pct_products_price_down,
  ROUND(100 * (SUM(upl_y2 * units_y1) / SUM(upl_y1 * units_y1) - 1), 1)      AS units_per_line_chg_pct
FROM both_years;
