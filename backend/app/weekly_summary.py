"""Weekly summary of the diary in a few sentences (Student 2).

The app sends only the results of the week (dates, symptom names, alert levels), never the notes.
Counting is always done here, in code. Gemini may only put the counts into friendlier sentences, and
its text is used only if check_text() finds nothing new in it; otherwise the plain sentences are used.
"""

from __future__ import annotations

import json
import re
from collections import Counter
from datetime import date
from typing import Any, Callable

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


def weekly_summary(
    days: list[dict[str, Any]],
    *,
    use_ai: bool,
    all_symptoms: list[str] = (),
    ask_fn: Callable[[str], str] | None = None,
) -> dict[str, Any]:
    facts = count_facts(days)
    plain = {"text": plain_text(facts) + emergency_text(facts), "method": "plain", "warning": None}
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
    return {"text": text + emergency_text(facts), "method": "gemini", "warning": None}
