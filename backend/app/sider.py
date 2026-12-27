"""Read side effects from the database built by scripts/build_db.py
(SIDER 4.1 + OnSIDES v3.1.1, see DATA.md).

Try it from the backend folder:
    python -m app.sider aspirin
"""

import sqlite3
from contextlib import closing
import sys
from functools import lru_cache
from pathlib import Path

from rapidfuzz import fuzz, process

from app.drug_aliases import ALIASES

DB_PATH = Path(__file__).resolve().parent.parent / "data" / "sider.db"

# A misspelled name is accepted only if it is at least this similar (0-100).
# 85 lets "aspirn" -> "aspirin" and "ibuprofin" -> "ibuprofen" through,
# but not "pain" -> "pamine" (80).
MATCH_CUTOFF = 85
SUGGEST_CUTOFF = 60  # below MATCH_CUTOFF but above this: offered as "did you mean"

QUERY = """
SELECT se.name,
       dse.freq_text,
       dse.freq_lower,
       dse.freq_upper,
       dse.boxed_warning,
       d.source
FROM drugs AS d
JOIN drug_side_effects AS dse ON dse.drug_id = d.id
JOIN side_effects      AS se  ON se.id = dse.side_effect_id
WHERE d.name IN ({placeholders})
"""


class DatabaseMissing(RuntimeError):
    """sider.db has not been built yet."""


def _connect(db_path=None):
    """Open the database. db_path=None means DB_PATH (tests point DB_PATH at a small test database)."""
    path = Path(db_path or DB_PATH)
    if not path.exists():
        # sqlite3.connect would silently create an empty file instead
        raise DatabaseMissing(
            f"{path} not found. Run scripts/download_sider.py, scripts/download_onsides.py "
            "and scripts/build_db.py first."
        )
    return sqlite3.connect(path)


@lru_cache
def _drug_names(db_path):
    with closing(_connect(db_path)) as con:
        names = {row[0] for row in con.execute("SELECT DISTINCT name FROM drugs")}
    # "salbutamol" and "albuterol" are one drug: list it once, under its backend name
    return tuple(sorted({ALIASES.get(name, name) for name in names}))


def _all_names_of(name):
    """The backend name and every other name of the same drug (app/drug_aliases.py)."""
    return [name] + [other for other, target in ALIASES.items() if target == name]


@lru_cache
def _side_effect_names(db_path):
    with closing(_connect(db_path)) as con:
        return tuple(row[0] for row in con.execute("SELECT name FROM side_effects ORDER BY name"))


def get_drug_names(db_path=None):
    """All drug names in the database, A-Z, each drug once under its backend
    name (see app/drug_aliases.py). Read once, then kept in memory."""
    return _drug_names(str(db_path or DB_PATH))


def get_aliases(db_path=None):
    """{other name: backend name} for the drugs that are in the database."""
    names = set(get_drug_names(db_path))
    return {other: name for other, name in ALIASES.items() if name in names}


def get_side_effect_names(db_path=None):
    """All side-effect names in the database, A-Z (for symptom matching)."""
    return _side_effect_names(str(db_path or DB_PATH))


def find_drug(drug_name, db_path=None):
    """Find the database name for what the user typed.

    Upper/lower case and extra spaces do not matter, other names of a drug
    are accepted, and small spelling mistakes are fixed with fuzzy matching
    (rapidfuzz):
        "Aspirin " -> "aspirin",  "ibuprofin" -> "ibuprofen",
        "Paracetamol" -> "acetaminophen",  "salbutamo" -> "albuterol",
        "Parol" (Turkish brand) -> "acetaminophen",  "varfarin" -> "warfarin"

    Returns (name, suggestions):
        name        the matched drug name, or None if nothing is close enough
        suggestions up to 3 similar names when there is no match
    """
    query = " ".join(drug_name.lower().split())
    query = ALIASES.get(query, query)
    names = get_drug_names(db_path)

    if query in names:
        return query, []

    # Turkish brand or ingredient name: "Parol" -> acetaminophen, "varfarin" -> warfarin
    from app.turkish import english_name  # imported here: app.turkish imports this module
    turkish = english_name(query) if db_path is None else None
    if turkish in names:
        return turkish, []

    aliases = get_aliases(db_path)
    choices = list(names) + list(aliases)  # a typo in another name is fixed too
    best = process.extractOne(query, choices, scorer=fuzz.ratio, score_cutoff=MATCH_CUTOFF)
    if best:
        return aliases.get(best[0], best[0]), []

    close = process.extract(query, choices, scorer=fuzz.ratio, limit=6, score_cutoff=SUGGEST_CUTOFF)
    suggestions = []
    for name, _score, _index in close:
        name = aliases.get(name, name)
        if name not in suggestions:
            suggestions.append(name)
    return None, suggestions[:3]


def get_side_effects(drug_name, db_path=None):
    """Return the known side effects of a drug, most frequent first.

    Each item is a dict:
        {"side_effect": "Nausea", "frequency": "common", "freq_lower": 0.01,
         "freq_upper": 0.1, "boxed_warning": False, "sources": ["OnSIDES", "SIDER"]}
    Frequency values are None when the label gives no frequency (only SIDER
    has frequencies). boxed_warning is True when an OnSIDES label lists the
    side effect in its boxed warning, the most serious kind of warning.
    Returns an empty list if the drug is not in the database.

    One drug can have several ids: two forms of omeprazole in SIDER, the same
    drug in both SIDER and OnSIDES, or under two names ("salbutamol" in SIDER,
    "albuterol" in OnSIDES). Their side effects are merged;
    for a side effect found twice we keep the higher frequency.
    """
    name = drug_name.strip().lower()
    names = _all_names_of(ALIASES.get(name, name))
    with closing(_connect(db_path)) as con:
        rows = con.execute(QUERY.format(placeholders=", ".join("?" * len(names))), names).fetchall()

    merged = {}
    for se_name, text, lower, upper, boxed, source in rows:
        item = merged.setdefault(se_name, {
            "side_effect": se_name,
            "frequency": None,
            "freq_lower": None,
            "freq_upper": None,
            "boxed_warning": False,
            "sources": [],
        })
        if upper is not None and (item["freq_upper"] is None or upper > item["freq_upper"]):
            item.update(frequency=text, freq_lower=lower, freq_upper=upper)
        item["boxed_warning"] = item["boxed_warning"] or bool(boxed)
        if source not in item["sources"]:
            item["sources"] = sorted(item["sources"] + [source])

    # Known frequencies first (highest first), then the rest in A-Z order
    return sorted(
        merged.values(),
        key=lambda item: (item["freq_upper"] is None, -(item["freq_upper"] or 0), item["side_effect"]),
    )


def drugs_with_side_effect(side_effect, db_path=None):
    """Names of every drug whose label lists this side effect (case does not matter)."""
    with closing(_connect(db_path)) as con:
        rows = con.execute(
            "SELECT DISTINCT d.name FROM drugs AS d "
            "JOIN drug_side_effects AS dse ON dse.drug_id = d.id "
            "JOIN side_effects AS se ON se.id = dse.side_effect_id "
            "WHERE lower(se.name) = lower(?)", (side_effect.strip(),)).fetchall()
    return {ALIASES.get(name, name) for (name,) in rows}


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
        boxed = "  BOXED WARNING" if item["boxed_warning"] else ""
        print(f"  {item['side_effect']:<40} {item['frequency'] or '-':<15} "
              f"{'+'.join(item['sources'])}{boxed}")


if __name__ == "__main__":
    main()
