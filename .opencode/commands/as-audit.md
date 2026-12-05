---
description: Run AS repository validation and report actionable failures
---

Run the AS validation suite from the repository root:

1. On Windows PowerShell, run `.\check.ps1 all`. On macOS/Linux/Git Bash, run `./check.sh all`.
2. Run `python3 -m unittest discover -s tests -v` if the tests directory exists.
3. If `docs/project-brief.json` exists, run `python scripts/validate_project_brief.py docs/project-brief.json`.
4. If `assets/` contains `*.sidecar.json` files, run `python scripts/validate_asset_sidecar.py FILE.sidecar.json` for each.
5. If an engine profile JSON and project brief exist, run `python scripts/validate_engine_profile.py PROFILE.json --budget docs/project-brief.json`.
6. Report each command's real exit code and summarize failures with file paths and line numbers.
7. Do not modify files unless the user explicitly asks to fix failures.
8. Do not claim a check passed if it was skipped or could not run.
