param name string
param location string
param tags object
param workspaceResourceId string

@description('Deploy Bastion in full Phase 1; defer it during networking-only continuation.')
param deployBastion bool = true

@description('Reference the already-deployed spoke and NAT Gateways without reapplying their provider-managed settings.')
param reuseExistingSpokeAndEgress bool = false

resource existingSpoke 'Microsoft.Network/virtualNetworks@2025-05-01' existing = {
  name: 'vnet-${name}-dbx'
}

resource existingNatGateways 'Microsoft.Network/natGateways@2025-05-01' existing = [for suffix in ['hub', 'dbx']: {
  name: 'nat-${name}-${suffix}'
}]

var spokeResourceId = reuseExistingSpokeAndEgress ? existingSpoke.id : spoke!.outputs.resourceId
var natResourceIds = [
  reuseExistingSpokeAndEgress ? existingNatGateways[0].id : natGateways[0]!.outputs.resourceId
  reuseExistingSpokeAndEgress ? existingNatGateways[1].id : natGateways[1]!.outputs.resourceId
]

var hubPrefix = '10.40.0.0/16'
var spokePrefix = '10.41.0.0/16'
var apimPrefix = '10.40.0.0/24'
var jumpboxPrefix = '10.40.1.0/24'
var bastionPrefix = '10.40.2.0/26'
var computePrefix = '10.41.0.0/23'
var privateEndpointPrefix = '10.41.2.0/24'

var nsgDefinitions = [
  {
    suffix: 'apim'
    rules: [
      { name: 'AllowClientHttps', priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'Internet', destination: apimPrefix, ports: ['80', '443'] }
      { name: 'AllowApimManagement', priority: 110, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'ApiManagement', destination: apimPrefix, ports: ['3443'] }
      { name: 'AllowLoadBalancer', priority: 120, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'AzureLoadBalancer', destination: apimPrefix, ports: ['6390', '6391'] }
      { name: 'AllowInternalCacheIn', priority: 130, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: apimPrefix, ports: ['6381-6383'] }
      { name: 'DenyOtherInbound', priority: 4096, direction: 'Inbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
      { name: 'AllowStorage', priority: 100, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'Storage', ports: ['443'] }
      { name: 'AllowSql', priority: 110, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'Sql', ports: ['1433'] }
      { name: 'AllowEntra', priority: 120, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'AzureActiveDirectory', ports: ['443'] }
      { name: 'AllowKeyVault', priority: 130, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'AzureKeyVault', ports: ['443'] }
      { name: 'AllowMonitor', priority: 140, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'AzureMonitor', ports: ['1886', '443'] }
      { name: 'AllowPrivateBackendHttps', priority: 150, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: privateEndpointPrefix, ports: ['443'] }
      { name: 'AllowInternalCacheOut', priority: 160, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: apimPrefix, ports: ['6381-6383'] }
      { name: 'AllowDns', priority: 170, direction: 'Outbound', access: 'Allow', protocol: '*', source: apimPrefix, destination: '168.63.129.16', ports: ['53'] }
      { name: 'AllowCertificatesAndUpdates', priority: 180, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: 'Internet', ports: ['80', '443'] }
      { name: 'AllowNtp', priority: 190, direction: 'Outbound', access: 'Allow', protocol: 'Udp', source: apimPrefix, destination: 'Internet', ports: ['123'] }
      { name: 'DenyOtherOutbound', priority: 4096, direction: 'Outbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
    ]
  }
  {
    suffix: 'jumpbox'
    rules: [
      { name: 'AllowRdpFromBastionOnly', priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: bastionPrefix, destination: jumpboxPrefix, ports: ['3389'] }
      { name: 'DenyOtherInbound', priority: 4096, direction: 'Inbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
      { name: 'DenyDatabricksCompute', priority: 100, direction: 'Outbound', access: 'Deny', protocol: '*', source: jumpboxPrefix, destination: computePrefix, ports: ['*'] }
    ]
  }
  {
    suffix: 'bastion'
    rules: [
      { name: 'AllowHttpsInbound', priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'Internet', destination: '*', ports: ['443'] }
      { name: 'AllowGatewayManagerInbound', priority: 110, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'GatewayManager', destination: '*', ports: ['443'] }
      { name: 'AllowAzureLoadBalancerInbound', priority: 120, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: 'AzureLoadBalancer', destination: '*', ports: ['443'] }
      { name: 'AllowBastionCommunicationIn', priority: 130, direction: 'Inbound', access: 'Allow', protocol: '*', source: 'VirtualNetwork', destination: 'VirtualNetwork', ports: ['8080', '5701'] }
      { name: 'DenyOtherInbound', priority: 4096, direction: 'Inbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
      { name: 'AllowRdpSshOutbound', priority: 100, direction: 'Outbound', access: 'Allow', protocol: '*', source: '*', destination: 'VirtualNetwork', ports: ['22', '3389'] }
      { name: 'AllowAzureCloudOutbound', priority: 110, direction: 'Outbound', access: 'Allow', protocol: 'Tcp', source: '*', destination: 'AzureCloud', ports: ['443'] }
      { name: 'AllowBastionCommunicationOut', priority: 120, direction: 'Outbound', access: 'Allow', protocol: '*', source: 'VirtualNetwork', destination: 'VirtualNetwork', ports: ['8080', '5701'] }
      { name: 'AllowHttpOutbound', priority: 130, direction: 'Outbound', access: 'Allow', protocol: '*', source: '*', destination: 'Internet', ports: ['80'] }
      { name: 'DenyOtherOutbound', priority: 4096, direction: 'Outbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
    ]
  }
  {
    suffix: 'dbx'
    // Databricks installs and owns its required rules through delegation in Phase 2.
    rules: []
  }
  {
    suffix: 'dbx-pe'
    rules: [
      { name: 'AllowApimHttps', priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: apimPrefix, destination: privateEndpointPrefix, ports: ['443'] }
      { name: 'AllowJumpboxHttps', priority: 110, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: jumpboxPrefix, destination: privateEndpointPrefix, ports: ['443'] }
      { name: 'AllowComputePrivateLink', priority: 120, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', source: computePrefix, destination: privateEndpointPrefix, ports: ['443', '3306', '6666', '8443-8451'] }
      { name: 'DenyOtherInbound', priority: 4096, direction: 'Inbound', access: 'Deny', protocol: '*', source: '*', destination: '*', ports: ['*'] }
      { name: 'DenyComputeOutbound', priority: 100, direction: 'Outbound', access: 'Deny', protocol: '*', source: privateEndpointPrefix, destination: computePrefix, ports: ['*'] }
    ]
  }
]

module nsgs 'br/public:avm/res/network/network-security-group:0.5.3' = [for definition in nsgDefinitions: {
  name: '${name}-nsg-${definition.suffix}'
  params: {
    name: 'nsg-${name}-${definition.suffix}'
    location: location
    tags: tags
    enableTelemetry: false
    securityRules: [for rule in definition.rules: {
      name: rule.name
      properties: {
        priority: rule.priority
        direction: rule.direction
        access: rule.access
        protocol: rule.protocol
        sourceAddressPrefix: rule.source
        destinationAddressPrefix: rule.destination
        sourcePortRange: '*'
        destinationPortRange: length(rule.ports) == 1 ? rule.ports[0] : null
        destinationPortRanges: length(rule.ports) > 1 ? rule.ports : null
      }
    }]
  }
}]

module natGateways 'br/public:avm/res/network/nat-gateway:2.1.1' = [for suffix in ['hub', 'dbx']: if (!reuseExistingSpokeAndEgress) {
  name: '${name}-nat-${suffix}'
  params: {
    name: 'nat-${name}-${suffix}'
    location: location
    tags: tags
    enableTelemetry: false
    availabilityZone: -1
    natGatewaySku: 'Standard'
    publicIPAddresses: [
      {
        name: 'pip-${name}-nat-${suffix}'
      }
    ]
  }
}]

module spoke 'br/public:avm/res/network/virtual-network:0.10.2' = if (!reuseExistingSpokeAndEgress) {
  name: '${name}-spoke'
  params: {
    name: 'vnet-${name}-dbx'
    location: location
    tags: tags
    enableTelemetry: false
    addressPrefixes: [spokePrefix]
    subnets: [
      {
        name: 'snet-dbx-host'
        addressPrefix: '10.41.0.0/24'
        defaultOutboundAccess: false
        delegation: 'Microsoft.Databricks/workspaces'
        networkSecurityGroupResourceId: nsgs[3].outputs.resourceId
        natGatewayResourceId: natResourceIds[1]
      }
      {
        name: 'snet-dbx-container'
        addressPrefix: '10.41.1.0/24'
        defaultOutboundAccess: false
        delegation: 'Microsoft.Databricks/workspaces'
        networkSecurityGroupResourceId: nsgs[3].outputs.resourceId
        natGatewayResourceId: natResourceIds[1]
      }
      {
        name: 'snet-dbx-pe'
        addressPrefix: privateEndpointPrefix
        defaultOutboundAccess: false
        networkSecurityGroupResourceId: nsgs[4].outputs.resourceId
        privateEndpointNetworkPolicies: 'Enabled'
      }
    ]
  }
}

module hub 'br/public:avm/res/network/virtual-network:0.10.2' = {
  name: '${name}-hub'
  params: {
    name: 'vnet-${name}-hub'
    location: location
    tags: tags
    enableTelemetry: false
    addressPrefixes: [hubPrefix]
    subnets: [
      {
        name: 'snet-apim'
        addressPrefix: apimPrefix
        defaultOutboundAccess: false
        networkSecurityGroupResourceId: nsgs[0].outputs.resourceId
        serviceEndpoints: ['Microsoft.Storage']
      }
      {
        name: 'snet-jumpbox'
        addressPrefix: jumpboxPrefix
        defaultOutboundAccess: false
        networkSecurityGroupResourceId: nsgs[1].outputs.resourceId
        natGatewayResourceId: natResourceIds[0]
      }
      {
        name: 'AzureBastionSubnet'
        addressPrefix: bastionPrefix
        defaultOutboundAccess: false
        networkSecurityGroupResourceId: nsgs[2].outputs.resourceId
      }
    ]
    peerings: [
      {
        name: 'hub-to-dbx'
        remoteVirtualNetworkResourceId: spokeResourceId
        remotePeeringEnabled: true
        remotePeeringName: 'dbx-to-hub'
        allowForwardedTraffic: false
        remotePeeringAllowForwardedTraffic: false
        allowGatewayTransit: false
        useRemoteGateways: false
      }
    ]
  }
}

module privateDns 'br/public:avm/res/network/private-dns-zone:0.8.1' = {
  name: '${name}-private-dns'
  params: {
    name: 'privatelink.azuredatabricks.net'
    tags: tags
    enableTelemetry: false
    virtualNetworkLinks: [
      {
        name: 'link-${name}-hub'
        virtualNetworkResourceId: hub.outputs.resourceId
        registrationEnabled: false
      }
      {
        name: 'link-${name}-dbx'
        virtualNetworkResourceId: spokeResourceId
        registrationEnabled: false
      }
    ]
  }
}

module bastion './bastion.bicep' = if (deployBastion) {
  name: '${name}-bastion'
  params: {
    name: name
    location: location
    tags: tags
    hubVnetResourceId: hub.outputs.resourceId
    workspaceResourceId: workspaceResourceId
  }
}

output hubVnetResourceId string = hub.outputs.resourceId
output spokeVnetResourceId string = spokeResourceId
output jumpboxSubnetResourceId string = '${hub.outputs.resourceId}/subnets/snet-jumpbox'
output privateDnsZoneResourceId string = privateDns.outputs.resourceId
output bastionName string = bastion.?outputs.name ?? ''
