"""Finds emergency symptoms in a diary note, also when they are misspelled (Student 2).

    find_red_flags("My chset realy hurts and I cant breeth")
    -> Chest pain (found words "chset realy hurts"), Difficulty breathing ("cant breeth")

Works without Gemini and without internet. Two kinds of rules:
  PHRASES  words that stand next to each other: "shortness of breath"
  PAIRS    two words close together in one sentence part, so that new wordings are found
           without listing each one: chest ... hurts, can't ... breathe, face ... swollen

The app has the same rules in mobile/side_effect_tracker/lib/logic/red_flag_matcher.dart, for when
the server cannot be reached. tests/red_flag_notes.json is run against both: change both together.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

CHEST = "Chest pain"
BREATHING = "Difficulty breathing"
ALLERGY = "Severe allergic reaction"

# How far apart the two words of a pair may be. Filler words do not count.
MAX_WORDS_BETWEEN = 2
FILLER = frozenset(
    "a an the my me i im i'm is are was were feel feels feeling felt it its in on of at to with from "
    "very really realy so such quite bit little kind sort left right side this that again still been has "
    "have look looks get gets getting got gotten all whole too".split()
)
# A note is cut here: words on the two sides do not belong together.
CLAUSE_END = re.compile(r"[.;:!?,\n()]|\bbut\b|\balthough\b|\bthough\b", re.I)
WORD = re.compile(r"[^\W_]+(?:'[^\W_]+)*")

LINKS = frozenset("in on across around is are was were look looks feel feels got".split())

# "My chest does not hurt": a word like this between the two words of a pair cancels it.
NEGATIONS = frozenset(
    "no not without never none don't dont doesn't doesnt didn't didnt isn't isnt wasn't wasnt aren't "
    "arent denies stopped".split()
)
# A correct, common word that looks like a typo of another one.
NOT_A_TYPO = frozenset(
    "cheat cheap chess check heat heard hears smell smells spell spells spelling smelling threat "
    "sneezing pleasure barley allergy allergies".split()
)


@dataclass(frozen=True)
class Pair:
    flag: str
    term: str  # MedDRA name used by extract_with_dictionary
    first: tuple[str, ...]
    second: tuple[str, ...]
    # False: "head hurts and chest is fine", "dry throat and swollen ankles" do not count,
    # but "pain in my arm and chest" and "face is red and swollen" do (see LINKS).
    joined_by_and: bool = True


@dataclass(frozen=True)
class Phrase:
    flag: str
    term: str | None  # None: shown by the app, but not looked up as a side effect
    words: str


@dataclass(frozen=True)
class RedFlag:
    flag: str
    term: str | None
    found: str  # the writer's own words, exactly as in the note
    negated: bool  # "no chest pain"


_CHEST = ("chest", "breastbone", "sternum")
_CHEST_PAIN = (
    "pain", "pains", "pian", "painful", "hurt", "hurts", "hurting", "ache", "aches", "aching", "achy", "sore",
    "tight", "tightness", "tightening", "pressure", "heavy", "heaviness", "squeezing", "crushing",
    "stabbing", "stab", "burning", "discomfort", "killing",
)
_CANNOT = (
    "can't", "cant", "cannot", "couldn't", "couldnt", "unable", "hard", "harder", "hardly", "barely",
    "difficult", "difficulty", "difficulties", "trouble", "struggle", "struggling", "struggled",
    "problem", "problems",
)
_BREATHE = ("breathe", "breath", "breathing", "breeth", "breth", "breathin")
_BREATHING_IS = ("hard", "harder", "difficult", "difficulty", "difficulties", "trouble", "problem",
                 "problems", "laboured", "labored")
_SWOLLEN = ("swollen", "swelling", "swelled", "swells", "swell", "swole")
_FACE = ("face",)
_MOUTH_THROAT = ("tongue", "tounge", "lip", "lips", "lipps", "throat")
_CLOSING = ("closing", "closed", "closes", "tight", "tightening", "tightness")

PAIRS = (
    Pair(CHEST, "Chest pain", _CHEST, _CHEST_PAIN),
    Pair(CHEST, "Chest pain", _CHEST_PAIN, _CHEST, joined_by_and=False),
    Pair(BREATHING, "Dyspnoea", _CANNOT, _BREATHE, joined_by_and=False),
    Pair(BREATHING, "Dyspnoea", _BREATHE, _BREATHING_IS, joined_by_and=False),
    Pair(ALLERGY, "Swelling face", _SWOLLEN, _FACE),
    Pair(ALLERGY, "Swelling face", _FACE, _SWOLLEN, joined_by_and=False),
    Pair(ALLERGY, "Angioedema", _SWOLLEN, _MOUTH_THROAT),
    Pair(ALLERGY, "Angioedema", _MOUTH_THROAT, _SWOLLEN, joined_by_and=False),
    Pair(ALLERGY, "Angioedema", ("throat", "airway"), _CLOSING, joined_by_and=False),
)

PHRASES = (
    Phrase(CHEST, None, "having a heart attack"),
    Phrase(CHEST, None, "like a heart attack"),
    Phrase(CHEST, "Chest pain", "heart hurts"),
    Phrase(CHEST, "Chest pain", "heart pain"),
    Phrase(BREATHING, "Dyspnoea", "short of breath"),
    Phrase(BREATHING, "Dyspnoea", "shortness of breath"),
    Phrase(BREATHING, "Dyspnoea", "shortness breath"),
    Phrase(BREATHING, "Dyspnoea", "short breath"),
    Phrase(BREATHING, "Dyspnoea", "out of breath"),
    Phrase(BREATHING, "Dyspnoea", "gasping for air"),
    Phrase(BREATHING, "Dyspnoea", "gasping for breath"),
    Phrase(BREATHING, "Dyspnoea", "get enough air"),
    Phrase(BREATHING, "Dyspnoea", "breathless"),
    Phrase(BREATHING, "Dyspnoea", "suffocating"),
    Phrase(BREATHING, "Dyspnoea", "dyspnea"),
    Phrase(BREATHING, "Dyspnoea", "dyspnoea"),
    Phrase(ALLERGY, "Hypersensitivity", "allergic reaction"),
    Phrase(ALLERGY, "Hypersensitivity", "allergy reaction"),
    Phrase(ALLERGY, "Hypersensitivity", "severe allergic"),
    Phrase(ALLERGY, "Anaphylactic reaction", "allergic shock"),
    Phrase(ALLERGY, "Anaphylactic reaction", "anaphylaxis"),
    Phrase(ALLERGY, "Anaphylactic reaction", "anafilaxis"),
    Phrase(ALLERGY, "Anaphylactic reaction", "anaphylactic"),
    Phrase(ALLERGY, "Anaphylactic reaction", "anafilactic"),
    Phrase(ALLERGY, "Anaphylactic reaction", "anaphylactoid"),
)


def edit_distance(a: str, b: str) -> int:
    """Letters to add, remove, change or swap with the next one to get from a to b."""
    before, row = [], list(range(len(b) + 1))
    for i in range(1, len(a) + 1):
        older, before = before, row
        row = [i] + [0] * len(b)
        for j in range(1, len(b) + 1):
            row[j] = min(before[j] + 1, row[j - 1] + 1, before[j - 1] + (a[i - 1] != b[j - 1]))
            if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
                row[j] = min(row[j], older[j - 2] + 1)
    return row[-1]


def same_word(typed: str, wanted: str) -> bool:
    """Is `typed` the word `wanted`, allowing a typing mistake?

    Short words must be exact ("can breathe" is not "cant breathe"); 5-7 letters may have one
    mistake, longer words two. The first letter must be right, unless the first two are swapped.
    """
    if typed == wanted:
        return True
    if len(wanted) < 5 or "'" in wanted or typed in NOT_A_TYPO:
        return False
    if typed[0] != wanted[0] and typed[:2] != wanted[1::-1]:
        return False
    allowed = 1 if len(wanted) < 8 else 2
    return abs(len(typed) - len(wanted)) <= allowed and edit_distance(typed, wanted) <= allowed


def _one_of(typed: str, wanted: tuple[str, ...]) -> bool:
    return any(same_word(typed, w) for w in wanted)


def _clauses(note: str) -> list[list[re.Match[str]]]:
    """The words of each sentence part, with their place in the note."""
    parts, start = [], 0
    for end in [*CLAUSE_END.finditer(note), None]:
        stop = end.start() if end else len(note)
        words = list(WORD.finditer(note, start, stop))
        if words:
            parts.append(words)
        start = end.end() if end else stop
    return parts


def _lower_words(clause: list[re.Match[str]]) -> list[str]:
    """Lower-case words; "can not" and "not able" count as "cannot"."""
    words = [m.group().lower() for m in clause]
    for i in range(len(words) - 1):
        if (words[i] in ("can", "could") and words[i + 1] == "not") or (
            words[i] == "not" and words[i + 1] == "able"
        ):
            words[i], words[i + 1] = "cannot", "it"
    return words


def find_red_flags(note: str) -> list[RedFlag]:
    """Every emergency symptom in the note, in the order of PAIRS and PHRASES.

    "no chest pain" is returned with negated=True, so the caller decides what to do with it.
    """
    # Same length as the note, so the places found also fit the original text.
    text = note.replace("’", "'").replace("‘", "'")
    spans: list[tuple[int, int, RedFlag]] = []

    def add(rule: Pair | Phrase, clause: list[re.Match[str]], words: list[str], i: int, j: int) -> None:
        start, stop = clause[i].start(), clause[j].end()
        negated = any(w in NEGATIONS for w in words[max(0, i - 4):i])
        spans.append((start, stop, RedFlag(rule.flag, rule.term, note[start:stop], negated)))

    for clause in _clauses(text):
        words = _lower_words(clause)
        for rule in PAIRS:
            for i, word in enumerate(words):
                if not _one_of(word, rule.first):
                    continue
                between = 0
                for j in range(i + 1, len(words)):
                    if _one_of(words[j], rule.second):
                        blood_pressure = words[j] == "pressure" and words[j - 1] == "blood"
                        together = (rule.joined_by_and or words[j - 1] != "and"
                                    or any(w in LINKS for w in words[i + 1:j]))
                        if together and not blood_pressure:
                            add(rule, clause, words, i, j)
                            break
                    if words[j] in NEGATIONS:
                        break
                    if words[j] not in FILLER:
                        between += 1
                    if between > MAX_WORDS_BETWEEN:
                        break
        for phrase in PHRASES:
            wanted = phrase.words.split()
            for i in range(len(words) - len(wanted) + 1):
                if all(same_word(words[i + k], w) for k, w in enumerate(wanted)):
                    add(phrase, clause, words, i, i + len(wanted) - 1)

    hits: list[RedFlag] = []
    for start, stop, hit in spans:
        # "lips and tongue are swollen" also gives "tongue are swollen": keep the longer one.
        inside_longer = any(
            a <= start and stop <= b and (a, b) != (start, stop) and (o.flag, o.term) == (hit.flag, hit.term)
            for a, b, o in spans
        )
        if not inside_longer and hit not in hits:
            hits.append(hit)
    return hits


def red_flags_in_note(note: str) -> list[str]:
    """Names of the emergency groups in the note. Also for "no chest pain": better one warning
    too many than one too few (the same choice as in the app)."""
    found = {hit.flag for hit in find_red_flags(note)}
    return [flag for flag in (CHEST, BREATHING, ALLERGY) if flag in found]
