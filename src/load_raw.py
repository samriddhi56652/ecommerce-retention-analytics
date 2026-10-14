"""Step 4: read the raw Excel file once, keep a local Parquet copy, upload it to BigQuery."""
import pandas as pd
from google.cloud import bigquery

from config import RAW, RAW_PARQUET, RAW_XLSX, get_client

TABLE = f"{RAW}.online_retail"
EXPECTED_ROWS = 1_067_371  # from the sheets' size info in Step 2

# BigQuery-friendly column names (no spaces); the values themselves are not touched
COLUMNS = {
    "Invoice": "invoice", "StockCode": "stock_code", "Description": "description",
    "Quantity": "quantity", "InvoiceDate": "invoice_date", "Price": "price",
    "Customer ID": "customer_id", "Country": "country",
}

print(f"Reading {RAW_XLSX.name} (this takes a few minutes)...")
sheets = pd.read_excel(RAW_XLSX, sheet_name=None)  # every sheet: {name: DataFrame}
for name, sheet in sheets.items():
    print(f"  {name}: {len(sheet):,} rows")

df = pd.concat(sheets.values(), ignore_index=True).rename(columns=COLUMNS)

# Some columns mix numbers and text (e.g. invoice 489434 and C489449), which BigQuery
# rejects, so store them as text. Customer IDs are whole numbers with gaps, so use a
# nullable integer instead of the float pandas picks when values are missing.
for col in ["invoice", "stock_code", "description", "country"]:
    df[col] = df[col].astype("string")
df["customer_id"] = df["customer_id"].astype("Int64")

df.to_parquet(RAW_PARQUET, index=False)
print(f"Saved local copy: {RAW_PARQUET.name}")

client = get_client()
job = client.load_table_from_dataframe(
    df, TABLE, job_config=bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
)
job.result()  # wait for the upload to finish

# Checkpoint: BigQuery holds exactly the rows we read
table = client.get_table(TABLE)
print(f"BigQuery {TABLE}: {table.num_rows:,} rows (expected {EXPECTED_ROWS:,})")
print("columns:", [f"{f.name}:{f.field_type}" for f in table.schema])
assert table.num_rows == len(df), "BigQuery row count differs from what pandas read"
print("Step 4 checkpoint passed")