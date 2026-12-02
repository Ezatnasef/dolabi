# CatVTON dataset status

No broad training dataset is included. The notebook is pretrained and does
not require a training dataset.

An existing local synthetic QA case is included at `qa_case/`:

| File | Role | Dimensions | White/black convention |
|---|---|---:|---|
| `person.png` | Synthetic person | 960 x 1242 | Person image |
| `garment.png` | Upper-garment example | 960 x 720 | Garment image |
| `manual_mask.png` | Replacement mask | 960 x 1242 | Only 0/255 pixels |

These files are not the original historical fingerprint set named in the
older CatVTON report. Their provenance is not sufficient to claim a fresh
Kaggle run. They are packaged only as a documented local QA case and must not
be described as inference proof.
