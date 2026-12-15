"""Medicines + symptoms in -> which symptoms are known side effects.

    check(["aspirin", "omeprazole"], ["Nausea", "Headache"])

For every symptom we look at every medicine: if the symptom is on that
medicine's side-effect list (SIDER + OnSIDES), we add a match with the label frequency and the number
of openFDA reports.
"""

from concurrent.futures import ThreadPoolExecutor

from app.openfda import count_reports
from app.sider import find_drug, get_side_effect_names, get_side_effects

# openFDA questions asked at the same time (stays far below its 240 per minute limit)
OPENFDA_WORKERS = 4


def check(medicines, symptoms):
    # 1. Turn what the user typed into database drug names
    found_drugs = []    # [{"query": "Aspirn", "drug": "aspirin"}]
    unknown_drugs = []  # [{"query": "xyz", "suggestions": [...]}]
    for typed in medicines:
        drug, suggestions = find_drug(typed)
        if drug is None:
            unknown_drugs.append({"query": typed, "suggestions": suggestions})
        elif drug not in [d["drug"] for d in found_drugs]:
            found_drugs.append({"query": typed, "drug": drug})

    # 2. Side effects of each drug, by lower-case name for easy lookup
    side_effects_of = {
        d["drug"]: {item["side_effect"].lower(): item for item in get_side_effects(d["drug"])}
        for d in found_drugs
    }
    known_terms = {name.lower(): name for name in get_side_effect_names()}

    # 3. Match each symptom against each drug (each symptom once, even if given twice)
    results = []
    seen = set()
    for symptom in symptoms:
        key = symptom.strip().lower()
        if not key or key in seen:
            continue
        seen.add(key)
        matches = []
        for d in found_drugs:
            item = side_effects_of[d["drug"]].get(key)
            if item:
                matches.append({
                    "drug": d["drug"],
                    "frequency": item["frequency"],
                    "freq_lower": item["freq_lower"],
                    "freq_upper": item["freq_upper"],
                    "boxed_warning": item["boxed_warning"],
                    "fda_reports": None,  # filled in step 4
                })
        results.append({
            "symptom": known_terms.get(key, symptom.strip()),
            "known_term": key in known_terms,  # False: not a side-effect name in our database at all
            "is_known_side_effect": bool(matches),
            "matches": matches,
        })

    # 4. openFDA report counts, several at a time because each takes 1-4 seconds
    pairs = [(m, r["symptom"]) for r in results for m in r["matches"]]
    with ThreadPoolExecutor(max_workers=OPENFDA_WORKERS) as pool:
        counts = pool.map(lambda pair: count_reports(pair[0]["drug"], pair[1]), pairs)
        for (match, _symptom), reports in zip(pairs, counts):
            match["fda_reports"] = reports

    return {"medicines": found_drugs, "unknown_medicines": unknown_drugs, "results": results}
