"""Step 6: apply the Step 5 cleaning rules in pandas and upload ecom_clean.order_lines."""
import numpy as np
import pandas as pd
from google.cloud import bigquery

from config import CLEAN, RAW_PARQUET, get_client

TABLE = f"{CLEAN}.order_lines"

# Rule 2: accounting and service lines, found with sql/00_profile_codes.sql.
# DCGS..., SP1002 and PADS look odd but are real products, so they stay.
NON_PRODUCT_CODES = ["POST", "DOT", "C2", "M", "m", "D", "S",
                     "BANK CHARGES", "AMAZONFEE", "CRUK", "B"]
NON_PRODUCT_PATTERN = r"^(ADJUST|TEST|gift_)"

df = pd.read_parquet(RAW_PARQUET)
raw_rows = len(df)
removed = []  # (rule, rows removed), in the order the rules run


def drop(df, mask, rule):
    """Remove rows where mask is True and record how many went."""
    removed.append((rule, int(mask.sum())))
    return df[~mask]


df = drop(df, df.duplicated(), "1. exact duplicate rows")

code = df["stock_code"]
is_non_product = code.isin(NON_PRODUCT_CODES) | code.str.match(NON_PRODUCT_PATTERN).fillna(False)
df = drop(df, is_non_product, "2. non-product lines")

df = drop(df, df["price"] <= 0, "3. price <= 0")

cancelled = df["invoice"].str.startswith("C")
df = drop(df, (df["quantity"] <= 0) & ~cancelled, "4. quantity <= 0, not cancelled")

# Safety net: every remaining invoice should be digits, optionally starting with C
df = drop(df, ~df["invoice"].str.match(r"^C?\d+$"), "extra: invalid invoice number")

# Rule 5: keep cancellations, flagged; their negative quantity makes revenue negative
df = df.assign(
    is_return=df["invoice"].str.startswith("C"),
    revenue=df["quantity"] * df["price"],
)
df = df[["invoice", "stock_code", "description", "quantity", "price", "revenue",
         "invoice_date", "customer_id", "country", "is_return"]]

# ---- Checkpoint: every row is accounted for, and the table makes sense
print(f"raw rows: {raw_rows:,}")
for rule, n in removed:
    print(f"  - {rule}: {n:,}")
print(f"clean rows: {len(df):,}")
assert raw_rows - sum(n for _, n in removed) == len(df), "rows don't reconcile"
assert df["invoice_date"].notna().all(), "missing dates"
assert not df["stock_code"].isin(NON_PRODUCT_CODES).any(), "non-product codes left"
assert np.allclose(df["revenue"], df["quantity"] * df["price"]), "revenue mismatch"
assert (df.loc[df["is_return"], "quantity"] < 0).all(), "a return has positive quantity"

purchases, returns = df[~df["is_return"]], df[df["is_return"]]
print(f"purchases: {len(purchases):,} rows | returns: {len(returns):,} rows")
print(f"gross revenue: £{purchases['revenue'].sum():,.2f}")
print(f"returns value: £{returns['revenue'].sum():,.2f}")
print(f"net revenue:   £{df['revenue'].sum():,.2f}")
print(f"orders (purchase invoices): {purchases['invoice'].nunique():,}")
print(f"customers (known IDs): {purchases['customer_id'].nunique():,}")
print(f"rows with no customer ID: {df['customer_id'].isna().sum():,}")

client = get_client()
client.load_table_from_dataframe(
    df, TABLE, job_config=bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
).result()
assert client.get_table(TABLE).num_rows == len(df), "BigQuery row count differs"
print(f"Uploaded {TABLE}. Step 6 checkpoint passed")