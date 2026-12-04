"""Download the SIDER 4.1 files the backend needs into backend/data/.

Run from the project root:
    python backend/scripts/download_sider.py
"""

from pathlib import Path
from urllib.request import urlretrieve

BASE_URL = "http://sideeffects.embl.de/media/download/"
FILES = [
    "drug_names.tsv",        # STITCH compound id -> drug name
    "meddra_all_se.tsv.gz",  # which drug has which side effect
    "meddra_freq.tsv.gz",    # how often a side effect happens (from drug labels)
]

DATA_DIR = Path(__file__).resolve().parent.parent / "data"


def main():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    for name in FILES:
        target = DATA_DIR / name
        if target.exists():
            print(f"already there: {name}")
            continue
        print(f"downloading {name} ...")
        urlretrieve(BASE_URL + name, target)
        print(f"  saved {target.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
