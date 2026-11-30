#!/usr/bin/env bash
# Replaces the sample recipe data with the full library from the private backend repo.
#   ci/fetch-bundle.sh            falls back to the committed sample if no token (forks, local)
#   ci/fetch-bundle.sh --require  fails instead (use for TestFlight builds)
set -euo pipefail

DEST="Rascal/Resources/plan-bundle.json"
REPO="killoldesai/rascal-backend"

if [ -z "${BACKEND_READ_TOKEN:-}" ]; then
  if [ "${1:-}" = "--require" ]; then
    echo "::error::BACKEND_READ_TOKEN is not set (or has expired); refusing to ship the sample recipe data."
    exit 1
  fi
  echo "::warning::BACKEND_READ_TOKEN not set; building with the sample recipe data."
  exit 0
fi

export GH_TOKEN="$BACKEND_READ_TOKEN"
run_id=$(gh run list -R "$REPO" --workflow export-bundle.yml --status success --limit 1 --json databaseId -q '.[0].databaseId')
if [ -z "$run_id" ]; then
  echo "::error::No successful 'Export app data bundle' run found in $REPO. Run that workflow first."
  exit 1
fi
rm -rf bundle-download
gh run download "$run_id" -R "$REPO" -n app-bundle -D bundle-download
cp bundle-download/plan-bundle.json "$DEST"
rm -rf bundle-download
python3 - <<'PY'
import json
d = json.load(open("Rascal/Resources/plan-bundle.json"))
print(f"Using the full library: {len(d['recipes'])} recipes, {len(d['catalog'])} ingredients, {len(d['prices'])} price rows")
PY
