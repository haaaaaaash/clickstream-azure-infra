// main.bicep - orchestrates all modules at resource-group scope.
// Order: identity -> network -> storage -> rbac -> monitoring -> governance (lock last).

targetScope = 'resourceGroup'

@description('Azure region. Defaults to the resource group region.')
param location string = resourceGroup().location

@description('Environment tag value.')
param env string = 'dev'

@description('Project tag value (required by policy).')
param project string = 'clickstream'

@description('Email for the budget alert. Comes from an env variable, never from Git.')
param budgetEmail string

@description('Monthly budget in your billing currency (EUR).')
param budgetAmount int = 5

@description('Create the budget (set false if your subscription type does not support budgets).')
param deployBudget bool = true

@description('Optional: your public IP, so you can reach the storage data plane from your laptop.')
param allowedIp string = ''

var tags = {
  env: env
  project: project
}

var suffix = uniqueString(resourceGroup().id)

module identity 'modules/identity.bicep' = {
  name: 'identity'
  params: {
    location: location
    tags: tags
    connectorName: 'dbac-${project}-${env}'
  }
}

module network 'modules/network.bicep' = {
  name: 'network'
  params: {
    location: location
    tags: tags
    vnetName: 'vnet-${project}-${env}'
  }
}

module storage 'modules/storage.bicep' = {
  name: 'storage'
  params: {
    location: location
    tags: tags
    storageAccountName: take('st${project}${suffix}', 24)
    accessConnectorId: identity.outputs.connectorId
    dataSubnetId: network.outputs.dataSubnetId
    allowedIp: allowedIp
  }
}

module rbac 'modules/rbac.bicep' = {
  name: 'rbac'
  params: {
    storageAccountName: storage.outputs.storageAccountName
    principalId: identity.outputs.principalId
  }
}

module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring'
  params: {
    location: location
    tags: tags
    workspaceName: 'log-${project}-${env}'
    storageAccountName: storage.outputs.storageAccountName
    budgetEmail: budgetEmail
    budgetAmount: budgetAmount
    deployBudget: deployBudget
  }
}

module governance 'modules/governance.bicep' = {
  name: 'governance'
  params: {
    project: project
  }
  // Lock goes on last, after everything else exists.
  dependsOn: [
    rbac
    monitoring
  ]
}

// Values you need for the Unity Catalog storage credential + external locations
output storageAccountName string = storage.outputs.storageAccountName
output accessConnectorId string = identity.outputs.connectorId
output bronzeUrl string = 'abfss://bronze@${storage.outputs.storageAccountName}.dfs.${environment().suffixes.storage}/'
output silverUrl string = 'abfss://silver@${storage.outputs.storageAccountName}.dfs.${environment().suffixes.storage}/'
output goldUrl string = 'abfss://gold@${storage.outputs.storageAccountName}.dfs.${environment().suffixes.storage}/'
