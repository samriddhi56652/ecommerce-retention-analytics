"""Step 3 checkpoint: can Python reach BigQuery, and do all three datasets exist?"""
from config import CLEAN, MARTS, RAW, get_client

client = get_client()
print("SELECT 1 ->", list(client.query("SELECT 1 AS ok").result())[0].ok)

found = sorted(d.dataset_id for d in client.list_datasets())
print("datasets:", found)
assert {RAW, CLEAN, MARTS} <= set(found), "a dataset is missing"
print("Step 3 checkpoint passed")