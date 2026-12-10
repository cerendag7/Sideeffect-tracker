"""Read side effects from the SIDER database (built by scripts/build_db.py).

Try it from the backend folder:
    python -m app.sider aspirin
"""

import sqlite3
from contextlib import closing
import sys
from functools import lru_cache
from pathlib import Path

from rapidfuzz import fuzz, process

DB_PATH = Path(__file__).resolve().parent.parent / "data" / "sider.db"

# A misspelled name is accepted only if it is at least this similar (0-100).
# 85 lets "aspirn" -> "aspirin" and "ibuprofin" -> "ibuprofen" through,
# but not "pain" -> "pamine" (80).
MATCH_CUTOFF = 85
SUGGEST_CUTOFF = 60  # below MATCH_CUTOFF but above this: offered as "did you mean"

# Names people use that SIDER stores under another name.
ALIASES = {
    "paracetamol": "acetaminophen",
}

QUERY = """
SELECT se.name,
       dse.freq_text,
       dse.freq_lower,
       dse.freq_upper
FROM drugs AS d
JOIN drug_side_effects AS dse ON dse.drug_id = d.id
JOIN side_effects      AS se  ON se.id = dse.side_effect_id
WHERE d.name = ?
"""


class DatabaseMissing(RuntimeError):
    """sider.db has not been built yet."""


def _connect(db_path=None):
    """Open the database. db_path=None means DB_PATH (tests point DB_PATH at a small test database)."""
    path = Path(db_path or DB_PATH)
    if not path.exists():
        # sqlite3.connect would silently create an empty file instead
        raise DatabaseMissing(
            f"{path} not found. Run scripts/download_sider.py and scripts/build_db.py first."
        )
    return sqlite3.connect(path)


@lru_cache
def _drug_names(db_path):
    with closing(_connect(db_path)) as con:
        return tuple(row[0] for row in con.execute("SELECT DISTINCT name FROM drugs ORDER BY name"))


@lru_cache
def _side_effect_names(db_path):
    with closing(_connect(db_path)) as con:
        return tuple(row[0] for row in con.execute("SELECT name FROM side_effects ORDER BY name"))


def get_drug_names(db_path=None):
    """All drug names in the database, A-Z. Read once, then kept in memory."""
    return _drug_names(str(db_path or DB_PATH))


def get_side_effect_names(db_path=None):
    """All side-effect names in the database, A-Z (for symptom matching)."""
    return _side_effect_names(str(db_path or DB_PATH))


def find_drug(drug_name, db_path=None):
    """Find the database name for what the user typed.

    Upper/lower case and extra spaces do not matter, and small spelling
    mistakes are fixed with fuzzy matching (rapidfuzz):
        "Aspirin " -> "aspirin",  "ibuprofin" -> "ibuprofen"

    Returns (name, suggestions):
        name        the matched drug name, or None if nothing is close enough
        suggestions up to 3 similar names when there is no match
    """
    query = " ".join(drug_name.lower().split())
    query = ALIASES.get(query, query)
    names = get_drug_names(db_path)

    if query in names:
        return query, []

    best = process.extractOne(query, names, scorer=fuzz.ratio, score_cutoff=MATCH_CUTOFF)
    if best:
        return best[0], []

    close = process.extract(query, names, scorer=fuzz.ratio, limit=3, score_cutoff=SUGGEST_CUTOFF)
    return None, [name for name, _score, _index in close]


def get_side_effects(drug_name, db_path=None):
    """Return the known side effects of a drug, most frequent first.

    Each item is a dict:
        {"side_effect": "Nausea", "frequency": "common", "freq_lower": 0.01, "freq_upper": 0.1}
    Frequency values are None when the label gives no frequency.
    Returns an empty list if the drug is not in the database.

    Some drug names belong to more than one SIDER id (e.g. two forms of omeprazole).
    Their side effects are merged; for a side effect found twice we keep the
    higher frequency.
    """
    name = drug_name.strip().lower()
    with closing(_connect(db_path)) as con:
        rows = con.execute(QUERY, (name,)).fetchall()

    merged = {}
    for se_name, text, lower, upper in rows:
        old = merged.get(se_name)
        if old is None or (upper or 0) > (old["freq_upper"] or 0):
            merged[se_name] = {
                "side_effect": se_name,
                "frequency": text,
                "freq_lower": lower,
                "freq_upper": upper,
            }

    # Known frequencies first (highest first), then the rest in A-Z order
    return sorted(
        merged.values(),
        key=lambda item: (item["freq_upper"] is None, -(item["freq_upper"] or 0), item["side_effect"]),
    )


def main():
    if len(sys.argv) < 2:
        print("usage: python -m app.sider <drug name>")
        return
    typed = " ".join(sys.argv[1:])
    drug_name, suggestions = find_drug(typed)
    if drug_name is None:
        hint = f" Did you mean: {', '.join(suggestions)}?" if suggestions else ""
        print(f"'{typed}' not found.{hint}")
        return
    side_effects = get_side_effects(drug_name)
    print(f"{drug_name}: {len(side_effects)} side effects")
    for item in side_effects:
        print(f"  {item['side_effect']:<40} {item['frequency'] or '-'}")


if __name__ == "__main__":
    main()
