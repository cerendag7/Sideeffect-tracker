"""Other names of the same drug -> the one name the backend uses.

Two reasons a drug has more than one name:

1. Countries use different official names. Europe and Turkey use the INN name
   ("paracetamol", "salbutamol"), the US uses the USAN name ("acetaminophen",
   "albuterol"). OnSIDES uses the US names (RxNorm).
2. The two data sources spell some drugs differently. SIDER says "salbutamol",
   OnSIDES says "albuterol": without this table they would be two drugs with
   two half lists.

The backend name (the value) is the US name, because openFDA uses US names
too. In app/sider.py every key is treated as the same drug as its value:
the side effects of both names are merged, and typing either name finds it.
"""

ALIASES = {
    # the same drug under two names in SIDER and OnSIDES
    "salbutamol": "albuterol",
    "adrenaline": "epinephrine",
    "glibenclamide": "glyburide",
    "thyroxine": "levothyroxine",
    "valproate": "valproic acid",
    "insulin-glargine": "insulin glargine",
    "strept-omycin": "streptomycin",
    # INN (Europe, Turkey) -> US name
    "paracetamol": "acetaminophen",
    "acetylsalicylic acid": "aspirin",
    "noradrenaline": "norepinephrine",
    "pethidine": "meperidine",
    "lignocaine": "lidocaine",
    "frusemide": "furosemide",
    "rifampicin": "rifampin",
    "ciclosporin": "cyclosporine",
    "cyclosporin": "cyclosporine",
    "isoprenaline": "isoproterenol",
    "thiamazole": "methimazole",
    "mesalazine": "mesalamine",
    "levosalbutamol": "levalbuterol",
    "phenobarbitone": "phenobarbital",
    "dexamfetamine": "dextroamphetamine",
    "amfetamine": "amphetamine",
    "colecalciferol": "cholecalciferol",
    "amethocaine": "tetracaine",
    "chlorphenamine": "chlorpheniramine",
    "beclometasone": "beclomethasone",
    "sulphasalazine": "sulfasalazine",
    "oestradiol": "estradiol",
    "cefalexin": "cephalexin",
    "leuprorelin": "leuprolide",
    "benzhexol": "trihexyphenidyl",
    "dicycloverine": "dicyclomine",
    "levomepromazine": "methotrimeprazine",
    "aciclovir": "acyclovir",
    "valaciclovir": "valacyclovir",
    "clomifene": "clomiphene",
    "chlortalidone": "chlorthalidone",
    "dosulepin": "dothiepin",
    "flupentixol": "flupenthixol",
    "amoxycillin": "amoxicillin",
    "norethisterone": "norethindrone",
    "hydroxycarbamide": "hydroxyurea",
    "tioguanine": "thioguanine",
    "eformoterol": "formoterol",
    "quinalbarbitone": "secobarbital",
    "orciprenaline": "metaproterenol",
    "guaiphenesin": "guaifenesin",
    "benzylpenicillin": "penicillin g",
    "phenoxymethylpenicillin": "penicillin v",
}
