#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Enabled','Disabled')][string]$ExpectedPublicNetworkAccess='Enabled',[switch]$ControlPlaneOnly)
. (Join-Path $PSScriptRoot 'Phase2.Common.ps1')
Assert-Phase1Context
$group = "rg-$($env:PREFIX)-demo"
$groupId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group"
$scope = @('--resource-group',$group,'--subscription',$env:AZURE_SUBSCRIPTION_ID)
$workspace = Invoke-AzJson -Arguments @('rest','--method','get','--url',
    "https://management.azure.com$groupId/providers/Microsoft.Databricks/workspaces/dbw-$($env:PREFIX)-demo?api-version=2024-05-01",
    '--subscription',$env:AZURE_SUBSCRIPTION_ID)
Assert-Phase2Workspace -Workspace $workspace -GroupId $groupId -ExpectedPublicNetworkAccess $ExpectedPublicNetworkAccess
if ($workspace.properties.provisioningState -ne 'Succeeded' -or $workspace.tags.demo -ne 'advantage-mcp' -or
    $workspace.tags.owner -ne $env:OWNER_TAG) { throw 'Databricks workspace is not ready or lacks required tags.' }
$workspaceHost = $workspace.properties.workspaceUrl
if ($workspaceHost -notmatch '^adb-\d+\.\d+\.azuredatabricks\.net$') { throw 'Unexpected workspace hostname.' }
$links = @(Invoke-AzJson (@('network','private-dns','link','vnet','list','--zone-name','privatelink.azuredatabricks.net') + $scope))
foreach ($suffix in @('hub','dbx')) {
    $link = @($links | Where-Object { $_.virtualNetwork.id -eq "$groupId/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-$suffix" })
    if ($link.Count -ne 1 -or $link[0].registrationEnabled -ne $false -or $link[0].virtualNetworkLinkState -ne 'Completed') {
        throw "Databricks private DNS link to $suffix is not ready."
    }
}
$rule = Invoke-AzJson (@('network','nsg','rule','show','--nsg-name',"nsg-$($env:PREFIX)-dbx-pe",'--name','AllowComputePrivateLink') + $scope)
if ($rule.access -ne 'Allow' -or $rule.sourceAddressPrefix -ne '10.41.0.0/23' -or $rule.destinationAddressPrefix -ne '10.41.2.0/24' -or
    @(Compare-Object @('443','3306','6666','8443-8451') @($rule.destinationPortRanges)).Count) { throw 'Databricks private endpoint NSG ports do not match the approved rule.' }
$probeRecords = @()
$zone = 'privatelink.azuredatabricks.net'
foreach ($definition in @(@{ suffix='ui'; group='databricks_ui_api' }, @{ suffix='auth'; group='browser_authentication' })) {
    $endpointName = "pe-$($env:PREFIX)-dbx-$($definition.suffix)"
    $endpoint = Invoke-AzJson (@('network','private-endpoint','show','--name',$endpointName) + $scope)
    $connections = @($endpoint.privateLinkServiceConnections)
    if ($endpoint.provisioningState -ne 'Succeeded' -or $connections.Count -ne 1 -or
        $connections[0].privateLinkServiceId -ne $workspace.id -or $connections[0].privateLinkServiceConnectionState.status -ne 'Approved' -or
        $connections[0].groupIds.Count -ne 1 -or $connections[0].groupIds[0] -ne $definition.group -or
        $endpoint.subnet.id -ne "$groupId/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-dbx/subnets/snet-dbx-pe" -or
        $endpoint.tags.demo -ne 'advantage-mcp' -or $endpoint.tags.owner -ne $env:OWNER_TAG) { throw "Private endpoint is not approved/ready or is misconfigured: $endpointName" }
    if ($endpoint.networkInterfaces.Count -ne 1 -or
        $endpoint.networkInterfaces[0].id -ne "$groupId/providers/Microsoft.Network/networkInterfaces/nic-$($env:PREFIX)-dbx-$($definition.suffix)-pe") {
        throw "Expected the named service-managed endpoint NIC: $endpointName"
    }
    $nic = Invoke-AzJson -Arguments @('network','nic','show','--ids',$endpoint.networkInterfaces[0].id,'--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $ips = @($nic.ipConfigurations | ForEach-Object privateIPAddress)
    if ($ips.Count -eq 0 -or @($ips | Where-Object { $_ -notmatch '^10\.41\.2\.\d{1,3}$' }).Count) { throw "Endpoint NIC is outside the private subnet: $endpointName" }
    $groups = @(Invoke-AzJson (@('network','private-endpoint','dns-zone-group','list','--endpoint-name',$endpointName) + $scope))
    if ($groups.Count -ne 1 -or $groups[0].provisioningState -ne 'Succeeded' -or $groups[0].privateDnsZoneConfigs.Count -ne 1 -or
        $groups[0].privateDnsZoneConfigs[0].privateDnsZoneId -ne "$groupId/providers/Microsoft.Network/privateDnsZones/$zone") {
        throw "Endpoint DNS zone group mismatch: $endpointName"
    }
    $records = @($groups[0].privateDnsZoneConfigs[0].recordSets)
    if ($records.Count -eq 0) { throw "No private DNS records provisioned for $endpointName." }
    foreach ($record in $records) {
        if ($record.recordType -ne 'A' -or $record.ipAddresses.Count -eq 0 -or
            @($record.ipAddresses | Where-Object { $_ -notin $ips }).Count) { throw "Endpoint DNS does not match its NIC: $endpointName" }
        $liveRecord = Invoke-AzJson (@('network','private-dns','record-set','a','show','--zone-name',$zone,'--name',$record.recordSetName) + $scope)
        if (@(Compare-Object @($record.ipAddresses | Sort-Object -Unique) @($liveRecord.aRecords.ipv4Address | Sort-Object -Unique)).Count) {
            throw "Live DNS A record differs from endpoint registration: $($record.recordSetName)"
        }
        $probeRecords += @{ host = $record.fqdn.Replace('.privatelink.azuredatabricks.net','.azuredatabricks.net'); addresses = @($record.ipAddresses) }
    }
}
if (@($probeRecords | Where-Object host -eq $workspaceHost).Count -ne 1) { throw 'The private endpoint DNS records do not include the workspace hostname.' }
if($ControlPlaneOnly) {
    Write-Host 'Workspace/endpoints/NSG/DNS control-plane checks passed; no guest action, user authentication or browser test performed.'
    return
}
$config = @{ workspaceHost = $workspaceHost; records = $probeRecords } | ConvertTo-Json -Depth 8 -Compress
$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($config))
$scriptPath = Join-Path $PSScriptRoot 'Test-DatabricksPrivateNetwork.ps1'
# The guest action starts Windows PowerShell; explicitly enter the installed PowerShell 7.
$guestScript = @'
param([string]$ConfigBase64)
$ErrorActionPreference = 'Stop'
$file = 'C:\ProgramData\AdvantageMcp\Test-DatabricksPrivateNetwork.ps1'
[IO.File]::WriteAllBytes($file, [Convert]::FromBase64String('__SCRIPT__'))
& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File $file -ConfigBase64 $ConfigBase64
if ($LASTEXITCODE) { throw 'Private Databricks guest probes failed.' }
'@
$guestScript = $guestScript.Replace('__SCRIPT__', [Convert]::ToBase64String([IO.File]::ReadAllBytes($scriptPath)))
$temporary = [IO.Path]::GetTempFileName()
try {
    Set-Content -LiteralPath $temporary -Value $guestScript -Encoding utf8
    $run = Invoke-AzJson (@('vm','run-command','invoke','--name',"vm-$($env:PREFIX)-jump",'--command-id','RunPowerShellScript',
        '--scripts',"@$temporary",'--parameters',"ConfigBase64=$encoded") + $scope)
} finally { Remove-Item -LiteralPath $temporary }
$output = ($run.value | ForEach-Object message) -join "`n"
if ($output -notmatch 'Databricks private DNS and HTTPS probes passed.' -or $output -match '\[stderr\]\s*\S') {
    throw "Private Databricks guest probes failed: $output"
}
Write-Host $output
if($ExpectedPublicNetworkAccess -eq 'Enabled') {
    $assignment = Get-Phase2Metastore -WorkspaceHost $workspaceHost -WorkspaceId ([string]$workspace.properties.workspaceId)
    Write-Host "Unity Catalog assignment verified: $($assignment.metastore_id)."
} else {
    Write-Host 'Private-workspace mode: the laptop metastore request is intentionally not attempted. Authenticated private access requires its separate probe.'
}
Write-Host "Workspace URL: https://$workspaceHost"
Write-Warning 'Phase 2 preview/browser gates remain: workspace admin > username > Previews > Managed MCP Servers = On; then verify the workspace UI in jumpbox Edge. This is not a Gate A MCP token/tool test and no compute was started.'
