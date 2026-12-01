# Dolabi Reorganized Repository Tree

## Structure

- `application/dolabi_app` - the only active Flutter application.
- `ai/models/production` - authoritative shipped TFLite model and labels.
- `ai/models/model_manifests` - production model metrics and validation.
- `ai/notebooks/virtual_try_on` - CatVTON and historical IDM-VTON notebooks.
- `ai/catvton/inputs` - authorized/synthetic CatVTON test inputs.
- `ai/catvton/outputs` - saved CatVTON inference outputs.
- `ai/experiments` - experimental and superseded assets that were not promoted.
- `backend/supabase` - migrations, functions, and RLS tests.
- `backend/python_workers/catvton_worker` - worker scaffold and tests.
- `docs` - architecture, setup, testing, AI, final and graduation reports.
- `testing/evidence/screenshots` - Android/Appium screenshots and lightweight evidence.
- `tools/automation` - existing automation assets.
- `archive` - placeholders for uncertain/superseded items.

The repository root contains the approved project folders and essential files;
there is no root-level `dolabi_app`, evidence dump, `reports`, `research`, or
`automation` directory. `.vscode/tasks.json` is retained as shared workspace
configuration for the documented Flutter web launch task.

## Reorganization safeguards

The old root duplicate `dolabi_app`, evidence folders, research, reports,
automation, and release-evidence directories were removed or moved after
verified migration. The final root contains only Git/shared configuration
folders and the authoritative project directories.

- Virtual environments and package caches were not moved into the final app
  structure.
- Build, Gradle cache, `.dart_tool`, pytest cache, and Python cache directories
  were excluded from the reorganized application copy.
- No second active Flutter project is retained at the repository root.
- Notebook asset paths referenced by `pubspec.yaml` were restored and verified.
- No model, migration, notebook, dataset, license, or inference evidence was
  deleted during reorganization.
