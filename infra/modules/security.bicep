param name string
param location string
param tags object
param operatorObjectId string
param workspaceResourceId string

@secure()
param jumpboxAdminPassword string

var vaultName = 'kv-${name}-${take(uniqueString(subscription().subscriptionId, resourceGroup().name), 8)}'

module identity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = {
  name: '${name}-apim-identity'
  params: {
    name: 'id-${name}-apim'
    location: location
    tags: tags
    enableTelemetry: false
  }
}

module vault 'br/public:avm/res/key-vault/vault:0.15.0' = {
  name: '${name}-vault'
  params: {
    name: vaultName
    location: location
    tags: tags
    enableTelemetry: false
    sku: 'standard'
    enableRbacAuthorization: true
    enableSoftDelete: true
    enablePurgeProtection: true
    softDeleteRetentionInDays: 7
    enableVaultForDeployment: false
    enableVaultForDiskEncryption: false
    enableVaultForTemplateDeployment: false
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
    }
    roleAssignments: [
      {
        principalId: operatorObjectId
        principalType: 'User'
        roleDefinitionIdOrName: 'Key Vault Secrets User'
      }
    ]
    diagnosticSettings: [
      {
        name: 'audit-to-log-analytics'
        workspaceResourceId: workspaceResourceId
        logCategoriesAndGroups: [
          {
            category: 'AuditEvent'
          }
        ]
        metricCategories: [
          {
            category: 'AllMetrics'
          }
        ]
      }
    ]
  }
}

resource existingVault 'Microsoft.KeyVault/vaults@2026-02-01' existing = {
  name: vaultName
}

// Keep the password in a secure parameter, not an ordinary AVM secrets array.
resource password 'Microsoft.KeyVault/vaults/secrets@2026-02-01' = {
  parent: existingVault
  name: 'jumpbox-admin-password'
  tags: tags
  properties: {
    value: jumpboxAdminPassword
    contentType: 'Windows local administrator password'
  }
  dependsOn: [
    vault
  ]
}

output vaultName string = vault.outputs.name
output vaultResourceId string = vault.outputs.resourceId
output identityResourceId string = identity.outputs.resourceId
output identityClientId string = identity.outputs.clientId
output identityPrincipalId string = identity.outputs.principalId
