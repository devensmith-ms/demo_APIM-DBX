targetScope = 'resourceGroup'

param workspaceTags object
param workspaceParameters object
param workspaceAuthorizations array

resource workspace 'Microsoft.Databricks/workspaces@2024-05-01' = {
  name: 'dbw-advmcp-demo'
  location: 'eastus'
  tags: workspaceTags
  sku: {
    name: 'premium'
  }
  properties: {
    managedResourceGroupId: subscriptionResourceId('Microsoft.Resources/resourceGroups', 'rg-advmcp-dbx-managed')
    parameters: workspaceParameters
    authorizations: workspaceAuthorizations
    publicNetworkAccess: 'Disabled'
    requiredNsgRules: 'NoAzureDatabricksRules'
  }
}

output workspaceResourceId string = workspace.id
