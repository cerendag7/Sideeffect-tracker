"""Load the SIDER files into one SQLite database: backend/data/sider.db

Run after download_sider.py, from the project root:
    python backend/scripts/build_db.py

Tables
------
drugs              one row per drug           (id, name)
side_effects       one row per side effect    (id, name)
drug_side_effects  which drug has which side effect, with frequency if known
                   (drug_id, side_effect_id, freq_text, freq_lower, freq_upper)

Why three tables and not two: one side effect (e.g. "Nausea") belongs to many
drugs, and one drug has many side effects. The middle table links them, so
each side-effect name is stored only once.
"""

import gzip
import sqlite3
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
DB_PATH = DATA_DIR / "sider.db"

SCHEMA = """
CREATE TABLE drugs (
    id   TEXT PRIMARY KEY,   -- STITCH flat id, e.g. CID100002244
    name TEXT NOT NULL       -- lower case, e.g. aspirin
);
CREATE TABLE side_effects (
    id   TEXT PRIMARY KEY,   -- UMLS id of the MedDRA preferred term, e.g. C0027497
    name TEXT NOT NULL       -- e.g. Nausea
);
CREATE TABLE drug_side_effects (
    drug_id        TEXT NOT NULL REFERENCES drugs(id),
    side_effect_id TEXT NOT NULL REFERENCES side_effects(id),
    freq_text      TEXT,     -- as on the label: '21%', 'common', 'rare', ... (NULL = unknown)
    freq_lower     REAL,     -- 0..1
    freq_upper     REAL,     -- 0..1
    PRIMARY KEY (drug_id, side_effect_id)
);
CREATE INDEX idx_drugs_name ON drugs(name);
"""


def read_tsv_gz(name):
    """Yield each row of a gzipped tab-separated file as a list of strings."""
    with gzip.open(DATA_DIR / name, "rt", encoding="utf-8") as f:
        for line in f:
            yield line.rstrip("\n").split("\t")


def load_drugs():
    """{drug id: name} from drug_names.tsv."""
    drugs = {}
    with open(DATA_DIR / "drug_names.tsv", encoding="utf-8") as f:
        for line in f:
            drug_id, name = line.rstrip("\n").split("\t")
            drugs[drug_id] = name
    return drugs


def load_side_effects(drugs):
    """Read meddra_all_se. Keep only PT (preferred term) rows of named drugs.

    Returns:
        side_effects: {side effect id: name}
        pairs:        set of (drug id, side effect id)
    """
    side_effects = {}
    pairs = set()
    for row in read_tsv_gz("meddra_all_se.tsv.gz"):
        drug_id, _stereo, _label_id, term_type, se_id, se_name = row
        if term_type != "PT" or drug_id not in drugs:
            continue
        side_effects[se_id] = se_name
        pairs.add((drug_id, se_id))
    return side_effects, pairs


def load_frequencies(pairs):
    """Read meddra_freq. For each (drug, side effect) pair keep the row with the
    highest upper bound (the worst case). Placebo rows are skipped: they describe
    people who did not take the drug.

    Returns {(drug id, side effect id): (freq_text, lower, upper)}
    """
    best = {}
    for row in read_tsv_gz("meddra_freq.tsv.gz"):
        drug_id, _stereo, _label_id, placebo, text, lower, upper, term_type, se_id, _name = row
        if placebo == "placebo" or term_type != "PT":
            continue
        key = (drug_id, se_id)
        if key not in pairs:
            continue
        lower, upper = float(lower), float(upper)
        if key not in best or upper > best[key][2]:
            best[key] = (text, lower, upper)
    return best


def main():
    print("reading files ...")
    drugs = load_drugs()
    side_effects, pairs = load_side_effects(drugs)
    frequencies = load_frequencies(pairs)

    DB_PATH.unlink(missing_ok=True)  # start from an empty database every time
    con = sqlite3.connect(DB_PATH)
    con.executescript(SCHEMA)
    con.executemany("INSERT INTO drugs VALUES (?, ?)", drugs.items())
    con.executemany("INSERT INTO side_effects VALUES (?, ?)", side_effects.items())
    con.executemany(
        "INSERT INTO drug_side_effects VALUES (?, ?, ?, ?, ?)",
        ((d, s, *frequencies.get((d, s), (None, None, None))) for d, s in sorted(pairs)),
    )
    con.commit()
    con.close()

    print(f"saved {DB_PATH.name}: {len(drugs)} drugs, {len(side_effects)} side effects, "
          f"{len(pairs)} drug-side effect pairs ({len(frequencies)} with a frequency)")


if __name__ == "__main__":
    main()
