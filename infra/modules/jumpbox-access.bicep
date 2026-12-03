param name string
param location string
param tags object
param keyVaultName string
param operatorObjectId string
param expectedVaultIp string
param vmPrincipalId string

resource vm 'Microsoft.Compute/virtualMachines@2025-04-01' existing = {
  name: 'vm-${name}-jump'
}

resource vault 'Microsoft.KeyVault/vaults@2026-02-01' existing = {
  name: keyVaultName
}

resource savedPassword 'Microsoft.KeyVault/vaults/secrets@2026-02-01' existing = {
  parent: vault
  name: 'jumpbox-admin-password'
}

resource secretReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(savedPassword.id, vm.id, 'bootstrap-secrets-user')
  scope: savedPassword
  properties: {
    principalId: vmPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
  }
}

resource operatorLogin 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vm.id, operatorObjectId, 'administrator-login')
  scope: vm
  properties: {
    principalId: operatorObjectId
    principalType: 'User'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1c0163c0-47e6-4577-8991-ea5c82e286e4')
  }
}

resource initializeCredential 'Microsoft.Compute/virtualMachines/runCommands@2025-04-01' = {
  parent: vm
  name: 'initialize-saved-credential'
  location: location
  tags: tags
  properties: {
    asyncExecution: false
    treatFailureAsDeploymentFailure: true
    timeoutInSeconds: 900
    source: {
      scriptShell: 'Powershell7'
      script: loadTextContent('../../scripts/Initialize-JumpboxCredential.ps1')
    }
    parameters: [
      {
        name: 'VaultName'
        value: keyVaultName
      }
      {
        name: 'ExpectedAddress'
        value: expectedVaultIp
      }
    ]
  }
  dependsOn: [secretReader]
}
