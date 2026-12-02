-- Step 8b (part 2): did prices rise, or did customers buy pricier products?
-- Like-for-like: products sold in both years, Y1 vs Y2 average unit price, weighted by Y1 units.
WITH lines AS (
  SELECT
    IF(DATE(invoice_date) < DATE '2010-12-01', 'Y1', 'Y2') AS year,
    stock_code, quantity, revenue
  FROM ecom_clean.order_lines
  WHERE NOT is_return
    AND DATE(invoice_date) < DATE '2011-12-01'
),
product_year AS (
  SELECT stock_code, year, SUM(revenue) AS revenue, SUM(quantity) AS units
  FROM lines
  GROUP BY stock_code, year
),
both_years AS (
  SELECT
    y1.stock_code,
    y1.units                AS units_y1,
    y1.revenue / y1.units   AS price_y1,
    y2.revenue / y2.units   AS price_y2
  FROM product_year AS y1
  JOIN product_year AS y2
    ON y1.stock_code = y2.stock_code
  WHERE y1.year = 'Y1' AND y2.year = 'Y2'
)
SELECT
  COUNT(*) AS products_in_both_years,
  ROUND(100 * SUM(units_y1) / (SELECT SUM(units) FROM product_year WHERE year = 'Y1'), 1) AS pct_y1_units_covered,
  ROUND(100 * (SUM(price_y2 * units_y1) / SUM(price_y1 * units_y1) - 1), 1)              AS like_for_like_price_chg_pct
FROM both_years;
