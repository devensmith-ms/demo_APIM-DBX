#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')

function Assert-Phase2Workspace {
    param([Parameter(Mandatory)]$Workspace, [Parameter(Mandatory)][string]$GroupId,
        [ValidateSet('Enabled','Disabled')][string]$ExpectedPublicNetworkAccess='Enabled')
    $properties = $Workspace.properties
    if ($Workspace.id -ne "$GroupId/providers/Microsoft.Databricks/workspaces/dbw-$($env:PREFIX)-demo" -or
        $Workspace.location -ne $env:AZURE_LOCATION -or $Workspace.sku.name -ne 'premium' -or
        $properties.publicNetworkAccess -ne $ExpectedPublicNetworkAccess -or $properties.requiredNsgRules -ne 'NoAzureDatabricksRules' -or
        $properties.managedResourceGroupId -ne "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-$($env:PREFIX)-dbx-managed" -or
        $properties.parameters.enableNoPublicIp.value -ne $true -or
        $properties.parameters.customVirtualNetworkId.value -ne "$GroupId/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-dbx" -or
        $properties.parameters.customPublicSubnetName.value -ne 'snet-dbx-host' -or
        $properties.parameters.customPrivateSubnetName.value -ne 'snet-dbx-container') {
        throw 'Databricks configuration differs from the expected Premium/VNet/SCC/public-access contract.'
    }
}

function Assert-Phase2WhatIf {
    param([Parameter(Mandatory)]$Result, [Parameter(Mandatory)][string]$GroupId, [switch]$RepairBrowserAuth)
    if ($Result.status -ne 'Succeeded') { throw 'Phase 2 what-if did not succeed.' }
    $workspaceId = "$GroupId/providers/Microsoft.Databricks/workspaces/dbw-$($env:PREFIX)-demo"
    $ruleId = "$GroupId/providers/Microsoft.Network/networkSecurityGroups/nsg-$($env:PREFIX)-dbx-pe/securityRules/AllowComputePrivateLink"
    foreach ($change in $Result.changes) {
        if (!$change.resourceId.StartsWith("$GroupId/", [StringComparison]::OrdinalIgnoreCase)) { throw 'Phase 2 preview contains an out-of-group resource.' }
        if ($change.changeType -in @('Ignore', 'NoChange')) { continue }
        $authId = "$GroupId/providers/Microsoft.Network/privateEndpoints/pe-$($env:PREFIX)-dbx-auth"
        if ($RepairBrowserAuth -and $change.resourceId -notin @($authId,"$authId/privateDnsZoneGroups/databricks")) {
            throw 'Browser-auth repair must not write workspace, NSG, UI endpoint or any other resource.'
        }
        if ($change.resourceId -eq $ruleId -and $change.changeType -eq 'Modify') {
            $rule = $change.after.properties
            if ($rule.sourceAddressPrefix -ne '10.41.0.0/23' -or $rule.destinationAddressPrefix -ne '10.41.2.0/24' -or
                $rule.sourcePortRange -ne '*' -or $rule.priority -ne 120 -or $rule.direction -ne 'Inbound' -or
                $rule.access -ne 'Allow' -or $rule.protocol -ne 'Tcp' -or
                @(Compare-Object @('443','3306','6666','8443-8451') @($rule.destinationPortRanges)).Count) {
                throw 'Phase 2 NSG change exceeds the exact compute-to-private-endpoint port rule.'
            }
            continue
        }
        $isRepairUpdate = $RepairBrowserAuth -and $change.resourceId -eq $authId -and $change.changeType -eq 'Modify'
        if (!$isRepairUpdate -and $change.changeType -ne 'Create') { throw 'Phase 2 may create only the workspace/endpoints and modify the one approved NSG rule.' }
        if ($change.resourceId -eq $workspaceId -and $change.after.type -eq 'Microsoft.Databricks/workspaces') {
            Assert-Phase2Workspace -Workspace $change.after -GroupId $GroupId
            continue
        }
        $matched = $false
        foreach ($endpoint in @(@{ suffix='ui'; group='databricks_ui_api' }, @{ suffix='auth'; group='browser_authentication' })) {
            $endpointId = "$GroupId/providers/Microsoft.Network/privateEndpoints/pe-$($env:PREFIX)-dbx-$($endpoint.suffix)"
            if ($change.resourceId -eq $endpointId -and $change.after.type -eq 'Microsoft.Network/privateEndpoints') {
                $properties = $change.after.properties
                $connections = @($properties.privateLinkServiceConnections)
                if ($properties.subnet.id -ne "$GroupId/providers/Microsoft.Network/virtualNetworks/vnet-$($env:PREFIX)-dbx/subnets/snet-dbx-pe" -or
                    $connections.Count -ne 1 -or $connections[0].properties.privateLinkServiceId -ne $workspaceId -or
                    $connections[0].properties.groupIds.Count -ne 1 -or $connections[0].properties.groupIds[0] -ne $endpoint.group) {
                    throw 'Phase 2 endpoint points to the wrong workspace, group or subnet.'
                }
                $matched = $true
            } elseif ($change.resourceId -eq "$endpointId/privateDnsZoneGroups/databricks" -and
                      $change.after.type -eq 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups') {
                $configs = @($change.after.properties.privateDnsZoneConfigs)
                if ($configs.Count -ne 1 -or $configs[0].properties.privateDnsZoneId -ne "$GroupId/providers/Microsoft.Network/privateDnsZones/privatelink.azuredatabricks.net") {
                    throw 'Phase 2 DNS zone group points to the wrong zone.'
                }
                $matched = $true
            }
        }
        if (!$matched) { throw "Unexpected Phase 2 resource write: $($change.resourceId)" }
    }
}

function Assert-Phase2Metastore {
    param([Parameter(Mandatory)]$Assignment, [Parameter(Mandatory)][string]$WorkspaceId)
    $metastoreId = [guid]::Empty
    if (!$Assignment.PSObject.Properties['metastore_id'] -or
        ![guid]::TryParse([string]$Assignment.metastore_id, [ref]$metastoreId) -or $metastoreId -eq [guid]::Empty -or
        !$Assignment.PSObject.Properties['workspace_id'] -or [string]$Assignment.workspace_id -ne $WorkspaceId) {
        throw 'Unity Catalog metastore is not assigned to this workspace. STOP: an account admin must assign the East US metastore in Account Console > Catalog > metastore > Workspaces > Assign to workspace.'
    }
}

function Get-Phase2Metastore {
    param([Parameter(Mandatory)][string]$WorkspaceHost, [Parameter(Mandatory)][string]$WorkspaceId)
    if ($WorkspaceHost -notmatch '^adb-\d+\.\d+\.azuredatabricks\.net$') { throw 'Refusing to send credentials to an unexpected Databricks hostname.' }
    $token = $null
    $headers = $null
    try {
        $token = Invoke-AzJson -Arguments @('account','get-access-token','--subscription',$env:AZURE_SUBSCRIPTION_ID,
            '--resource','2ff814a6-3304-4ab8-85cb-cd0e6f879c1d')
        $headers = @{ Authorization = "Bearer $($token.accessToken)" }
        $response = Invoke-WebRequest -Uri "https://$WorkspaceHost/api/2.1/unity-catalog/current-metastore-assignment" `
            -Headers $headers -SkipHttpErrorCheck -TimeoutSec 60
        if ([int]$response.StatusCode -ne 200) {
            throw "Unity Catalog assignment check returned HTTP $([int]$response.StatusCode). STOP: verify workspace access and East US metastore assignment with an account admin. Body and token redacted; no assignment was changed."
        }
        $assignment = $response.Content | ConvertFrom-Json
        Assert-Phase2Metastore -Assignment $assignment -WorkspaceId $WorkspaceId
        return $assignment
    } finally {
        $token = $null
        $headers = $null
    }
}
