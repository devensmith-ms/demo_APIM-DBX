targetScope = 'resourceGroup'

param environmentName string
param location string
param prefix string
param owner string

resource workspace 'Microsoft.Databricks/workspaces@2024-05-01' existing = {
  name: 'dbw-${prefix}-demo'
}

resource spoke 'Microsoft.Network/virtualNetworks@2025-05-01' existing = {
  name: 'vnet-${prefix}-dbx'
}

resource dns 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  name: 'privatelink.azuredatabricks.net'
}

module endpoint './modules/databricks-private-endpoints.bicep' = {
  name: '${prefix}-phase2-repair-browser-auth'
  params: {
    name: prefix
    location: location
    tags: {
      demo: 'advantage-mcp'
      owner: owner
      'azd-env-name': environmentName
    }
    workspaceResourceId: workspace.id
    subnetResourceId: '${spoke.id}/subnets/snet-dbx-pe'
    dnsZoneResourceId: dns.id
    browserAuthOnly: true
  }
}
