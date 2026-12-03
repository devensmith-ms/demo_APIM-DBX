param name string
param location string
param tags object

var bootstrap = loadFileAsBase64('../../scripts/Install-JumpboxTools.ps1')
var command = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$p=Join-Path $env:ProgramData \'AdvantageMcp\'; New-Item -ItemType Directory -Force $p | Out-Null; $s=Join-Path $p \'Install-JumpboxTools.ps1\'; [IO.File]::WriteAllBytes($s,[Convert]::FromBase64String(\'${bootstrap}\')); & $s; if (-not $?) { exit 1 }"'

resource vm 'Microsoft.Compute/virtualMachines@2025-04-01' existing = {
  name: 'vm-${name}-jump'
}

resource tools 'Microsoft.Compute/virtualMachines/extensions@2024-11-01' = {
  parent: vm
  name: 'install-jumpbox-tools'
  location: location
  tags: tags
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    forceUpdateTag: uniqueString(bootstrap)
    settings: {
      commandToExecute: command
    }
  }
}
