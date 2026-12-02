#requires -Version 7.0
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
Assert-Phase1Context
$group = "rg-$($env:PREFIX)-demo"
$scope = @('--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
$resources = @(Invoke-AzJson (@('resource', 'list') + $scope))
foreach ($resource in $resources) {
    if ($resource.type -eq 'Microsoft.Resources/deployments') { continue }
    if ($resource.tags.demo -ne 'advantage-mcp' -or $resource.tags.owner -ne $env:OWNER_TAG) {
        throw "Required tags missing: $($resource.id)"
    }
    if ($resource.type -in @('Microsoft.ApiManagement/service', 'Microsoft.Databricks/workspaces')) {
        throw "Unexpected later-phase resource: $($resource.id)"
    }
}
$vaults = @(Invoke-AzJson (@('keyvault', 'list') + $scope))
if ($vaults.Count -ne 1) { throw 'Expected exactly one demo Key Vault.' }
$vault = Invoke-AzJson (@('keyvault', 'show', '--name', $vaults[0].name) + $scope)
if ($vault.properties.publicNetworkAccess -ne 'Enabled' -or !$vault.properties.enableRbacAuthorization -or
    !$vault.properties.enablePurgeProtection -or $vault.properties.softDeleteRetentionInDays -ne 7) {
    throw 'Key Vault live networking, RBAC or retention does not match the approved foundation.'
}
$vmName = "vm-$($env:PREFIX)-jump"
$vm = Invoke-AzJson (@('vm', 'show', '--name', $vmName) + $scope)
foreach ($nic in $vm.networkProfile.networkInterfaces) {
    $network = Invoke-AzJson -Arguments @('network', 'nic', 'show', '--ids', $nic.id, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    foreach ($ip in $network.ipConfigurations) {
        if ($ip.PSObject.Properties.Name -contains 'publicIPAddress' -and $ip.publicIPAddress) { throw 'The jumpbox has a public IP.' }
        if ($ip.privateIPAddress -ne '10.40.1.4') { throw 'Unexpected jumpbox private IP.' }
    }
}
foreach ($suffix in @('hub', 'dbx')) {
    $peers = @(Invoke-AzJson (@('network', 'vnet', 'peering', 'list', '--vnet-name', "vnet-$($env:PREFIX)-$suffix") + $scope))
    $remoteSuffix = if ($suffix -eq 'hub') { 'dbx' } else { 'hub' }
    $remoteId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-$remoteSuffix"
    if ($peers.Count -ne 1 -or $peers[0].peeringState -ne 'Connected' -or
        $peers[0].remoteVirtualNetwork.id -ne $remoteId -or !$peers[0].allowVirtualNetworkAccess -or
        $peers[0].allowForwardedTraffic -or $peers[0].allowGatewayTransit -or $peers[0].useRemoteGateways) {
        throw "Unexpected or disconnected peering: $suffix"
    }
    $vnet = Invoke-AzJson (@('network', 'vnet', 'show', '--name', "vnet-$($env:PREFIX)-$suffix") + $scope)
    foreach ($subnet in $vnet.subnets) {
        if ($subnet.defaultOutboundAccess -ne $false -or !$subnet.networkSecurityGroup.id) {
            throw "Subnet is not private or has no NSG: $($subnet.name)"
        }
        if ($subnet.name -in @('snet-dbx-host', 'snet-dbx-container', 'snet-jumpbox')) {
            $natSuffix = if ($subnet.name -eq 'snet-jumpbox') { 'hub' } else { 'dbx' }
            if ($subnet.natGateway.id -notlike "*/natGateways/nat-$($env:PREFIX)-$natSuffix") {
                throw "Incorrect explicit egress: $($subnet.name)"
            }
        }
        if ($subnet.name -in @('snet-dbx-host', 'snet-dbx-container') -and
            @($subnet.delegations | Where-Object serviceName -eq 'Microsoft.Databricks/workspaces').Count -ne 1) {
            throw "Databricks delegation is missing: $($subnet.name)"
        }
    }
}
$links = @(Invoke-AzJson (@('network', 'private-dns', 'link', 'vnet', 'list', '--zone-name', 'privatelink.azuredatabricks.net') + $scope))
if ($links.Count -ne 2 -or @($links | Where-Object { $_.registrationEnabled -or $_.virtualNetworkLinkState -ne 'Completed' }).Count) {
    throw 'Private DNS links are not ready or auto-registration is enabled.'
}
foreach ($suffix in @('hub', 'dbx')) {
    if (@($links | Where-Object { $_.virtualNetwork.id -eq "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-$suffix" }).Count -ne 1) {
        throw "Private DNS is not linked to the expected $suffix VNet."
    }
    $nat = Invoke-AzJson (@('network', 'nat', 'gateway', 'show', '--name', "nat-$($env:PREFIX)-$suffix") + $scope)
    if ($nat.sku.name -ne 'Standard' -or $nat.provisioningState -ne 'Succeeded' -or $nat.publicIpAddresses.Count -ne 1) {
        throw "Standard NAT Gateway is not ready: $suffix"
    }
}
$nsg = Invoke-AzJson (@('network', 'nsg', 'show', '--name', "nsg-$($env:PREFIX)-jumpbox") + $scope)
$allows = @($nsg.securityRules | Where-Object { $_.direction -eq 'Inbound' -and $_.access -eq 'Allow' })
if ($allows.Count -ne 1 -or $allows[0].sourceAddressPrefix -ne '10.40.2.0/26' -or
    $allows[0].destinationPortRange -ne '3389' -or
    @($nsg.securityRules | Where-Object { $_.direction -eq 'Inbound' -and $_.access -eq 'Deny' -and $_.priority -eq 4096 }).Count -ne 1) {
    throw 'Jumpbox inbound access is not limited to Bastion RDP.'
}
$bastion = Invoke-AzJson (@('network', 'bastion', 'show', '--name', "bas-$($env:PREFIX)-demo") + $scope)
if ($bastion.sku.name -ne 'Basic' -or $bastion.provisioningState -ne 'Succeeded') { throw 'Bastion Basic is not ready.' }
$extension = Invoke-AzJson (@('vm', 'extension', 'show', '--vm-name', $vmName, '--name', 'install-jumpbox-tools') + $scope)
if ($extension.provisioningState -ne 'Succeeded') { throw 'Jumpbox tool installation did not succeed.' }
$run = Invoke-AzJson (@('vm', 'run-command', 'invoke', '--name', $vmName, '--command-id', 'RunPowerShellScript',
    '--scripts', "& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File 'C:\ProgramData\AdvantageMcp\Install-JumpboxTools.ps1' -VerifyOnly; if (`$LASTEXITCODE) { throw 'Guest verification failed.' }") + $scope)
$output = ($run.value | ForEach-Object message) -join "`n"
if ($output -notmatch '"outboundHttps":"Passed: Entra discovery and ARM metadata"' -or $output -match '\[stderr\]\s*\S') {
    throw "Guest verification failed: $output"
}
Write-Host $output
Write-Host 'ARM and guest checks passed. REQUIRED MANUAL GATE: open a Bastion browser RDP session as advadmin and verify Edge. Do not mark Phase 1 complete until recorded.'
