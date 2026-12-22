"""Safety checks for the user's medicines: interactions, double medicines, allergies, diseases.

    safety_check(["Coraspin", "warfarin"], allergies=["penicillin"], conditions=["asthma"])

Where the warnings come from
----------------------------
- Interactions, allergy and disease warnings: the US drug label (openFDA, app/labels.py).
  We look for the other medicine, its drug class, the allergen or the disease in the
  label sections "contraindications", "boxed warning", "drug interactions" and
  "warnings", and return the sentence we found, so the user can read why.
- Drug classes (penicillins, NSAIDs, SSRIs, ...) come from the ATC codes of the
  Turkish medicine list (app/turkish.py): ibuprofen is M01AE01, so it is an NSAID.
- "Double medicines": the same ingredient twice (Parol + Minoset are both
  paracetamol) or two medicines of a class that should not be doubled (two NSAIDs).

Severity, most serious first: "contraindicated" (the label says do not use),
"boxed_warning", "interaction" / "warning" (the label mentions it).
A label that does not mention something is not proof that it is safe.
"""

import re
from concurrent.futures import ThreadPoolExecutor
from itertools import combinations

from app.drug_aliases import ALIASES
from app.labels import get_label
from app.sider import find_drug
from app.turkish import atc_codes, drugs_of_brand, english_name, fold

LABEL_WORKERS = 4
EXCERPT_CHARS = 320

DISCLAIMER = (
    "Based on US drug labels (openFDA) and the Turkish medicine list (TİTCK). "
    "Educational prototype, not medical advice: ask your doctor or pharmacist."
)

# ATC class -> words the labels use for it. Used to find "NSAIDs" in the warfarin label for ibuprofen.
CLASS_TERMS = [
    ("M01A", "NSAIDs", ["nsaid", "nonsteroidal anti-inflammatory", "non-steroidal anti-inflammatory"]),
    ("N02BA", "salicylates", ["salicylate", "nsaid"]),
    ("B01AC", "antiplatelet medicines", ["antiplatelet", "platelet aggregation inhibitor", "platelet inhibitor"]),
    ("B01AA", "vitamin K antagonists", ["anticoagulant", "vitamin k antagonist", "coumarin"]),
    ("B01AB", "heparins", ["anticoagulant", "heparin"]),
    ("B01AE", "anticoagulants", ["anticoagulant"]),
    ("B01AF", "anticoagulants", ["anticoagulant"]),
    ("N06AB", "SSRIs", ["ssri", "selective serotonin reuptake inhibitor", "serotonergic"]),
    ("N06AX", "antidepressants", ["serotonergic", "antidepressant"]),
    ("N06AF", "MAO inhibitors", ["maoi", "mao inhibitor", "monoamine oxidase inhibitor"]),
    ("N06AG", "MAO inhibitors", ["maoi", "mao inhibitor", "monoamine oxidase inhibitor"]),
    ("C09A", "ACE inhibitors", ["ace inhibitor", "angiotensin converting enzyme inhibitor",
                                "angiotensin-converting enzyme inhibitor"]),
    ("C09B", "ACE inhibitors", ["ace inhibitor", "angiotensin-converting enzyme inhibitor"]),
    ("C09C", "angiotensin receptor blockers", ["angiotensin receptor blocker", "angiotensin ii receptor"]),
    ("C09D", "angiotensin receptor blockers", ["angiotensin receptor blocker", "angiotensin ii receptor"]),
    ("C03DA", "potassium-sparing diuretics", ["potassium-sparing diuretic", "diuretic"]),
    ("C03", "diuretics", ["diuretic"]),
    ("C10AA", "statins", ["statin", "hmg-coa reductase inhibitor"]),
    ("C07", "beta blockers", ["beta blocker", "beta-blocker", "beta-adrenergic blocking"]),
    ("C08", "calcium channel blockers", ["calcium channel blocker"]),
    ("J01MA", "fluoroquinolones", ["fluoroquinolone", "quinolone"]),
    ("J01FA", "macrolides", ["macrolide"]),
    ("J02AC", "azole antifungals", ["azole antifungal"]),
    ("N05BA", "benzodiazepines", ["benzodiazepine", "cns depressant"]),
    ("N05CD", "benzodiazepines", ["benzodiazepine", "cns depressant"]),
    ("N02A", "opioids", ["opioid", "cns depressant"]),
    ("N05A", "antipsychotics", ["antipsychotic", "cns depressant"]),
    ("N03A", "antiepileptics", ["antiepileptic", "anticonvulsant"]),
    ("A02BC", "proton pump inhibitors", ["proton pump inhibitor"]),
    ("H02AB", "corticosteroids", ["corticosteroid", "glucocorticoid"]),
    ("A10A", "insulins", ["insulin", "antidiabetic", "hypoglycemic agent"]),
    ("A10B", "diabetes medicines", ["antidiabetic", "hypoglycemic agent", "oral hypoglycemic"]),
    ("G03A", "hormonal contraceptives", ["oral contraceptive", "hormonal contraceptive"]),
]

# Classes where two medicines at the same time are usually a mistake
NO_DOUBLE_CLASSES = {
    "NSAIDs": ["M01A"],
    "anticoagulants": ["B01AA", "B01AB", "B01AE", "B01AF"],  # not low-dose aspirin (B01AC)
    "SSRIs": ["N06AB"],
    "statins": ["C10AA"],
    "proton pump inhibitors": ["A02BC"],
    "benzodiazepines": ["N05BA", "N05CD"],
    "opioids": ["N02A"],
    "ACE inhibitors": ["C09A", "C09B"],
    "angiotensin receptor blockers": ["C09C", "C09D"],
}

# Allergy groups: words the user may type (folded: no Turkish letters), ATC classes
# of the group, label words, and a related group that can cause a reaction too.
ALLERGY_GROUPS = [
    {"name": "penicillins", "words": ["penisilin", "penicillin", "amoksisilin", "amoxicillin",
                                      "ampisilin", "ampicillin", "augmentin"],
     "atc": ["J01C"], "terms": ["penicillin", "beta-lactam"],
     "related": (["J01D"], "Some people allergic to penicillins also react to cephalosporins.")},
    {"name": "cephalosporins", "words": ["sefalosporin", "cephalosporin"],
     "atc": ["J01DB", "J01DC", "J01DD", "J01DE", "J01DI"], "terms": ["cephalosporin", "beta-lactam"],
     "related": (["J01C"], "Some people allergic to cephalosporins also react to penicillins.")},
    {"name": "sulfonamides", "words": ["sulfa", "sulfonamid", "sulphonamide", "sulfonamide"],
     "atc": ["J01E"], "terms": ["sulfonamide", "sulfa"], "related": None},
    {"name": "NSAIDs and aspirin", "words": ["nsaid", "aspirin", "asetilsalisilik", "ibuprofen",
                                             "nonsteroid", "non-steroid", "steroid olmayan"],
     "atc": ["M01A", "N02BA", "B01AC06"], "terms": ["nsaid", "aspirin", "salicylate"], "related": None},
    {"name": "quinolones", "words": ["kinolon", "quinolone", "siprofloksasin", "ciprofloxacin"],
     "atc": ["J01M", "S01AE"], "terms": ["quinolone"], "related": None},
    {"name": "macrolides", "words": ["makrolid", "macrolide", "klaritromisin", "azitromisin"],
     "atc": ["J01FA"], "terms": ["macrolide"], "related": None},
    {"name": "tetracyclines", "words": ["tetrasiklin", "tetracycline"],
     "atc": ["J01AA"], "terms": ["tetracycline"], "related": None},
    {"name": "opioids", "words": ["opioid", "opiat", "opiate", "morfin", "morphine", "kodein", "codeine"],
     "atc": ["N02A", "R05DA"], "terms": ["opioid", "opiate"], "related": None},
    {"name": "local anaesthetics", "words": ["lokal anestezik", "local anesthetic", "local anaesthetic",
                                             "lidokain", "lidocaine"],
     "atc": ["N01B"], "terms": ["local anesthetic", "amide-type"], "related": None},
    {"name": "iodine and contrast media", "words": ["iyot", "iodine", "kontrast", "contrast"],
     "atc": ["V08A"], "terms": ["iodine", "iodinated"], "related": None},
]

# Diseases: words the user may type (folded), label words, and the label sections to search.
ALL_SECTIONS = ["contraindications", "boxed_warning", "warnings"]
STRONG_SECTIONS = ["contraindications", "boxed_warning"]
CONDITIONS = [
    {"name": "asthma", "words": ["astim", "asthma"], "terms": ["asthma", "bronchospasm"]},
    {"name": "kidney disease", "words": ["bobrek", "kidney", "renal"],
     "terms": ["renal impairment", "renal failure", "renal disease", "kidney disease", "renal insufficiency"]},
    {"name": "liver disease", "words": ["karaciger", "liver", "hepatic", "siroz", "cirrhosis", "hepatit"],
     "terms": ["hepatic impairment", "hepatic failure", "liver disease", "hepatic disease",
               "hepatic insufficiency", "cirrhosis"]},
    {"name": "heart failure", "words": ["kalp yetmezligi", "heart failure"], "terms": ["heart failure"]},
    {"name": "high blood pressure", "words": ["hipertansiyon", "hypertension", "yuksek tansiyon"],
     "terms": ["hypertension"]},
    {"name": "diabetes", "words": ["diyabet", "diabet", "seker hastaligi", "seker"],
     "terms": ["diabetes", "diabetic", "hyperglycemia"]},
    {"name": "stomach ulcer", "words": ["ulser", "ulcer", "gastrit", "mide kanamasi"],
     "terms": ["peptic ulcer", "ulcer", "gastrointestinal bleeding"]},
    {"name": "glaucoma", "words": ["glokom", "glaucoma", "goz tansiyonu"], "terms": ["glaucoma"]},
    {"name": "epilepsy", "words": ["epilepsi", "epilepsy", "sara", "nobet", "seizure"],
     "terms": ["seizure", "epilepsy", "convulsion"]},
    {"name": "bleeding disorder", "words": ["hemofili", "hemophilia", "kanama bozuklugu",
                                            "bleeding disorder", "pihtilasma"],
     "terms": ["bleeding disorder", "hemophilia", "coagulation disorder"]},
    {"name": "heart rhythm problem", "words": ["aritmi", "arrhythmia", "ritim bozuklugu", "uzun qt", "long qt"],
     "terms": ["qt prolongation", "qt interval", "torsade", "arrhythmia"]},
    {"name": "myasthenia gravis", "words": ["miyastenia", "myasthenia"], "terms": ["myasthenia gravis"]},
    {"name": "G6PD deficiency", "words": ["g6pd", "favizm", "favism"],
     "terms": ["g6pd", "glucose-6-phosphate dehydrogenase"]},
    {"name": "depression", "words": ["depresyon", "depression"], "terms": ["depression", "suicidal"]},
    {"name": "thyroid disease", "words": ["tiroid", "thyroid", "hipertiroid", "hipotiroid", "guatr"],
     "terms": ["thyroid"]},
    {"name": "enlarged prostate", "words": ["prostat", "prostate"],
     "terms": ["prostatic hypertrophy", "urinary retention"]},
    {"name": "pregnancy", "words": ["hamile", "gebe", "pregnan"], "terms": ["pregnancy", "pregnant"],
     "sections": STRONG_SECTIONS},
    {"name": "breastfeeding", "words": ["emzir", "breastfeed", "lactation", "laktasyon"],
     "terms": ["breastfeeding", "breast-feeding", "nursing mothers", "lactation"],
     "sections": STRONG_SECTIONS},
]

SECTION_SEVERITY = {"contraindications": "contraindicated", "boxed_warning": "boxed_warning",
                    "drug_interactions": "interaction", "warnings": "warning"}
SEVERITY_ORDER = ["contraindicated", "boxed_warning", "interaction", "warning"]


# ---------- helpers ----------

def resolve(typed):
    """English drug names for what the user typed (a medicine can have several ingredients).

    "Augmentin" -> ["amoxicillin", "clavulanate"], "Parol" -> ["acetaminophen"],
    "aspirn" -> ["aspirin"]. Returns ([], suggestions) if nothing is found.
    """
    brand = drugs_of_brand(typed)
    if len(brand) > 1:
        return brand, []
    drug, suggestions = find_drug(typed)
    if drug:
        return [drug], []
    other = english_name(typed)
    if other:
        return [other], []
    return [], suggestions


def _pattern(terms):
    words = sorted({t.lower() for t in terms if t}, key=len, reverse=True)
    return re.compile(r"\b(" + "|".join(re.escape(w) for w in words) + r")s?\b", re.IGNORECASE)


def _excerpt(text, start, end):
    """The sentence around a match, at most EXCERPT_CHARS long."""
    left = max(text.rfind(". ", 0, start) + 2, start - EXCERPT_CHARS // 2, 0)
    right = text.find(". ", end)
    right = len(text) if right == -1 else right + 1
    right = min(right, left + EXCERPT_CHARS)
    snippet = text[left:right].strip()
    return ("…" if left > 0 and text[left - 2:left] != ". " else "") + snippet + ("…" if right < len(text) else "")


def _search(label, pattern, sections):
    """First match of pattern in each section: [{"section", "mentions", "text"}]."""
    found = []
    for section in sections:
        text = (label or {}).get(section)
        if not text:
            continue
        m = pattern.search(text)
        if m:
            found.append({"section": section, "mentions": m.group(1).lower(),
                          "text": _excerpt(text, m.start(), m.end())})
    return found


def _severity(evidence):
    levels = [SECTION_SEVERITY[e["section"]] for e in evidence]
    return min(levels, key=SEVERITY_ORDER.index)


def _matches_group(text, words):
    return any(re.search(r"\b" + re.escape(w), text) for w in words)


def _codes(drug):
    return atc_codes(drug)


def _in_class(drug, prefixes):
    return any(code.startswith(p) for code in _codes(drug) for p in prefixes)


def terms_of(drug):
    """Words a label may use for this drug: its names and its drug classes."""
    terms = [drug] + [other for other, target in ALIASES.items() if target == drug]
    for prefix, _name, words in CLASS_TERMS:
        if _in_class(drug, [prefix]):
            terms += words
    return terms


# ---------- the checks ----------

def find_interactions(drugs, labels):
    """Pairs of drugs whose labels mention each other (or each other's class)."""
    results = []
    for a, b in combinations(drugs, 2):
        evidence = []
        for x, y in ((a, b), (b, a)):
            for item in _search(labels.get(x), _pattern(terms_of(y)),
                                ["contraindications", "boxed_warning", "drug_interactions", "warnings"]):
                evidence.append({"label_of": x, **item})
        if evidence:
            results.append({"drugs": [a, b], "severity": _severity(evidence), "evidence": evidence})
    return sorted(results, key=lambda r: SEVERITY_ORDER.index(r["severity"]))


def find_doubles(medicines):
    """The same ingredient in two medicines, or two medicines of a no-double class."""
    doubles = []
    by_drug = {}
    for med in medicines:
        for drug in med["drugs"]:
            by_drug.setdefault(drug, []).append(med["query"])
    for drug, queries in by_drug.items():
        if len(queries) > 1:
            doubles.append({"type": "same_ingredient", "name": drug, "drugs": [drug], "medicines": queries})
    for name, prefixes in NO_DOUBLE_CLASSES.items():
        members = [d for d in by_drug if _in_class(d, prefixes)]
        if len(members) > 1:
            doubles.append({"type": "same_class", "name": name, "drugs": members})
    return doubles


def find_allergy_alerts(allergies, drugs, labels):
    alerts, unrecognized = [], []
    for allergy in allergies:
        key = fold(allergy)
        if not key:
            continue
        groups = [g for g in ALLERGY_GROUPS if _matches_group(key, g["words"])]
        allergen_drugs, _ = resolve(allergy)
        if not groups and not allergen_drugs:
            unrecognized.append(allergy)
            continue
        terms = [t for g in groups for t in g["terms"]] + [t for d in allergen_drugs for t in terms_of(d)[:1]]
        pattern = _pattern(terms) if terms else None
        for drug in drugs:
            alert = None
            if drug in allergen_drugs:
                alert = {"type": "is_allergen", "message": f"{drug} is the medicine you are allergic to."}
            for g in groups:
                if alert is None and _in_class(drug, g["atc"]):
                    alert = {"type": "same_group", "message": f"{drug} belongs to the {g['name']}."}
                if alert is None and g["related"] and _in_class(drug, g["related"][0]):
                    alert = {"type": "related_group", "message": g["related"][1]}
            evidence = []
            if pattern:
                for item in _search(labels.get(drug), pattern, ["contraindications", "boxed_warning"]):
                    if re.search(r"hypersensitiv|allerg|anaphyla", item["text"], re.IGNORECASE):
                        evidence.append(item)
            if alert is None and evidence:
                alert = {"type": "label", "message": f"The {drug} label warns about this allergy."}
            if alert:
                alerts.append({"allergy": allergy, "drug": drug, **alert, "evidence": evidence})
    return alerts, unrecognized


def find_condition_alerts(conditions, drugs, labels):
    alerts, unrecognized = [], []
    for condition in conditions:
        key = fold(condition)
        if not key:
            continue
        matched = [c for c in CONDITIONS if _matches_group(key, c["words"])]
        if not matched:
            unrecognized.append(condition)
            continue
        for c in matched:
            pattern = _pattern(c["terms"])
            for drug in drugs:
                evidence = _search(labels.get(drug), pattern, c.get("sections", ALL_SECTIONS))
                if evidence:
                    alerts.append({"condition": condition, "matched": c["name"], "drug": drug,
                                   "severity": _severity(evidence), "evidence": evidence})
    alerts.sort(key=lambda a: SEVERITY_ORDER.index(a["severity"]))
    return alerts, unrecognized


def safety_check(medicines, allergies=(), conditions=()):
    """All safety checks for one user. See the module docstring."""
    resolved, unknown = [], []
    for typed in medicines:
        if not typed.strip():
            continue
        drugs, suggestions = resolve(typed)
        if drugs:
            resolved.append({"query": typed, "drugs": drugs})
        else:
            unknown.append({"query": typed, "suggestions": suggestions})
    drugs = list(dict.fromkeys(d for med in resolved for d in med["drugs"]))

    with ThreadPoolExecutor(max_workers=LABEL_WORKERS) as pool:
        labels = dict(zip(drugs, pool.map(get_label, drugs)))
    label_status = {d: "unavailable" if labels[d] is None else ("found" if labels[d] else "no_label")
                    for d in drugs}

    allergy_alerts, unknown_allergies = find_allergy_alerts(allergies, drugs, labels)
    condition_alerts, unknown_conditions = find_condition_alerts(conditions, drugs, labels)
    return {
        "medicines": resolved,
        "unknown_medicines": unknown,
        "interactions": find_interactions(drugs, labels),
        "doubles": find_doubles(resolved),
        "allergy_alerts": allergy_alerts,
        "condition_alerts": condition_alerts,
        "unrecognized": {"allergies": unknown_allergies, "conditions": unknown_conditions},
        "labels": label_status,
        "disclaimer": DISCLAIMER,
    }
