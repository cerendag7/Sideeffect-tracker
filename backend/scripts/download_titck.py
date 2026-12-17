"""Download the Turkish medicine list (TİTCK) and the English names of its ATC codes.

Run from the project root, after download_sider.py and download_onsides.py:
    python backend/scripts/download_titck.py

Saves into backend/data/titck/:
    ruhsatli_urunler.xlsx  "Ruhsatlı Beşeri Tıbbi Ürünler Listesi" of the Turkish
                           Medicines and Medical Devices Agency (TİTCK): every
                           licensed medicine with its barcode, Turkish ingredient
                           name and ATC code (about 23,000 products).
    atc_rxnorm.json        for each ATC code in that list, the English ingredient
                           names from the US National Library of Medicine
                           (RxNav RxClass API, free, no key). About 630 requests (2 minutes).

TİTCK publishes a new list every month at https://www.titck.gov.tr/dinamikmodul/85
To use a newer one, pass its address:
    python backend/scripts/download_titck.py --url https://titck.gov.tr/storage/...xlsx --force
"""

import argparse
import json
import re
import sys
import time
from pathlib import Path

import requests

sys.path.insert(0, str(Path(__file__).resolve().parent))
from titck import read_products  # noqa: E402

DATA_DIR = Path(__file__).resolve().parent.parent / "data" / "titck"
XLSX_PATH = DATA_DIR / "ruhsatli_urunler.xlsx"
ATC_PATH = DATA_DIR / "atc_rxnorm.json"

# The list of 11 Dec 2026
TITCK_URL = (
    "https://titck.gov.tr/storage/Archive/2026/dynamicModulesAttachment/"
    "RuhsatlBeeriTbbirnlerListesi11.12.2026_64997c6d-828b-4cd4-ba97-577230613edf.xlsx"
)
RXCLASS_URL = "https://rxnav.nlm.nih.gov/REST/rxclass/classMembers.json"


def download_list(url, force):
    if XLSX_PATH.exists() and not force:
        print(f"already there: {XLSX_PATH.name}")
        return
    print(f"downloading {url}")
    response = requests.get(url, timeout=300, headers={"User-Agent": "Mozilla/5.0"})
    response.raise_for_status()
    if not response.content.startswith(b"PK"):
        sys.exit("the answer is not an .xlsx file; check the address on titck.gov.tr")
    part = XLSX_PATH.with_suffix(".part")
    part.write_bytes(response.content)
    part.replace(XLSX_PATH)
    print(f"  saved {XLSX_PATH.name} ({len(response.content) / 1e6:.1f} MB)")


def download_atc_names(force):
    if ATC_PATH.exists() and not force:
        print(f"already there: {ATC_PATH.name}")
        return
    codes = {p["atc"] for p in read_products(XLSX_PATH)}
    classes = sorted({c[:5] for c in codes if re.fullmatch(r"[A-Z]\d\d[A-Z][A-Z](\d\d)?", c)})
    print(f"asking RxClass for the ingredients of {len(classes)} ATC classes ...")
    members = {}
    session = requests.Session()
    for i, atc_class in enumerate(classes, 1):
        response = session.get(RXCLASS_URL, params={"classId": atc_class, "relaSource": "ATC"}, timeout=60)
        response.raise_for_status()
        for member in (response.json().get("drugMemberGroup") or {}).get("drugMember", []):
            attrs = {a["attrName"]: a["attrValue"] for a in member.get("nodeAttr", [])}
            members.setdefault(attrs.get("SourceId", atc_class), []).append({
                "rxcui": member["minConcept"]["rxcui"],
                "name": member["minConcept"]["name"],
                "who_name": attrs.get("SourceName"),
            })
        if i % 100 == 0:
            print(f"  {i}/{len(classes)}")
        time.sleep(0.06)  # RxNav allows 20 requests per second
    ATC_PATH.write_text(json.dumps(members, ensure_ascii=False, indent=0), encoding="utf-8")
    print(f"  saved {ATC_PATH.name}: {len(members)} ATC codes")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--url", default=TITCK_URL, help="address of a newer TİTCK list (.xlsx)")
    parser.add_argument("--force", action="store_true", help="download again even if the files exist")
    args = parser.parse_args()
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    download_list(args.url, args.force)
    download_atc_names(args.force)


if __name__ == "__main__":
    main()
