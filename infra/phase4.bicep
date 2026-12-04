targetScope = 'resourceGroup'

@allowed(['advmcp'])
param prefix string
param tenantId string
param owner string
param operatorObjectId string
param managedIdentityPrincipalId string
param databricksPrincipalId string
param databricksScopeId string
param vscodeClientId string = 'aebc6443-996d-45c2-90f0-388ff96faa56'

module apps './modules/entra-apps.bicep' = {
  name: '${prefix}-phase4-apps'
  params: {
    prefix: prefix
    tenantId: tenantId
    owner: owner
    operatorObjectId: operatorObjectId
    databricksScopeId: databricksScopeId
  }
}

module configuration './modules/entra-configuration.bicep' = {
  name: '${prefix}-phase4-configuration'
  params: {
    prefix: prefix
    tenantId: tenantId
    gatewayAppId: apps.outputs.gatewayAppId
    gatewayPrincipalId: apps.outputs.gatewayPrincipalId
    clientAppId: apps.outputs.clientAppId
    clientPrincipalId: apps.outputs.clientPrincipalId
    mcpScopeId: apps.outputs.mcpScopeId
    managedIdentityPrincipalId: managedIdentityPrincipalId
    databricksPrincipalId: databricksPrincipalId
    vscodeClientId: vscodeClientId
  }
}

output gatewayAppId string = apps.outputs.gatewayAppId
output gatewayObjectId string = apps.outputs.gatewayObjectId
output gatewayPrincipalId string = apps.outputs.gatewayPrincipalId
output clientAppId string = apps.outputs.clientAppId
output clientObjectId string = apps.outputs.clientObjectId
output clientPrincipalId string = apps.outputs.clientPrincipalId
output mcpScopeId string = apps.outputs.mcpScopeId
output vscodeAppId string = vscodeClientId
