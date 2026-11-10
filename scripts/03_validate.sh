#!/bin/bash
# 03_validate.sh: compiles and lints the Bicep, then shows what a deployment would change
# Usage (from the repo root): bash scripts/03_validate.sh
# Read-only: deploys nothing.
set -e

[ -f .env ] && { set -a; source .env; set +a; }
RG="${RG:-rg-clickstream-dev}"
export BUDGET_EMAIL="${BUDGET_EMAIL:-validate@example.com}"

echo "1. Bicep build..."
az bicep build --file main.bicep --stdout > /dev/null
az bicep build-params --file params/dev.bicepparam --stdout > /dev/null

echo "2. Lint..."
az bicep lint --file main.bicep

echo "3. Shell scripts..."
shellcheck -S warning setup_repo.sh scripts/*.sh

if [ "$(az group exists -n "$RG")" == "true" ]; then
  echo "4. What-if against $RG..."
  az deployment group what-if -g "$RG" -f main.bicep -p params/dev.bicepparam
else
  echo "4. (Resource group $RG does not exist, skipping what-if.)"
fi

echo "Done."
