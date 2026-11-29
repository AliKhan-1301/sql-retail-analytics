"""Download UCI Online Retail II, load it into SQLite, and build the cleaned schema.

Run:  python build_db.py
Makes data/retail.db. The cleaning itself is SQL, in sql/01_clean.sql.
"""
import io
import sqlite3
import urllib.request
import zipfile
from pathlib import Path

import pandas as pd

URL = "https://archive.ics.uci.edu/static/public/502/online+retail+ii.zip"
DATA = Path("data")
XLSX = DATA / "online_retail_II.xlsx"
CSV = DATA / "online_retail_raw.csv"  # reading the Excel file takes minutes, so it is cached as CSV once
DB = DATA / "retail.db"


def download():
    if XLSX.exists():
        return
    print("Downloading", URL)
    with urllib.request.urlopen(URL) as r:
        zipped = r.read()
    with zipfile.ZipFile(io.BytesIO(zipped)) as z:
        name = next(n for n in z.namelist() if n.endswith(".xlsx"))
        XLSX.write_bytes(z.read(name))
    print(f"Saved {XLSX} ({XLSX.stat().st_size / 1e6:.1f} MB)")


def raw_frame():
    if CSV.exists():
        return pd.read_csv(CSV, dtype={"Invoice": str, "StockCode": str})
    print("Reading both Excel sheets (slow, once)...")
    sheets = pd.read_excel(XLSX, sheet_name=None, dtype={"Invoice": str, "StockCode": str})
    df = pd.concat(sheets.values(), ignore_index=True)
    df.to_csv(CSV, index=False)
    return df


def main():
    DATA.mkdir(exist_ok=True)
    download()
    df = raw_frame()
    df.columns = ["invoice", "stock_code", "description", "quantity", "invoice_date", "price", "customer_id", "country"]
    df["invoice_date"] = pd.to_datetime(df["invoice_date"]).dt.strftime("%Y-%m-%d %H:%M:%S")
    df["customer_id"] = df["customer_id"].astype("Int64")
    assert len(df) > 1_000_000, f"expected about 1.07M rows, got {len(df):,}"

    DB.unlink(missing_ok=True)
    con = sqlite3.connect(DB)
    df.to_sql("raw_transactions", con, index=False)
    con.executescript(Path("sql/01_clean.sql").read_text(encoding="utf-8"))
    log = pd.read_sql("SELECT * FROM cleaning_log ORDER BY step", con)
    print(log.to_string(index=False))
    con.close()


if __name__ == "__main__":
    main()
