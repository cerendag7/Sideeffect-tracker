# Data notes

The side-effect database combines two sources of drug-label side effects:

| | SIDER 4.1 | OnSIDES v3.1.1 |
|---|---|---|
| Paper | Kuhn et al., *Nucleic Acids Research* 2016 | Tanaka et al., *Med* 2025 |
| Data from | 2015 | April 2025 |
| How it was made | text mining of US labels | PubMedBERT language model on 41,119 US, EU, UK and Japanese labels |
| Drugs we use | 1,331 (1,317 names) | 1,536 RxNorm ingredients |
| Frequency ("common", "21%") | yes, for 56,010 pairs | no |
| Boxed warning | no | yes (label section `BW`) |
| License | CC BY-NC-SA 4.0 | CC BY 4.0 |

Why both: SIDER alone could not find several common drugs (warfarin, levothyroxine,
diclofenac, olanzapine, sildenafil have no usable name in it, and semaglutide was
approved after 2015). OnSIDES alone has no frequencies and lists far fewer side
effects per drug (on average 43 against SIDER's 103; atorvastatin: 25 against 209).
Of 50 common drugs we tried, 42 are in SIDER by name (43 with levothyroxine, stored as "thyroxine") and 49 in OnSIDES (the 50th,
"insulin", is a family name; the app suggests "insulin aspart" etc.).

Get the files and build the database:

```
python backend/scripts/download_sider.py
python backend/scripts/download_onsides.py
python backend/scripts/build_db.py
```

They go to `backend/data/`, which is not stored in git. Try it from the `backend` folder:

```
python -m app.sider warfarin
```

## Database: `backend/data/sider.db`

(The name stayed `sider.db` so the code that already used it keeps working.)

| Table | Rows | Columns |
|---|---|---|
| `drugs` | 2,867 ids, 2,080 names | `id` (SIDER: STITCH flat id; OnSIDES: `RXN` + RxNorm id), `name`, `source` |
| `side_effects` | 5,113 | `id` (SIDER: UMLS id; OnSIDES-only: `MDR` + MedDRA id), `name` (MedDRA preferred term) |
| `drug_side_effects` | 201,990 | `drug_id`, `side_effect_id`, `freq_text`, `freq_lower`, `freq_upper`, `boxed_warning` |

- 136,264 pairs come from SIDER (56,010 with a frequency), 65,726 from OnSIDES (364 in a boxed warning).
- 771 drug names are in both sources, 763 only in OnSIDES, the rest only in SIDER.
- 923 side-effect names are only in OnSIDES.

A drug name can have several ids (two SIDER forms of omeprazole, or the same drug
in SIDER and OnSIDES). `app/sider.py` merges them by name when it answers:
`get_side_effects("ibuprofen")` gives one list, each side effect once, with the
SIDER frequency when there is one, `boxed_warning` if any OnSIDES label has it in
the boxed warning, and `sources` (`["OnSIDES", "SIDER"]`).

Some drugs have a different name in each source, because SIDER often uses the
European (INN) name and OnSIDES the US name: salbutamol / albuterol,
adrenaline / epinephrine, glibenclamide / glyburide, thyroxine / levothyroxine,
valproic acid / valproate, and two spelling variants (insulin-glargine,
strept-omycin). `app/drug_aliases.py` lists them, plus about 45 European names
users may type (paracetamol → acetaminophen). The database keeps both names;
`app/sider.py` treats them as one drug, listed under the US name. 2,073 drugs
remain after this.

## OnSIDES

Release `onsides-v3.1.1.zip` from <https://github.com/tatonetti-lab/onsides/releases>
(84.9 MB; the newer v3.2.x releases changed only code). `build_db.py` reads the CSV
files straight from the zip.

| File | What we use from it |
|---|---|
| `product_adverse_effect.csv` (6.9 million rows) | label id, `label_section` (`AR` adverse reactions, `WP` warnings and precautions, `BW` boxed warning, `NA` section not marked: EU/UK/JP), MedDRA id of the side effect |
| `product_label.csv` | label id → source country (US 35,340, UK 2,874, JP 1,884, EU 1,021) |
| `product_to_rxnorm.csv`, `vocab_rxnorm_ingredient_to_product.csv`, `vocab_rxnorm_ingredient.csv` | label → RxNorm product → ingredient name (`warfarin`) |
| `vocab_meddra_adverse_effect.csv` | MedDRA id → name and term type (`PT` or `LLT`) |

Choices:

- **Single-ingredient labels only.** In a combination product (ibuprofen + famotidine)
  we cannot tell which ingredient causes a side effect.
- **All sections and countries.** A side effect found in any `BW` section gets `boxed_warning = 1`.
- **Preferred terms only**, like SIDER. About a third of OnSIDES rows use a lowest-level
  term (`LLT`). `scripts/meddra_synonyms.py` maps them by British spelling
  ("Hemorrhage" → "Haemorrhage"), word order ("Peripheral neuropathy" →
  "Neuropathy peripheral") and a hand-made list of about 100 synonyms
  ("Bleeding" → "Haemorrhage", "Fever" → "Pyrexia"). The list was written from the
  most common unmapped terms and every unmapped boxed-warning term; `build_db.py`
  warns if a synonym points to a name that does not exist. The rest are skipped;
  most of them are noise such as chemical symbols ("Cl", "Fe") or lab names ("Bilirubin").

Known limits:

- OnSIDES is made by a model, so it has mistakes. Example: ciprofloxacin's boxed
  warning names the infections it should be kept for, and "Acute sinusitis" is
  marked as a boxed-warning side effect. The OnSIDES authors say the data is for
  research, not for patient care; our app is an educational prototype too.
- OnSIDES lists fewer side effects per drug than SIDER, so a drug found only in OnSIDES has a short list (warfarin: 22).
- Frequencies exist only for SIDER pairs.

## SIDER

SIDER 4.1 (Side Effect Resource) lists the side effects printed on drug labels.

### Where the files come from

The official site `sideeffects.embl.de` was unreachable in December 2026, so:

| File | Source |
|---|---|
| `meddra_all_se.tsv.gz` | Unchanged SIDER 4.1 file, archived in [dhimmel/SIDER4](https://github.com/dhimmel/SIDER4) (Zenodo DOI 10.5281/zenodo.45521) |
| `meddra_freq.tsv.gz` | Same archive |
| `drug_names.tsv` | Not in the archive. Rebuilt from PubChem by our script (see below) |

### Drug ids

Every row starts with two STITCH ids:

- **flat id** `CID1xxxxxxxx`: the drug without stereo details. This is the id we use for a drug.
  PubChem id = number − 100,000,000 (`CID100002244` → PubChem 2244 = aspirin).
- **stereo id** `CID0xxxxxxxx`: a specific form, often the salt that is sold
  (`CID000060822` = atorvastatin calcium).

### `meddra_all_se.tsv.gz`: which drug has which side effect

309,849 rows, no header.

| # | Column | Example |
|---|---|---|
| 1 | STITCH flat id | `CID100000085` |
| 2 | STITCH stereo id | `CID000010917` |
| 3 | UMLS id of the term found on the label | `C0000729` |
| 4 | MedDRA term type: `LLT` (lowest level term) or `PT` (preferred term) | `PT` |
| 5 | UMLS id of the MedDRA term | `C0000737` |
| 6 | Side effect name | `Abdominal pain` |

Every label term appears as an `LLT` row and again as one or more `PT` rows.
**We use only `PT` rows**: they are the standard names (163,206 rows, 4,251 distinct
side effects), so "Abdominal cramps" and "Abdominal pain" both count as
"Abdominal pain". Example: aspirin has 70 distinct PT side effects.

### `meddra_freq.tsv.gz`: how often a side effect happens

291,632 rows, no header. Only some drug–side effect pairs have frequency information.

| # | Column | Example |
|---|---|---|
| 1–2 | STITCH flat / stereo id | `CID100000085` |
| 3 | UMLS id from the label | `C0000737` |
| 4 | `placebo` if the number is for the placebo group, empty otherwise | |
| 5 | Frequency as written on the label | `21%`, `common`, `rare`, `postmarketing` |
| 6 | Lower bound (0–1) | `0.21` |
| 7 | Upper bound (0–1) | `0.21` |
| 8–10 | MedDRA type, UMLS id, name (as columns 4–6 above) | `PT`, `C0000737`, `Abdominal pain` |

- About two thirds of rows are exact percentages; the rest are words
  (`postmarketing` 41,655, `infrequent` 13,089, `rare` 12,600, `uncommon`, `common`,
  `very rare`, `frequent`, `very common`).
- 37,900 rows are placebo rows. **We skip them**: they describe people who did not take the drug.
- One pair can have several rows (different trials or doses). We will keep one value per pair
  (the highest upper bound), so the report shows the worst case.

### `drug_names.tsv`: drug names

Two columns: STITCH flat id, drug name (lower case). Example: `CID100002244	aspirin`.

The script asks PubChem for the names of each flat and stereo id, then picks the
first name that looks like a normal drug name. It removes salt words
("atorvastatin calcium" → "atorvastatin") and skips catalogue codes such as
"CHEMBL…" or "… impurity B".

Result: 1,331 of 1,430 drugs are named. The 99 skipped drugs have only chemical
formulas or retired ids in PubChem; they cannot be searched by name.
Several ids can share one name (for example two forms of omeprazole); a search
for that name returns the side effects of all of them.
