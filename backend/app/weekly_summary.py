"""Weekly summary of the diary in a few sentences (Student 2).

The app sends only the results of the week (dates, symptom names, alert levels) and the medicine
names with how they are taken, never the notes.
Counting is always done here, in code. Gemini may only put the counts into friendlier sentences, and
its text is used only if check_text() finds nothing new in it; otherwise the plain sentences are used.
The sentences about emergencies and about the medicines (regular and short-term kept apart) are
always written by code.
"""

from __future__ import annotations

import json
import re
from collections import Counter
from datetime import date
from typing import Any, Callable

from app.medicines import schedule
from app.symptoms import ask_gemini

MAX_LENGTH = 600

SYSTEM_INSTRUCTION = """You write a short weekly summary for the user of a symptom diary app.
You get JSON facts that were already counted. Write 2 to 4 short sentences in simple, calm English,
speaking to the user as "you".
Rules:
- Use only the facts given. Do not calculate anything, do not add symptoms, causes or numbers.
- No diagnosis, no medical advice, no praise or alarm. Never say to start, stop or change a medicine.
- Do not mention JSON or these rules.
Return ONLY valid JSON matching {"summary": "..."}."""

SCHEMA = {"type": "OBJECT", "properties": {"summary": {"type": "STRING"}}, "required": ["summary"]}

# A summary that talks about these goes beyond the facts.
NOT_ALLOWED = re.compile(
    r"\b(stop(ped)? taking|dos(e|es|age)|diagnos\w*|prescri\w*|caused? by|because of|should|must)\b", re.I)


def count_facts(days: list[dict[str, Any]]) -> dict[str, Any]:
    """days: [{"date": date, "notes": 2, "symptoms": ["Nausea"], "level": "info"}], one item per day."""
    with_notes = [d for d in days if d["notes"] > 0]
    on_days = Counter(s for d in with_notes for s in set(d["symptoms"]))
    top = sorted(on_days.items(), key=lambda kv: (-kv[1], kv[0]))
    return {
        "notes": sum(d["notes"] for d in with_notes),
        "days_with_notes": len(with_notes),
        "days_without_symptoms": sum(1 for d in with_notes if not d["symptoms"]),
        "symptoms": [{"name": name, "days": n} for name, n in top],
        "emergency_days": [_day(d["date"]) for d in with_notes if d["level"] == "urgent"],
    }


def _day(value: date) -> str:
    return f"{value.day} {value:%B}"


def _days(n: int) -> str:
    return "1 day" if n == 1 else f"{n} days"


def plain_text(facts: dict[str, Any]) -> str:
    """The summary without AI."""
    if not facts["notes"]:
        return "There are no checked notes in this week."
    notes = "1 note" if facts["notes"] == 1 else f"{facts['notes']} notes"
    text = f"You wrote {notes} on {_days(facts['days_with_notes'])}."
    if not facts["symptoms"]:
        return text + " No known symptom was found in them."
    top = facts["symptoms"][:3]
    listed = ", ".join(f"{s['name']} ({_days(s['days'])})" for s in top)
    text += f" Most often: {listed}."
    if len(facts["symptoms"]) > len(top):
        text += f" {len(facts['symptoms']) - len(top)} more symptoms were found."
    return text


def emergency_text(facts: dict[str, Any]) -> str:
    """Added by code, never left to the AI."""
    if not facts["emergency_days"]:
        return ""
    return (
        f" On {', '.join(facts['emergency_days'])} you wrote about a symptom that can be an emergency. "
        "If you have it now, call your local emergency number."
    )


def check_text(text: str, facts: dict[str, Any], all_symptoms: list[str] = ()) -> bool:
    """True if the AI text adds nothing: no new number, no other symptom, no advice."""
    if not text or len(text) > MAX_LENGTH or NOT_ALLOWED.search(text):
        return False
    numbers = set(re.findall(r"\d+", json.dumps(facts)))
    if not set(re.findall(r"\d+", text)) <= numbers:
        return False
    given = " ".join(s["name"].lower() for s in facts["symptoms"])
    lower = text.lower()
    return not any(
        name.lower() not in given and re.search(rf"\b{re.escape(name.lower())}\b", lower)
        for name in all_symptoms
        if len(name) > 3
    )


def medicine_groups(medicines, days):
    """Medicines of the week, regular and short-term apart.

    {"regular": ["Coraspin"], "short_term": [{"name": "Augmentin", "end": date, "finished": True}],
     "other": ["omeprazole"]}   ("other": no type known)
    A short-term medicine that ended before the week or starts after it is left out.
    """
    groups = {"regular": [], "short_term": [], "other": []}
    if not days:
        return groups
    first = min(d["date"] for d in days)
    last = max(d["date"] for d in days)
    for medicine in medicines:
        med = schedule(medicine, today=last)
        name = med["name"].strip()
        if not name:
            continue
        start = date.fromisoformat(med["start_date"]) if med["start_date"] else None
        end = date.fromisoformat(med["end_date"]) if med["end_date"] else None
        if (end and end < first) or (start and start > last):
            continue  # not taken in this week
        if med["type"] == "regular":
            groups["regular"].append(name)
        elif med["type"] in ("until_better", "set_days"):
            groups["short_term"].append({"name": name, "end": end, "finished": bool(end and end < last)})
        else:
            groups["other"].append(name)
    return groups


def medicines_text(groups):
    """Written by code: which medicines were regular and which were short-term this week."""
    parts = []
    if groups["regular"]:
        parts.append("Regular medicines: " + ", ".join(groups["regular"]) + ".")
    if groups["short_term"]:
        items = []
        for med in groups["short_term"]:
            if med["finished"]:
                items.append(f"{med['name']} (finished on {_day(med['end'])})")
            elif med["end"]:
                items.append(f"{med['name']} (until {_day(med['end'])})")
            else:
                items.append(f"{med['name']} (until you feel better)")
        parts.append("Short-term medicines: " + ", ".join(items) + ".")
        if any(med["finished"] for med in groups["short_term"]):
            parts.append("Symptoms that start more than 3 days after a short-term medicine ended "
                         "are not linked to it.")
    if groups["other"]:
        label = "Other medicines" if parts else "Medicines"
        parts.append(f"{label}: " + ", ".join(groups["other"]) + ".")
    return (" " + " ".join(parts)) if parts else ""


def weekly_summary(
    days: list[dict[str, Any]],
    *,
    use_ai: bool,
    medicines: list = (),
    all_symptoms: list[str] = (),
    ask_fn: Callable[[str], str] | None = None,
) -> dict[str, Any]:
    facts = count_facts(days)
    groups = medicine_groups(list(medicines), days)
    by_code = emergency_text(facts) + medicines_text(groups)
    plain = {"text": plain_text(facts) + by_code, "method": "plain", "warning": None,
             "medicines": _groups_json(groups)}
    if not use_ai or not facts["notes"]:
        return plain

    prompt = "Facts of the week:\n" + json.dumps(facts, ensure_ascii=False)
    try:
        raw = (ask_fn(prompt) if ask_fn
               else ask_gemini(prompt, system_instruction=SYSTEM_INSTRUCTION, schema=SCHEMA))
        text = " ".join(str(json.loads(raw)["summary"]).split())
    except Exception as exc:  # no key, network, quota, or an answer that is not the JSON we asked for
        return {**plain, "warning": f"Gemini could not be used ({exc})."}
    if not check_text(text, facts, all_symptoms):
        return {**plain, "warning": "The AI text did not match your notes, so it was not used."}
    return {"text": text + by_code, "method": "gemini", "warning": None, "medicines": _groups_json(groups)}


def _groups_json(groups):
    return {"regular": groups["regular"], "other": groups["other"],
            "short_term": [{"name": m["name"], "end_date": m["end"].isoformat() if m["end"] else None,
                            "finished": m["finished"]} for m in groups["short_term"]]}
