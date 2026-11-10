// storage.bicep - ADLS Gen2 data lake with bronze/silver/gold containers.
// Locked down: HTTPS + TLS 1.2, no account keys, no public blobs,
// firewall denies by default and only lets in the Access Connector,
// trusted Azure services, the data subnet and (optionally) your IP.

param location string
param tags object
param storageAccountName string
param accessConnectorId string
param dataSubnetId string
param allowedIp string = ''

resource sa 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS' // cheapest; ZRS adds zone redundancy but costs more and has no Archive tier
  }
  properties: {
    isHnsEnabled: true               // hierarchical namespace = ADLS Gen2
    accessTier: 'Hot'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false      // Entra ID (RBAC) only, no account keys
    defaultToOAuthAuthentication: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices, Logging, Metrics'
      virtualNetworkRules: [
        { id: dataSubnetId, action: 'Allow' }
      ]
      ipRules: empty(allowedIp) ? [] : [
        { value: allowedIp, action: 'Allow' }
      ]
      resourceAccessRules: [
        { tenantId: tenant().tenantId, resourceId: accessConnectorId }
      ]
    }
  }
}

resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: sa
  name: 'default'
}

resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [for c in [ 'bronze', 'silver', 'gold' ]: {
  parent: blob
  name: c
  properties: {
    publicAccess: 'None'
  }
}]

// Raw data gets cheaper over time: Hot -> Cool (30d) -> Archive (90d)
resource lifecycle 'Microsoft.Storage/storageAccounts/managementPolicies@2023-05-01' = {
  parent: sa
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'bronze-tiering'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: [ 'blockBlob' ]
              prefixMatch: [ 'bronze/' ]
            }
            actions: {
              baseBlob: {
                tierToCool: { daysAfterModificationGreaterThan: 30 }
                tierToArchive: { daysAfterModificationGreaterThan: 90 }
              }
            }
          }
        }
      ]
    }
  }
  dependsOn: [ containers ]
}

output storageAccountName string = sa.name
