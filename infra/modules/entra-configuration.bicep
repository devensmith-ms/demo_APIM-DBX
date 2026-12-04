extension 'br:mcr.microsoft.com/bicep/extensions/microsoftgraph/v1.0:1.0.0'

param prefix string
param tenantId string
param gatewayAppId string
param gatewayPrincipalId string
param clientAppId string
param clientPrincipalId string
param mcpScopeId string
param managedIdentityPrincipalId string
param databricksPrincipalId string
param vscodeClientId string

// Configure after app IDs exist to avoid circular gateway/client references.
resource gateway 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: '${prefix}-dbx-mcp-gateway'
  displayName: '${prefix}-dbx-mcp-gateway'
  identifierUris: ['api://${gatewayAppId}']
  api: {
    requestedAccessTokenVersion: 2
    oauth2PermissionScopes: [
      {
        id: mcpScopeId
        value: 'mcp.access'
        type: 'Admin'
        isEnabled: true
        adminConsentDisplayName: 'Access the Advantage MCP gateway'
        adminConsentDescription: 'Call the demo MCP gateway on behalf of the signed-in user.'
      }
    ]
    preAuthorizedApplications: [
      for appId in ['04b07795-8ddb-461a-bbee-02f9e1bf7b46', clientAppId, vscodeClientId]: {
        appId: appId
        delegatedPermissionIds: [mcpScopeId]
      }
    ]
  }

  resource federation 'federatedIdentityCredentials@v1.0' = {
    name: '${gateway.uniqueName}/${prefix}-apim-managed-identity'
    issuer: '${environment().authentication.loginEndpoint}${tenantId}/v2.0'
    subject: managedIdentityPrincipalId
    audiences: ['api://AzureADTokenExchange']
    description: 'Trust only the existing demo APIM user-assigned managed identity.'
  }
}

resource databricksConsent 'Microsoft.Graph/oauth2PermissionGrants@v1.0' = {
  clientId: gatewayPrincipalId
  consentType: 'AllPrincipals'
  resourceId: databricksPrincipalId
  scope: 'user_impersonation'
  dependsOn: [gateway]
}

resource gatewayConsent 'Microsoft.Graph/oauth2PermissionGrants@v1.0' = {
  clientId: clientPrincipalId
  consentType: 'AllPrincipals'
  resourceId: gatewayPrincipalId
  scope: 'mcp.access'
  dependsOn: [gateway]
}
