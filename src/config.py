"""Project settings in one place, so other scripts never hard-code them."""
from pathlib import Path

import google.auth
from google.cloud import bigquery

PROJECT_ID = "hr-rag-assistant-510309"   # shared with the HR assistant (see ERRORS.md E-01)
LOCATION = "asia-south1"                 # Mumbai; all three datasets live here
RAW, CLEAN, MARTS = "ecom_raw", "ecom_clean", "ecom_marts"

ROOT = Path(__file__).resolve().parent.parent
RAW_XLSX = ROOT / "data" / "raw" / "online_retail_II.xlsx"
RAW_PARQUET = ROOT / "data" / "raw" / "online_retail.parquet"


def get_client() -> bigquery.Client:
    # Count quota against this project explicitly, whatever gcloud's default is
    credentials, _ = google.auth.default(quota_project_id=PROJECT_ID)
    return bigquery.Client(project=PROJECT_ID, credentials=credentials, location=LOCATION)