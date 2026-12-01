# Dolabi Run and Test Guide

```powershell
cd application/dolabi_app
flutter analyze --no-pub lib test
flutter test --no-pub --concurrency=1
flutter build apk --debug --no-pub
flutter build apk --release --no-pub
flutter build appbundle --release --no-pub
```

Python worker:

```powershell
cd ../../backend/python_workers/catvton_worker
python -m pytest -q tests
python -m unittest discover -s tests -q
```
