"""SideEffect Tracker REST API.

Start the server from the backend folder:
    uvicorn app.main:app --reload

Then open http://127.0.0.1:8000/docs to try every endpoint in the browser.
"""

from datetime import date
from typing import Literal

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from app.check import check
from app.medicine_photo import BadImage, PhotoReadingFailed, read_medicine_photo
from app.pdf_report import doctor_report_pdf, emergency_card, emergency_card_pdf
from app.possible_causes import possible_causes
from app.report import EmptyNote, make_report
from app.safety import safety_check
from app.stock import stock_status
from app.symptom_causes import put_mentioned_first, symptom_causes
from app.symptom_drugs import drugs_for_symptom
from app.turkish import brand_names, fold
from app.sider import (
    DatabaseMissing,
    find_drug,
    get_aliases,
    get_drug_names,
    get_side_effect_names,
    get_side_effects,
)
from app.weekly_summary import weekly_summary

app = FastAPI(
    title="SideEffect Tracker API",
    description=(
        "Drug side effects from SIDER 4.1 and OnSIDES v3.1.1, FDA report counts and drug labels "
        "from openFDA, Turkish medicine names from the TİTCK list. "
        "Educational prototype, not medical advice."
    ),
    version="1.0.0",
)

# Lets the app also run in a browser (flutter run -d chrome). The Android app does not need it.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.exception_handler(DatabaseMissing)
def database_missing(request: Request, exc: DatabaseMissing):
    """A clear message instead of a crash when sider.db has not been built."""
    return JSONResponse(status_code=503, content={"detail": {"message": str(exc)}})


@app.get("/")
def root():
    """Check that the server is running."""
    return {"status": "ok", "docs": "/docs"}


@app.get("/drugs")
def list_drugs(search: str = "", limit: int = Query(20, ge=1, le=100)):
    """Drug names that start with `search` (for the app's medicine search box).

    Example: /drugs?search=asp -> ["aspirin", "asparaginase", ...]
    Other names count too: /drugs?search=parac -> ["acetaminophen"],
    and Turkish brands: /drugs?search=parol -> ["acetaminophen"].
    """
    search = search.strip().lower()
    names = set(get_drug_names())
    matches = {name for name in names if name.startswith(search)}
    matches |= {name for other, name in get_aliases().items() if other.startswith(search)}
    if search:
        key = fold(search)
        matches |= {name for brand, name in brand_names().items() if brand.startswith(key) and name in names}
    return sorted(matches)[:limit]


@app.get("/drugs/{drug_name}/side-effects")
def drug_side_effects(drug_name: str):
    """Known side effects of one drug, most frequent first.

    Upper/lower case and small spelling mistakes are accepted:
    /drugs/Aspirn/side-effects returns the side effects of aspirin.
    If no drug is close enough, the answer is 404 with up to 3 suggestions.
    """
    matched, suggestions = find_drug(drug_name)
    if matched is None:
        raise HTTPException(
            status_code=404,
            detail={"message": f"Drug '{drug_name}' not found", "suggestions": suggestions},
        )
    side_effects = get_side_effects(matched)
    return {
        "query": drug_name,
        "drug": matched,
        "count": len(side_effects),
        "side_effects": side_effects,
    }


class Medicine(BaseModel):
    """A medicine with how it is taken. A plain name ("aspirin") is accepted everywhere too."""
    name: str = Field(examples=["Parol"])
    type: Literal["regular", "until_better", "set_days"] | None = Field(
        default=None, description="regular: every day; until_better: until the user feels better; "
                                  "set_days: for a set number of days")
    start_date: date | None = Field(default=None, examples=["2026-12-20"])
    end_date: date | None = Field(default=None, description="last day; for set_days made from `days` if missing")
    days: int | None = Field(default=None, ge=1, le=366, description="set_days: number of days")


def _medicines(items):
    return [m if isinstance(m, str) else m.model_dump() for m in items]


class CheckRequest(BaseModel):
    medicines: list[str | Medicine] = Field(examples=[["aspirin", "omeprazole"]])
    symptoms: list[str] = Field(examples=[["Nausea", "Diarrhoea", "Headache"]])
    noted_on: date | None = Field(default=None, description="date of the symptoms, for the timing rule")


@app.post("/check")
def check_symptoms(request: CheckRequest):
    """Which of the user's symptoms are known side effects of their medicines.

    Symptoms must be side-effect names from GET /side-effects (MedDRA preferred
    terms); upper/lower case does not matter. Medicine names may have small
    spelling mistakes.

    For each symptom the answer lists the medicines that have it on their label,
    with the label frequency, `boxed_warning` (in the label's boxed warning) and
    the number of openFDA reports (null if openFDA could not be reached).
    `known_term: false` means the symptom is not a side-effect name in the database.
    """
    return check(_medicines(request.medicines), request.symptoms, noted_on=request.noted_on)


class ReportRequest(BaseModel):
    medicines: list[str | Medicine] = Field(examples=[[
        "omeprazole", {"name": "aspirin", "type": "regular", "start_date": "2026-12-01"}]])
    note: str = Field(examples=["Since this morning I feel dizzy and a bit sick, and my head hurts."])
    note_date: date | None = Field(default=None, description="day the note was written; default today")
    use_ai: bool = Field(True, description="false: the user did not allow AI, the note is not sent to Gemini")


@app.post("/report")
def diary_report(request: ReportRequest):
    """Diary note in, side-effect report out.

    The symptoms in the note are found with Gemini (Student 2's extract_symptoms)
    and then checked against the medicines exactly like POST /check.
    `note.method` says how the symptoms were found: "gemini", or "dictionary"
    (simple keyword matching) when Gemini could not be used; `note.warning` then says why.
    `note.evidence` lists the words of the note behind each symptom ("Why this alert?").
    With `use_ai: false` the note is never sent to Gemini.

    Medicines can carry `type`, `start_date` and `end_date` (or `days`); they come back in
    `medicines` with `status` (active, finished, not_started). Each match then has `timing`:
    does the note's date fit the medicine's dates? `possible_cause` is false when no medicine
    with this side effect was taken at that time. `fda_text` ("Often reported" / "Rarely
    reported") is the FDA count in words.
    An empty note is answered with 400.
    """
    try:
        return make_report(_medicines(request.medicines), request.note, use_ai=request.use_ai,
                           noted_on=request.note_date)
    except EmptyNote as exc:
        raise HTTPException(status_code=400, detail={"message": str(exc)})


class SummaryDay(BaseModel):
    date: date
    notes: int = Field(ge=0, le=100, description="checked notes on this day")
    symptoms: list[str] = Field(default=[], max_length=50)
    level: Literal["none", "info", "warning", "urgent"] = "none"


class WeeklySummaryRequest(BaseModel):
    days: list[SummaryDay] = Field(max_length=7)
    use_ai: bool = False
    medicines: list[str | Medicine] = Field(default=[], max_length=50, description="the user's medicines "
                                            "with their type and dates: regular and short-term are kept apart")


@app.post("/weekly-summary")
def week_in_words(request: WeeklySummaryRequest):
    """The week in a few sentences. Gets only counted results, never the diary notes.

    `method` is "gemini" or "plain" (sentences made by code: AI not allowed, not available,
    or its text did not match the facts; `warning` then says which).
    Symptoms that are not side-effect names in the database are ignored.
    `medicines` (with `type` and dates) adds a sentence that keeps regular and short-term
    medicines apart; the answer's `medicines` has the same groups.
    """
    names = {name.lower(): name for name in get_side_effect_names()}
    days = [
        {**day.model_dump(),
         "symptoms": sorted({names[s.strip().lower()] for s in day.symptoms if s.strip().lower() in names})}
        for day in request.days
    ]
    return weekly_summary(days, use_ai=request.use_ai, all_symptoms=list(names.values()),
                          medicines=_medicines(request.medicines))


class PhotoRequest(BaseModel):
    image_base64: str = Field(max_length=7_000_000, description="JPEG, PNG or WebP, 5 MB at most")


@app.post("/medicine-from-photo")
def medicine_from_photo(request: PhotoRequest):
    """Medicine names on a photo of the box, read with Gemini. The photo is not stored.

    `drug` is the name in our database, or null (then `suggestions` has similar names).
    The app must let the user confirm: a photo can be misread.
    400: not a usable photo. 503: Gemini could not be used; the user can type the name instead.
    """
    try:
        return read_medicine_photo(request.image_base64)
    except BadImage as exc:
        raise HTTPException(status_code=400, detail={"message": str(exc)})
    except PhotoReadingFailed as exc:
        raise HTTPException(status_code=503, detail={"message": f"The photo could not be read: {exc}"})


@app.get("/side-effects")
def list_side_effects():
    """Every side-effect name in the database (MedDRA preferred terms).

    Used by the symptom extraction part to match symptoms to these terms.
    """
    return get_side_effect_names()


@app.get("/side-effects/{symptom}/drugs")
def symptom_drugs(symptom: str, limit: int = Query(10, ge=1, le=50),
                  exclude: list[str] = Query(default=[], description="medicines the user already takes"),
                  mentioned: list[str] = Query(default=[], description="medicines written in the note "
                                               "(note.mentioned_medicines of POST /report): put on top")):
    """Widely used medicines whose label lists this symptom, most reported to the FDA first
    ("Did you forget a medicine?").

    Example: /side-effects/Headache/drugs?limit=10&exclude=Parol&exclude=aspirin
    `source` is "openfda", or "labels" when openFDA could not be reached (then sorted by
    label frequency and `reports` is null). 404 if the symptom is not a side-effect name.
    `mentioned` (repeat it): medicines the user wrote in the note but has not listed; they come
    first, with `mentioned_in_note: true` and `on_label` (does their label list the symptom).
    """
    result = drugs_for_symptom(symptom, limit=limit, exclude=exclude)
    if result is None:
        raise HTTPException(status_code=404, detail={"message": f"'{symptom}' is not a side-effect name"})
    if mentioned:
        result = put_mentioned_first(result, mentioned, limit=limit)
    return result


class CausesRequest(BaseModel):
    note: str = Field(max_length=5000, examples=["Slept 3 hours and my head hurts since Monday."])
    symptoms: list[str] = Field(max_length=10, examples=[["Headache"]],
                                description="note.symptoms of POST /report")
    medicines: list[str | Medicine] = Field(default=[], examples=[["Parol"]])
    allergies: list[str] = Field(default=[], max_length=30, examples=[["pollen"]])
    note_date: date | None = Field(default=None, description="day the note was written; default today")
    use_ai: bool = Field(False, description="true only if the user allowed AI")


@app.post("/symptom-causes")
def possible_causes_of_symptoms(request: CausesRequest):
    """3 to 5 possible causes for each symptom of a note, in "may / can" language (Student 2).

    `method` is "gemini", or "general" when Gemini is not allowed or not available: then only the
    general list (GET /possible-causes) is given, with the causes the note supports moved up.
    Causes the note supports come first; `based_on` has the user's own words ("slept 3 hours").
    `found_in_note` lists causes that are not medicines (sleep, alcohol, stress, water, ...),
    `time` the time phrases, `mentioned_medicines` medicines in the note that are not in the list.
    A medicine whose dates do not fit the symptom (a short course that ended long before) is never
    named as a cause. Not a diagnosis.
    """
    return symptom_causes(request.note, request.symptoms, medicines=_medicines(request.medicines),
                          allergies=request.allergies, note_date=request.note_date, use_ai=request.use_ai)


@app.get("/possible-causes")
def general_possible_causes():
    """General possible causes of a symptom in three categories: medicines, health, daily life.
    The same for every symptom; not a diagnosis."""
    return possible_causes()


# ---------- safety: interactions, allergies, diseases ----------

class SafetyRequest(BaseModel):
    medicines: list[str] = Field(examples=[["Coraspin", "warfarin", "Augmentin"]])
    allergies: list[str] = Field(default=[], examples=[["penicillin"]])
    conditions: list[str] = Field(default=[], examples=[["asthma", "kidney failure"]])
    pregnant: bool = False
    breastfeeding: bool = False


@app.post("/safety")
def safety(request: SafetyRequest):
    """Warnings for the user's medicines, from the US drug labels (openFDA).

    - `interactions`: pairs of medicines whose labels mention each other or each other's
      drug class (e.g. the warfarin label lists NSAIDs), with the label sentence.
    - `doubles`: the same ingredient twice (Parol + Minoset) or two medicines of one class.
    - `allergy_alerts`: a medicine is, or belongs to the group of, an allergy (penicillin -> Augmentin).
    - `allergy_alerts` also covers what a medicine contains: bee products, pollen.
    - `condition_alerts`: the label warns about one of the user's diseases.
    - `pregnancy_alerts`: with `pregnant` or `breastfeeding` (or those words among the conditions),
      the label's pregnancy or nursing advice for each medicine.
    Severity: contraindicated > boxed_warning > interaction / warning.
    Medicines, allergies and diseases may be written in Turkish or English;
    `unrecognized` lists the allergies and diseases we could not use.
    """
    return safety_check(request.medicines, request.allergies, request.conditions,
                        pregnant=request.pregnant, breastfeeding=request.breastfeeding)


# ---------- stock and expiry ----------

class StockItem(BaseModel):
    medicine: str | None = Field(default=None, examples=["Parol"])
    pills_left: float | None = Field(default=None, ge=0, examples=[10])
    daily_dose: float | None = Field(default=None, gt=0, examples=[3])
    expiry: date | None = Field(default=None, examples=["2027-01-31"])
    datamatrix: str | None = Field(default=None, examples=["(01)08699536090115(21)A1(17)270131(10)L1"])


class StockRequest(BaseModel):
    items: list[StockItem]
    today: date | None = Field(default=None, description="for testing; default is today")


@app.post("/stock")
def stock(request: StockRequest):
    """Days left, refill reminder and expiry for each medicine box.

    `refill_soon` when the pills last 7 days or less, `expires_soon` within 30 days,
    `expires_before_finished` when the box expires before the pills run out.
    A DataMatrix code gives the expiry date, serial and batch number by itself.
    """
    return stock_status([item.model_dump() for item in request.items], today=request.today)


# ---------- PDF report for the doctor ----------

class Patient(BaseModel):
    name: str | None = Field(default=None, examples=["Jane Doe"])
    birth_year: int | None = Field(default=None, examples=[1958])
    sex: str | None = Field(default=None, examples=["female"])
    blood_type: str | None = Field(default=None, examples=["A Rh+"])
    pregnant: bool = False
    breastfeeding: bool = False
    allergies: list[str] = Field(default=[], examples=[["penicillin"]])
    conditions: list[str] = Field(default=[], examples=[["asthma"]])


class DiaryEntry(BaseModel):
    date: date
    note: str = ""
    symptoms: list[str] = Field(default=[], description="side-effect names found for this note (from POST /report)")


class ReportParts(BaseModel):
    """Which parts go into the PDF (the user chooses before making it)."""
    patient: bool = True
    medicines: bool = True
    side_effects: bool = True
    safety: bool = True
    diary: bool = True
    diary_notes: bool = Field(True, description="false: the diary shows dates and symptoms, not the note text")


class DoctorReportRequest(BaseModel):
    patient: Patient = Patient()
    medicines: list[str | Medicine] = Field(examples=[["Coraspin", "warfarin"]])
    include: ReportParts = ReportParts()
    entries: list[DiaryEntry] = Field(default=[], examples=[[
        {"date": "2026-12-10", "note": "My gums bleed when I brush my teeth.", "symptoms": ["Gingival bleeding"]}]])


@app.post("/report/pdf", response_class=Response,
          responses={200: {"content": {"application/pdf": {}}, "description": "The PDF file"}})
def report_pdf(request: DoctorReportRequest):
    """A PDF to show the doctor: patient (blood type, pregnancy), medicines, which noted
    symptoms are known side effects (label frequency, boxed warning, how often reported to the
    FDA, days noted; emergency symptoms marked), safety warnings and the diary.
    `include` leaves parts out. The app sends the diary; nothing is stored on the server.
    """
    pdf = doctor_report_pdf(
        request.patient.model_dump(), _medicines(request.medicines),
        [{**e.model_dump(), "date": e.date.isoformat()} for e in request.entries],
        include=request.include.model_dump())
    return Response(pdf, media_type="application/pdf",
                    headers={"Content-Disposition": 'attachment; filename="sidetrace-report.pdf"'})


# ---------- emergency card ----------

class Contact(BaseModel):
    name: str = Field(examples=["John Doe"])
    phone: str = Field(examples=["0532 000 00 00"])
    relation: str | None = Field(default=None, examples=["son"])


class EmergencyCardRequest(BaseModel):
    name: str = Field(examples=["Jane Doe"])
    birth_date: date | None = None
    blood_type: str | None = Field(default=None, examples=["A Rh+"])
    allergies: list[str] = []
    conditions: list[str] = []
    pregnant: bool = False
    breastfeeding: bool = False
    medicines: list[str] = Field(default=[], examples=[["Coraspin", "warfarin"]])
    emergency_contacts: list[Contact] = []
    notes: str | None = None


def _card(request):
    return emergency_card(
        request.name, request.birth_date.isoformat() if request.birth_date else None, request.blood_type,
        request.allergies, request.conditions, request.medicines,
        [c.model_dump() for c in request.emergency_contacts], request.notes,
        pregnant=request.pregnant, breastfeeding=request.breastfeeding)


@app.post("/emergency-card")
def emergency_card_json(request: EmergencyCardRequest):
    """The emergency card's content, with `critical_warnings` for paramedics
    (blood thinners, insulin, steroids, ...) and the emergency number 112.
    `pregnant` / `breastfeeding` (or those words among the conditions) give the `pregnancy` line."""
    return _card(request)


@app.post("/emergency-card/pdf", response_class=Response,
          responses={200: {"content": {"application/pdf": {}}, "description": "The PDF file"}})
def emergency_card_file(request: EmergencyCardRequest):
    """The emergency card as an A6 PDF to print and carry."""
    return Response(emergency_card_pdf(_card(request)), media_type="application/pdf",
                    headers={"Content-Disposition": 'attachment; filename="emergency-card.pdf"'})
