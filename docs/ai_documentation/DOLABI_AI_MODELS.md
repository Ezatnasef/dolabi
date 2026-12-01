# Dolabi AI Models

## Production classifier

- File: `ai/models/production/dolabi_clothing_classifier.tflite`
- Labels: `ai/models/production/labels.txt`
- Holdout: 289/341, 84.75%.
- Dresses: 18/32, 56.25%.
- Runtime Android benchmark: not completed.

## Recommendation engine

The active recommender is rule-based. Experimental candidate/scorer components
remain separated until human relevance evidence exists.

## Virtual Try-On

The active graduation demo is the manual Kaggle CatVTON workflow. An always-on
automatic free API was not independently verified and must not be claimed.
