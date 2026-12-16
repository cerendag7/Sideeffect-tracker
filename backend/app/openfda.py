"""Adverse-event report counts from openFDA (FDA Adverse Event Reporting System).

SIDER and OnSIDES tell us what the drug label says. openFDA tells us how many reports
people and doctors have sent to the FDA about a drug and a side effect.

    count_reports("aspirin", "Nausea") -> 28623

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

import os
import sqlite3
from contextlib import closing
from pathlib import Path

import requests

OPENFDA_URL = "https://api.fda.gov/drug/event.json"
CACHE_PATH = Path(__file__).resolve().parent.parent / "data" / "openfda_cache.db"
TIMEOUT_SECONDS = 10


def _connect(cache_path):
    con = sqlite3.connect(cache_path)
    con.execute(
        "CREATE TABLE IF NOT EXISTS report_counts ("
        " drug TEXT, side_effect TEXT, reports INTEGER,"
        " PRIMARY KEY (drug, side_effect))"
    )
    return con


def _ask_openfda(drug_name, side_effect):
    """Number of FDA reports for this drug and reaction. None if openFDA is unreachable."""
    search = (
        f'patient.drug.activesubstance.activesubstancename:"{drug_name}"'
        f' AND patient.reaction.reactionmeddrapt.exact:"{side_effect.upper()}"'
    )
    params = {"search": search, "limit": 1}
    api_key = os.environ.get("OPENFDA_API_KEY")
    if api_key:
        params["api_key"] = api_key

    try:
        response = requests.get(OPENFDA_URL, params=params, timeout=TIMEOUT_SECONDS)
    except requests.RequestException:
        return None
    if response.status_code == 404:  # openFDA's way of saying "no reports"
        return 0
    if not response.ok:  # rate limit or server error: try again next time
        return None
    try:
        return int(response.json()["meta"]["results"]["total"])
    except (ValueError, KeyError, TypeError):  # an answer we do not understand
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

        reports = _ask_openfda(drug_name, side_effect)
        if reports is not None:  # do not cache failures
            con.execute(
                "INSERT OR REPLACE INTO report_counts VALUES (?, ?, ?)", (drug_name, side_effect, reports)
            )
        return reports
