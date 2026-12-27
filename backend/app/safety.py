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
- Pregnancy and breastfeeding are checked on their own (pregnancy_alerts), with the label's
  pregnancy and nursing sections as well.
- Allergies to what a medicine contains (bee products, pollen) are found in the Turkish
  ingredient list (TİTCK) and the label's active and inactive ingredients.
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
from app.turkish import atc_codes, drugs_of_brand, english_name, fold, turkish_ingredients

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

# Allergies to something a medicine contains. "words": what the user may type (folded, whole words);
# "ingredients": how the TİTCK list (folded Turkish) and US labels write it; "related": other
# ingredients that can contain it, with the reason.
INGREDIENT_ALLERGIES = [
    {"name": "bee products",
     "words": ["ari", "ari urunu", "ari urunleri", "bee", "bee product", "bee products", "propolis",
               "royal jelly", "ari sutu", "honey", "bal", "balmumu", "bal mumu", "beeswax", "bee venom"],
     "ingredients": ["propolis", "royal jelly", "ari sutu", "bee pollen", "ari poleni", "apis mellifera",
                     "bee venom", "ari zehiri", "beeswax", "balmumu", "bal mumu", "cera alba", "cera flava",
                     "yellow wax", "white wax", "honey", "bal"],
     "related": None},
    {"name": "pollen",
     "words": ["polen", "pollen", "saman nezlesi", "hay fever"],
     "ingredients": ["pollen", "polen", "bee pollen", "ari poleni"],
     "related": (["propolis", "royal jelly", "ari sutu"],
                 "Bee products such as propolis and royal jelly can contain pollen.")},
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
]

SECTION_SEVERITY = {"contraindications": "contraindicated", "boxed_warning": "boxed_warning",
                    "drug_interactions": "interaction", "warnings": "warning"}
SEVERITY_ORDER = ["contraindicated", "boxed_warning", "interaction", "warning", "info"]

# Pregnancy and breastfeeding: words the user may type (folded) and label words
PREGNANCY_WORDS = ["hamile", "gebe", "pregnan"]
BREASTFEEDING_WORDS = ["emzir", "breastfeed", "breast-feed", "lactation", "laktasyon", "nursing"]
PREGNANCY_TERMS = ["pregnancy", "pregnant"]
BREASTFEEDING_TERMS = ["breastfeeding", "breast-feeding", "nursing mothers", "nursing", "lactation",
                       "breast milk", "human milk"]
# In the label's pregnancy section: words that mean "do not use" and "avoid / risk"
DO_NOT_USE = re.compile(r"category x|contraindicated|must not be used|do not use|should not be used|not to use",
                        re.I)
AVOID = re.compile(r"category d|fetal harm|harm to the fetus|fetal toxicity|not recommended|avoid|"
                   r"should not breastfeed|discontinue (nursing|breastfeeding)", re.I)
# "There was no evidence of harm to the fetus": a match right after one of these does not count
NEGATED = re.compile(r"(no evidence of|no increased|not associated with|without|no reports? of|no)\W+(\w+\W+){0,3}$",
                     re.I)


def _risk(pattern, text):
    """First match of pattern in text that is not negated ("no evidence of fetal harm"), or None."""
    for m in pattern.finditer(text or ""):
        if not NEGATED.search(text[max(0, m.start() - 40):m.start()]):
            return m
    return None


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

def find_interactions(drugs, labels, medicines=()):
    """Pairs of drugs whose labels mention each other (or each other's class).

    Two ingredients of one medicine (amoxicillin and clavulanate in Augmentin) are not
    compared, unless they also come from two different medicines.
    """
    sources = {}
    for med in medicines:
        for drug in med["drugs"]:
            sources.setdefault(drug, set()).add(med["query"])
    results = []
    for a, b in combinations(drugs, 2):
        if sources.get(a) and sources.get(a) == sources.get(b) and len(sources[a]) == 1:
            continue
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
        if _ingredient_groups(key):  # bee products, pollen: find_ingredient_allergies() checks these
            continue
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


def _whole_words(words):
    return re.compile(r"\b(" + "|".join(re.escape(w) for w in sorted(words, key=len, reverse=True)) + r")\b")


def _ingredient_groups(folded_allergy):
    return [g for g in INGREDIENT_ALLERGIES if _whole_words(g["words"]).search(folded_allergy)]


def ingredient_texts(typed, drugs, labels):
    """What a medicine is made of: [(where, text)] from the TİTCK list and the US labels."""
    texts = [("Turkish medicine list", t) for t in turkish_ingredients(typed)]
    for drug in drugs:
        text = (labels.get(drug) or {}).get("ingredients")
        if text:
            texts.append((f"{drug} label", text))
    return texts


def find_ingredient_allergies(allergies, medicines, labels):
    """Allergies to an ingredient (bee products, pollen) in what the medicines contain.

    medicines: [{"query": "Propolis Sprey", "drugs": [...]}], also medicines without an English name.
    """
    alerts = []
    for allergy in allergies:
        for group in _ingredient_groups(fold(allergy)):
            own = _whole_words(group["ingredients"])
            related = _whole_words(group["related"][0]) if group["related"] else None
            for med in medicines:
                for where, text in ingredient_texts(med["query"], med["drugs"], labels):
                    folded = fold(text)
                    found = own.search(folded)
                    kind = "ingredient"
                    if not found and related:
                        found, kind = related.search(folded), "related_ingredient"
                    if not found:
                        continue
                    word = found.group(1)
                    message = (f"{med['query']} contains {word} ({group['name']})." if kind == "ingredient"
                               else f"{med['query']} contains {word}. {group['related'][1]}")
                    alerts.append({"allergy": allergy, "drug": med["query"], "type": kind, "message": message,
                                   "evidence": [{"section": "ingredients", "source": where, "mentions": word,
                                                 "text": _excerpt(folded, found.start(), found.end())}]})
                    break  # one alert per medicine and allergy is enough
    return alerts


def _pregnancy_alert(drug, label, status):
    """One alert for a drug, from the strong label sections and the pregnancy or nursing section."""
    if status == "pregnant":
        terms, section, what = PREGNANCY_TERMS, "pregnancy", "pregnancy"
    else:
        terms, section, what = BREASTFEEDING_TERMS, "nursing", "breastfeeding"
    evidence = _search(label, _pattern(terms), STRONG_SECTIONS)
    severity = _severity(evidence) if evidence else None
    # the warnings section, near a mention of pregnancy: "not to use ibuprofen during the last 3 months of pregnancy"
    warnings = (label or {}).get("warnings") or ""
    for mention in _pattern(terms).finditer(warnings):
        start, end = max(0, mention.start() - 60), mention.end() + 200
        hit = _risk(DO_NOT_USE, warnings[start:end]) or _risk(AVOID, warnings[start:end])
        if hit:
            evidence.append({"section": "warnings", "mentions": hit.group(0).lower(),
                             "text": _excerpt(warnings, start + hit.start(), start + hit.end())})
            severity = severity or "warning"
            break
    text = (label or {}).get(section)
    if text:
        strong, risk = _risk(DO_NOT_USE, text), _risk(AVOID, text)
        hit = strong or risk
        if hit:
            evidence.append({"section": section, "mentions": hit.group(0).lower(),
                             "text": _excerpt(text, hit.start(), hit.end())})
        else:
            evidence.append({"section": section, "mentions": what, "text": _excerpt(text, 0, 0)})
        if severity is None:
            severity = "contraindicated" if strong else "warning" if risk else "info"
    if not evidence:
        return None
    message = {"contraindicated": f"The {drug} label says not to use it during {what}.",
               "boxed_warning": f"The {drug} label has a boxed warning about {what}.",
               "warning": f"The {drug} label warns about use during {what}.",
               "info": f"The {drug} label has advice about {what}: ask your doctor."}[severity]
    return {"status": status, "drug": drug, "severity": severity, "message": message, "evidence": evidence}


def find_pregnancy_alerts(drugs, labels, pregnant=False, breastfeeding=False):
    """Pregnancy and breastfeeding warnings, most serious first."""
    alerts = []
    for status, wanted in (("pregnant", pregnant), ("breastfeeding", breastfeeding)):
        if wanted:
            alerts += [a for a in (_pregnancy_alert(d, labels.get(d), status) for d in drugs) if a]
    return sorted(alerts, key=lambda a: SEVERITY_ORDER.index(a["severity"]))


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


def safety_check(medicines, allergies=(), conditions=(), pregnant=False, breastfeeding=False):
    """All safety checks for one user. See the module docstring.

    "pregnant" or "breastfeeding" written among the conditions count as pregnant=True /
    breastfeeding=True and are checked by find_pregnancy_alerts(), not as diseases.
    """
    resolved, unknown, everything = [], [], []
    for typed in medicines:
        if not typed.strip():
            continue
        drugs, suggestions = resolve(typed)
        everything.append({"query": typed, "drugs": drugs})
        if drugs:
            resolved.append({"query": typed, "drugs": drugs})
        else:
            unknown.append({"query": typed, "suggestions": suggestions})
    drugs = list(dict.fromkeys(d for med in resolved for d in med["drugs"]))

    diseases = []
    for condition in conditions:
        key = fold(condition)
        if _matches_group(key, PREGNANCY_WORDS):
            pregnant = True
        elif _matches_group(key, BREASTFEEDING_WORDS):
            breastfeeding = True
        else:
            diseases.append(condition)

    with ThreadPoolExecutor(max_workers=LABEL_WORKERS) as pool:
        labels = dict(zip(drugs, pool.map(get_label, drugs)))
    label_status = {d: "unavailable" if labels[d] is None else ("found" if labels[d] else "no_label")
                    for d in drugs}

    allergy_alerts, unknown_allergies = find_allergy_alerts(allergies, drugs, labels)
    allergy_alerts += find_ingredient_allergies(allergies, everything, labels)
    condition_alerts, unknown_conditions = find_condition_alerts(diseases, drugs, labels)
    return {
        "medicines": resolved,
        "unknown_medicines": unknown,
        "interactions": find_interactions(drugs, labels, resolved),
        "doubles": find_doubles(resolved),
        "allergy_alerts": allergy_alerts,
        "condition_alerts": condition_alerts,
        "pregnancy": {"pregnant": pregnant, "breastfeeding": breastfeeding},
        "pregnancy_alerts": find_pregnancy_alerts(drugs, labels, pregnant, breastfeeding),
        "unrecognized": {"allergies": unknown_allergies, "conditions": unknown_conditions},
        "labels": label_status,
        "disclaimer": DISCLAIMER,
    }
