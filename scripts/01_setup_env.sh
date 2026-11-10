#!/bin/bash
# 01_setup_env.sh: installs the tools for this project (Azure CLI, Bicep, shellcheck)
# Usage (from the repo root): bash scripts/01_setup_env.sh
# Safe to re-run. May ask for your sudo password (WSL Ubuntu).
set -e

echo "1. Checking Azure CLI..."
if ! command -v az > /dev/null; then
  echo "   Azure CLI not installed -> installing"
  curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
fi
az version --query '"azure-cli"' -o tsv

echo "2. Installing / upgrading Bicep..."
az bicep install 2>/dev/null || true
az bicep upgrade 2>/dev/null || true

echo "3. Checking shellcheck (same script check as GitHub Actions)..."
if ! command -v shellcheck > /dev/null; then
  echo "   shellcheck not installed -> installing"
  sudo apt-get install -y shellcheck
fi

echo "4. Verifying..."
az bicep version
shellcheck --version | head -2

echo "Done. Next: bash scripts/02_setup_azure_connection.sh"
