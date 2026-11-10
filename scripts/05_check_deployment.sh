#!/bin/bash
# 05_check_deployment.sh: verifies every part of the deployment from the terminal
# Usage (from the repo root): bash scripts/05_check_deployment.sh
# Run after 04_deploy.sh. Read-only: changes nothing.
set -e

[ -f .env ] && { set -a; source .env; set +a; }
RG="${RG:-rg-clickstream-dev}"
SA=$(az storage account list -g "$RG" --query "[0].name" -o tsv)

echo "1. Resources and tags:"
az resource list -g "$RG" --query "[].{name:name, type:type, env:tags.env, project:tags.project}" -o table

echo; echo "2. Delete lock:"
az lock list -g "$RG" --query "[].{name:name, level:level}" -o table

echo; echo "3. Policy assignments:"
az policy assignment list -g "$RG" --query "[].displayName" -o tsv

echo; echo "4. Storage security ($SA):"
az storage account show -n "$SA" -g "$RG" --query "{hns:isHnsEnabled, httpsOnly:enableHttpsTrafficOnly, tls:minimumTlsVersion, sharedKey:allowSharedKeyAccess, publicBlob:allowBlobPublicAccess, firewall:networkRuleSet.defaultAction}" -o table

echo; echo "5. Containers:"
az storage container list --account-name "$SA" --auth-mode login --query "[].name" -o tsv \
  || echo "   (needs a data role for your user; containers are visible in the portal)"

echo; echo "6. Role assignment for the Access Connector:"
az role assignment list --scope "$(az storage account show -n "$SA" -g "$RG" --query id -o tsv)" \
  --query "[].{role:roleDefinitionName, principal:principalName, type:principalType}" -o table

echo; echo "7. Budget:"
az consumption budget list --resource-group "$RG" --query "[].{name:name, amount:amount, timeGrain:timeGrain}" -o table 2>/dev/null \
  || echo "   (not available for this subscription type)"

echo; echo "8. Policy compliance (may be empty for the first 10-15 min):"
az policy state summarize -g "$RG" --query "results.{nonCompliantResources:nonCompliantResources}" -o table

echo; echo "Done."
