"""SideEffect Tracker REST API.

Start the server from the backend folder:
    uvicorn app.main:app --reload

Then open http://127.0.0.1:8000/docs to try every endpoint in the browser.
"""

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from app.check import check
from app.sider import find_drug, get_drug_names, get_side_effect_names, get_side_effects

app = FastAPI(
    title="SideEffect Tracker API",
    description="Drug side effects from SIDER 4.1. Educational prototype, not medical advice.",
    version="0.1.0",
)


@app.get("/")
def root():
    """Check that the server is running."""
    return {"status": "ok", "docs": "/docs"}


@app.get("/drugs")
def list_drugs(search: str = "", limit: int = 20):
    """Drug names that start with `search` (for the app's medicine search box).

    Example: /drugs?search=asp -> ["aspirin", "asparaginase", ...]
    """
    search = search.strip().lower()
    matches = [name for name in get_drug_names() if name.startswith(search)]
    return matches[:limit]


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

    Symptoms must be SIDER side-effect names (see GET /side-effects); upper/lower
    case does not matter. Medicine names may have small spelling mistakes.

    For each symptom the answer lists the medicines that have it on their label,
    with the label frequency and the number of openFDA reports (null if openFDA
    could not be reached). `known_term: false` means the symptom is not a SIDER
    side-effect name at all.
    """
    return check(request.medicines, request.symptoms)


@app.get("/side-effects")
def list_side_effects():
    """Every side-effect name in the database (MedDRA preferred terms).

    Used by the symptom extraction part to match symptoms to these terms.
    """
    return get_side_effect_names()
