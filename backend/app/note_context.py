"""What a diary note says besides the symptoms (Student 2). Code only, no Gemini, no internet.

    time_phrases("Headache since Monday, worse after my dose", note_date=date(2026, 12, 24))
    -> [{"text": "since Monday", "kind": "since", "date": "2026-12-21", "medicine": None},
        {"text": "after my dose", "kind": "after_dose", "date": None, "medicine": None}]

    mentioned_medicines("I took a Nurofen for it", listed=["Parol"])
    -> [{"query": "Nurofen", "drugs": ["ibuprofen"]}]

    note_factors("Slept 3 hours and didn't drink much water")
    -> [{"id": "sleep", "words": ["Slept 3 hours"]}, {"id": "water", "words": ["didn't drink much water"]}]

Every "text" and "words" value is copied from the note as the user wrote it, so the app can
highlight it.
"""

from __future__ import annotations

import re
from datetime import date, timedelta

from app.drug_aliases import ALIASES
from app.safety import resolve
from app.sider import get_drug_names
from app.turkish import drugs_of_brand, english_name, fold

# ---------------------------------------------------------------- time

WEEKDAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august",
          "september", "october", "november", "december"]
NUMBER_WORDS = {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
                "seven": 7, "eight": 8, "nine": 9, "ten": 10, "a couple of": 2, "a few": 3}

_DAY = r"(?:mon|tues|wednes|thurs|fri|satur|sun)day"
_MONTH = r"(?:" + "|".join(MONTHS) + r")"
_NUM = r"(?:\d{1,3}|a couple of|a few|an?|one|two|three|four|five|six|seven|eight|nine|ten)"
_UNIT = r"(?:day|week|hour)s?"
_DOSE = (r"(?:my|the|this|today'?s|last|a|each|every)\s+(?:dose|pill|tablet|capsule|injection|shot|medicine|"
         r"medication|meds)")

# (kind, pattern). The first group, if any, is the part used for the date.
TIME_PATTERNS = [
    ("after_start", r"\bsince\s+(?:i\s+)?(?:started|starting|began|beginning)\s+(?:taking\s+|on\s+)?"
                    r"(?:the\s+|my\s+|this\s+)?(?:new\s+)?([\w-]+(?:\s+[\w-]+)?)"),
    ("after_start", r"\b(?:after|since)\s+(?:i\s+)?(?:started|starting)\s+(?:taking\s+)?([\w-]+)"),
    ("after_dose", rf"\bafter\s+(?:taking\s+|i\s+took\s+)?(?:{_DOSE}|(?:taking|i\s+took)\s+(?:it|them|(?:an?\s+|the\s+|my\s+|some\s+)?([\w-]+)))"),
    ("since", rf"\bsince\s+(yesterday|last\s+night|this\s+morning|this\s+week|last\s+week|today|"
              rf"(?:last\s+)?{_DAY}|{_NUM}\s+{_UNIT}\s+ago|(?:the\s+)?\d{{1,2}}(?:st|nd|rd|th)?(?:\s+(?:of\s+)?{_MONTH})?|"
              rf"{_MONTH}\s+\d{{1,2}}(?:st|nd|rd|th)?)"),
    ("since", rf"\bfor\s+(?:the\s+(?:last|past)\s+)?({_NUM}\s+{_UNIT})"),
    ("since", rf"\b(?:started|began|it\s+started)\s+(yesterday|last\s+night|this\s+morning|today|"
              rf"(?:on\s+|last\s+)?{_DAY}|{_NUM}\s+{_UNIT}\s+ago)"),
    ("when", rf"\b({_NUM}\s+{_UNIT}\s+ago)"),
    ("when", r"\b(yesterday|last\s+night|this\s+morning|this\s+evening|tonight|today)\b"),
    ("when", rf"\b(?:on|last)\s+({_DAY})"),
]


def _number(text):
    text = " ".join(text.split())
    return int(text) if text.isdigit() else NUMBER_WORDS.get(text)


def _date_of(part, note_date):
    """The calendar day a time phrase points to, or None. Weekdays are the latest one on or
    before the note date."""
    part = " ".join(part.lower().split())
    if part in ("today", "this morning", "this evening", "tonight"):
        return note_date
    if part in ("yesterday", "last night"):
        return note_date - timedelta(days=1)
    if part == "this week":
        return note_date - timedelta(days=note_date.weekday())
    if part == "last week":
        return note_date - timedelta(days=note_date.weekday() + 7)
    day = re.fullmatch(rf"(?:on\s+|last\s+)?({_DAY})", part)
    if day:
        back = (note_date.weekday() - WEEKDAYS.index(day[1])) % 7
        if part.startswith("last") and back == 0:
            back = 7
        return note_date - timedelta(days=back)
    ago = re.fullmatch(rf"({_NUM})\s+({_UNIT})(\s+ago)?", part)
    if ago:
        n = _number(ago[1])
        unit = ago[2].rstrip("s")
        if n is None or unit == "hour":
            return note_date if unit == "hour" else None
        days = n * (7 if unit == "week" else 1)
        # "for 3 days" = today and the 2 days before; "3 days ago" = 3 days back
        return note_date - timedelta(days=days if ago[3] else max(days - 1, 0))
    numbered = re.fullmatch(rf"(?:the\s+)?(\d{{1,2}})(?:st|nd|rd|th)?(?:\s+(?:of\s+)?({_MONTH}))?", part) or \
        re.fullmatch(rf"({_MONTH})\s+(\d{{1,2}})(?:st|nd|rd|th)?", part)
    if numbered:
        a, b = numbered.groups()
        day_no, month = (int(b), a) if not a.isdigit() else (int(a), b)
        month_no = MONTHS.index(month) + 1 if month else note_date.month
        year = note_date.year
        try:
            found = date(year, month_no, day_no)
            if found > note_date:  # "since the 28th" written on 3 January
                found = date(year - 1, month_no, day_no) if month else \
                    (found.replace(day=1) - timedelta(days=1)).replace(day=day_no)
            return found
        except ValueError:
            return None
    return None


def time_phrases(note, note_date=None):
    """Time information in the note, in the order it is written.

    kind: "since" (the symptom started then), "when" (something happened then),
          "after_dose" (after taking a medicine), "after_start" (since a medicine was started).
    date: ISO date when the phrase points to a day ("since Monday"), else None.
    medicine: for after_start / after_dose, the medicine word if one is written ("since I started Parol").
    """
    if not isinstance(note, str):
        return []
    note_date = note_date or date.today()
    text = note.replace("’", "'")
    found, taken = [], []
    for kind, pattern in TIME_PATTERNS:
        for match in re.finditer(pattern, text, re.I):
            start, end = match.span()
            if any(start < b and a < end for a, b in taken):
                continue
            taken.append((start, end))
            item = {"text": note[start:end], "kind": kind, "date": None, "medicine": None, "_at": start}
            if kind in ("since", "when"):
                day = _date_of(match.group(1), note_date)
                item["date"] = day.isoformat() if day else None
            else:
                word = (match.group(1) or "").split()
                word = [w for w in word if w.lower() not in ("medicine", "medication", "pill", "pills",
                                                              "tablet", "tablets", "meds", "it", "them",
                                                              "my", "the", "dose", "taking")]
                if word and _drugs_for(" ".join(word)):
                    item["medicine"] = " ".join(word)
            found.append(item)
    found.sort(key=lambda i: i["_at"])
    return [{k: v for k, v in item.items() if k != "_at"} for item in found]


def onset_date(phrases):
    """The earliest day a "since" or "when" phrase points to: when the symptom began. None if none."""
    days = [p["date"] for p in phrases if p["kind"] in ("since", "when") and p["date"]]
    return date.fromisoformat(min(days)) if days else None


# ---------------------------------------------------------------- medicines in the note

# Words that are also drug or brand names but are almost always meant as ordinary words.
NOT_MEDICINES = frozenset("""
water coffee tea alcohol caffeine nicotine sugar salt honey iron zinc oxygen sleep rest
vitamin vitamins magnesium calcium potassium sodium milk juice beer wine food bread
stress pain ache head heart chest skin face hand arm leg body day night week today morning
evening home work school exam run walk gym sun heat cold flu fever cough rash itch red
""".split())


def _drugs_for(name):
    """Database drug names for an exact name, alias or Turkish brand; [] if none. No guessing:
    "parol" and "nurofen" count, "parl" does not."""
    key = fold(name)
    if not key or key in NOT_MEDICINES or len(key) < 4:
        return []
    names = set(get_drug_names())
    if key in names:
        return [key]
    if ALIASES.get(key) in names:
        return [ALIASES[key]]
    brand = [d for d in drugs_of_brand(name) if d in names]
    if brand:
        return brand
    other = english_name(name)
    return [other] if other in names else []


def mentioned_medicines(note, listed=()):
    """Medicines written in the note that are not in the user's list (`listed`, any names).

    [{"query": "Nurofen", "drugs": ["ibuprofen"]}]; "query" is copied from the note.
    """
    if not isinstance(note, str):
        return []
    taking = set()
    for item in listed:
        name = item if isinstance(item, str) else item.get("name", "")
        taking.update(resolve(name)[0] if name.strip() else [])
    words = list(re.finditer(r"[^\W\d_][\w-]*", note))
    found, used = [], set()
    for size in (3, 2, 1):  # "insulin glargine" before "insulin"
        for i in range(len(words) - size + 1):
            if any(k in used for k in range(i, i + size)):
                continue
            start, end = words[i].start(), words[i + size - 1].end()
            phrase = note[start:end]
            drugs = _drugs_for(phrase)
            if not drugs:
                continue
            used.update(range(i, i + size))
            if set(drugs) <= taking or any(drugs == f["drugs"] for f in found):
                continue
            found.append({"query": phrase, "drugs": drugs, "_at": start})
    found.sort(key=lambda f: f["_at"])
    return [{"query": f["query"], "drugs": f["drugs"]} for f in found]


# ---------------------------------------------------------------- causes that are not medicines

NEGATIONS = r"\b(?:no|not|never|without|didn'?t|don'?t|haven'?t|hasn'?t|wasn'?t|isn'?t)\b"


def _p(*patterns):
    return re.compile("|".join(f"(?:{p})" for p in patterns), re.I)


# id: (title, patterns, negatable). Negatable: "I didn't drink alcohol" does not count.
FACTORS = {
    "sleep": ("Not enough sleep", _p(
        r"\bslept\s+(?:only\s+|just\s+|about\s+|around\s+)?(?:[0-5]|one|two|three|four|five|a\s+few|an?)\s+hours?",
        r"\b(?:only|just)\s+(?:[0-5]|one|two|three|four|five)\s+hours?\s+(?:of\s+)?sleep",
        r"\b(?:didn'?t|did\s+not|couldn'?t|could\s+not|can'?t|cannot)\s+sleep\b(?!\s+(?:well\s+)?because\s+of)",
        r"\bbarely\s+slept", r"\bhardly\s+slept", r"\bno\s+sleep\b", r"\bup\s+all\s+night",
        r"\bstayed\s+up\s+(?:late|all\s+night|until\s+\w+)", r"\blittle\s+sleep", r"\bsleepless\s+night",
        r"\bbad\s+night'?s?\s+sleep", r"\bslept\s+(?:badly|poorly|very\s+little)", r"\bpulled\s+an\s+all-?nighter",
    ), False),
    "alcohol": ("Alcohol", _p(
        r"\b(?:drank|drinking|had)\s+(?:a\s+lot\s+of\s+|some\s+|too\s+much\s+|a\s+few\s+|two\s+|three\s+|\d+\s+)?"
        r"(?:alcohol|beers?|wine|glasses\s+of\s+wine|vodka|raki|rakı|whiske?y|cocktails?|shots|drinks)",
        r"\bhang\s?over\b", r"\bhung\s?over\b", r"\bwent\s+out\s+drinking",
    ), True),
    "stress": ("Stress or worry", _p(
        r"\bstress(?:ed|ful)?\b", r"\bunder\s+(?:a\s+lot\s+of\s+)?pressure", r"\bexams?\b(?!ination)",
        r"\bdeadlines?\b", r"\bworried\b", r"\bworrying\b", r"\b(?:an\s+)?argument\b", r"\bfight\s+with\b",
        r"\boverwhelmed\b", r"\bbusy\s+(?:day|week)\b",
    ), True),
    "water": ("Not drinking enough water", _p(
        r"\b(?:didn'?t|did\s+not|haven'?t|have\s+not|forgot\s+to)\s+drink\s+(?:much|enough|any)?\s*water",
        r"\bnot\s+drinking\s+(?:much|enough)?\s*water", r"\bbarely\s+drank\s+(?:any\s+)?water",
        r"\b(?:little|no)\s+water\s+(?:today|all\s+day)", r"\bdehydrated\b", r"\bthirsty\s+all\s+day",
    ), False),
    "caffeine": ("Too much caffeine", _p(
        r"\b(?:[2-9]|1\d|two|three|four|five|six|several|many|lots\s+of|a\s+lot\s+of|too\s+much)\s+"
        r"(?:(?:big\s+)?(?:cups?|mugs?|glasses)\s+of\s+)?(?:coffees?|espressos?|(?:black\s+)?teas?)\b",
        r"\benergy\s+drinks?\b", r"\bcaffeine\b",
    ), True),
    "missed_meal": ("A missed meal", _p(
        r"\bskipped\s+(?:breakfast|lunch|dinner|a\s+meal|meals)",
        r"\b(?:didn'?t|did\s+not|haven'?t|have\s+not)\s+(?:eat|eaten)\b(?:\s+(?:anything|much))?",
        r"\bon\s+an\s+empty\s+stomach", r"\bfasting\b", r"\bforgot\s+to\s+eat",
    ), False),
    "exercise": ("Heavy exercise or physical work", _p(
        r"\b(?:went\s+to\s+the\s+)?gym\b", r"\bwork(?:ed)?\s*out\b", r"\bworkout\b", r"\bwent\s+running\b",
        r"\bran\s+\d+\s*(?:km|kilometres|kilometers|miles)", r"\b(?:long|hard)\s+(?:run|hike|walk|training)\b",
        r"\blifted\s+(?:heavy|weights)", r"\bmoved\s+(?:house|furniture)",
    ), True),
    "heat": ("Hot weather or too much sun", _p(
        r"\bhot\s+(?:weather|day)", r"\b(?:in|under)\s+the\s+sun\b", r"\bsunburn(?:t|ed)?\b", r"\bheat\s?wave\b",
        r"\bat\s+the\s+beach\b",
    ), True),
    "screen": ("Long hours at a screen", _p(
        r"\b(?:at\s+the\s+|on\s+the\s+|in\s+front\s+of\s+the\s+)?(?:computer|laptop|screen|phone)\s+all\s+day",
        r"\b\d+\s+hours\s+(?:at|on)\s+(?:the\s+)?(?:computer|laptop|screen|phone)", r"\bgaming\s+all\s+night",
    ), True),
    "infection": ("An infection such as a cold or the flu", _p(
        r"\bcaught\s+(?:a\s+)?(?:cold|the\s+flu|a\s+bug|something)", r"\bhave\s+(?:a\s+)?(?:cold|the\s+flu)\b",
        r"\beveryone\s+(?:at\s+\w+\s+)?is\s+sick", r"\bmy\s+\w+\s+(?:is|was)\s+sick\b",
    ), True),
    "food": ("Something you ate", _p(
        r"\bspicy\s+food", r"\bfast\s+food", r"\bate\s+(?:something|out|street\s+food|seafood|a\s+lot)",
        r"\bfood\s+poisoning", r"\bheavy\s+(?:meal|dinner|lunch)", r"\bafter\s+(?:eating|dinner|lunch|breakfast)",
    ), True),
    "new_medicine": ("A new medicine or a new dose", _p(
        r"\bnew\s+(?:medicine|medication|pill|pills|tablet|tablets|meds|prescription|dose)",
        r"\bstarted\s+(?:taking|a\s+new|on\s+a\s+new)", r"\b(?:higher|bigger|double|extra)\s+dose",
        r"\b(?:doubled|increased|changed)\s+(?:my\s+|the\s+)?dose", r"\bswitched\s+(?:to|from)\b",
    ), True),
    "allergy": ("Allergy to the medicine or an ingredient in it", _p(
        r"\ballerg(?:y|ic|ies)\b", r"\bpollen\b", r"\bbee\s+sting", r"\bstung\s+by",
    ), True),
    "hormones": ("Hormonal changes", _p(
        r"\b(?:my\s+)?period\b", r"\bmenstrua\w*", r"\bpregnan\w*", r"\bmenopaus\w*",
    ), True),
}


def _negated(text, start):
    before = text[max(0, start - 40):start]
    clause = re.split(r"[.;!?,]|\bbut\b", before)[-1]
    return re.search(NEGATIONS, clause, re.I) is not None


def note_factors(note, allergies=()):
    """Possible causes that are not medicines, found in the note: [{"id", "title", "words"}].

    Allergies saved in the profile count as the "allergy" factor even if the note does not say so.
    """
    text = note.replace("’", "'") if isinstance(note, str) else ""
    found = []
    for factor_id, (title, pattern, negatable) in FACTORS.items():
        words = []
        for match in pattern.finditer(text):
            if negatable and _negated(text, match.start()):
                continue
            phrase = note[match.start():match.end()].strip()
            if phrase and phrase.lower() not in [w.lower() for w in words]:
                words.append(phrase)
        if factor_id == "allergy":
            words += [f"allergy: {a.strip()}" for a in allergies if a and a.strip()]
        if words:
            found.append({"id": factor_id, "title": title, "words": words})
    return found
