"""Medicines that can cause a symptom: "Did you forget a medicine?"

    drugs_for_symptom("Headache", limit=10, exclude=["Parol"])
    -> {"symptom": "Headache", "source": "openfda",
        "drugs": [{"name": "ibuprofen", "reports": 13896, "fda_level": "rarely",
                   "fda_text": "Rarely reported", "frequency": "1%"}, ...]}

Only widely used medicines are offered (COMMON_DRUGS), and only those whose label lists the
symptom (SIDER + OnSIDES). They are sorted by the number of FDA reports that mention the
medicine together with the symptom (one openFDA question per symptom, cached). Medicines the
user already takes (`exclude`, any name the other endpoints accept) are left out.
If openFDA cannot be reached, the label frequency is used for the order (`source: "labels"`).
"""

from app.openfda import drugs_reported_with, reported_level, total_reports
from app.safety import resolve
from app.sider import drugs_with_side_effect, get_drug_names, get_side_effect_names, get_side_effects

# Widely used medicines (painkillers, blood pressure, diabetes, stomach, allergy, antibiotics,
# mental health, contraceptives, ...), by the names our database uses.
COMMON_DRUGS = [
    # pain, fever, inflammation
    "acetaminophen", "ibuprofen", "naproxen", "diclofenac", "aspirin", "celecoxib", "meloxicam",
    "metamizole", "flurbiprofen", "dexketoprofen", "tramadol", "codeine",
    # heart and blood pressure
    "amlodipine", "lisinopril", "ramipril", "enalapril", "losartan", "valsartan", "candesartan",
    "metoprolol", "bisoprolol", "atenolol", "carvedilol", "nebivolol", "hydrochlorothiazide",
    "furosemide", "spironolactone", "indapamide", "diltiazem", "verapamil", "nitroglycerin",
    # cholesterol and blood thinners
    "atorvastatin", "rosuvastatin", "simvastatin", "ezetimibe", "warfarin", "clopidogrel",
    "rivaroxaban", "apixaban",
    # diabetes and thyroid
    "metformin", "gliclazide", "glimepiride", "sitagliptin", "empagliflozin", "dapagliflozin",
    "insulin glargine", "levothyroxine",
    # stomach and bowel
    "omeprazole", "pantoprazole", "lansoprazole", "esomeprazole", "famotidine", "metoclopramide",
    "domperidone", "ondansetron", "loperamide", "trimebutine",
    # allergy, asthma, cold
    "cetirizine", "levocetirizine", "loratadine", "desloratadine", "fexofenadine", "montelukast",
    "albuterol", "budesonide", "fluticasone", "pseudoephedrine",
    # antibiotics and antifungals
    "amoxicillin", "clavulanate", "azithromycin", "clarithromycin", "ciprofloxacin", "levofloxacin",
    "doxycycline", "cefuroxime", "cephalexin", "sulfamethoxazole", "trimethoprim", "nitrofurantoin",
    "metronidazole", "fluconazole",
    # mental health and sleep
    "sertraline", "escitalopram", "citalopram", "fluoxetine", "paroxetine", "venlafaxine",
    "duloxetine", "mirtazapine", "trazodone", "amitriptyline", "bupropion", "quetiapine",
    "alprazolam", "lorazepam", "diazepam", "zolpidem", "methylphenidate",
    # nerves and pain
    "gabapentin", "pregabalin", "carbamazepine", "levetiracetam", "lamotrigine", "valproic acid",
    "sumatriptan",
    # hormones and others
    "prednisolone", "prednisone", "methylprednisolone", "dexamethasone", "ethinyl estradiol",
    "levonorgestrel", "drospirenone", "estradiol", "tamsulosin", "finasteride", "sildenafil",
    "allopurinol", "colchicine", "alendronate", "isotretinoin", "hydroxychloroquine",
]


def drugs_for_symptom(symptom, limit=10, exclude=()):
    """See the module docstring. Returns None if the symptom is not a side-effect name."""
    names = {n.lower(): n for n in get_side_effect_names()}
    symptom_name = names.get(symptom.strip().lower())
    if symptom_name is None:
        return None

    taking = {drug for typed in exclude if typed.strip() for drug in resolve(typed)[0]}
    in_database = set(get_drug_names())
    listed = drugs_with_side_effect(symptom_name)
    candidates = [d for d in dict.fromkeys(COMMON_DRUGS)
                  if d in in_database and d in listed and d not in taking]

    def frequency_of(drug):
        for item in get_side_effects(drug):
            if item["side_effect"] == symptom_name:
                return item
        return {"frequency": None, "freq_upper": None}

    counts = drugs_reported_with(symptom_name)
    if counts is not None:
        source = "openfda"
        ranked = sorted(candidates, key=lambda d: (-counts.get(d, 0), d))
    else:
        source = "labels"
        ranked = sorted(candidates, key=lambda d: (-(frequency_of(d)["freq_upper"] or 0), d))

    drugs = []
    for drug in ranked[:limit]:
        reports = counts.get(drug, 0) if counts is not None else None
        level, text = reported_level(reports, total_reports(drug) if reports else None)
        drugs.append({"name": drug, "reports": reports, "fda_level": level, "fda_text": text,
                      "frequency": frequency_of(drug)["frequency"]})
    return {"symptom": symptom_name, "source": source, "drugs": drugs}
