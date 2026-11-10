#!/bin/bash
# 99_destroy.sh: removes the delete lock and deletes the whole resource group
# Usage (from the repo root): bash scripts/99_destroy.sh
# Always run after testing -> nothing left to pay for. Safe to re-run.
set -e

[ -f .env ] && { set -a; source .env; set +a; }
RG="${RG:-rg-clickstream-dev}"

if [ "$(az group exists -n "$RG")" != "true" ]; then
  echo "Resource group $RG does not exist. Nothing to delete."
  exit 0
fi

echo "1. Removing lock..."
az lock delete --name lock-nodelete -g "$RG" 2>/dev/null || echo "   (no lock found)"

echo "2. Deleting resource group $RG (a few minutes)..."
az group delete -n "$RG" --yes

echo "3. Check: resource group exists? $(az group exists -n "$RG")"
echo "Done. Zero resources left."
