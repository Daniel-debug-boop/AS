#!/usr/bin/env bash
# One command for every check in this repo. Works in any terminal, including opencode's.
#
#   ./check.sh                 # interactive menu
#   ./check.sh all             # every check, in order
#   ./check.sh manifests       # schema + invariants + budgets
#   ./check.sh brief           # validate docs/project-brief.json at G0
#   ./check.sh tests           # unit tests
#   ./check.sh links           # every URL resolves (add --strict for bot-wall failures)
#   ./check.sh attributions    # ATTRIBUTIONS.md from sidecars, fail on a missing credit
#   ./check.sh sidecars        # validate provenance sidecars against AS manifests
#   ./check.sh room FILE.glb   # one interior room against the per-room budget
#   ./check.sh cluster FILE... # one frame: street + visible rooms, aggregate budget
#
# Skips the audit targets that need a .glb argument. A missing venv is created once; a missing
# jsonschema is installed into it, never into the system Python.
set -euo pipefail
cd "$(dirname "$0")"

ROOM_BUDGET="manifests/12_interiors_furniture.json"
SCENE_BUDGET="manifests/12_interiors_furniture.json"

ensure_python() {
  if [ ! -x .venv/bin/python ]; then
    echo "→ creating .venv (first run)…"
    python3 -m venv .venv
  fi
  PY=.venv/bin/python
  if ! "$PY" -c 'import jsonschema' >/dev/null 2>&1; then
    echo "→ installing jsonschema into .venv…"
    "$PY" -m pip install --quiet -r requirements-dev.txt
  fi
}

run_manifests() {
  ensure_python
  echo "── manifests ────────────────────────────────────────"
  "$PY" scripts/validate_manifests.py
}

run_brief() {
  ensure_python
  local brief="${PROJECT_BRIEF:-docs/project-brief.json}"
  [ -f "$brief" ] || { echo "ERROR: missing $brief (copy templates/project-brief.example.json first)"; return 2; }
  "$PY" scripts/validate_project_brief.py "$brief"
}

run_tests() {
  ensure_python
  echo "── unit tests ────────────────────────────────────────"
  "$PY" -m unittest discover -s tests -v
}

run_links() {
  ensure_python
  echo "── links ────────────────────────────────────────────"
  "$PY" scripts/check_links.py "$@"
}

run_sidecars() {
  ensure_python
  local dir="${SIDECARS:-assets}"
  if [ ! -d "$dir" ]; then echo "  skipped: no sidecar directory '$dir'"; return 0; fi
  local found=0
  while IFS= read -r -d '' file; do
    found=1
    "$PY" scripts/validate_asset_sidecar.py "$file"
  done < <(find "$dir" -type f -name '*.sidecar.json' -print0)
  if [ "$found" -eq 0 ]; then echo "  skipped: no *.sidecar.json files found in '$dir'"; fi
}

run_attributions() {
  ensure_python
  echo "── attributions ─────────────────────────────────────"
  local dir="${SIDECARS:-assets}"
  if [ ! -e "$dir" ]; then
    echo "  skipped: no sidecar directory '$dir' yet (it appears once you route assets)"
    return 0
  fi
  "$PY" scripts/attributions.py --sidecars "$dir" --out ATTRIBUTIONS.md
}

run_room() {
  local glb="${1:?usage: ./check.sh room path/to/room_l0.glb}"
  ensure_python
  echo "── room: $glb ───────────────────────────────────────"
  "$PY" scripts/audit_glb.py "$glb" --room --budget-from "$ROOM_BUDGET"
}

run_cluster() {
  [ "$#" -ge 1 ] || { echo "usage: ./check.sh cluster street.glb room1.glb room2.glb …"; exit 2; }
  ensure_python
  echo "── cluster: $# file(s) ──────────────────────────────"
  "$PY" scripts/audit_cluster.py "$@" --budget-from "$SCENE_BUDGET"
}

run_all() {
  run_manifests
  run_tests
  if [ -f "${PROJECT_BRIEF:-docs/project-brief.json}" ]; then run_brief; else echo "── G0 brief skipped: docs/project-brief.json not created yet ──"; fi
  run_links
  run_sidecars
  run_attributions
  echo
  echo "Configured checks completed. Any skipped/unverified gates are listed above. Room/cluster audits need asset paths: ./check.sh room FILE.glb"
}

menu() {
  echo
  echo "open-world-manifest — checks"
  echo "  1) all"
  echo "  2) manifests (schema, ids, budgets)"
  echo "  3) unit tests"
  echo "  4) G0 project brief"
  echo "  5) links (every URL)"
  echo "  6) provenance sidecars"
  echo "  7) attributions → ATTRIBUTIONS.md"
  echo "  8) room audit      (per-room budget)"
  echo "  9) cluster audit   (street + visible rooms)"
  echo "  q) quit"
  printf "  choice: "
  read -r choice
  case "$choice" in
    1) run_all ;;
    2) run_manifests ;;
    3) run_tests ;;
    4) run_brief ;;
    5) run_links ;;
    6) run_sidecars ;;
    7) run_attributions ;;
    8) printf "  room .glb path: "; read -r glb; run_room "$glb" ;;
    9) printf "  .glb paths (street first, space separated): "; read -r -a files; run_cluster "${files[@]}" ;;
    q|Q) exit 0 ;;
    *) echo "  unknown choice: $choice"; exit 2 ;;
  esac
}

case "${1:-}" in
  all)          run_all ;;
  manifests|validate) run_manifests ;;
  tests|test) run_tests ;;
  brief) run_brief ;;
  sidecars) run_sidecars ;;
  links)        shift; run_links "$@" ;;
  attributions|credits) run_attributions ;;
  room)         shift; run_room "$@" ;;
  cluster|scene) shift; run_cluster "$@" ;;
  -h|--help|help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//' ;;
  "")           if [ -t 0 ]; then menu; else run_all; fi ;;
  *)            echo "unknown command: $1 (try ./check.sh --help)"; exit 2 ;;
esac
