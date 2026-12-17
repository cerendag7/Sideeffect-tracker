"""Medicine stock: how many days are left, when to buy more, and expiry dates.

The phone keeps the numbers (pills left, daily dose, the box's DataMatrix code); the
backend only does the arithmetic, so no personal data is stored on the server.

    stock_status([{"medicine": "Parol", "pills_left": 10, "daily_dose": 3,
                   "datamatrix": "(01)08699536090115(21)A1(17)270131(10)L1"}])
"""

import math
from datetime import date, timedelta

from app.datamatrix import NotADataMatrix, parse_datamatrix
from app.safety import resolve
from app.turkish import lookup_barcode

REFILL_DAYS = 7    # "buy more" when the pills last this many days or fewer
EXPIRY_DAYS = 30   # "expires soon" within this many days


def _one(item, today):
    result = {
        "medicine": item.get("medicine"),
        "pills_left": item.get("pills_left"),
        "daily_dose": item.get("daily_dose"),
        "days_left": None,
        "runs_out_on": None,
        "refill_soon": None,
        "expiry": None,
        "expired": None,
        "expires_soon": None,
        "expires_before_finished": None,
        "serial": None,
        "batch": None,
        "product": None,
        "warnings": [],
    }

    pills, dose = item.get("pills_left"), item.get("daily_dose")
    if pills is not None and dose:
        days = math.floor(pills / dose)
        result.update(days_left=days, runs_out_on=(today + timedelta(days=days)).isoformat(),
                      refill_soon=days <= REFILL_DAYS)
        if days <= REFILL_DAYS:
            result["warnings"].append(
                "Out of this medicine today." if days == 0 else f"Only {days} day(s) left: buy more soon.")

    expiry = item.get("expiry")
    if item.get("datamatrix"):
        try:
            code = parse_datamatrix(item["datamatrix"], today=today)
        except NotADataMatrix as exc:
            result["warnings"].append(f"Could not read the DataMatrix code: {exc}")
        else:
            result.update(serial=code["serial"], batch=code["batch"])
            expiry = expiry or code["expiry"]
            product = lookup_barcode(code["barcode"])
            if product:
                result["product"] = product["product"]
                in_box = {i["drug"] for i in product["ingredients"] if i["drug"]}
                typed = set(resolve(result["medicine"])[0]) if result["medicine"] else set()
                if typed and in_box and not typed & in_box:
                    result["warnings"].append(
                        f"The scanned box is {product['product']}, not {result['medicine']}.")
                result["medicine"] = result["medicine"] or product["product"]

    if expiry:
        expiry_date = date.fromisoformat(str(expiry)[:10])
        result.update(expiry=expiry_date.isoformat(), expired=expiry_date < today,
                      expires_soon=today <= expiry_date <= today + timedelta(days=EXPIRY_DAYS))
        if result["expired"]:
            result["warnings"].append("This box has expired: do not use it.")
        elif result["expires_soon"]:
            result["warnings"].append(f"This box expires on {expiry_date.isoformat()}.")
        if result["runs_out_on"]:
            before = expiry_date < date.fromisoformat(result["runs_out_on"])
            result["expires_before_finished"] = before
            if before and not result["expired"]:
                result["warnings"].append("The box will expire before the pills are finished.")
    return result


def stock_status(items, today=None):
    """One result per item, in the same order (see _one for the fields)."""
    today = today or date.today()
    return [_one(item, today) for item in items]
