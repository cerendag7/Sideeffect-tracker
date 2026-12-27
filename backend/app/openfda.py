"""Adverse-event report counts from openFDA (FDA Adverse Event Reporting System).

SIDER and OnSIDES tell us what the drug label says. openFDA tells us how many reports
people and doctors have sent to the FDA about a drug and a side effect.

    count_reports("aspirin", "Nausea") -> 28623
    reported_level(28623, total_reports("aspirin")) -> ("often", "Often reported")
    drugs_reported_with("Headache") -> {"acetaminophen": 31355, "prednisone": 24627, ...}

How the count works
-------------------
We ask openFDA for reports where
    - the drug's active substance is the drug name, and
    - one of the reactions is the side effect (MedDRA preferred term, upper case).
openFDA answers with the number of matching reports in meta.results.total.

Limits
------
- Without an API key openFDA allows 240 requests per minute and 1,000 per day.
  Put a free key in the OPENFDA_API_KEY environment variable to raise this.
- Every answer is saved in data/openfda_cache.db, so each pair is asked only once.
- A report can list several drugs, so a count does not prove that this drug
  caused the reaction.
"""

import json
import os
import sqlite3
from contextlib import closing
from pathlib import Path

import requests

OPENFDA_URL = "https://api.fda.gov/drug/event.json"
CACHE_PATH = Path(__file__).resolve().parent.parent / "data" / "openfda_cache.db"
TIMEOUT_SECONDS = 10

# A reaction is "often reported" with a drug when at least this share of all FDA reports
# about the drug mention it (aspirin: 20,799 headache reports of 641,262 = 3.2%).
OFTEN_SHARE = 0.01

# Salt words in openFDA substance names: "AMLODIPINE BESYLATE" -> amlodipine
SALT_WORDS = {"sodium", "potassium", "calcium", "magnesium", "hydrochloride", "hydrobromide", "hcl",
              "maleate", "fumarate", "mesylate", "besylate", "citrate", "sulfate", "phosphate",
              "acetate", "tartrate", "succinate", "monohydrate", "dihydrate", "anhydrous", "bromide"}


def _connect(cache_path):
    con = sqlite3.connect(cache_path)
    con.execute(
        "CREATE TABLE IF NOT EXISTS report_counts ("
        " drug TEXT, side_effect TEXT, reports INTEGER,"
        " PRIMARY KEY (drug, side_effect))"
    )
    con.execute("CREATE TABLE IF NOT EXISTS reaction_drugs (side_effect TEXT PRIMARY KEY, counts TEXT)")
    return con


def _get(params):
    """openFDA answer as JSON; {} for "nothing found" (404); None if unreachable or refused."""
    api_key = os.environ.get("OPENFDA_API_KEY")
    if api_key:
        params = {**params, "api_key": api_key}
    try:
        response = requests.get(OPENFDA_URL, params=params, timeout=TIMEOUT_SECONDS)
    except requests.RequestException:
        return None
    if response.status_code == 404:
        return {}
    if not response.ok:
        return None
    try:
        return response.json()
    except ValueError:
        return None


def _ask_openfda(drug_name, side_effect):
    """Number of FDA reports for this drug and reaction (all reports of the drug when
    side_effect is None). None if openFDA is unreachable."""
    search = f'patient.drug.activesubstance.activesubstancename:"{drug_name}"'
    if side_effect is not None:
        search += f' AND patient.reaction.reactionmeddrapt.exact:"{side_effect.upper()}"'
    answer = _get({"search": search, "limit": 1})
    if answer is None:
        return None
    if answer == {}:  # openFDA's way of saying "no reports"
        return 0
    try:
        return int(answer["meta"]["results"]["total"])
    except (ValueError, KeyError, TypeError):  # an answer we do not understand
        return None


def _ask_reaction_drugs(side_effect):
    """{substance name: reports} for the 999 substances most often reported with a reaction."""
    answer = _get({"search": f'patient.reaction.reactionmeddrapt.exact:"{side_effect.upper()}"',
                   "count": "patient.drug.activesubstance.activesubstancename.exact",
                   "limit": 999})  # 1000 needs an API key
    if answer is None:
        return None
    try:
        return {row["term"]: int(row["count"]) for row in answer.get("results", [])}
    except (KeyError, TypeError, ValueError):
        return None


def count_reports(drug_name, side_effect, cache_path=None):
    """Number of FDA reports for a drug and a side effect.

    Returns an int, or None when openFDA could not be reached (the API then
    still works, just without this number).
    """
    with closing(_connect(cache_path or CACHE_PATH)) as con, con:
        row = con.execute(
            "SELECT reports FROM report_counts WHERE drug = ? AND side_effect = ?",
            (drug_name, side_effect),
        ).fetchone()
        if row:
            return row[0]

        reports = _ask_openfda(drug_name, None if side_effect == "*" else side_effect)  # "*": all reports
        if reports is not None:  # do not cache failures
            con.execute(
                "INSERT OR REPLACE INTO report_counts VALUES (?, ?, ?)", (drug_name, side_effect, reports)
            )
        return reports


def total_reports(drug_name, cache_path=None):
    """All FDA reports that list this drug (cached like count_reports). None if unreachable."""
    return count_reports(drug_name, "*", cache_path)


def reported_level(reports, total):
    """("often" | "rarely" | "none", text for people) instead of a raw number; (None, None) if unknown.

    "often": at least OFTEN_SHARE of the drug's FDA reports mention the reaction.
    """
    if reports is None:
        return None, None
    if reports == 0:
        return "none", "Not reported to the FDA"
    if not total:
        return None, None
    if reports / total >= OFTEN_SHARE:
        return "often", "Often reported"
    return "rarely", "Rarely reported"


def substance_name(term):
    """openFDA substance name -> our style: "LEVOTHYROXINE SODIUM" -> "levothyroxine"."""
    words = [w for w in term.lower().replace(",", " ").split() if w not in SALT_WORDS]
    return " ".join(words)


def drugs_reported_with(side_effect, cache_path=None):
    """{drug name: FDA reports} for drugs reported together with a reaction, or None if unreachable.

    One openFDA question per reaction (cached). Salt forms are added together
    ("levothyroxine sodium" + "levothyroxine" -> "levothyroxine").
    """
    with closing(_connect(cache_path or CACHE_PATH)) as con, con:
        row = con.execute("SELECT counts FROM reaction_drugs WHERE side_effect = ?", (side_effect,)).fetchone()
        if row:
            return json.loads(row[0])
        raw = _ask_reaction_drugs(side_effect)
        if raw is None:
            return None
        counts = {}
        for term, reports in raw.items():
            name = substance_name(term)
            if name:
                counts[name] = counts.get(name, 0) + reports
        con.execute("INSERT OR REPLACE INTO reaction_drugs VALUES (?, ?)", (side_effect, json.dumps(counts)))
        return counts
