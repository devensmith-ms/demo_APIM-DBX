param name string
param location string
param tags object
param vaultResourceId string
param hubVnetResourceId string
param spokeVnetResourceId string

module dns 'br/public:avm/res/network/private-dns-zone:0.8.1' = {
  name: '${name}-kv-private-dns'
  params: {
    name: 'privatelink.vaultcore.azure.net'
    tags: tags
    enableTelemetry: false
    virtualNetworkLinks: [
      {
        name: 'link-${name}-kv-hub'
        virtualNetworkResourceId: hubVnetResourceId
        registrationEnabled: false
      }
      {
        name: 'link-${name}-kv-dbx'
        virtualNetworkResourceId: spokeVnetResourceId
        registrationEnabled: false
      }
    ]
  }
}

module endpoint 'br/public:avm/res/network/private-endpoint:0.12.2' = {
  name: '${name}-kv-private-endpoint'
  params: {
    name: 'pe-${name}-kv'
    location: location
    tags: tags
    enableTelemetry: false
    subnetResourceId: '${spokeVnetResourceId}/subnets/snet-dbx-pe'
    customNetworkInterfaceName: 'nic-${name}-kv-pe'
    privateLinkServiceConnections: [
      {
        name: 'plsc-${name}-kv'
        properties: {
          privateLinkServiceId: vaultResourceId
          groupIds: ['vault']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'vault'
      privateDnsZoneGroupConfigs: [
        {
          name: 'vault'
          privateDnsZoneResourceId: dns.outputs.resourceId
        }
      ]
    }
  }
}

output endpointResourceId string = endpoint.outputs.resourceId
output dnsZoneResourceId string = dns.outputs.resourceId
