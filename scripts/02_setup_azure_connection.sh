#!/bin/bash
# 02_setup_azure_connection.sh: logs in to Azure and prepares the subscription (one-time)
# Usage (from the repo root): bash scripts/02_setup_azure_connection.sh
#
# - Reads AZURE_SUBSCRIPTION_ID from .env (git-ignored). Template: .env.example
# - Login runs in the browser (device code, works well in WSL); no password in files
# - Registers the resource providers this project needs
set -e

# 1. Load .env
if [ ! -f .env ]; then
  echo "ERROR: .env not found. Run: cp .env.example .env  and fill it in."
  exit 1
fi
set -a; source .env; set +a
echo "1. Loaded settings from .env"

# 2. Log in (skipped if already logged in)
if ! az account show > /dev/null 2>&1; then
  echo "2. Logging in (open the link and enter the code)..."
  az login --use-device-code -o none
else
  echo "2. Already logged in"
fi

# 3. Select the subscription
if [ -n "$AZURE_SUBSCRIPTION_ID" ] && [ "$AZURE_SUBSCRIPTION_ID" != "00000000-0000-0000-0000-000000000000" ]; then
  az account set --subscription "$AZURE_SUBSCRIPTION_ID"
fi
echo "3. Using subscription:"
az account show --query "{name:name, id:id, user:user.name}" -o table

# 4. Register resource providers (first time only, usually 1-5 min, PolicyInsights can take up to 10)
echo "4. Registering resource providers (skips the ones already registered)..."
echo "(first time usually takes up to 5 min, PolicyInsights can take up to 10)..."
for p in Microsoft.Databricks Microsoft.Storage Microsoft.Network \
         Microsoft.OperationalInsights Microsoft.Insights \
         Microsoft.Consumption Microsoft.PolicyInsights; do
  state=$(az provider show --namespace "$p" --query registrationState -o tsv)
  if [ "$state" == "Registered" ]; then
    echo "   $p: already registered"
    continue
  fi
  az provider register --namespace "$p" -o none
  start=$SECONDS
  while [ "$state" != "Registered" ]; do
    printf "\r   %s: %s (%ss)   " "$p" "$state" "$((SECONDS - start))"
    sleep 10
    state=$(az provider show --namespace "$p" --query registrationState -o tsv)
  done
  printf "\r   %s: Registered (%ss)          \n" "$p" "$((SECONDS - start))"
done

echo "Done. Next to validate: bash scripts/03_validate.sh"
echo "Or next to deploy: bash scripts/04_deploy.sh"
