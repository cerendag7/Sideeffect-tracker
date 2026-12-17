"""Read the square code (GS1 DataMatrix) printed on Turkish medicine boxes.

Every box sold in Türkiye carries a DataMatrix code with four fields (ITS, the drug tracking system):
    (01) GTIN          08699536090115  -> barcode 8699536090115
    (21) serial number unique for this one box
    (17) expiry date   YYMMDD, day 00 means the end of the month
    (10) batch number

A phone scanner returns the fields one after another, with an invisible
separator (ASCII 29, "GS") after the serial and batch numbers:
    "0108699536090115" "21ABC123" "\\x1d" "17280131" "10LOT42"
Some scanners show the codes in brackets instead: "(01)08699536090115(21)ABC123(17)280131(10)LOT42",
and some drop the separator. All three forms are accepted.

    parse_datamatrix("(01)08699536090115(21)ABC(17)280131(10)L1")
    -> {"gtin": "08699536090115", "barcode": "8699536090115", "serial": "ABC",
        "batch": "L1", "expiry": "2028-01-31"}
"""

import calendar
import re
from datetime import date

GS = "\x1d"
FIXED_LENGTH = {"01": 14, "11": 6, "15": 6, "17": 6}  # application identifiers with a fixed length
VARIABLE = {"10", "21"}
SYMBOLOGY_PREFIXES = ("]d2", "]C1", "]Q3")


class NotADataMatrix(ValueError):
    """The text is not a GS1 code we can read."""


def _expiry(yymmdd):
    """"280131" -> date(2028, 1, 31); "280100" -> date(2028, 1, 31) (end of month)."""
    year, month, day = 2000 + int(yymmdd[:2]), int(yymmdd[2:4]), int(yymmdd[4:])
    if not 1 <= month <= 12:
        raise NotADataMatrix(f"bad expiry date {yymmdd}")
    last = calendar.monthrange(year, month)[1]
    if day == 0:
        day = last
    if day > last:
        raise NotADataMatrix(f"bad expiry date {yymmdd}")
    return date(year, month, day)


def _fields_in_brackets(text):
    return dict(re.findall(r"\((\d{2})\)([^()]*)", text))


def _fields_in_a_row(text):
    """Read "01...21...<GS>17...10..." left to right."""
    fields, pos = {}, 0
    while pos < len(text):
        if text[pos] == GS:
            pos += 1
            continue
        ai = text[pos:pos + 2]
        pos += 2
        if ai in FIXED_LENGTH:
            fields[ai] = text[pos:pos + FIXED_LENGTH[ai]]
            pos += FIXED_LENGTH[ai]
        elif ai in VARIABLE:
            end = text.find(GS, pos)
            end = len(text) if end == -1 else end
            fields[ai] = text[pos:end]
            pos = end
        else:
            raise NotADataMatrix(f"unknown field ({ai})")
    return fields


def _fields_without_separator(text):
    """The usual Turkish order when a scanner dropped the GS separators."""
    m = re.fullmatch(r"01(\d{14})21(.{1,20}?)17(\d{6})10(.{1,20})", text)
    if m:
        return {"01": m[1], "21": m[2], "17": m[3], "10": m[4]}
    return None


def parse_datamatrix(text, today=None):
    """The fields of a DataMatrix code as a dict (see the module docstring).

    Also returns "expired" (True/False) and "days_to_expiry" when there is an
    expiry date. Raises NotADataMatrix if the text cannot be read.
    """
    text = (text or "").strip()
    for prefix in SYMBOLOGY_PREFIXES:
        if text.startswith(prefix):
            text = text[len(prefix):]
    if not text:
        raise NotADataMatrix("empty code")

    if text.startswith("("):
        fields = _fields_in_brackets(text)
    elif GS in text:
        fields = _fields_in_a_row(text)
    else:
        fields = _fields_without_separator(text) or _fields_in_a_row(text)

    gtin = fields.get("01")
    if not gtin or not re.fullmatch(r"\d{14}", gtin):
        raise NotADataMatrix("no GTIN (01) in the code")

    result = {
        "gtin": gtin,
        "barcode": gtin[1:] if gtin.startswith("0") else gtin,
        "serial": fields.get("21") or None,
        "batch": fields.get("10") or None,
        "expiry": None,
        "expired": None,
        "days_to_expiry": None,
    }
    if fields.get("17"):
        if not re.fullmatch(r"\d{6}", fields["17"]):
            raise NotADataMatrix(f"bad expiry date {fields['17']}")
        expiry = _expiry(fields["17"])
        today = today or date.today()
        result.update(expiry=expiry.isoformat(), expired=expiry < today,
                      days_to_expiry=(expiry - today).days)
    return result
