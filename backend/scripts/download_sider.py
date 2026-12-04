"""Download the SIDER 4.1 files the backend needs into backend/data/.

Run from the project root:
    python backend/scripts/download_sider.py           # skip files that exist
    python backend/scripts/download_sider.py --force   # rebuild drug_names.tsv

Where the data comes from
-------------------------
The official SIDER site (http://sideeffects.embl.de) was unreachable in
December 2026, so we use:

1. meddra_all_se.tsv.gz and meddra_freq.tsv.gz: unchanged copies of the
   official SIDER 4.1 files, archived in the dhimmel/SIDER4 GitHub repository
   (also on Zenodo, DOI 10.5281/zenodo.45521). License: CC BY-NC-SA 4.0.
2. drug_names.tsv: the official file is not in that archive, so we rebuild it
   from PubChem. Output format is the same as the original:
   <STITCH flat id> <TAB> <drug name>

How SIDER ids work
------------------
Each row of meddra_all_se starts with two STITCH ids:
  - flat id   'CID1' + 8 digits: the drug without 3D (stereo) details.
              PubChem id = number - 100,000,000  ('CID100002244' -> 2244)
  - stereo id 'CID0' + 8 digits: a specific form, often the salt that is sold.
              PubChem id = number                ('CID000060822' -> 60822)
For each drug we ask PubChem for the names of both, then pick the first name
that looks like a normal drug name (see pick_name).
"""

import gzip
import re
import sys
import time
from pathlib import Path

import requests

MIRROR_URL = "https://raw.githubusercontent.com/dhimmel/SIDER4/master/download/"
MEDDRA_FILES = ["meddra_all_se.tsv.gz", "meddra_freq.tsv.gz"]

PUBCHEM = "https://pubchem.ncbi.nlm.nih.gov/rest/pug/compound/cid/"
BATCH_SIZE = 100  # how many compounds we ask PubChem about in one request

DATA_DIR = Path(__file__).resolve().parent.parent / "data"

# Words at the end of a name that only describe the salt form:
# "atorvastatin calcium" -> "atorvastatin", "sertraline hcl" -> "sertraline"
SALT_WORDS = (
    "hydrochloride|hcl|hydrobromide|sodium|potassium|calcium|magnesium|besylate|"
    "mesylate|maleate|fumarate|tartrate|citrate|succinate|sulfate|phosphate|acetate|"
    "bromide|chloride|hemihydrate|trihydrate|dihydrate|monohydrate|hydrate|anhydrous"
)
# Names that are catalogue codes or chemistry notes, not drug names.
BAD_NAME = re.compile(
    r"impurity|refchem|chembl|unii|dsstox|schembl|nsc|\busp\b|\bep\b|\binn\b|\bban\b|"
    r"\bjan\b|\bmart\b|\bvan\b|\bwho\b|combination|\bsalt\b"
)
# A normal drug name: letters, spaces and hyphens only, 3-36 characters.
LOOKS_LIKE_A_NAME = re.compile(r"^[a-z][a-z\- ]{2,35}$")


# ---------- 1. MedDRA files from the mirror ----------

def download_meddra_files():
    for name in MEDDRA_FILES:
        target = DATA_DIR / name
        if target.exists():
            print(f"already there: {name}")
            continue
        print(f"downloading {name} ...")
        response = requests.get(MIRROR_URL + name, timeout=120)
        response.raise_for_status()
        target.write_bytes(response.content)
        print(f"  saved {target.stat().st_size / 1024:.0f} KB")


# ---------- 2. drug names from PubChem ----------

def read_drug_ids():
    """{flat id: [stereo ids]} for every drug in meddra_all_se.tsv.gz."""
    drugs = {}
    with gzip.open(DATA_DIR / "meddra_all_se.tsv.gz", "rt", encoding="utf-8") as f:
        for line in f:
            flat_id, stereo_id = line.split("\t")[:2]
            drugs.setdefault(flat_id, set()).add(stereo_id)
    return {flat_id: sorted(stereo_ids) for flat_id, stereo_ids in drugs.items()}


def flat_to_pubchem(stitch_id):
    return int(stitch_id[3:]) - 100_000_000


def stereo_to_pubchem(stitch_id):
    return int(stitch_id[3:])


def fetch_pubchem_names(cids):
    """Return {cid: [title, synonym 1, synonym 2, ...]} for a list of PubChem ids."""
    names = {cid: [] for cid in cids}
    for start in range(0, len(cids), BATCH_SIZE):
        batch = ",".join(map(str, cids[start:start + BATCH_SIZE]))

        # PubChem's preferred name for the compound, e.g. "Aspirin"
        r = requests.post(PUBCHEM + "property/Title/JSON", data={"cid": batch}, timeout=120)
        if r.ok:
            for item in r.json()["PropertyTable"]["Properties"]:
                if item.get("Title"):
                    names[item["CID"]].append(item["Title"])

        # Other names; PubChem lists the most used ones first
        r = requests.post(PUBCHEM + "synonyms/JSON", data={"cid": batch}, timeout=120)
        if r.ok:
            for item in r.json()["InformationList"]["Information"]:
                names[item["CID"]].extend(item.get("Synonym", [])[:40])

        time.sleep(0.5)  # PubChem allows at most 5 requests per second
        print(f"  {min(start + BATCH_SIZE, len(cids))}/{len(cids)}")
    return names


def normalize(name):
    """'(+-)-Atorvastatin Calcium' -> 'atorvastatin'."""
    name = name.lower().strip()
    name = re.sub(r"^\(?[+\-±]+\)?-?|^\((r|s|rs|e|z)\)-|^(dl|d|l)-", "", name)  # stereo prefixes
    name = re.sub(r"\s*\(.*?\)\s*$", "", name)  # trailing "(brand name)"
    name = re.sub(rf"(\s+({SALT_WORDS}))+$", "", name)  # trailing salt words
    return name.strip(" ,")


def is_good_name(name):
    return bool(LOOKS_LIKE_A_NAME.match(name)) and not BAD_NAME.search(name)


def pick_name(pubchem_ids, names):
    """First good-looking name. Titles are tried before synonyms."""
    for cid in pubchem_ids:
        if names[cid] and is_good_name(normalize(names[cid][0])):
            return normalize(names[cid][0])
    for cid in pubchem_ids:
        for name in names[cid][1:]:
            if is_good_name(normalize(name)):
                return normalize(name)
    return None


def build_drug_names(force):
    target = DATA_DIR / "drug_names.tsv"
    if target.exists() and not force:
        print("already there: drug_names.tsv")
        return

    drugs = read_drug_ids()
    all_cids = set()
    for flat_id, stereo_ids in drugs.items():
        all_cids.add(flat_to_pubchem(flat_id))
        all_cids.update(stereo_to_pubchem(s) for s in stereo_ids)
    print(f"looking up names of {len(drugs)} drugs ({len(all_cids)} PubChem compounds) ...")
    names = fetch_pubchem_names(sorted(all_cids))

    unnamed = []
    with open(target, "w", encoding="utf-8", newline="\n") as f:
        for flat_id, stereo_ids in sorted(drugs.items()):
            pubchem_ids = [flat_to_pubchem(flat_id)] + [stereo_to_pubchem(s) for s in stereo_ids]
            name = pick_name(pubchem_ids, names)
            if name is None:
                unnamed.append(flat_id)
            else:
                f.write(f"{flat_id}\t{name}\n")
    print(f"  saved drug_names.tsv: {len(drugs) - len(unnamed)} drugs named, {len(unnamed)} skipped")


def main():
    force = "--force" in sys.argv
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    download_meddra_files()
    build_drug_names(force)


if __name__ == "__main__":
    main()
