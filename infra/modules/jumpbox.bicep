param name string
param location string
param tags object
param vmSize string
param subnetResourceId string

@secure()
param adminPassword string

var bootstrap = loadFileAsBase64('../../scripts/Install-JumpboxTools.ps1')
var command = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$p=Join-Path $env:ProgramData \'AdvantageMcp\'; New-Item -ItemType Directory -Force $p | Out-Null; $s=Join-Path $p \'Install-JumpboxTools.ps1\'; [IO.File]::WriteAllBytes($s,[Convert]::FromBase64String(\'${bootstrap}\')); & $s; if (-not $?) { exit 1 }"'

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
    extensionCustomScriptConfig: {
      name: 'install-jumpbox-tools'
      forceUpdateTag: uniqueString(bootstrap)
      settings: {
        commandToExecute: command
      }
    }
  }
}

output vmName string = vm.outputs.name
output vmResourceId string = vm.outputs.resourceId
