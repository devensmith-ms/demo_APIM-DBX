targetScope = 'resourceGroup'

param environmentName string
param location string
param prefix string
param owner string
param keyVaultName string
param operatorObjectId string
param expectedVaultIp string

@secure()
@minLength(24)
param bootstrapAdminPassword string

var tags = {
  demo: 'advantage-mcp'
  owner: owner
  'azd-env-name': environmentName
}

resource hub 'Microsoft.Network/virtualNetworks@2025-05-01' existing = {
  name: 'vnet-${prefix}-hub'
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2025-07-01' existing = {
  name: 'log-${prefix}-demo'
}

module jumpbox './modules/jumpbox.bicep' = {
  name: '${prefix}-phase1-access-jumpbox'
  params: {
    name: prefix
    location: location
    tags: tags
    vmSize: 'Standard_E2as_v4'
    subnetResourceId: '${hub.id}/subnets/snet-jumpbox'
    adminPassword: bootstrapAdminPassword
    enableEntraLogin: true
  }
}

resource existingVm 'Microsoft.Compute/virtualMachines@2025-04-01' existing = {
  name: 'vm-${prefix}-jump'
}

module access './modules/jumpbox-access.bicep' = {
  name: '${prefix}-phase1-access-configuration'
  params: {
    name: prefix
    location: location
    tags: tags
    keyVaultName: keyVaultName
    operatorObjectId: operatorObjectId
    expectedVaultIp: expectedVaultIp
    vmPrincipalId: jumpbox.outputs.principalId
  }
}

module bastion './modules/bastion.bicep' = {
  name: '${prefix}-phase1-access-bastion'
  params: {
    name: prefix
    location: location
    tags: tags
    hubVnetResourceId: hub.id
    workspaceResourceId: workspace.id
  }
}

output JUMPBOX_RESOURCE_ID string = existingVm.id
output JUMPBOX_NAME string = existingVm.name
output BASTION_NAME string = bastion.outputs.name
