targetScope = 'resourceGroup'

param environmentName string
param location string
param prefix string
param owner string
param keyVaultName string

var tags = {
  demo: 'advantage-mcp'
  owner: owner
  'azd-env-name': environmentName
}

resource vault 'Microsoft.KeyVault/vaults@2026-02-01' existing = {
  name: keyVaultName
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2025-07-01' existing = {
  name: 'log-${prefix}-demo'
}

module network './modules/network.bicep' = {
  name: '${prefix}-phase1-network'
  params: {
    name: prefix
    location: location
    tags: tags
    workspaceResourceId: workspace.id
    deployBastion: false
    reuseExistingSpokeAndEgress: true
  }
}

module vaultPrivateLink './modules/key-vault-private-link.bicep' = {
  name: '${prefix}-phase1-vault-private-link'
  params: {
    name: prefix
    location: location
    tags: tags
    vaultResourceId: vault.id
    hubVnetResourceId: network.outputs.hubVnetResourceId
    spokeVnetResourceId: network.outputs.spokeVnetResourceId
  }
}

output HUB_VNET_ID string = network.outputs.hubVnetResourceId
output SPOKE_VNET_ID string = network.outputs.spokeVnetResourceId
output DATABRICKS_PRIVATE_DNS_ZONE_ID string = network.outputs.privateDnsZoneResourceId
output KEY_VAULT_PRIVATE_ENDPOINT_ID string = vaultPrivateLink.outputs.endpointResourceId
output KEY_VAULT_PRIVATE_DNS_ZONE_ID string = vaultPrivateLink.outputs.dnsZoneResourceId
