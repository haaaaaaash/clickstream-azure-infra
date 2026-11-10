// network.bicep - VNet with two subnets and an NSG.
// snet-data has a Storage service endpoint, so the storage firewall can allow it.
// snet-compute is reserved for future Databricks VNet injection (Terraform repo).

param location string
param tags object
param vnetName string

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-${vnetName}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        // Only HTTPS inside the VNet. Everything else from the internet is
        // blocked by the default DenyAllInBound rule.
        name: 'Allow-HTTPS-From-VNet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: 'VirtualNetwork'
          destinationPortRange: '443'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [ '10.20.0.0/16' ]
    }
    subnets: [
      {
        name: 'snet-data'
        properties: {
          addressPrefix: '10.20.1.0/24'
          networkSecurityGroup: { id: nsg.id }
          serviceEndpoints: [ { service: 'Microsoft.Storage' } ]
        }
      }
      {
        name: 'snet-compute'
        properties: {
          addressPrefix: '10.20.2.0/24'
          networkSecurityGroup: { id: nsg.id }
        }
      }
    ]
  }
}

output dataSubnetId string = vnet.properties.subnets[0].id
