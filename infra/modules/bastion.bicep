param name string
param location string
param tags object
param hubVnetResourceId string
param workspaceResourceId string

module bastion 'br/public:avm/res/network/bastion-host:0.8.2' = {
  name: '${name}-bastion-host'
  params: {
    name: 'bas-${name}-demo'
    location: location
    tags: tags
    enableTelemetry: false
    virtualNetworkResourceId: hubVnetResourceId
    skuName: 'Basic'
    scaleUnits: 2
    enableFileCopy: false
    publicIPAddressObject: {
      name: 'pip-${name}-bastion'
      tags: tags
    }
    diagnosticSettings: [
      {
        name: 'bastion-to-log-analytics'
        workspaceResourceId: workspaceResourceId
        logCategoriesAndGroups: [
          {
            category: 'BastionAuditLogs'
          }
        ]
      }
    ]
  }
}

output name string = bastion.outputs.name
