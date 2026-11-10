// identity.bicep - Databricks Access Connector with a system-assigned managed identity.
// Databricks (Unity Catalog) uses this identity to reach storage. No keys, no secrets.

param location string
param tags object
param connectorName string

resource connector 'Microsoft.Databricks/accessConnectors@2023-05-01' = {
  name: connectorName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {}
}

output connectorId string = connector.id
output principalId string = connector.identity.principalId
