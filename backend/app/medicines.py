"""How a medicine is taken (type, start and end date) and the timing rule.

The app may send a medicine as a plain name ("Parol") or with its schedule:

    {"name": "Parol", "type": "set_days", "start_date": "2026-12-20", "days": 5}

type        "regular"       taken every day, no end ("Regularly")
            "until_better"  taken until the user feels better; end_date when they mark it finished
            "set_days"      taken for a set number of days: end_date = start_date + days - 1
start_date  first day (optional)
end_date    last day (optional; for "set_days" it is calculated from `days` when missing)

Timing rule: a symptom can only come from a medicine the user was taking when the symptom
was noted. A symptom noted before the first dose cannot be caused by it, and a symptom noted
more than GRACE_DAYS after the last dose is unlikely to be.
"""

from datetime import date, timedelta

TYPES = ("regular", "until_better", "set_days")

# Side effects can last a few days after the last dose
GRACE_DAYS = 3


def _as_date(value):
    if value is None or isinstance(value, date):
        return value
    return date.fromisoformat(str(value))


def schedule(medicine, today=None):
    """A medicine (name or dict) -> {"name", "type", "start_date", "end_date", "status"}.

    status: "active", "finished" (end date passed) or "not_started" (start date in the future);
    null when nothing is known about the dates.
    """
    today = today or date.today()
    if isinstance(medicine, str):
        return {"name": medicine, "type": None, "start_date": None, "end_date": None, "status": None}
    kind = medicine.get("type")
    start = _as_date(medicine.get("start_date"))
    end = _as_date(medicine.get("end_date"))
    if end is None and kind == "set_days" and start and medicine.get("days"):
        end = start + timedelta(days=int(medicine["days"]) - 1)
    if start and start > today:
        status = "not_started"
    elif end and end < today:
        status = "finished"
    elif start or end or kind:
        status = "active"
    else:
        status = None
    return {
        "name": medicine["name"],
        "type": kind,
        "start_date": start.isoformat() if start else None,
        "end_date": end.isoformat() if end else None,
        "status": status,
    }


def timing(med, noted_on):
    """Does the date of a symptom fit the medicine's dates?

    med: a schedule() dict. Returns {"status", "fits", "days", "message"}:
        "while_taking"      noted on day `days` of taking it (day 1 = start date)
        "after_end_recent"  noted `days` day(s) after the last dose, within GRACE_DAYS
        "after_end"         noted `days` days after the last dose: unlikely to be the cause
        "before_start"      noted `days` day(s) before the first dose: cannot be the cause
        "unknown"           no start date
    """
    noted_on = _as_date(noted_on)
    start, end = _as_date(med.get("start_date")), _as_date(med.get("end_date"))
    name = med.get("query") or med.get("name") or med.get("drug")  # as the user wrote it: "Parol"
    if noted_on is None or (start is None and end is None):
        return {"status": "unknown", "fits": None, "days": None, "message": None}
    if start and noted_on < start:
        days = (start - noted_on).days
        return {"status": "before_start", "fits": False, "days": days,
                "message": f"Noted {days} day(s) before you started {name}, so {name} cannot be the cause."}
    if end and noted_on > end:
        days = (noted_on - end).days
        if days <= GRACE_DAYS:
            return {"status": "after_end_recent", "fits": True, "days": days,
                    "message": f"Noted {days} day(s) after your last {name}; side effects can last a few days."}
        return {"status": "after_end", "fits": False, "days": days,
                "message": f"Noted {days} days after you finished {name}, so {name} is unlikely to be the cause."}
    if start is None:
        return {"status": "unknown", "fits": None, "days": None, "message": None}
    days = (noted_on - start).days + 1
    return {"status": "while_taking", "fits": True, "days": days,
            "message": f"Noted on day {days} of taking {name}."}
