#!/bin/bash
# 04_deploy.sh: creates the resource group and deploys all Bicep modules
# Usage (from the repo root): bash scripts/04_deploy.sh
# Prerequisite: bash scripts/02_setup_azure_connection.sh
# Safe to re-run (Bicep deployments are idempotent).
set -e

# 1. Load .env
if [ ! -f .env ]; then
  echo "ERROR: .env not found. Run from the repo root (see .env.example)."
  exit 1
fi
set -a; source .env; set +a
: "${BUDGET_EMAIL:?Set BUDGET_EMAIL in .env}"
RG="${RG:-rg-clickstream-dev}"
LOCATION="${LOCATION:-germanywestcentral}"
echo "1. Loaded settings from .env (RG=$RG, LOCATION=$LOCATION)"

# 2. Check login
echo "2. Checking Azure login..."
az account show --query "{subscription:name, user:user.name}" -o table \
  || { echo "ERROR: not logged in. Run: bash scripts/02_setup_azure_connection.sh"; exit 1; }

# 3. Your public IP, so the storage firewall lets you in from your laptop
MY_IP="${MY_IP:-$(curl -s --max-time 5 https://api.ipify.org || true)}"
export MY_IP
echo "3. Allowing your IP through the storage firewall: ${MY_IP:-none}"

# 4. Resource group (tagged, so it passes the tag policy)
echo "4. Creating resource group..."
az group create -n "$RG" -l "$LOCATION" --tags env=dev project=clickstream -o none

# 5. Deploy
echo "5. Deploying Bicep (3-5 minutes)..."
az deployment group create \
  -g "$RG" \
  -n clickstream-foundation \
  -f main.bicep \
  -p params/dev.bicepparam \
  -o none

# 6. Outputs for Databricks Unity Catalog
echo "6. Outputs:"
az deployment group show -g "$RG" -n clickstream-foundation \
  --query "properties.outputs.{storage:storageAccountName.value, accessConnectorId:accessConnectorId.value, bronze:bronzeUrl.value, silver:silverUrl.value, gold:goldUrl.value}" \
  -o yaml

# 7. Start a policy scan so the Compliance page fills in sooner
echo "7. Starting policy compliance scan (results in ~10-15 min)..."
az policy state trigger-scan -g "$RG" --no-wait

echo
echo "Done. Next: bash scripts/05_check_deployment.sh"
