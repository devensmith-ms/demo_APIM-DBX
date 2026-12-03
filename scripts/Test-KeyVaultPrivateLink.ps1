#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$VaultName,
    [switch]$CheckClientAccess
)
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
Assert-Phase1Context
$group = "rg-$($env:PREFIX)-demo"
$scope = @('--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
$vault = Invoke-AzJson (@('keyvault', 'show', '--name', $VaultName) + $scope)
if ($vault.properties.publicNetworkAccess -ne 'Disabled' -or !$vault.properties.enableRbacAuthorization) {
    throw 'Key Vault must retain Disabled public access and RBAC.'
}
$endpointName = "pe-$($env:PREFIX)-kv"
$endpoint = Invoke-AzJson (@('network', 'private-endpoint', 'show', '--name', $endpointName) + $scope)
$connections = @($endpoint.privateLinkServiceConnections)
$expectedSubnetId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-dbx/subnets/snet-dbx-pe"
if ($endpoint.provisioningState -ne 'Succeeded' -or $endpoint.subnet.id -ne $expectedSubnetId -or
    $connections.Count -ne 1 -or $connections[0].privateLinkServiceId -ne $vault.id -or
    $connections[0].privateLinkServiceConnectionState.status -ne 'Approved' -or
    $connections[0].groupIds.Count -ne 1 -or $connections[0].groupIds[0] -ne 'vault') {
    throw 'Key Vault endpoint is not approved/ready or targets the wrong vault, subnet or group.'
}
$expectedNicId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/networkInterfaces/nic-$($env:PREFIX)-kv-pe"
if ($endpoint.networkInterfaces.Count -ne 1 -or $endpoint.networkInterfaces[0].id -ne $expectedNicId) {
    throw 'Expected the named, service-managed private endpoint NIC.'
}
$nic = Invoke-AzJson -Arguments @('network', 'nic', 'show', '--ids', $endpoint.networkInterfaces[0].id,
    '--subscription', $env:AZURE_SUBSCRIPTION_ID)
$privateIps = @($nic.ipConfigurations | ForEach-Object privateIPAddress)
if ($privateIps.Count -ne 1 -or !$privateIps[0].StartsWith('10.41.2.')) {
    throw 'Key Vault endpoint must have one IP in the approved private endpoint subnet.'
}
$zone = 'privatelink.vaultcore.azure.net'
$zoneId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/privateDnsZones/$zone"
$zoneGroups = @(Invoke-AzJson (@('network', 'private-endpoint', 'dns-zone-group', 'list', '--endpoint-name', $endpointName) + $scope))
if ($zoneGroups.Count -ne 1 -or $zoneGroups[0].privateDnsZoneConfigs.Count -ne 1 -or
    $zoneGroups[0].privateDnsZoneConfigs[0].privateDnsZoneId -ne $zoneId -or $zoneGroups[0].provisioningState -ne 'Succeeded') {
    throw 'Key Vault private endpoint DNS zone group is not ready or points to the wrong zone.'
}
$record = Invoke-AzJson (@('network', 'private-dns', 'record-set', 'a', 'show', '--zone-name', $zone, '--name', $VaultName) + $scope)
$recordIps = @($record.aRecords | ForEach-Object ipv4Address)
if ($recordIps.Count -ne 1 -or $recordIps[0] -ne $privateIps[0]) { throw 'Private DNS A record does not match the endpoint NIC.' }
$links = @(Invoke-AzJson (@('network', 'private-dns', 'link', 'vnet', 'list', '--zone-name', $zone) + $scope))
if ($links.Count -ne 2) { throw 'Expected exactly two Key Vault private DNS VNet links.' }
foreach ($suffix in @('hub', 'dbx')) {
    $expectedId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-$suffix"
    $link = @($links | Where-Object { $_.virtualNetwork.id -eq $expectedId })
    if ($link.Count -ne 1 -or $link[0].registrationEnabled -ne $false -or $link[0].virtualNetworkLinkState -ne 'Completed') {
        throw "Key Vault private DNS link to $suffix is not ready or has auto-registration enabled."
    }
}
$vaultHost = ([uri]$vault.properties.vaultUri).Host
if ($CheckClientAccess) {
    $resolved = @([Net.Dns]::GetHostAddresses($vaultHost) | ForEach-Object IPAddressToString)
    Assert-PrivateEndpointResolution -ExpectedAddress $privateIps[0] -Addresses $resolved
    $response = Invoke-WebRequest -Uri "https://$vaultHost/secrets?api-version=7.4" -SkipHttpErrorCheck -NoProxy -TimeoutSec 20
    if ([int]$response.StatusCode -ne 401) {
        throw "Private Key Vault HTTPS probe expected an unauthenticated 401 challenge, got $([int]$response.StatusCode). No secret read was attempted."
    }
}
[pscustomobject]@{
    vaultName = $VaultName
    vaultHost = $vaultHost
    privateIp = $privateIps[0]
    endpointId = $endpoint.id
    dnsZoneId = $zoneId
    clientAccessChecked = $CheckClientAccess.IsPresent
}
