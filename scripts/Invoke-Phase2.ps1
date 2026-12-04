#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('WhatIf','Deploy')][string]$Mode = 'WhatIf',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName = 'advmcp',
    [switch]$RepairBrowserAuth,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase2.Common.ps1')
if ($Mode -eq 'Deploy' -and !$Approve) { throw 'Phase 2 deployment requires -Approve after review and a fresh go.' }
$root = Split-Path $PSScriptRoot
$keys = @('AZURE_SUBSCRIPTION_ID','AZURE_TENANT_ID','AZURE_LOCATION','AZURE_ENV_NAME','PREFIX','OWNER_TAG')
$saved = @{}
foreach ($key in $keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key) }
Push-Location $root
try {
    $values = & azd env get-values --environment $EnvironmentName --output json
    if ($LASTEXITCODE -ne 0) { throw 'Cannot load the azd environment.' }
    $values = $values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach ($key in $keys) {
        if (!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) { throw "Missing $key in the azd environment." }
        [Environment]::SetEnvironmentVariable($key,$values[$key])
    }
    Assert-Phase1Context
    $group = "rg-$($env:PREFIX)-demo"
    $groupId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group"
    $scope = @('--resource-group',$group,'--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $resourceGroup = Invoke-AzJson (@('group','show') + $scope)
    if ($resourceGroup.location -ne $env:AZURE_LOCATION -or $resourceGroup.tags.demo -ne 'advantage-mcp' -or
        $resourceGroup.tags.owner -ne $env:OWNER_TAG) { throw 'The target group does not match the confirmed location/demo/owner.' }
    $inventory = @(Invoke-AzJson (@('resource','list') + $scope))
    $workspaces = @($inventory | Where-Object type -eq 'Microsoft.Databricks/workspaces')
    if (!$RepairBrowserAuth -and $workspaces.Count) {
        throw 'A Databricks workspace already exists. Phase 2 is initial-create only; use Test-Phase2.ps1 for verification. Never replay temporary public-access settings after lockdown.'
    }
    $managedExists = Invoke-AzJson -Arguments @('group','exists','--name',"rg-$($env:PREFIX)-dbx-managed",'--subscription',$env:AZURE_SUBSCRIPTION_ID)
    if (!$RepairBrowserAuth -and $managedExists) { throw 'The intended Databricks managed group already exists without the workspace. Stop for explicit recovery, not reuse or deletion.' }
    if ($RepairBrowserAuth) {
        if ($workspaces.Count -ne 1 -or $workspaces[0].name -ne "dbw-$($env:PREFIX)-demo" -or !$managedExists) {
            throw 'Browser-auth repair requires the exact existing workspace and its managed resource group.'
        }
        $workspace = Invoke-AzJson -Arguments @('rest','--method','get','--url',
            "https://management.azure.com$($workspaces[0].id)?api-version=2024-05-01",'--subscription',$env:AZURE_SUBSCRIPTION_ID)
        Assert-Phase2Workspace -Workspace $workspace -GroupId $groupId
        if ($workspace.properties.provisioningState -ne 'Succeeded') { throw 'Wait for the workspace to finish updating before endpoint repair.' }
        $ui = Invoke-AzJson (@('network','private-endpoint','show','--name',"pe-$($env:PREFIX)-dbx-ui") + $scope)
        if ($ui.provisioningState -ne 'Succeeded' -or $ui.privateLinkServiceConnections[0].privateLinkServiceId -ne $workspace.id) {
            throw 'Wait for the exact UI/API endpoint to finish before browser-auth repair.'
        }
        $auth = Invoke-AzJson (@('network','private-endpoint','show','--name',"pe-$($env:PREFIX)-dbx-auth") + $scope)
        if ($auth.provisioningState -notin @('Failed','Succeeded') -or $auth.privateLinkServiceConnections.Count -ne 1 -or
            $auth.privateLinkServiceConnections[0].privateLinkServiceId -ne $workspace.id -or
            $auth.privateLinkServiceConnections[0].groupIds[0] -ne 'browser_authentication') {
            throw 'Browser-auth repair requires the existing matching endpoint in a terminal state.'
        }
    }
    $provider = Invoke-AzJson -Arguments @('provider','show','--namespace','Microsoft.Databricks','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    if ($provider.registrationState -ne 'Registered') { throw 'Microsoft.Databricks is not registered. No automatic provider change is allowed.' }
    $spoke = Invoke-AzJson (@('network','vnet','show','--name',"vnet-$($env:PREFIX)-dbx") + $scope)
    if ($spoke.location -ne $env:AZURE_LOCATION) { throw 'Spoke region mismatch.' }
    foreach ($name in @('snet-dbx-host','snet-dbx-container','snet-dbx-pe')) {
        $subnet = @($spoke.subnets | Where-Object name -eq $name)
        if ($subnet.Count -ne 1 -or $subnet[0].defaultOutboundAccess -ne $false) { throw "Expected private subnet missing: $name" }
        if ($name -ne 'snet-dbx-pe') {
            if ($subnet[0].networkSecurityGroup.id -ne "$groupId/providers/Microsoft.Network/networkSecurityGroups/nsg-$($env:PREFIX)-dbx" -or
                $subnet[0].natGateway.id -ne "$groupId/providers/Microsoft.Network/natGateways/nat-$($env:PREFIX)-dbx" -or
                @($subnet[0].delegations | Where-Object serviceName -eq 'Microsoft.Databricks/workspaces').Count -ne 1) {
                throw "Databricks NSG/NAT/delegation mismatch on $name."
            }
        } elseif ($subnet[0].networkSecurityGroup.id -ne "$groupId/providers/Microsoft.Network/networkSecurityGroups/nsg-$($env:PREFIX)-dbx-pe") {
            throw 'Private endpoint subnet NSG mismatch.'
        }
    }
    $zone = 'privatelink.azuredatabricks.net'
    $links = @(Invoke-AzJson (@('network','private-dns','link','vnet','list','--zone-name',$zone) + $scope))
    foreach ($suffix in @('hub','dbx')) {
        $link = @($links | Where-Object { $_.virtualNetwork.id -eq "$groupId/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-$suffix" })
        if ($link.Count -ne 1 -or $link[0].registrationEnabled -ne $false -or $link[0].virtualNetworkLinkState -ne 'Completed') {
            throw "Databricks private DNS link to $suffix is not ready."
        }
    }
    $records = @(Invoke-AzJson (@('network','private-dns','record-set','a','list','--zone-name',$zone) + $scope))
    if (!$RepairBrowserAuth -and @($records | Where-Object { $_.name -like '*.pl-auth*' }).Count) {
        throw 'A browser-authentication DNS record already exists. Do not replace the region-shared endpoint without approval.'
    }
    $entryPoint = if ($RepairBrowserAuth) { 'phase2-endpoint-repair' } else { 'phase2' }
    $arguments = @('deployment','group','what-if') + $scope + @('--name',"$($env:PREFIX)-$entryPoint",
        '--parameters',".\infra\$entryPoint.bicepparam",'--mode','Incremental','--no-pretty-print')
    $preview = Invoke-AzJson -Arguments $arguments
    $preview | ConvertTo-Json -Depth 100 | Set-Content (Join-Path $root ".azure\$EnvironmentName\$entryPoint-whatif.json")
    Assert-Phase2WhatIf -Result $preview -GroupId $groupId -RepairBrowserAuth:$RepairBrowserAuth
    $preview.changes | Group-Object changeType | Select-Object Name,Count | Format-Table
    if ($Mode -eq 'WhatIf') {
        Write-Host "Review .azure\$EnvironmentName\$entryPoint-whatif.json. No resources deployed by this invocation."
        return
    }
    $deployment = Invoke-AzJson -Arguments (@('deployment','group','create') + $scope +
        @('--name',"$($env:PREFIX)-$entryPoint",'--parameters',".\infra\$entryPoint.bicepparam",'--mode','Incremental'))
    if ($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Phase 2 provisioning did not succeed.' }
    Write-Host "Phase 2 deployment: $($deployment.id)"
    & (Join-Path $PSScriptRoot 'Test-Phase2.ps1')
} finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
    Pop-Location
}
