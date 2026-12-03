targetScope = 'subscription'

@description('Azure Developer CLI environment name.')
param environmentName string

@description('Approved Azure region.')
param location string

@minLength(3)
@maxLength(10)
@description('Lowercase alphanumeric resource prefix.')
param prefix string = 'advmcp'

@minLength(1)
@description('Owner tag, supplied from ignored local configuration.')
param owner string

@description('Object ID of the operator in the deployment tenant.')
param operatorObjectId string

@secure()
@minLength(24)
@description('Generated in process memory; persisted only as a Key Vault secret.')
param jumpboxAdminPassword string

@description('Quota-checked jumpbox SKU.')
param jumpboxVmSize string = 'Standard_E2as_v4'

var tags = {
  demo: 'advantage-mcp'
  owner: owner
  'azd-env-name': environmentName
}

resource resourceGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-${prefix}-demo'
  location: location
  tags: tags
}

module monitoring './modules/monitoring.bicep' = {
  name: '${prefix}-phase1-monitoring'
  scope: resourceGroup
  params: {
    name: prefix
    location: location
    tags: tags
  }
}

module network './modules/network.bicep' = {
  name: '${prefix}-phase1-network'
  scope: resourceGroup
  params: {
    name: prefix
    location: location
    tags: tags
    workspaceResourceId: monitoring.outputs.workspaceResourceId
  }
}

module security './modules/security.bicep' = {
  name: '${prefix}-phase1-security'
  scope: resourceGroup
  params: {
    name: prefix
    location: location
    tags: tags
    operatorObjectId: operatorObjectId
    jumpboxAdminPassword: jumpboxAdminPassword
    workspaceResourceId: monitoring.outputs.workspaceResourceId
  }
}

module vaultPrivateLink './modules/key-vault-private-link.bicep' = {
  name: '${prefix}-phase1-vault-private-link'
  scope: resourceGroup
  params: {
    name: prefix
    location: location
    tags: tags
    vaultResourceId: security.outputs.vaultResourceId
    hubVnetResourceId: network.outputs.hubVnetResourceId
    spokeVnetResourceId: network.outputs.spokeVnetResourceId
  }
}

module jumpbox './modules/jumpbox.bicep' = {
  name: '${prefix}-phase1-jumpbox'
  scope: resourceGroup
  params: {
    name: prefix
    location: location
    tags: tags
    adminPassword: jumpboxAdminPassword
    vmSize: jumpboxVmSize
    subnetResourceId: network.outputs.jumpboxSubnetResourceId
  }
  dependsOn: [
    security
  ]
}

output AZURE_RESOURCE_GROUP string = resourceGroup.name
output AZURE_LOG_ANALYTICS_WORKSPACE_ID string = monitoring.outputs.workspaceResourceId
output APPLICATION_INSIGHTS_RESOURCE_ID string = monitoring.outputs.appInsightsResourceId
output AZURE_KEY_VAULT_NAME string = security.outputs.vaultName
output APIM_IDENTITY_RESOURCE_ID string = security.outputs.identityResourceId
output APIM_IDENTITY_CLIENT_ID string = security.outputs.identityClientId
output APIM_IDENTITY_PRINCIPAL_ID string = security.outputs.identityPrincipalId
output HUB_VNET_ID string = network.outputs.hubVnetResourceId
output SPOKE_VNET_ID string = network.outputs.spokeVnetResourceId
output DATABRICKS_PRIVATE_DNS_ZONE_ID string = network.outputs.privateDnsZoneResourceId
output KEY_VAULT_PRIVATE_ENDPOINT_ID string = vaultPrivateLink.outputs.endpointResourceId
output KEY_VAULT_PRIVATE_DNS_ZONE_ID string = vaultPrivateLink.outputs.dnsZoneResourceId
output BASTION_NAME string = network.outputs.bastionName
output JUMPBOX_NAME string = jumpbox.outputs.vmName
output JUMPBOX_RESOURCE_ID string = jumpbox.outputs.vmResourceId
output JUMPBOX_ADMIN_USERNAME string = 'advadmin'
output JUMPBOX_PRIVATE_IP string = '10.40.1.4'
