# Recommendation notebook

`outfit_recommendation_rules_audit.ipynb` is a newly created audit notebook,
not an original training notebook. It uses Python standard-library modules
only. No `pip` packages are required.

From the repository, open the notebook and run its cells. The first audit
reads the bundled synthetic review-candidate CSV and verifies the counts and
absence of human labels. The optional Flutter test cell defaults to disabled;
set `RUN_FLUTTER_TESTS = True` only when Flutter and the app's dependencies
are available. The test command runs from `application/dolabi_app`.

No P@K, R@K, or NDCG@K values are computed because the CSV has no independent
human relevance labels.
