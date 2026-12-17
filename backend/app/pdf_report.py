"""PDF files: the side-effect report for the doctor and the emergency card.

    doctor_report_pdf(patient, medicines, entries) -> bytes of a PDF
    emergency_card(...)       -> dict (shown in the app)
    emergency_card_pdf(card)  -> bytes of a PDF (A6, to print and carry)

The app sends everything the PDF needs (the diary is kept on the phone); the
server builds the file and forgets it. Made with fpdf2.

Turkish letters (ğ, ş, ı, İ) need a Unicode font. We use one that comes with
the operating system (Arial on Windows and macOS, DejaVu Sans on Linux). If
none is found, the PDF is still made with a built-in font and Turkish letters
are written without their marks (ş -> s).
"""

import unicodedata
from datetime import date
from pathlib import Path

from fpdf import FPDF
from fpdf.enums import XPos, YPos

from app.check import check
from app.safety import DISCLAIMER, _in_class, resolve, safety_check

FONT_CANDIDATES = [
    ("C:/Windows/Fonts/arial.ttf", "C:/Windows/Fonts/arialbd.ttf"),
    ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ("/usr/share/fonts/dejavu/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"),
    ("/System/Library/Fonts/Supplemental/Arial.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"),
    ("/Library/Fonts/Arial.ttf", "/Library/Fonts/Arial Bold.ttf"),
]

# Medicines a paramedic must know about: ATC classes -> what to write on the card
CRITICAL_CLASSES = [
    (["B01AA", "B01AB", "B01AE", "B01AF"], "Anticoagulant: bleeding risk"),
    (["B01AC"], "Antiplatelet: bleeding risk"),
    (["A10A"], "Insulin: risk of low blood sugar"),
    (["A10B"], "Diabetes medicine: risk of low blood sugar"),
    (["H02AB"], "Corticosteroid: do not stop suddenly"),
    (["N03A"], "Epilepsy medicine"),
    (["N02A"], "Opioid painkiller"),
    (["C01AA", "C01B"], "Heart rhythm medicine"),
]
EMERGENCY_NUMBER = "112"


class _PDF(FPDF):
    footer_text = ""

    def footer(self):
        if not self.footer_text:  # the emergency card has no footer
            return
        self.set_y(-12)
        self.set_font(self.body_font, "", 7)
        self.set_text_color(110)
        self.cell(0, 4, self.safe(f"{self.footer_text}   Page {self.page_no()}/{{nb}}"), align="C")
        self.set_text_color(0)

    def safe(self, value):
        """Text the chosen font can draw."""
        value = "" if value is None else str(value)
        if self.unicode:
            return value
        value = value.replace("ı", "i").replace("İ", "I").replace("…", "...").replace("–", "-")
        value = unicodedata.normalize("NFKD", value)
        return value.encode("latin-1", "ignore").decode("latin-1")


def _new_pdf(fmt="A4", orientation="P"):
    pdf = _PDF(orientation=orientation, format=fmt)
    pdf.unicode = False
    pdf.body_font = "helvetica"
    for regular, bold in FONT_CANDIDATES:
        if Path(regular).exists() and Path(bold).exists():
            pdf.add_font("body", "", regular)
            pdf.add_font("body", "B", bold)
            pdf.body_font, pdf.unicode = "body", True
            break
    pdf.alias_nb_pages()
    pdf.set_auto_page_break(auto=True, margin=16)
    return pdf


def _heading(pdf, title):
    pdf.ln(3)
    pdf.set_font(pdf.body_font, "B", 12)
    pdf.cell(0, 7, pdf.safe(title), new_x=XPos.LMARGIN, new_y=YPos.NEXT)
    pdf.set_font(pdf.body_font, "", 9)


def _line(pdf, text, size=9, bold=False):
    pdf.set_font(pdf.body_font, "B" if bold else "", size)
    pdf.multi_cell(0, 4.8, pdf.safe(text), new_x=XPos.LMARGIN, new_y=YPos.NEXT)
    pdf.set_font(pdf.body_font, "", 9)


def _table(pdf, header, rows, widths):
    pdf.set_font(pdf.body_font, "", 8.5)
    with pdf.table(col_widths=widths, text_align="LEFT", line_height=4.6,
                   headings_style=_bold_heading(pdf)) as table:
        table.row([pdf.safe(h) for h in header])
        for row in rows:
            table.row([pdf.safe(c) for c in row])
    pdf.set_font(pdf.body_font, "", 9)


def _bold_heading(pdf):
    from fpdf.fonts import FontFace
    return FontFace(emphasis="BOLD", fill_color=(230, 236, 245))


def _short(text, limit):
    text = " ".join((text or "").split())
    return text if len(text) <= limit else text[: limit - 1] + "…"


def _medicine_label(typed, drugs):
    english = ", ".join(drugs)
    return typed if not drugs or typed.strip().lower() == english else f"{typed} ({english})"


# ---------- report for the doctor ----------

def _safety_lines(safety):
    lines = []
    for item in safety["interactions"]:
        e = item["evidence"][0]
        lines.append((f"{' + '.join(item['drugs'])}: {item['severity'].replace('_', ' ')}",
                      f"{e['label_of']} label, {e['section'].replace('_', ' ')}: \"{_short(e['text'], 240)}\""))
    for item in safety["doubles"]:
        what = ", ".join(item.get("medicines") or item.get("drugs"))
        lines.append((f"Double medicine ({item['name']})", what))
    for item in safety["allergy_alerts"]:
        lines.append((f"Allergy '{item['allergy']}': {item['drug']}", item["message"]))
    for item in safety["condition_alerts"]:
        e = item["evidence"][0]
        lines.append((f"{item['matched'].capitalize()}: {item['drug']} ({item['severity'].replace('_', ' ')})",
                      f"\"{_short(e['text'], 240)}\""))
    return lines


def doctor_report_pdf(patient, medicines, entries, today=None):
    """PDF for the doctor: medicines, diary, which symptoms are known side effects, safety warnings.

    patient:   {"name", "birth_year", "sex", "allergies": [...], "conditions": [...]} (all optional)
    medicines: ["Parol", "warfarin"]
    entries:   [{"date": "2026-12-10", "note": "...", "symptoms": ["Nausea"]}]
    """
    today = today or date.today()
    patient = patient or {}
    entries = sorted(entries, key=lambda e: str(e.get("date", "")))
    symptoms = list(dict.fromkeys(s for e in entries for s in e.get("symptoms", [])))
    matched = check(medicines, symptoms) if symptoms else {"results": []}
    safety = safety_check(medicines, patient.get("allergies", []), patient.get("conditions", []))

    pdf = _new_pdf()
    pdf.footer_text = "SideEffect Tracker - " + DISCLAIMER
    pdf.add_page()
    pdf.set_font(pdf.body_font, "B", 16)
    pdf.cell(0, 9, pdf.safe("Side-effect report for the doctor"), new_x=XPos.LMARGIN, new_y=YPos.NEXT)
    pdf.set_font(pdf.body_font, "", 9)
    period = f"{entries[0]['date']} to {entries[-1]['date']}" if entries else "no diary entries"
    _line(pdf, f"Made on {today.isoformat()} with SideEffect Tracker. Diary period: {period}.")

    _heading(pdf, "Patient")
    who = [patient.get("name") or "Name not given"]
    if patient.get("birth_year"):
        who.append(f"born {patient['birth_year']}")
    if patient.get("sex"):
        who.append(patient["sex"])
    _line(pdf, ", ".join(str(w) for w in who))
    _line(pdf, "Allergies: " + (", ".join(patient.get("allergies") or []) or "none given"))
    _line(pdf, "Diseases: " + (", ".join(patient.get("conditions") or []) or "none given"))

    _heading(pdf, "Medicines")
    rows = [(m["query"], ", ".join(m["drugs"])) for m in safety["medicines"]]
    rows += [(m["query"], "not found in our lists") for m in safety["unknown_medicines"]]
    _table(pdf, ["As written by the patient", "Active ingredient"], rows or [("-", "-")], (60, 120))

    _heading(pdf, "Symptoms that are known side effects")
    days = {}
    for e in entries:
        for s in e.get("symptoms", []):
            days.setdefault(s.lower(), set()).add(e.get("date"))
    rows = []
    for r in matched["results"]:
        for m in r["matches"]:
            rows.append((r["symptom"], m["drug"], m["frequency"] or "on label",
                         "yes" if m["boxed_warning"] else "", "" if m["fda_reports"] is None else str(m["fda_reports"]),
                         str(len(days.get(r["symptom"].lower(), ())))))
    if rows:
        _table(pdf, ["Symptom", "Medicine", "Label frequency", "Boxed warning", "FDA reports", "Days noted"],
               rows, (38, 38, 30, 22, 24, 22))
    else:
        _line(pdf, "None of the noted symptoms is on the labels of these medicines.")
    others = [r["symptom"] for r in matched["results"] if not r["matches"]]
    if others:
        _line(pdf, "Noted, but not on these labels: " + ", ".join(others))

    _heading(pdf, "Safety warnings")
    lines = _safety_lines(safety)
    if lines:
        for title, detail in lines:
            _line(pdf, title, bold=True)
            _line(pdf, detail, size=8)
    else:
        _line(pdf, "No interaction, double medicine, allergy or disease warning was found.")

    _heading(pdf, "Diary")
    rows = [(str(e.get("date", "")), ", ".join(e.get("symptoms", [])) or "-", _short(e.get("note"), 160))
            for e in entries]
    _table(pdf, ["Date", "Symptoms found", "Note"], rows or [("-", "-", "-")], (24, 50, 106))
    return bytes(pdf.output())


# ---------- emergency card ----------

def emergency_card(name, birth_date=None, blood_type=None, allergies=(), conditions=(),
                   medicines=(), contacts=(), notes=None):
    """What goes on the card, with the important medicine warnings added."""
    meds, warnings = [], []
    for typed in medicines:
        drugs, _ = resolve(typed)
        meds.append({"name": typed, "active_ingredients": drugs, "label": _medicine_label(typed, drugs)})
        for drug in drugs:
            for prefixes, text in CRITICAL_CLASSES:
                if _in_class(drug, prefixes) and f"{text} ({drug})" not in warnings:
                    warnings.append(f"{text} ({drug})")
    return {
        "name": name,
        "birth_date": birth_date,
        "blood_type": blood_type,
        "allergies": list(allergies),
        "conditions": list(conditions),
        "medicines": meds,
        "critical_warnings": warnings,
        "emergency_contacts": list(contacts),
        "notes": notes,
        "emergency_number": EMERGENCY_NUMBER,
    }


def emergency_card_pdf(card):
    """A6 page (148 x 105 mm) to print, fold and carry."""
    pdf = _new_pdf(fmt=(105, 148), orientation="L")  # A6
    pdf.set_margins(7, 7, 7)
    pdf.set_auto_page_break(auto=True, margin=8)
    pdf.add_page()
    pdf.set_fill_color(200, 30, 30)
    pdf.set_text_color(255)
    pdf.set_font(pdf.body_font, "B", 13)
    pdf.cell(0, 9, pdf.safe(f"  EMERGENCY CARD       Emergency number: {card['emergency_number']}"),
             fill=True, new_x=XPos.LMARGIN, new_y=YPos.NEXT)
    pdf.set_text_color(0)
    pdf.ln(1.5)

    def row(label, value, bold=False):
        if not value:
            return
        pdf.set_font(pdf.body_font, "B", 8)
        pdf.cell(30, 4.6, pdf.safe(label))
        pdf.set_font(pdf.body_font, "B" if bold else "", 8)
        pdf.multi_cell(0, 4.6, pdf.safe(value), new_x=XPos.LMARGIN, new_y=YPos.NEXT)

    row("Name", card["name"], bold=True)
    row("Date of birth", card.get("birth_date"))
    row("Blood type", card.get("blood_type"), bold=True)
    row("Allergies", ", ".join(card["allergies"]) or "none known", bold=bool(card["allergies"]))
    row("Conditions", ", ".join(card["conditions"]))
    row("Medicines", "; ".join(m["label"] for m in card["medicines"]))
    if card["critical_warnings"]:
        pdf.set_text_color(170, 0, 0)
        row("Important", "; ".join(card["critical_warnings"]), bold=True)
        pdf.set_text_color(0)
    contacts = "; ".join(
        " ".join(str(c.get(k)) for k in ("name", "relation", "phone") if c.get(k)) for c in card["emergency_contacts"])
    row("Contact", contacts, bold=True)
    row("Notes", card.get("notes"))
    return bytes(pdf.output())
