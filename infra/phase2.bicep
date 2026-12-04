targetScope = 'resourceGroup'

param environmentName string
param location string
param prefix string
param owner string

var tags = {
  demo: 'advantage-mcp'
  owner: owner
  'azd-env-name': environmentName
}

resource spoke 'Microsoft.Network/virtualNetworks@2025-05-01' existing = {
  name: 'vnet-${prefix}-dbx'
}

resource dns 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.azuredatabricks.net'
}

resource endpointNsg 'Microsoft.Network/networkSecurityGroups@2025-05-01' existing = {
  name: 'nsg-${prefix}-dbx-pe'
}

// Update only this customer rule; never redeploy the service-managed compute NSG.
resource computePrivateLink 'Microsoft.Network/networkSecurityGroups/securityRules@2025-05-01' = {
  parent: endpointNsg
  name: 'AllowComputePrivateLink'
  properties: {
    priority: 120
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourceAddressPrefix: '10.41.0.0/23'
    destinationAddressPrefix: '10.41.2.0/24'
    sourcePortRange: '*'
    destinationPortRanges: ['443', '3306', '6666', '8443-8451']
  }
}

module workspace 'br/public:avm/res/databricks/workspace:0.12.1' = {
  name: '${prefix}-phase2-workspace'
  params: {
    name: 'dbw-${prefix}-demo'
    location: location
    tags: tags
    enableTelemetry: false
    skuName: 'premium'
    managedResourceGroupResourceId: subscriptionResourceId('Microsoft.Resources/resourceGroups', 'rg-${prefix}-dbx-managed')
    customVirtualNetworkResourceId: spoke.id
    customPublicSubnetName: 'snet-dbx-host'
    customPrivateSubnetName: 'snet-dbx-container'
    disablePublicIp: true
    publicNetworkAccess: 'Enabled'
    requiredNsgRules: 'NoAzureDatabricksRules'
    storageAccountSkuName: 'Standard_LRS'
  }
  dependsOn: [computePrivateLink]
}

module privateEndpoints './modules/databricks-private-endpoints.bicep' = {
  name: '${prefix}-phase2-endpoints'
  params: {
    name: prefix
    location: location
    tags: tags
    workspaceResourceId: workspace.outputs.resourceId
    subnetResourceId: '${spoke.id}/subnets/snet-dbx-pe'
    dnsZoneResourceId: dns.id
  }
}

output DATABRICKS_RESOURCE_ID string = workspace.outputs.resourceId
output DATABRICKS_WORKSPACE_ID string = workspace.outputs.workspaceResourceId
output DATABRICKS_URL string = 'https://${workspace.outputs.workspaceUrl}'
output DATABRICKS_MANAGED_RESOURCE_GROUP_ID string = workspace.outputs.managedResourceGroupResourceId
