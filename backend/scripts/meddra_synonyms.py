"""Turn OnSIDES lowest-level terms (LLT) into MedDRA preferred terms (PT).

Our database stores only preferred terms ("Haemorrhage"), but OnSIDES often
reports a lowest-level term ("Bleeding"). The full MedDRA hierarchy that links
them is licensed, so we use three free steps instead (see to_preferred_term):

1. British spelling:  "Hemorrhage"            -> "Haemorrhage"
2. Word order:        "Peripheral neuropathy" -> "Neuropathy peripheral"
3. SYNONYMS below:    "Bleeding"              -> "Haemorrhage"

SYNONYMS was written by hand from the OnSIDES terms that could not be mapped
by steps 1-2, starting with the most common ones and every term found in a
boxed warning. A value can list more than one name because MedDRA renamed some
terms over time (SIDER 2015 says "Convulsion", newer MedDRA says "Seizure");
the first name that exists in the database is used. Terms that are too vague
("Neuropathy"), are not side effects ("Cl", "Blood pressure", "Fe") or are
abbreviations that also match other words ("Flu" is found inside
"fluoroquinolone", "TEN" can be the number) are left
out on purpose, so they are skipped.
"""

import re

SYNONYMS = {
    # allergy and skin
    "hypersensitivity reaction": ["Hypersensitivity"],
    "allergic reaction": ["Hypersensitivity"],
    "allergy": ["Hypersensitivity"],
    "anaphylaxis": ["Anaphylactic reaction"],
    "itching": ["Pruritus"],
    "itch": ["Pruritus"],
    "skin rash": ["Rash"],
    "skin eruption": ["Rash"],
    "redness": ["Erythema"],
    "photosensitivity": ["Photosensitivity reaction"],
    "epidermal necrolysis": ["Toxic epidermal necrolysis"],
    "stevens johnson syndrome": ["Stevens-Johnson syndrome"],
    "sweating": ["Hyperhidrosis"],
    "sweaty": ["Hyperhidrosis"],
    "petechia": ["Petechiae"],
    # general
    "fever": ["Pyrexia"],
    "weakness": ["Asthenia"],
    "feelings of weakness": ["Asthenia"],
    "general malaise": ["Malaise"],
    "anorexia": ["Decreased appetite", "Anorexia"],
    "inappetence": ["Decreased appetite"],
    "weight decrease": ["Weight decreased"],
    "weight loss": ["Weight decreased"],
    "weight increase": ["Weight increased"],
    "weight gain": ["Weight increased"],
    # nervous system and mind
    "confusion": ["Confusional state"],
    "seizures": ["Seizure", "Convulsion"],
    "convulsions": ["Seizure", "Convulsion"],
    "paresthesia": ["Paraesthesia"],
    "numbness": ["Hypoaesthesia"],
    "hypoesthesia": ["Hypoaesthesia"],
    "sleepiness": ["Somnolence"],
    "drowsiness": ["Somnolence"],
    "sleeplessness": ["Insomnia"],
    "lightheadedness": ["Dizziness"],
    "nightmares": ["Nightmare"],
    "hallucinations": ["Hallucination"],
    "restless": ["Restlessness"],
    "psychotic": ["Psychotic disorder"],
    "psychosis": ["Psychotic disorder"],
    "suicide": ["Completed suicide"],
    "addiction": ["Drug dependence", "Dependence"],
    "taste abnormality": ["Dysgeusia"],
    "neuroleptic malignant": ["Neuroleptic malignant syndrome"],
    "stroke": ["Cerebrovascular accident"],
    "tia": ["Transient ischaemic attack"],
    # eyes
    "blurred vision": ["Vision blurred"],
    "visual disturbance": ["Visual impairment"],
    "visual disturbances": ["Visual impairment"],
    "abnormal vision": ["Visual impairment"],
    "vision loss": ["Blindness"],
    "lacrimation": ["Lacrimation increased"],
    # heart and blood vessels
    "palpitation": ["Palpitations"],
    "myocardial infarct": ["Myocardial infarction"],
    "congestive heart failure": ["Cardiac failure congestive"],
    "heart failure": ["Cardiac failure"],
    "cardiac arrhythmia": ["Arrhythmia"],
    "av block": ["Atrioventricular block"],
    "qt prolonged": ["Electrocardiogram QT prolonged"],
    "torsades de pointes": ["Torsade de pointes"],
    "hypertensive": ["Hypertension"],
    "increased blood pressure": ["Hypertension"],
    "low blood pressure": ["Hypotension"],
    "postural hypotension": ["Orthostatic hypotension"],
    "thrombus": ["Thrombosis"],
    "dvt": ["Deep vein thrombosis"],
    "bleeding": ["Haemorrhage"],
    "gi bleed": ["Gastrointestinal haemorrhage"],
    # stomach and gut
    "queasy": ["Nausea"],
    "heartburn": ["Dyspepsia"],
    "bloating": ["Abdominal distension"],
    "stomach discomfort": ["Abdominal discomfort"],
    "gastrooesophageal reflux": ["Gastrooesophageal reflux disease"],
    # muscles and bones
    "muscle spasm": ["Muscle spasms"],
    "muscle cramp": ["Muscle spasms"],
    "muscle cramps": ["Muscle spasms"],
    "muscle weakness": ["Muscular weakness"],
    "muscle dissolution": ["Rhabdomyolysis"],
    "tendinitis": ["Tendonitis"],
    # lungs and infections
    "coughing": ["Cough"],
    "interstitial pneumonia": ["Interstitial lung disease"],
    "interstitial pneumonitis": ["Interstitial lung disease"],
    "pharyngolaryngeal pain": ["Oropharyngeal pain"],
    "uti": ["Urinary tract infection"],
    "tb": ["Tuberculosis"],
    "active tuberculosis": ["Tuberculosis"],
    "pneumocystis carinii pneumonia": ["Pneumocystis jirovecii pneumonia"],
    "candidiasis": ["Candida infection"],
    # liver, kidney, lab values
    "hepatic function disorder": ["Hepatic function abnormal"],
    "acute liver failure": ["Acute hepatic failure"],
    "ast increased": ["Aspartate aminotransferase increased"],
    "aspartate aminotransferase increase": ["Aspartate aminotransferase increased"],
    "sgot": ["Aspartate aminotransferase increased"],
    "alt increased": ["Alanine aminotransferase increased"],
    "alanine aminotransferase increase": ["Alanine aminotransferase increased"],
    "sgpt": ["Alanine aminotransferase increased"],
    "acute renal failure": ["Acute kidney injury"],
    "chronic renal impairment": ["Chronic kidney disease"],
    "nephrotoxicity": ["Nephropathy toxic"],
    "urinary frequency": ["Pollakiuria"],
    "platelets decreased": ["Platelet count decreased"],
    "white blood cell decreased": ["White blood cell count decreased"],
    "leucopenia": ["Leukopenia", "Leukocytopenia"],
    "bone marrow suppression": ["Bone marrow failure"],
    "metformin associated lactic acidosis": ["Lactic acidosis"],
    "siadh": ["Inappropriate antidiuretic hormone secretion"],
    # hormones and other
    "impotence": ["Erectile dysfunction"],
    "birth defects": ["Congenital anomaly"],
    "cancer": ["Neoplasm malignant"],
    "malignant lymphoma": ["Lymphoma"],
}

# US -> British spelling, as in MedDRA preferred terms.
_SPELLING = [
    (r"hemorrh", "haemorrh"), (r"(?<!a)hem(?=[aoi])", "haem"), (r"(?<![ao])edema", "oedema"),
    (r"esophag", "oesophag"), (r"estrogen", "oestrogen"), (r"(?<![a])emia", "aemia"),
    (r"(?<![a])emic", "aemic"), (r"rrhea", "rrhoea"), (r"pnea\b", "pnoea"),
    (r"tumor", "tumour"), (r"pediatric", "paediatric"), (r"color", "colour"),
    (r"gynec", "gynaec"), (r"ischemi", "ischaemi"), (r"leukemi", "leukaemi"),
]


def british_spelling(name):
    for us, uk in _SPELLING:
        name = re.sub(us, uk, name)
    return name


def to_preferred_term(name, preferred):
    """Return the key of the matching preferred term, or None.

    name:      the OnSIDES term, any case
    preferred: {lower-case preferred-term name: anything}
    """
    key = name.lower()
    candidates = [key, british_spelling(key)]
    words = candidates[-1].split()
    if len(words) == 2:
        candidates.append(f"{words[1]} {words[0]}")
    candidates += [n.lower() for n in SYNONYMS.get(key, [])]
    for candidate in candidates:
        if candidate in preferred:
            return candidate
    return None


def missing_targets(preferred):
    """SYNONYMS entries none of whose names exist (printed by build_db.py)."""
    return sorted(k for k, names in SYNONYMS.items()
                  if not any(n.lower() in preferred for n in names))
