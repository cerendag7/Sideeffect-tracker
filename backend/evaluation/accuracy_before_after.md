# Symptom extraction — comparison of the methods

`dictionary` = keyword method, `v1` = Gemini with the weeks 2-5 prompt, `v2` = Gemini with the improved week 6 prompt.

## Test set: notes 51-100, not used while developing

| Method | Correct | Missed | Wrong | Precision | Recall | F1 | Notes fully right | No-symptom notes left empty | Gemini errors |
|---|---|---|---|---|---|---|---|---|---|
| dictionary | 27 | 21 | 7 | 79.4% | 56.2% | 65.9% | 27/50 | 4/9 | 0 |
| v1 | 46 | 2 | 3 | 93.9% | 95.8% | 94.8% | 47/50 | 8/9 | 0 |
| v2 | 47 | 1 | 0 | 100.0% | 97.9% | 98.9% | 49/50 | 9/9 | 0 |

## Development set: notes 1-50

| Method | Correct | Missed | Wrong | Precision | Recall | F1 | Notes fully right | No-symptom notes left empty | Gemini errors |
|---|---|---|---|---|---|---|---|---|---|
| dictionary | 30 | 23 | 4 | 88.2% | 56.6% | 69.0% | 30/50 | 7/8 | 0 |
| v1 | 48 | 5 | 6 | 88.9% | 90.6% | 89.7% | 44/50 | 8/8 | 0 |
| v2 | 53 | 0 | 1 | 98.1% | 100.0% | 99.1% | 49/50 | 8/8 | 0 |

## All notes

| Method | Correct | Missed | Wrong | Precision | Recall | F1 | Notes fully right | No-symptom notes left empty | Gemini errors |
|---|---|---|---|---|---|---|---|---|---|
| dictionary | 57 | 44 | 11 | 83.8% | 56.4% | 67.5% | 57/100 | 11/17 | 0 |
| v1 | 94 | 7 | 9 | 91.3% | 93.1% | 92.2% | 91/100 | 16/17 | 0 |
| v2 | 100 | 1 | 1 | 99.0% | 99.0% | 99.0% | 98/100 | 17/17 | 0 |

- **Correct**: expected symptoms that were found. **Missed**: expected but not found. **Wrong**: found but not expected.
- **Precision** = correct / (correct + wrong): of the symptoms we report, how many are right.
- **Recall** = correct / (correct + missed): of the symptoms in the notes, how many we find.
- **F1**: one number combining precision and recall.
- **Notes fully right**: notes with no missed and no wrong symptom.

- `dictionary`: 2026-12-15 23:29 UTC, model —
- `v1`: 2026-12-15 19:59 UTC, model gemini-3.5-flash-lite
- `v2`: 2026-12-15 20:12 UTC, model gemini-3.5-flash-lite

## `v1` → `v2`

- Notes fixed: 8, 17, 41, 43, 47, 88, 93, 97
- Notes that got worse: 96
