# SIDER data notes

SIDER 4.1 (Side Effect Resource, Kuhn et al., *Nucleic Acids Research* 2016,
doi:10.1093/nar/gkv1075) lists the side effects printed on drug labels.
The data is from 2015. License: CC BY-NC-SA 4.0 (non-commercial, attribution).

Get the files with:

```
python backend/scripts/download_sider.py
```

They go to `backend/data/`, which is not stored in git.

Then build the SQLite database and try it (second command from the `backend` folder):

```
python backend/scripts/build_db.py
python -m app.sider aspirin
```

## Database: `backend/data/sider.db`

| Table | Rows | Columns |
|---|---|---|
| `drugs` | 1,331 | `id` (STITCH flat id), `name` |
| `side_effects` | 4,190 | `id` (UMLS id of the MedDRA PT), `name` |
| `drug_side_effects` | 136,264 | `drug_id`, `side_effect_id`, `freq_text`, `freq_lower`, `freq_upper` |

56,010 of the pairs have a frequency; for the rest the label gives none
(aspirin, for example, has 70 side effects and no frequencies).
`app/sider.py` has `get_side_effects(drug_name)`, which returns them most frequent first.

## Where the files come from

The official site `sideeffects.embl.de` was unreachable in December 2026, so:

| File | Source |
|---|---|
| `meddra_all_se.tsv.gz` | Unchanged SIDER 4.1 file, archived in [dhimmel/SIDER4](https://github.com/dhimmel/SIDER4) (Zenodo DOI 10.5281/zenodo.45521) |
| `meddra_freq.tsv.gz` | Same archive |
| `drug_names.tsv` | Not in the archive. Rebuilt from PubChem by our script (see below) |

## Drug ids

Every row starts with two STITCH ids:

- **flat id** `CID1xxxxxxxx`: the drug without stereo details. This is the id we use for a drug.
  PubChem id = number − 100,000,000 (`CID100002244` → PubChem 2244 = aspirin).
- **stereo id** `CID0xxxxxxxx`: a specific form, often the salt that is sold
  (`CID000060822` = atorvastatin calcium).

## `meddra_all_se.tsv.gz`: which drug has which side effect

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

## `meddra_freq.tsv.gz`: how often a side effect happens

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

## `drug_names.tsv`: drug names

Two columns: STITCH flat id, drug name (lower case). Example: `CID100002244	aspirin`.

The script asks PubChem for the names of each flat and stereo id, then picks the
first name that looks like a normal drug name. It removes salt words
("atorvastatin calcium" → "atorvastatin") and skips catalogue codes such as
"CHEMBL…" or "… impurity B".

Result: 1,331 of 1,430 drugs are named. The 99 skipped drugs have only chemical
formulas or retired ids in PubChem; they cannot be searched by name.
Several ids can share one name (for example two forms of omeprazole); a search
for that name returns the side effects of all of them.
