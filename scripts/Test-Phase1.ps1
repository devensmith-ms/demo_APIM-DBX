#requires -Version 7.0
[CmdletBinding()]
param([switch]$NetworkingOnly, [switch]$AccessOnly)
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
Assert-Phase1Context
$group = "rg-$($env:PREFIX)-demo"
$scope = @('--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
$resources = @(Invoke-AzJson (@('resource', 'list') + $scope))
foreach ($resource in $resources) {
    if ($resource.type -eq 'Microsoft.Resources/deployments') { continue }
    if ($NetworkingOnly -and $resource.type -notlike 'Microsoft.Network/*') { continue }
    if ($AccessOnly -and $resource.type -notlike 'Microsoft.Network/*' -and $resource.type -notlike 'Microsoft.Compute/*') { continue }
    # The endpoint's service-managed NIC is checked by association, not independent tags.
    if ($resource.type -eq 'Microsoft.Network/networkInterfaces' -and $resource.name -eq "nic-$($env:PREFIX)-kv-pe") { continue }
    # Defender deploys and owns this extension through subscription policy.
    if ($resource.type -eq 'Microsoft.Compute/virtualMachines/extensions' -and $resource.name -eq "vm-$($env:PREFIX)-jump/MDE.Windows") { continue }
    if ($resource.tags.demo -ne 'advantage-mcp' -or $resource.tags.owner -ne $env:OWNER_TAG) {
        throw "Required tags missing: $($resource.id)"
    }
    if ($resource.type -in @('Microsoft.ApiManagement/service', 'Microsoft.Databricks/workspaces')) {
        throw "Unexpected later-phase resource: $($resource.id)"
    }
}
if (!$NetworkingOnly) {
    $vaults = @(Invoke-AzJson (@('keyvault', 'list') + $scope))
    if ($vaults.Count -ne 1) { throw 'Expected exactly one demo Key Vault.' }
    $vault = Invoke-AzJson (@('keyvault', 'show', '--name', $vaults[0].name) + $scope)
    if ($vault.properties.publicNetworkAccess -ne 'Disabled' -or !$vault.properties.enableRbacAuthorization -or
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
$apimNsg = Invoke-AzJson (@('network', 'nsg', 'show', '--name', "nsg-$($env:PREFIX)-apim") + $scope)
$dnsRules = @($apimNsg.securityRules | Where-Object name -eq 'AllowDns')
if ($dnsRules.Count -ne 1 -or $dnsRules[0].access -ne 'Allow' -or $dnsRules[0].direction -ne 'Outbound' -or
    $dnsRules[0].destinationAddressPrefix -ne '168.63.129.16' -or $dnsRules[0].destinationPortRange -ne '53') {
    throw 'The APIM NSG DNS correction is not present.'
}
$vaultResources = @($resources | Where-Object type -eq 'Microsoft.KeyVault/vaults')
if ($vaultResources.Count -ne 1) { throw 'Expected exactly one demo Key Vault for Private Link verification.' }
$vaultLink = & (Join-Path $PSScriptRoot 'Test-KeyVaultPrivateLink.ps1') -VaultName $vaultResources[0].name
Write-Host "Key Vault Private Link control-plane checks passed: $($vaultLink.privateIp). Client access has not been tested."
if ($NetworkingOnly) {
    Write-Host 'Networking/Private Link checks passed: private subnets, delegated compute, NAT Gateways, peering, DNS links, vault endpoint and RDP NSG.'
    Write-Warning 'Phase 1 is NOT complete. Operator private routing/DNS, authenticated Key Vault access, Bastion, jumpbox, tools and interactive RDP remain deferred.'
    return
}
$bastion = Invoke-AzJson -Arguments @('rest', '--method', 'get', '--url',
    "https://management.azure.com/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/bastionHosts/bas-$($env:PREFIX)-demo?api-version=2024-07-01",
    '--subscription', $env:AZURE_SUBSCRIPTION_ID)
if ($bastion.sku.name -ne 'Basic' -or $bastion.properties.provisioningState -ne 'Succeeded') { throw 'Bastion Basic is not ready.' }
$extension = Invoke-AzJson (@('vm', 'extension', 'show', '--vm-name', $vmName, '--name', 'install-jumpbox-tools') + $scope)
if ($extension.provisioningState -ne 'Succeeded') { throw 'Jumpbox tool installation did not succeed.' }
if ($AccessOnly) {
    $aad = Invoke-AzJson (@('vm', 'extension', 'show', '--vm-name', $vmName, '--name', 'AADLogin') + $scope)
    if ($aad.provisioningState -ne 'Succeeded' -or [string]::IsNullOrWhiteSpace($vm.identity.principalId)) {
        throw 'Entra login extension or VM system identity is not ready.'
    }
    $initialization = (Invoke-AzJson -Arguments @('rest', '--method', 'get', '--url',
        "https://management.azure.com$($vm.id)/runCommands/initialize-saved-credential?api-version=2025-04-01",
        '--url-parameters', '$expand=instanceView',
        '--subscription', $env:AZURE_SUBSCRIPTION_ID)).properties
    if ($initialization.provisioningState -ne 'Succeeded' -or $initialization.instanceView.executionState -ne 'Succeeded' -or
        $initialization.instanceView.exitCode -ne 0) { throw 'Private guest credential initialization did not succeed.' }
    $loginRoles = @(Invoke-AzJson -Arguments @('role', 'assignment', 'list', '--scope', $vm.id,
        '--assignee-object-id', $env:OPERATOR_OBJECT_ID, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
    if (@($loginRoles | Where-Object { $_.roleDefinitionId -like '*/1c0163c0-47e6-4577-8991-ea5c82e286e4' -and $_.scope -eq $vm.id }).Count -ne 1) {
        throw 'The operator lacks the explicit VM-scoped administrator login role.'
    }
    $secretScope = "$($vault.id)/secrets/jumpbox-admin-password"
    $readRoles = @(Invoke-AzJson -Arguments @('role', 'assignment', 'list', '--scope', $secretScope,
        '--assignee-object-id', $vm.identity.principalId, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
    if (@($readRoles | Where-Object { $_.roleDefinitionId -like '*/4633458b-17de-408a-b874-0445c86b69e6' -and $_.scope -eq $secretScope }).Count -ne 1) {
        throw 'The VM lacks the exact single-secret read role.'
    }
}
$guestScript = "& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File 'C:\ProgramData\AdvantageMcp\Install-JumpboxTools.ps1' -VerifyOnly; if (`$LASTEXITCODE) { throw 'Guest verification failed.' }"
if ($AccessOnly) {
    $guestScript += @'

$state = Get-Content -Raw 'C:\ProgramData\AdvantageMcp\credential-initialization.json' | ConvertFrom-Json
if ($state.initialized -ne $true -or $state.secretChanged -ne $false) { throw 'Guest credential marker is invalid.' }
$join = & dsregcmd.exe /status
if (($join -join "`n") -notmatch 'AzureAdJoined\s*:\s*YES') { throw 'Guest is not Microsoft Entra joined.' }
Write-Output 'Guest Entra join and private credential initialization verified.'
'@
}
$guestFile = [IO.Path]::GetTempFileName()
try {
    Set-Content -LiteralPath $guestFile -Value $guestScript -Encoding utf8
    $run = Invoke-AzJson (@('vm', 'run-command', 'invoke', '--name', $vmName, '--command-id', 'RunPowerShellScript',
        '--scripts', "@$guestFile") + $scope)
} finally {
    Remove-Item -LiteralPath $guestFile
}
$output = ($run.value | ForEach-Object message) -join "`n"
if ($output -notmatch '"outboundHttps":"Passed: Entra discovery and ARM metadata"' -or $output -match '\[stderr\]\s*\S') {
    throw "Guest verification failed: $output"
}
Write-Host $output
if ($AccessOnly) {
    if ($output -notmatch 'Guest Entra join and private credential initialization verified.') { throw 'Guest access verification output is missing.' }
    Write-Host 'No-VPN ARM/guest checks passed. REQUIRED MANUAL GATE: VM > Connect > Bastion > Microsoft Entra ID (Preview), then verify Edge. Do not mark Phase 1 complete before a real browser sign-in.'
} else {
    Write-Host 'ARM and guest checks passed. REQUIRED MANUAL GATE: open a Bastion browser RDP session as advadmin and verify Edge. Do not mark Phase 1 complete until recorded.'
}
