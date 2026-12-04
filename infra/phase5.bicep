targetScope = 'resourceGroup'

@allowed(['advmcp'])
param prefix string
@allowed(['eastus'])
param location string
param owner string
@minLength(3)
param publisherEmail string
param gatewayAppId string
param demoClientAppId string
param vscodeClientAppId string
param managedIdentityClientId string

var apimName = 'apim-${prefix}-demo'
var backendUrl = 'https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp'
var tags = {
  demo: 'advantage-mcp'
  owner: owner
}

resource hub 'Microsoft.Network/virtualNetworks@2025-05-01' existing = {
  name: 'vnet-${prefix}-hub'
  resource subnet 'subnets' existing = {
    name: 'snet-apim'
  }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = {
  name: 'id-${prefix}-apim'
}
resource insights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: 'appi-${prefix}-demo'
}

resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: 'Developer'
    capacity: 1
  }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    publisherName: 'Advantage MCP Demo'
    publisherEmail: publisherEmail
    virtualNetworkType: 'External'
    virtualNetworkConfiguration: {
      subnetResourceId: hub::subnet.id
    }
    publicNetworkAccess: 'Enabled'
    customProperties: {
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls10': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls11': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls10': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls11': 'false'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Ssl30': 'false'
    }
  }
}

var namedValues = [
  { name: 'tenant-id', value: tenant().tenantId }
  { name: 'gateway-app-id', value: gatewayAppId }
  { name: 'demo-client-app-id', value: demoClientAppId }
  { name: 'vscode-client-app-id', value: vscodeClientAppId }
  { name: 'obo-mi-client-id', value: managedIdentityClientId }
  { name: 'dbx-resource-id', value: '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' }
]
resource values 'Microsoft.ApiManagement/service/namedValues@2024-05-01' = [for item in namedValues: {
  parent: apim
  name: item.name
  properties: {
    displayName: item.name
    value: item.value
    secret: false
  }
}]
resource backend 'Microsoft.ApiManagement/service/backends@2024-05-01' = {
  parent: apim
  name: 'dbx-mcp-private'
  properties: {
    protocol: 'http'
    url: backendUrl
    tls: {
      validateCertificateChain: true
      validateCertificateName: true
    }
  }
}
resource api 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'dbx-mcp'
  properties: {
    displayName: 'Private Databricks MCP'
    apiType: 'http'
    path: 'dbx-mcp'
    protocols: ['https']
    subscriptionRequired: false
    serviceUrl: backendUrl
  }
}
resource operations 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = [for method in ['GET', 'POST', 'DELETE']: {
  parent: api
  name: toLower(method)
  properties: {
    displayName: '${method} MCP wildcard'
    method: method
    urlTemplate: '/*'
    templateParameters: []
    responses: []
  }
}]
resource policy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: api
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: loadTextContent('../policies/dbx-mcp.xml')
  }
  dependsOn: [values, backend, operations]
}
resource logger 'Microsoft.ApiManagement/service/loggers@2024-05-01' = {
  parent: apim
  name: 'appinsights'
  properties: {
    loggerType: 'applicationInsights'
    resourceId: insights.id
    credentials: {
      instrumentationKey: insights.properties.InstrumentationKey
    }
    isBuffered: false
  }
}
var diagnosticProperties = {
  loggerId: logger.id
  alwaysLog: 'allErrors'
  sampling: {
    samplingType: 'fixed'
    percentage: 100
  }
  verbosity: 'information'
  logClientIp: false
  httpCorrelationProtocol: 'None'
  operationNameFormat: 'Name'
  frontend: {
    request: { body: { bytes: 0 }, headers: [] }
    response: { body: { bytes: 0 }, headers: [] }
  }
  backend: {
    request: { body: { bytes: 0 }, headers: [] }
    response: { body: { bytes: 0 }, headers: [] }
  }
}
resource serviceDiagnostic 'Microsoft.ApiManagement/service/diagnostics@2024-05-01' = {
  parent: apim
  name: 'applicationinsights'
  properties: diagnosticProperties
}
resource apiDiagnostic 'Microsoft.ApiManagement/service/apis/diagnostics@2024-05-01' = {
  parent: api
  name: 'applicationinsights'
  properties: diagnosticProperties
}
output apimResourceId string = apim.id
output gatewayUrl string = 'https://${apimName}.azure-api.net'
output apiUrl string = 'https://${apimName}.azure-api.net/dbx-mcp'
