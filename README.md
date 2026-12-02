# E-Commerce Sales & Customer Retention Analytics

A BigQuery pipeline that turns **1.07 million raw e-commerce transactions** into reliable answers about growth, retention and customer value — profiled in SQL, cleaned in pandas, and analysed with SQL CTEs and window functions.

## Business questions

An online retailer has two years of transactions but no trustworthy view of:

1. **Is the business growing — and is it more orders or bigger orders?** → monthly KPIs
2. **Do customers come back after their first purchase?** → cohort retention
3. **Who are the most valuable customers, and who is slipping away?** → RFM segmentation

For a D2C brand these decide where money goes: winning customers is expensive, so profit depends on repeat purchases.

## Data

[UCI Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) — 1,067,371 order lines from a UK online giftware retailer, 1 Dec 2009 – 9 Dec 2011, 5,942 customers in 43 countries. Many customers are wholesalers.

## Pipeline

```
online_retail_II.xlsx
   │  pandas: read once, keep a local Parquet copy            src/load_raw.py
   ▼
BigQuery  ecom_raw.online_retail    untouched copy of the source
   │  SQL: count every data problem                           sql/00_profile*.sql
   │  pandas: apply cleaning rules, reconcile row counts      src/clean.py
   ▼
BigQuery  ecom_clean.order_lines    one trusted row per valid order line
   │  SQL cross-check: totals must match pandas exactly       sql/00_check_clean.sql
   │  SQL: CTEs + window functions                            sql/01–03*.sql
   ▼
BigQuery  ecom_marts.*              one table per business question
```

Every step ends with a checkpoint (row counts, reconciliations, assertions). Loads use `WRITE_TRUNCATE` and marts use `CREATE OR REPLACE`, so every step is safe to re-run.

## Data cleaning — profiled first, every rule backed by a count

| Rule | Rows | Decision |
|---|---|---|
| Exact duplicate rows | 34,335 | Removed (one copy kept) |
| Non-product lines (postage, Amazon fees, bad debt, adjustments, test items, vouchers) | 5,799 | Removed — they distort revenue (Amazon fees alone: –£260,764) |
| Price ≤ 0 (free items, adjustments; also caught all stock write-offs) | 5,965 | Removed |
| Cancellations (invoice starts with `C`) | 17,915 kept | Kept, flagged `is_return` |
| No customer ID | 227,089 (22.2%) | Kept for revenue; excluded from customer-level analysis |
| **Result** | **1,021,272** | 1,067,371 − 46,099; SQL and pandas totals match to the penny |

A blanket "drop stock codes that aren't 5 digits" rule would have deleted real products (`DCGS…`, `SP1002`, `PADS`), so non-product codes are listed explicitly after inspecting them.

## Analysis tables

| Table | Question | SQL techniques |
|---|---|---|
| `ecom_marts.monthly_kpis` | Growth, AOV, seasonality | `DATE_TRUNC`, conditional aggregation, `LAG` (MoM and YoY), running `SUM() OVER`, `SAFE_DIVIDE` |
| `ecom_marts.cohort_retention` | Do new customers come back? | CTE chain, `MIN` per customer, `DATE_DIFF`, `FIRST_VALUE() OVER (PARTITION BY …)` |
| `ecom_marts.rfm_segments` | Best and at-risk customers | `NTILE`, `CASE` scoring, `HAVING`, window over an aggregate (`SUM(COUNT(*)) OVER ()`) |

## Key findings

1. **The leak is right after the first purchase.** On average 21% of a cohort buys again in month 1 — and it stays about the same through month 12 (18%). Customers who return keep returning; most never make a second purchase.
2. **A quarter of customers drive 70% of revenue.** Champions are 23.8% of customers and 69.6% of revenue; with Loyal customers, 44% of customers bring 84.5% of revenue.
3. **711 "At Risk" customers are the win-back target** — they used to order ~5–6 times but have been silent for about a year (~8.4% of revenue).
4. **Growth is flat and came from bigger orders, not more orders.** Comparing full December–November years: revenue +1.9%, orders –4.0%, revenue per order +6.1%. Sales peak every November (~£1.4M, about double a typical month), so year-over-year is the honest comparison — December 2010 was –45.6% month-over-month but only –2.6% year-over-year.
5. **Bigger orders came from basket shape, not higher prices.** Checkout order value rose 6.8% (£475.95 → £508.14): revenue per unit +9.9%, units per order –2.8%. Prices on the price list did not rise — each product's median listed price fell 0.9% (weighted by units), with 28% of products cheaper and 9% dearer. Instead, customers ordered more products per order (+7.8% lines) in smaller quantities (–9.9% units per line). About half the products are cheaper in bulk, so smaller quantities meant fewer units at bulk-discount prices.

## Decisions checked against the data

- **NTILE split identical customers.** `NTILE(5)` forces equal-sized groups, so customers with the same order count (e.g. 945 customers with 2 orders) landed in different frequency scores — and different segments. The frequency score now uses thresholds read from the distribution (1 / 2 / 3–4 / 5–9 / 10+ orders), which still give near-equal groups (27.6 / 16.1 / 19.6 / 20.2 / 16.4%).
- **The first cohort is excluded from average retention.** The data starts in December 2009, so long-standing customers look "new" that month; that cohort retains 35–42% vs ~21% for the rest.
- **December 2011 is flagged as partial** — the data ends on the 9th.

## Limitations

- No marketing spend (so no CAC) and no surveys (so no NPS); no product categories.
- Retention and RFM cover customers with a known ID (~78% of rows).
- Many customers are wholesalers, so order values (AOV £497) are higher than typical consumer retail.

## How to run

**Prerequisites:** Python 3.12+ (tested on 3.14), a Google Cloud project with BigQuery enabled, and the [gcloud CLI](https://cloud.google.com/sdk/docs/install).

```bash
pip install -r requirements.txt
gcloud auth application-default login
```

1. Set `PROJECT_ID` (and optionally `LOCATION`) in `src/config.py`.
2. Create the datasets:
   ```bash
   bq mk --location=asia-south1 --dataset ecom_raw
   bq mk --location=asia-south1 --dataset ecom_clean
   bq mk --location=asia-south1 --dataset ecom_marts
   ```
3. Download the dataset from UCI and place `online_retail_II.xlsx` in `data/raw/`.
4. Run the pipeline:
   ```bash
   python src/check_bigquery.py
   python src/load_raw.py
   python src/run_sql.py sql/00_profile.sql
   python src/clean.py
   python src/run_sql.py sql/00_check_clean.sql
   python src/run_sql.py sql/01_monthly_kpis.sql
   python src/run_sql.py sql/02_cohort_retention.sql
   python src/run_sql.py sql/03_rfm_segments.sql
   python src/run_sql.py sql/04_order_value_drivers.sql   # also 04b, 04c, 04d
   ```
   The `*b_*.sql` files print summaries of each table.

## Repository structure

```
src/config.py            project settings (project ID, datasets, paths)
src/check_bigquery.py    connection check
src/load_raw.py          Excel → Parquet → BigQuery raw table
src/clean.py             cleaning rules, reconciliation, clean table
src/run_sql.py           runs a .sql file and prints the result
sql/00_profile*.sql      data-quality profile
sql/00_check_clean.sql   SQL vs pandas cross-check
sql/01_monthly_kpis.sql  monthly KPIs        (+ 01b view)
sql/02_cohort_retention.sql  cohort retention (+ 02b summary)
sql/03_rfm_segments.sql  RFM segmentation    (+ 03b summary)
sql/04_order_value_drivers.sql  order value = price per unit x units per order, by year
sql/04b_price_vs_mix.sql        like-for-like realised price change (same products)
sql/04c_list_price_check.sql    median listed price change (robust to quantity tiers)
sql/04d_volume_tiers.sql        are bulk quantities cheaper per unit?
```

## Next steps

- Tableau dashboard (sales, retention heatmap, RFM segments)
- Returns analysis and top products by country
- dbt models with automated data tests; scheduled runs
