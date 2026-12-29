"""PDF files: the side-effect report for the doctor and the emergency card.

    doctor_report_pdf(patient, medicines, entries, include=...) -> bytes of a PDF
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
from app.medicines import schedule
from app.safety import (BREASTFEEDING_WORDS, DISCLAIMER, PREGNANCY_WORDS, _in_class, _matches_group,
                        resolve, safety_check)
from app.turkish import fold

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

# Symptoms the app treats as emergencies (red alert, call 112), as MedDRA names
EMERGENCY_SYMPTOMS = {"chest pain", "chest discomfort", "dyspnoea", "respiratory distress",
                      "anaphylactic reaction", "anaphylactic shock", "angioedema", "hypersensitivity",
                      "swelling face", "lip swelling", "throat tightness"}

# Parts of the doctor report the user can leave out
SECTIONS = ("patient", "medicines", "side_effects", "safety", "diary", "diary_notes")

TYPE_TEXT = {"regular": "Regularly", "until_better": "Until feeling better", "set_days": "For a set number of days"}


def is_emergency(symptom):
    return symptom.strip().lower() in EMERGENCY_SYMPTOMS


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
    for item in safety.get("pregnancy_alerts", []):
        e = item["evidence"][0]
        lines.append((f"{item['status'].capitalize()}: {item['drug']} ({item['severity'].replace('_', ' ')})",
                      f"{item['message']} \"{_short(e['text'], 200)}\""))
    return lines


def _dates(med):
    start, end = med.get("start_date"), med.get("end_date")
    if start and end:
        return f"{start} to {end}"
    if start:
        return f"since {start}"
    return f"until {end}" if end else ""


def doctor_report_pdf(patient, medicines, entries, today=None, include=None):
    """PDF for the doctor: medicines, diary, which symptoms are known side effects, safety warnings.

    patient:   {"name", "birth_year", "sex", "blood_type", "pregnant", "breastfeeding",
                "allergies": [...], "conditions": [...]} (all optional)
    medicines: ["Parol", ...] or [{"name": "Parol", "type": "set_days", "start_date": ..., ...}]
    entries:   [{"date": "2026-12-10", "note": "...", "symptoms": ["Nausea"]}]
    include:   {"patient": True, "medicines": True, "side_effects": True, "safety": True,
                "diary": True, "diary_notes": True}; a part set to False is left out.
    """
    today = today or date.today()
    patient = patient or {}
    show = {name: True for name in SECTIONS}
    show.update({k: bool(v) for k, v in (include or {}).items() if k in SECTIONS})
    entries = sorted(entries, key=lambda e: str(e.get("date", "")))
    names = [m if isinstance(m, str) else m["name"] for m in medicines]
    symptoms = list(dict.fromkeys(s for e in entries for s in e.get("symptoms", [])))
    matched = check(medicines, symptoms, today=today) if symptoms else {"results": [], "medicines": []}
    safety = safety_check(names, patient.get("allergies", []), patient.get("conditions", []),
                          pregnant=bool(patient.get("pregnant")), breastfeeding=bool(patient.get("breastfeeding")))

    pdf = _new_pdf()
    pdf.footer_text = "SideTrace - " + DISCLAIMER
    pdf.add_page()
    pdf.set_font(pdf.body_font, "B", 16)
    pdf.cell(0, 9, pdf.safe("SideTrace: side-effect report for the doctor"), new_x=XPos.LMARGIN, new_y=YPos.NEXT)
    pdf.set_font(pdf.body_font, "", 9)
    period = f"{entries[0]['date']} to {entries[-1]['date']}" if entries else "no diary entries"
    _line(pdf, f"Made on {today.isoformat()} with SideTrace. Diary period: {period}.")

    urgent = {}
    for e in entries:
        for s_ in e.get("symptoms", []):
            if is_emergency(s_):
                urgent.setdefault(s_, []).append(str(e.get("date", "")))
    if urgent and (show["side_effects"] or show["diary"]):
        pdf.ln(2)
        pdf.set_fill_color(200, 30, 30)
        pdf.set_text_color(255)
        pdf.set_font(pdf.body_font, "B", 10)
        text = "EMERGENCY SYMPTOMS NOTED: " + "; ".join(f"{k} ({', '.join(v)})" for k, v in urgent.items())
        pdf.multi_cell(0, 6, pdf.safe(text), fill=True, new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.set_text_color(0)
        pdf.set_font(pdf.body_font, "", 9)

    if show["patient"]:
        _heading(pdf, "Patient")
        who = [patient.get("name") or "Name not given"]
        if patient.get("birth_year"):
            who.append(f"born {patient['birth_year']}")
        if patient.get("sex"):
            who.append(patient["sex"])
        _line(pdf, ", ".join(str(w) for w in who))
        _line(pdf, "Blood type: " + (patient.get("blood_type") or "not given"))
        _line(pdf, "Allergies: " + (", ".join(patient.get("allergies") or []) or "none given"))
        diseases = [c for c in patient.get("conditions") or []
                    if not _matches_group(fold(c), PREGNANCY_WORDS + BREASTFEEDING_WORDS)]
        _line(pdf, "Diseases: " + (", ".join(diseases) or "none given"))
        status = [w for w, on in (("pregnant", safety["pregnancy"]["pregnant"]),
                                  ("breastfeeding", safety["pregnancy"]["breastfeeding"])) if on]
        if status:
            _line(pdf, "Pregnancy: " + " and ".join(status), bold=True)

    if show["medicines"]:
        _heading(pdf, "Medicines")
        plans = {schedule(m, today)["name"]: schedule(m, today) for m in medicines}
        with_dates = any(p["type"] or p["start_date"] or p["end_date"] for p in plans.values())
        rows = []
        for m in safety["medicines"]:
            plan = plans.get(m["query"], {})
            row = [m["query"], ", ".join(m["drugs"])]
            if with_dates:
                row += [TYPE_TEXT.get(plan.get("type"), ""), _dates(plan)]
            rows.append(row)
        for m in safety["unknown_medicines"]:
            plan = plans.get(m["query"], {})
            row = [m["query"], "not found in our lists"]
            if with_dates:
                row += [TYPE_TEXT.get(plan.get("type"), ""), _dates(plan)]
            rows.append(row)
        if with_dates:
            _table(pdf, ["As written by the patient", "Active ingredient", "How taken", "Dates"],
                   rows or [("-", "-", "-", "-")], (45, 50, 40, 45))
        else:
            _table(pdf, ["As written by the patient", "Active ingredient"], rows or [("-", "-")], (60, 120))

    if show["side_effects"]:
        _heading(pdf, "Symptoms that are known side effects")
        days = {}
        for e in entries:
            for s_ in e.get("symptoms", []):
                days.setdefault(s_.lower(), set()).add(e.get("date"))
        found = [(r, m) for r in matched["results"] for m in r["matches"]]
        with_frequency = any(m["frequency"] for _r, m in found)
        rows = []
        for r, m in found:
            name = r["symptom"] + (" (EMERGENCY)" if is_emergency(r["symptom"]) else "")
            row = [name, m["drug"]]
            if with_frequency:
                row.append(m["frequency"] or "")
            row += ["yes" if m["boxed_warning"] else "", m["fda_text"] or "",
                    str(len(days.get(r["symptom"].lower(), ())))]
            rows.append(row)
        if rows:
            header = ["Symptom", "Medicine"] + (["Label frequency"] if with_frequency else []) + [
                "Boxed warning", "FDA reports", "Days noted"]
            widths = (38, 36, 28, 22, 34, 22) if with_frequency else (46, 44, 24, 42, 24)
            _table(pdf, header, rows, widths)
        else:
            _line(pdf, "None of the noted symptoms is on the labels of these medicines.")
        others = [r["symptom"] for r in matched["results"] if not r["matches"]]
        if others:
            _line(pdf, "Noted, but not on these labels: " + ", ".join(others))

    if show["safety"]:
        _heading(pdf, "Safety warnings")
        lines = _safety_lines(safety)
        if lines:
            for title, detail in lines:
                _line(pdf, title, bold=True)
                _line(pdf, detail, size=8)
        else:
            _line(pdf, "No interaction, double medicine, allergy, disease or pregnancy warning was found.")

    if show["diary"]:
        _heading(pdf, "Diary")
        if show["diary_notes"]:
            rows = [(str(e.get("date", "")), ", ".join(e.get("symptoms", [])) or "-", _short(e.get("note"), 160))
                    for e in entries]
            _table(pdf, ["Date", "Symptoms found", "Note"], rows or [("-", "-", "-")], (24, 50, 106))
        else:
            rows = [(str(e.get("date", "")), ", ".join(e.get("symptoms", [])) or "-") for e in entries]
            _table(pdf, ["Date", "Symptoms found"], rows or [("-", "-")], (40, 140))
    return bytes(pdf.output())


# ---------- emergency card ----------

def emergency_card(name, birth_date=None, blood_type=None, allergies=(), conditions=(),
                   medicines=(), contacts=(), notes=None, pregnant=False, breastfeeding=False):
    """What goes on the card, with the important medicine warnings added.

    Pregnancy and breastfeeding get their own line ("pregnancy"); the words "pregnant" or
    "emziriyorum" among the conditions count too and are taken out of them.
    """
    diseases = []
    for c in conditions:
        if _matches_group(fold(c), PREGNANCY_WORDS):
            pregnant = True
        elif _matches_group(fold(c), BREASTFEEDING_WORDS):
            breastfeeding = True
        else:
            diseases.append(c)
    status = [w for w, on in (("pregnant", pregnant), ("breastfeeding", breastfeeding)) if on]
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
        "conditions": diseases,
        "pregnancy": " and ".join(status).capitalize() or None,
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
    row("Pregnancy", card.get("pregnancy"), bold=True)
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
