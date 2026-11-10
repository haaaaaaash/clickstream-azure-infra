using '../main.bicep'

// No secrets or personal data in Git: values come from environment variables.
param env = 'dev'
param project = 'clickstream'
param budgetEmail = readEnvironmentVariable('BUDGET_EMAIL')
param budgetAmount = 5
param deployBudget = bool(readEnvironmentVariable('DEPLOY_BUDGET', 'true'))
param allowedIp = readEnvironmentVariable('MY_IP', '')
