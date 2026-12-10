"""Unit tests for scripts/meddra_synonyms.py (OnSIDES term -> MedDRA preferred term)."""

import pytest

from scripts.meddra_synonyms import british_spelling, missing_targets, to_preferred_term

PREFERRED = {name.lower(): True for name in [
    "Haemorrhage", "Oedema peripheral", "Neuropathy peripheral", "Anaemia",
    "Diarrhoea", "Dyspnoea", "Pyrexia", "Seizure", "Angioedema",
]}


@pytest.mark.parametrize("term, expected", [
    ("Haemorrhage", "haemorrhage"),                     # already a preferred term
    ("Hemorrhage", "haemorrhage"),                      # US spelling
    ("Anemia", "anaemia"),
    ("Diarrhea", "diarrhoea"),
    ("Dyspnea", "dyspnoea"),
    ("Angioedema", "angioedema"),                       # no "angiooedema"
    ("Peripheral neuropathy", "neuropathy peripheral"),  # word order
    ("Peripheral edema", "oedema peripheral"),          # spelling + word order
    ("Bleeding", "haemorrhage"),                        # synonym
    ("Fever", "pyrexia"),
    ("Seizures", "seizure"),                            # first name that exists
])
def test_terms_are_mapped(term, expected):
    assert to_preferred_term(term, PREFERRED) == expected


@pytest.mark.parametrize("term", ["Cl", "Flu", "Blood pressure", "Neuropathy"])
def test_noise_and_vague_terms_are_skipped(term):
    assert to_preferred_term(term, PREFERRED) is None


def test_british_spelling():
    assert british_spelling("hypokalemia") == "hypokalaemia"
    assert british_spelling("methemoglobinemia") == "methaemoglobinaemia"
    assert british_spelling("oedema") == "oedema"  # unchanged


def test_missing_targets_lists_synonyms_with_no_preferred_term():
    missing = missing_targets(PREFERRED)
    assert "bleeding" not in missing  # Haemorrhage exists
    assert "anaphylaxis" in missing   # Anaphylactic reaction is not in PREFERRED
