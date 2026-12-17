"""Drug label text from openFDA (the US package insert of a drug).

    get_label("warfarin") -> {"boxed_warning": "WARNING: BLEEDING RISK ...",
                              "contraindications": "...", "warnings": "...",
                              "drug_interactions": "..."}

The interaction, allergy and disease warnings (app/safety.py) search these
sections. Labels are saved in data/openfda_cache.db (table labels), so each
drug is asked only once. A drug without a label is saved as {} (no sections).
Returns None when openFDA could not be reached (nothing is saved then).
"""

import json
import os
import sqlite3
from contextlib import closing

import requests

from app import openfda

LABEL_URL = "https://api.fda.gov/drug/label.json"
TIMEOUT_SECONDS = 15

# Section name in our answer -> openFDA fields (old labels use "warnings" and "precautions")
SECTIONS = {
    "boxed_warning": ["boxed_warning"],
    "contraindications": ["contraindications"],
    "warnings": ["warnings_and_cautions", "warnings", "precautions"],
    "drug_interactions": ["drug_interactions"],
}


def _connect():
    con = sqlite3.connect(openfda.CACHE_PATH)
    con.execute("CREATE TABLE IF NOT EXISTS labels (drug TEXT PRIMARY KEY, sections TEXT)")
    return con


def _pick(results, drug_name):
    """The label of the drug alone if there is one (not a combination product)."""
    for result in results:
        substances = result.get("openfda", {}).get("substance_name", [])
        if len(substances) == 1 and drug_name.lower() in substances[0].lower():
            return result
    return results[0]


def _ask_label(drug_name):
    """{section: text} from openFDA; {} if it has no label; None if unreachable."""
    params = {"search": f'openfda.generic_name:"{drug_name}"', "limit": 10}
    api_key = os.environ.get("OPENFDA_API_KEY")
    if api_key:
        params["api_key"] = api_key
    try:
        response = requests.get(LABEL_URL, params=params, timeout=TIMEOUT_SECONDS)
    except requests.RequestException:
        return None
    if response.status_code == 404:
        return {}
    if not response.ok:
        return None
    try:
        label = _pick(response.json()["results"], drug_name)
    except (ValueError, KeyError, IndexError, TypeError):
        return None
    sections = {}
    for name, fields in SECTIONS.items():
        text = " ".join(" ".join(label.get(field, [])) for field in fields).strip()
        if text:
            sections[name] = text
    return sections


def get_label(drug_name):
    """{section: text} of a drug's label ({} if none), or None if openFDA is unreachable."""
    with closing(_connect()) as con, con:
        row = con.execute("SELECT sections FROM labels WHERE drug = ?", (drug_name,)).fetchone()
        if row:
            return json.loads(row[0])
        sections = _ask_label(drug_name)
        if sections is not None:
            con.execute("INSERT OR REPLACE INTO labels VALUES (?, ?)", (drug_name, json.dumps(sections)))
        return sections
