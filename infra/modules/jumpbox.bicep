param name string
param location string
param tags object
param vmSize string
param subnetResourceId string

@description('Enable the VM system identity and Entra login extension for browser-only access.')
param enableEntraLogin bool = false

@secure()
param adminPassword string

module vm 'br/public:avm/res/compute/virtual-machine:0.23.0' = {
  name: '${name}-jumpbox-vm'
  params: {
    name: 'vm-${name}-jump'
    computerName: '${name}-jump'
    location: location
    tags: tags
    enableTelemetry: false
    adminUsername: 'advadmin'
    adminPassword: adminPassword
    vmSize: vmSize
    availabilityZone: -1
    osType: 'Windows'
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-g2'
      version: '20348.5773.261025'
    }
    osDisk: {
      name: 'osdisk-${name}-jump'
      diskSizeGB: 128
      caching: 'ReadWrite'
      managedDisk: {
        storageAccountType: 'StandardSSD_LRS'
      }
    }
    bootDiagnostics: true
    extensionAntiMalwareConfig: {
      enabled: false
    }
    extensionAadJoinConfig: {
      enabled: enableEntraLogin
    }
    managedIdentities: enableEntraLogin ? { systemAssigned: true } : null
    nicConfigurations: [
      {
        name: 'nic-${name}-jump'
        ipConfigurations: [
          {
            name: 'primary'
            subnetResourceId: subnetResourceId
            privateIPAllocationMethod: 'Static'
            privateIPAddress: '10.40.1.4'
          }
        ]
      }
    ]
  }
}

module tools './jumpbox-tools.bicep' = {
  name: '${name}-jumpbox-tools'
  params: {
    name: name
    location: location
    tags: tags
  }
  dependsOn: [vm]
}

output vmName string = vm.outputs.name
output vmResourceId string = vm.outputs.resourceId
output principalId string = vm.outputs.?systemAssignedMIPrincipalId ?? ''
