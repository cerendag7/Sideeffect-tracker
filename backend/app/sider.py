"""Read side effects from the SIDER database (built by scripts/build_db.py).

Try it from the backend folder:
    python -m app.sider aspirin
"""

import sqlite3
import sys
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent.parent / "data" / "sider.db"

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


def get_side_effects(drug_name, db_path=DB_PATH):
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
    with sqlite3.connect(db_path) as con:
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
    drug_name = " ".join(sys.argv[1:])
    side_effects = get_side_effects(drug_name)
    if not side_effects:
        print(f"'{drug_name}' not found")
        return
    print(f"{drug_name}: {len(side_effects)} side effects")
    for item in side_effects:
        print(f"  {item['side_effect']:<40} {item['frequency'] or '-'}")


if __name__ == "__main__":
    main()
