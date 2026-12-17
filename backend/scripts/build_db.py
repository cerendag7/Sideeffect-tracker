"""Load SIDER and OnSIDES into one SQLite database: backend/data/sider.db

Run after download_sider.py and download_onsides.py, from the project root:
    python backend/scripts/build_db.py

(The file keeps the name sider.db so code that already uses it keeps working.)

Tables
------
drugs              one row per drug id        (id, name, source)
side_effects       one row per side effect    (id, name)
drug_side_effects  which drug has which side effect
                   (drug_id, side_effect_id, freq_text, freq_lower, freq_upper,
                    boxed_warning)

Why three tables and not two: one side effect (e.g. "Nausea") belongs to many
drugs, and one drug has many side effects. The middle table links them, so
each side-effect name is stored only once.

How the two sources are combined
--------------------------------
- SIDER 4.1 (2015): 1,331 drugs, has frequencies ("common", "21%").
- OnSIDES v3.1.1 (2025): newer drugs and labels, no frequencies, but tells
  us if a side effect is in the label's boxed warning (the most serious kind).
A drug can have one SIDER id and one OnSIDES id with the same name
(e.g. ibuprofen). app/sider.py merges them by name, so the user sees one list:
side effects from both sources, with the SIDER frequency when there is one.
Side effects are matched by their MedDRA preferred-term name.
"""

import csv
import gzip
import io
import sqlite3
import zipfile
from collections import defaultdict
from pathlib import Path

import sys

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))  # for app.drug_aliases

try:  # imported by the tests as scripts.build_db
    from scripts.meddra_synonyms import missing_targets, to_preferred_term
    from scripts import titck
except ImportError:  # run as a script: python backend/scripts/build_db.py
    from meddra_synonyms import missing_targets, to_preferred_term
    import titck
from app.drug_aliases import ALIASES  # noqa: E402

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
DB_PATH = DATA_DIR / "sider.db"
ONSIDES_ZIP = DATA_DIR / "onsides-v3.1.1.zip"
TITCK_XLSX = DATA_DIR / "titck" / "ruhsatli_urunler.xlsx"
TITCK_ATC = DATA_DIR / "titck" / "atc_rxnorm.json"

SCHEMA = """
CREATE TABLE drugs (
    id     TEXT PRIMARY KEY, -- SIDER: STITCH flat id (CID100002244), OnSIDES: 'RXN' + RxNorm id
    name   TEXT NOT NULL,    -- lower case, e.g. aspirin
    source TEXT NOT NULL     -- 'SIDER' or 'OnSIDES'
);
CREATE TABLE side_effects (
    id   TEXT PRIMARY KEY,   -- SIDER: UMLS id (C0027497), OnSIDES-only: 'MDR' + MedDRA id
    name TEXT NOT NULL       -- MedDRA preferred term, e.g. Nausea
);
CREATE TABLE drug_side_effects (
    drug_id        TEXT NOT NULL REFERENCES drugs(id),
    side_effect_id TEXT NOT NULL REFERENCES side_effects(id),
    freq_text      TEXT,     -- SIDER only: '21%', 'common', 'rare', ... (NULL = unknown)
    freq_lower     REAL,     -- 0..1
    freq_upper     REAL,     -- 0..1
    boxed_warning  INTEGER NOT NULL DEFAULT 0, -- OnSIDES: 1 if in the label's boxed warning
    PRIMARY KEY (drug_id, side_effect_id)
);
CREATE INDEX idx_drugs_name ON drugs(name);
-- Turkish medicines (TİTCK list, optional): barcode -> product -> English drug names
CREATE TABLE tr_products (
    barcode     TEXT PRIMARY KEY, -- 13 digits, as printed under the box's barcode
    name        TEXT NOT NULL,    -- PAROL 500 MG TABLET, 20 TABLET
    brand       TEXT NOT NULL,    -- parol (lower case, Turkish letters kept)
    ingredients TEXT NOT NULL,    -- Turkish, as in the list: parasetamol
    atc         TEXT NOT NULL     -- ATC code, e.g. N02BE01 ('' if missing)
);
CREATE TABLE tr_product_drugs (
    barcode TEXT NOT NULL REFERENCES tr_products(barcode),
    turkish TEXT NOT NULL,        -- one ingredient, Turkish: parasetamol
    drug    TEXT,                 -- English name, e.g. acetaminophen (NULL: not found)
    method  TEXT NOT NULL         -- how it was found: atc, atc-class, name, none (scripts/titck.py)
);
CREATE INDEX idx_tr_brand ON tr_products(brand);
CREATE INDEX idx_tr_drug ON tr_product_drugs(drug);
"""

# ---------- SIDER ----------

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


# ---------- OnSIDES ----------

def read_onsides(zip_file, name):
    """Yield each row of csv/<name> inside the OnSIDES zip as a dict."""
    with zip_file.open("csv/" + name) as f:
        yield from csv.DictReader(io.TextIOWrapper(f, encoding="utf-8"))


def label_ingredients(zip_file):
    """{label id: set of RxNorm ingredient ids} (label -> product -> ingredients)."""
    product_ingredients = defaultdict(set)
    for row in read_onsides(zip_file, "vocab_rxnorm_ingredient_to_product.csv"):
        product_ingredients[row["product_id"]].add(row["ingredient_id"])
    result = defaultdict(set)
    for row in read_onsides(zip_file, "product_to_rxnorm.csv"):
        result[row["label_id"]] |= product_ingredients.get(row["rxnorm_product_id"], set())
    return result


def load_onsides(pt_ids):
    """Read OnSIDES drug - side effect pairs.

    pt_ids: {lower-case preferred-term name: side effect id} of the SIDER terms.
            OnSIDES-only terms are added to it.

    Only labels of single-ingredient products are used: in a combination
    product (e.g. ibuprofen + famotidine) we cannot tell which ingredient
    causes a side effect. Lowest-level terms are turned into their preferred
    term (see meddra_synonyms.py); the ones we cannot map are skipped, so
    every side effect in the database is a preferred term.

    Returns:
        drugs:        {'RXN' + RxNorm id: ingredient name (lower case)}
        side_effects: {side effect id: name} for terms SIDER does not have
        pairs:        {(drug id, side effect id): boxed warning? (bool)}
    """
    with zipfile.ZipFile(ONSIDES_ZIP) as z:
        ingredient_names = {
            row["rxnorm_id"]: row["rxnorm_name"].lower()
            for row in read_onsides(z, "vocab_rxnorm_ingredient.csv")
        }
        terms = list(read_onsides(z, "vocab_meddra_adverse_effect.csv"))
        names = {}
        for row in terms:  # preferred terms first, so lowest-level terms can map to them
            if row["meddra_term_type"] == "PT":
                pt_ids.setdefault(row["meddra_name"].lower(), "MDR" + row["meddra_id"])
                names[pt_ids[row["meddra_name"].lower()]] = row["meddra_name"]
        term_to_id = {}  # MedDRA id -> our side effect id
        for row in terms:
            key = to_preferred_term(row["meddra_name"], pt_ids)
            if key:
                term_to_id[row["meddra_id"]] = pt_ids[key]
        for term in missing_targets(pt_ids):
            print(f"  warning: no preferred term for synonym '{term}'")

        ingredients_of = label_ingredients(z)
        pairs = {}
        for row in read_onsides(z, "product_adverse_effect.csv"):
            ingredients = ingredients_of.get(row["product_label_id"], ())
            se_id = term_to_id.get(row["effect_meddra_id"])
            if len(ingredients) != 1 or se_id is None:
                continue
            key = ("RXN" + next(iter(ingredients)), se_id)
            pairs[key] = pairs.get(key, False) or row["label_section"] == "BW"

    drugs = {"RXN" + i: ingredient_names[i] for i in {d[3:] for d, _ in pairs}}
    used = {se for _, se in pairs}
    side_effects = {se: name for se, name in names.items() if se in used}
    return drugs, side_effects, pairs


# ---------- TİTCK (Turkish medicines) ----------

ENGLISH_SALTS = {"sodium", "potassium", "calcium", "magnesium", "hydrochloride", "hydrobromide",
                 "maleate", "fumarate", "mesylate", "besylate", "citrate", "sulfate", "phosphate",
                 "acetate", "tartrate", "succinate", "monohydrate", "dihydrate", "anhydrous"}


def backend_name_finder(db_names):
    """Function: English name -> our database name if we have it, else the name itself.

    "metamizole sodium" -> "metamizole", "salbutamol" -> "albuterol".
    """
    def to_backend(name):
        name = ALIASES.get(name.lower(), name.lower())
        if name in db_names:
            return name
        words = [w for w in name.split() if w not in ENGLISH_SALTS]
        short = ALIASES.get(" ".join(words), " ".join(words))
        return short if short in db_names or short != name else name
    return to_backend


def load_titck(con, db_names):
    """Fill tr_products and tr_product_drugs. Returns (products, ingredients, found)."""
    to_backend = backend_name_finder(db_names)
    mapper = titck.IngredientMapper(
        titck.atc_members_from_json(TITCK_ATC), set(db_names) | set(ALIASES), to_backend)
    products = titck.read_products(TITCK_XLSX)
    seen, cache, rows, found = set(), {}, [], 0
    for p in products:
        if p["barcode"] in seen:
            continue
        seen.add(p["barcode"])
        con.execute("INSERT INTO tr_products VALUES (?, ?, ?, ?, ?)",
                    (p["barcode"], p["name"], titck.brand_of(p["name"]), p["ingredients"], p["atc"]))
        parts = titck.split_ingredients(p["ingredients"])
        for part in parts:
            key = (part, p["atc"], len(parts) == 1)
            if key not in cache:
                cache[key] = mapper.map(*key)
            drug, method = cache[key]
            rows.append((p["barcode"], part, drug, method))
            found += drug is not None
    con.executemany("INSERT INTO tr_product_drugs VALUES (?, ?, ?, ?)", rows)
    return len(seen), len(rows), found


def main():
    print("reading SIDER ...")
    sider_drugs = load_drugs()
    side_effects, sider_pairs = load_side_effects(sider_drugs)
    frequencies = load_frequencies(sider_pairs)

    print("reading OnSIDES ...")
    pt_ids = {name.lower(): se_id for se_id, name in side_effects.items()}
    onsides_drugs, onsides_side_effects, onsides_pairs = load_onsides(pt_ids)
    for se_id, name in onsides_side_effects.items():
        side_effects.setdefault(se_id, name)

    DB_PATH.unlink(missing_ok=True)  # start from an empty database every time
    con = sqlite3.connect(DB_PATH)
    con.executescript(SCHEMA)
    con.executemany("INSERT INTO drugs VALUES (?, ?, 'SIDER')", sider_drugs.items())
    con.executemany("INSERT INTO drugs VALUES (?, ?, 'OnSIDES')", onsides_drugs.items())
    con.executemany("INSERT INTO side_effects VALUES (?, ?)", side_effects.items())
    con.executemany(
        "INSERT INTO drug_side_effects VALUES (?, ?, ?, ?, ?, 0)",
        ((d, s, *frequencies.get((d, s), (None, None, None))) for d, s in sorted(sider_pairs)),
    )
    con.executemany(
        "INSERT INTO drug_side_effects VALUES (?, ?, NULL, NULL, NULL, ?)",
        ((d, s, int(boxed)) for (d, s), boxed in sorted(onsides_pairs.items())),
    )
    con.commit()
    names = {row[0] for row in con.execute("SELECT DISTINCT name FROM drugs")}

    if TITCK_XLSX.exists() and TITCK_ATC.exists():
        print("reading the TİTCK list ...")
        tr = load_titck(con, names)
        con.commit()
    else:
        tr = None
        print("TİTCK list not found: run scripts/download_titck.py for barcodes and Turkish brand names")
    con.close()

    print(f"saved {DB_PATH.name}:")
    print(f"  SIDER:   {len(sider_drugs)} drugs, {len(sider_pairs)} pairs "
          f"({len(frequencies)} with a frequency)")
    print(f"  OnSIDES: {len(onsides_drugs)} drugs, {len(onsides_pairs)} pairs "
          f"({sum(onsides_pairs.values())} in a boxed warning)")
    print(f"  together: {len(names)} drug names, {len(side_effects)} side effects")
    if tr:
        print(f"  TİTCK:   {tr[0]} products, {tr[2]} of {tr[1]} ingredients have an English name")


if __name__ == "__main__":
    main()
