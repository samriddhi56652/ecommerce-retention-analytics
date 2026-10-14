"""Run one .sql file in BigQuery and print the result table."""
import sys
from pathlib import Path

import pandas as pd

from config import get_client

sql = Path(sys.argv[1]).read_text(encoding="utf-8")
job = get_client().query(sql)
df = job.to_dataframe()

pd.set_option("display.width", 220, "display.max_columns", 50, "display.max_rows", 200)
print(df.to_string(index=False))
print(f"\n(scanned {job.total_bytes_processed / 1e6:.1f} MB)")  # BigQuery bills by data scanned