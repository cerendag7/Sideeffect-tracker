"""SideEffect Tracker REST API.

Start the server from the backend folder:
    uvicorn app.main:app --reload

Then open http://127.0.0.1:8000/docs to try every endpoint in the browser.
"""

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from app.check import check
from app.report import EmptyNote, make_report
from app.sider import (
    DatabaseMissing,
    find_drug,
    get_aliases,
    get_drug_names,
    get_side_effect_names,
    get_side_effects,
)

app = FastAPI(
    title="SideEffect Tracker API",
    description=(
        "Drug side effects from SIDER 4.1 and OnSIDES v3.1.1, FDA report counts from openFDA. "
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
    Other names count too: /drugs?search=parac -> ["acetaminophen"].
    """
    search = search.strip().lower()
    matches = {name for name in get_drug_names() if name.startswith(search)}
    matches |= {name for other, name in get_aliases().items() if other.startswith(search)}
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


class CheckRequest(BaseModel):
    medicines: list[str] = Field(examples=[["aspirin", "omeprazole"]])
    symptoms: list[str] = Field(examples=[["Nausea", "Diarrhoea", "Headache"]])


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
    return check(request.medicines, request.symptoms)


class ReportRequest(BaseModel):
    medicines: list[str] = Field(examples=[["aspirin", "omeprazole"]])
    note: str = Field(examples=["Since this morning I feel dizzy and a bit sick, and my head hurts."])


@app.post("/report")
def diary_report(request: ReportRequest):
    """Diary note in, side-effect report out.

    The symptoms in the note are found with Gemini (Student 2's extract_symptoms)
    and then checked against the medicines exactly like POST /check.
    `note.method` says how the symptoms were found: "gemini", or "dictionary"
    (simple keyword matching) when Gemini could not be used; `note.warning` then says why.
    An empty note is answered with 400.
    """
    try:
        return make_report(request.medicines, request.note)
    except EmptyNote as exc:
        raise HTTPException(status_code=400, detail={"message": str(exc)})


@app.get("/side-effects")
def list_side_effects():
    """Every side-effect name in the database (MedDRA preferred terms).

    Used by the symptom extraction part to match symptoms to these terms.
    """
    return get_side_effect_names()
