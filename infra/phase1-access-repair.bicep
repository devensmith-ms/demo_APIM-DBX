targetScope = 'resourceGroup'

param environmentName string
param location string
param prefix string
param owner string
param keyVaultName string
param operatorObjectId string
param expectedVaultIp string
param vmPrincipalId string

var tags = {
  demo: 'advantage-mcp'
  owner: owner
  'azd-env-name': environmentName
}

module tools './modules/jumpbox-tools.bicep' = {
  name: '${prefix}-repair-jumpbox-tools'
  params: {
    name: prefix
    location: location
    tags: tags
  }
}

module access './modules/jumpbox-access.bicep' = {
  name: '${prefix}-repair-access-configuration'
  params: {
    name: prefix
    location: location
    tags: tags
    keyVaultName: keyVaultName
    operatorObjectId: operatorObjectId
    expectedVaultIp: expectedVaultIp
    vmPrincipalId: vmPrincipalId
  }
  dependsOn: [tools]
}
