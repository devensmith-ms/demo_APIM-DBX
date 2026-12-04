extension 'br:mcr.microsoft.com/bicep/extensions/microsoftgraph/v1.0:1.0.0'

param prefix string
param tenantId string
param owner string
param operatorObjectId string
param databricksScopeId string

var scopeId = guid(tenantId, prefix, 'mcp.access')
var tags = ['demo=advantage-mcp', 'owner=${owner}']

resource gateway 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: '${prefix}-dbx-mcp-gateway'
  displayName: '${prefix}-dbx-mcp-gateway'
  signInAudience: 'AzureADMyOrg'
  isFallbackPublicClient: false
  tags: tags
  owners: {
    relationships: [operatorObjectId]
  }
  api: {
    requestedAccessTokenVersion: 2
    oauth2PermissionScopes: [
      {
        id: scopeId
        value: 'mcp.access'
        type: 'Admin'
        isEnabled: true
        adminConsentDisplayName: 'Access the Advantage MCP gateway'
        adminConsentDescription: 'Call the demo MCP gateway on behalf of the signed-in user.'
      }
    ]
  }
  requiredResourceAccess: [
    {
      resourceAppId: '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d'
      resourceAccess: [
        {
          id: databricksScopeId
          type: 'Scope'
        }
      ]
    }
  ]
}

resource client 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: '${prefix}-dbx-mcp-client'
  displayName: '${prefix}-dbx-mcp-client'
  signInAudience: 'AzureADMyOrg'
  isFallbackPublicClient: true
  publicClient: {
    redirectUris: ['http://localhost']
  }
  tags: tags
  owners: {
    relationships: [operatorObjectId]
  }
  requiredResourceAccess: [
    {
      resourceAppId: gateway.appId
      resourceAccess: [
        {
          id: scopeId
          type: 'Scope'
        }
      ]
    }
  ]
}

resource gatewayPrincipal 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: gateway.appId
  accountEnabled: true
  appRoleAssignmentRequired: false
  tags: tags
}

resource clientPrincipal 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: client.appId
  accountEnabled: true
  appRoleAssignmentRequired: false
  tags: tags
}

output gatewayAppId string = gateway.appId
output gatewayObjectId string = gateway.id
output gatewayPrincipalId string = gatewayPrincipal.id
output clientAppId string = client.appId
output clientObjectId string = client.id
output clientPrincipalId string = clientPrincipal.id
output mcpScopeId string = scopeId
