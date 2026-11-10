// monitoring.bicep - Log Analytics workspace, blob access logs, and a budget alert.

param location string
param tags object
param workspaceName string
param storageAccountName string
param budgetEmail string
param budgetAmount int
param deployBudget bool = true

@description('Budget start = first day of the current month (computed at deploy time).')
param budgetStartDate string = utcNow('yyyy-MM-01')

resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

resource sa 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageAccountName
}

resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: sa
  name: 'default'
}

// Who read, wrote or deleted which blob -> Log Analytics (table: StorageBlobLogs)
resource blobDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'blob-to-law'
  scope: blob
  properties: {
    workspaceId: law.id
    logs: [
      { category: 'StorageRead', enabled: true }
      { category: 'StorageWrite', enabled: true }
      { category: 'StorageDelete', enabled: true }
    ]
    metrics: [
      { category: 'Transaction', enabled: true }
    ]
  }
}

// Budget on this resource group: email at 50% actual and 80% forecast
resource budget 'Microsoft.Consumption/budgets@2023-05-01' = if (deployBudget) {
  name: 'budget-clickstream'
  properties: {
    category: 'Cost'
    amount: budgetAmount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: budgetStartDate
    }
    notifications: {
      actual50: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 50
        thresholdType: 'Actual'
        contactEmails: [ budgetEmail ]
      }
      forecast80: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 80
        thresholdType: 'Forecasted'
        contactEmails: [ budgetEmail ]
      }
    }
  }
}
