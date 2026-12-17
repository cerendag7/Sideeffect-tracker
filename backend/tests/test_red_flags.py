"""Emergency symptoms in a note: missing wordings and typing mistakes (app/red_flags.py)."""

import json
from pathlib import Path

import pytest

from app.red_flags import edit_distance, find_red_flags, red_flags_in_note, same_word
from app.symptoms import dictionary_evidence, extract_with_dictionary

NOTES = json.loads((Path(__file__).parent / "red_flag_notes.json").read_text(encoding="utf-8"))["notes"]
TERMS = ["Chest pain", "Dyspnoea", "Hypersensitivity", "Angioedema", "Anaphylactic reaction", "Swelling face"]


@pytest.mark.parametrize("item", NOTES, ids=[n["note"] for n in NOTES])
def test_shared_notes(item):
    assert red_flags_in_note(item["note"]) == item["flags"]


def test_found_words_are_the_writers_own_words():
    note = "Since 3 am my chset REALY hurts.\nAlso I can’t breathe"
    assert [(h.flag, h.found) for h in find_red_flags(note)] == [
        ("Chest pain", "chset REALY hurts"),
        ("Difficulty breathing", "can’t breathe"),
    ]


def test_negated_red_flag_still_warns_in_the_app_but_is_not_a_symptom():
    note = "No chest pain and no trouble breathing today"
    assert all(h.negated for h in find_red_flags(note))
    assert red_flags_in_note(note) == ["Chest pain", "Difficulty breathing"]
    assert extract_with_dictionary(note, TERMS) == []


def test_a_symptom_that_is_over_is_not_reported():
    assert extract_with_dictionary("The chest pain is gone", TERMS) == []


def test_heart_attack_warns_but_is_not_looked_up_as_a_side_effect():
    assert red_flags_in_note("It feels like a heart attack") == ["Chest pain"]
    assert extract_with_dictionary("It feels like a heart attack", TERMS) == []


@pytest.mark.parametrize("typed, wanted, same", [
    ("chset", "chest", True),
    ("hcest", "chest", True),       # first two letters swapped
    ("breating", "breathing", True),
    ("can", "cant", False),         # short words must be exact: the opposite meaning
    ("night", "tight", False),      # other first letter
    ("cheat", "chest", False),      # a real word
    ("sneezing", "squeezing", False),
])
def test_same_word(typed, wanted, same):
    assert same_word(typed, wanted) is same


def test_edit_distance():
    assert [edit_distance(a, b) for a, b in [("a", "a"), ("ab", "ba"), ("", "abc"), ("chest", "ches")]] == [0, 1, 3, 1]


def test_dictionary_gives_the_words_behind_each_symptom():
    note = "My Head hurts and chset realy hurts, no rash."
    assert dictionary_evidence(note, TERMS + ["Headache", "Rash"]) == {
        "Headache": ["Head hurts"],
        "Chest pain": ["chset realy hurts"],
    }
