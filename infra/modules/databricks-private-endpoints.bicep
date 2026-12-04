param name string
param location string
param tags object
param workspaceResourceId string
param subnetResourceId string
param dnsZoneResourceId string
param browserAuthOnly bool = false

var endpointDefinitions = [
  { suffix: 'ui', group: 'databricks_ui_api' }
  { suffix: 'auth', group: 'browser_authentication' }
]
var endpoints = browserAuthOnly ? [endpointDefinitions[1]] : endpointDefinitions

// Each endpoint updates the workspace; Databricks rejects concurrent updates.
@batchSize(1)
module privateEndpoints 'br/public:avm/res/network/private-endpoint:0.12.2' = [for endpoint in endpoints: {
  name: '${name}-phase2-endpoint-${endpoint.suffix}'
  params: {
    name: 'pe-${name}-dbx-${endpoint.suffix}'
    location: location
    tags: tags
    enableTelemetry: false
    subnetResourceId: subnetResourceId
    customNetworkInterfaceName: 'nic-${name}-dbx-${endpoint.suffix}-pe'
    privateLinkServiceConnections: [
      {
        name: 'plsc-${name}-dbx-${endpoint.suffix}'
        properties: {
          privateLinkServiceId: workspaceResourceId
          groupIds: [endpoint.group]
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'databricks'
      privateDnsZoneGroupConfigs: [
        {
          name: 'databricks'
          privateDnsZoneResourceId: dnsZoneResourceId
        }
      ]
    }
  }
}]
