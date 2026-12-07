targetScope = 'resourceGroup'

@allowed(['advmcp'])
param prefix string

resource apim 'Microsoft.ApiManagement/service@2024-05-01' existing = {
  name: 'apim-${prefix}-demo'
}
resource mcp 'Microsoft.ApiManagement/service/apis@2024-05-01' existing = {
  parent: apim
  name: 'dbx-mcp'
}
resource logger 'Microsoft.ApiManagement/service/loggers@2024-05-01' existing = {
  parent: apim
  name: 'appinsights'
}
resource metadata 'Microsoft.ApiManagement/service/apis@2024-05-01' = {
  parent: apim
  name: 'dbx-mcp-oauth-metadata'
  properties: {
    displayName: 'Databricks MCP OAuth discovery only'
    description: 'Public RFC9728 metadata; no Databricks forwarding or per-MCP registration.'
    apiType: 'http'
    path: '.well-known'
    protocols: ['https']
    subscriptionRequired: false
  }
}
var metadataOperationDefinitions = [
  { name: 'root', path: '/oauth-protected-resource' }
  { name: 'resource', path: '/oauth-protected-resource/*' }
]
resource metadataOperations 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = [for operation in metadataOperationDefinitions: {
  parent: metadata
  name: operation.name
  properties: {
    displayName: 'GET OAuth metadata ${operation.name}'
    method: 'GET'
    urlTemplate: operation.path
    templateParameters: []
    responses: []
  }
}]
resource metadataPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: metadata
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: loadTextContent('../policies/oauth-metadata.xml')
  }
  dependsOn: [metadataOperations]
}
resource metadataDiagnostic 'Microsoft.ApiManagement/service/apis/diagnostics@2024-05-01' = {
  parent: metadata
  name: 'applicationinsights'
  properties: {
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
}
resource mcpPolicy 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = {
  parent: mcp
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: loadTextContent('../policies/dbx-mcp.xml')
  }
  dependsOn: [metadataPolicy, metadataDiagnostic]
}

output metadataUrl string = 'https://apim-${prefix}-demo.azure-api.net/.well-known/oauth-protected-resource'
output gatewayApiUrl string = 'https://apim-${prefix}-demo.azure-api.net/dbx-mcp'
