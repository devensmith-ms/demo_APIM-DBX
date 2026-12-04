#requires -Version 7.0
param([string]$TemplatePath, [string]$RepairTemplatePath)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase2.Common.ps1')
function Assert-Throws([scriptblock]$Action, [string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected a failure containing: $Expected"
}
$keys = @('PREFIX','AZURE_LOCATION','AZURE_SUBSCRIPTION_ID')
$saved = @{}
foreach ($key in $keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key) }
try {
    $env:PREFIX = 'advmcp'
    $env:AZURE_LOCATION = 'eastus'
    $env:AZURE_SUBSCRIPTION_ID = '00000000-0000-0000-0000-000000000001'
    $groupId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $workspace = @{
        id = "$groupId/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo"
        type = 'Microsoft.Databricks/workspaces'
        location = 'eastus'
        sku = @{ name = 'premium' }
        properties = @{
            managedResourceGroupId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-dbx-managed"
            publicNetworkAccess = 'Enabled'
            requiredNsgRules = 'NoAzureDatabricksRules'
            parameters = @{
                enableNoPublicIp = @{ value = $true }
                customVirtualNetworkId = @{ value = "$groupId/providers/Microsoft.Network/virtualNetworks/vnet-advmcp-dbx" }
                customPublicSubnetName = @{ value = 'snet-dbx-host' }
                customPrivateSubnetName = @{ value = 'snet-dbx-container' }
            }
        }
    }
    $rule = @{
        priority=120; direction='Inbound'; access='Allow'; protocol='Tcp'
        sourceAddressPrefix='10.41.0.0/23'; destinationAddressPrefix='10.41.2.0/24'; sourcePortRange='*'
        destinationPortRanges=@('443','3306','6666','8443-8451')
    }
    $workspaceChange = @{ changeType='Create'; resourceId=$workspace.id; after=$workspace }
    $ruleChange = @{
        changeType='Modify'
        resourceId="$groupId/providers/Microsoft.Network/networkSecurityGroups/nsg-advmcp-dbx-pe/securityRules/AllowComputePrivateLink"
        after=@{ type='Microsoft.Network/networkSecurityGroups/securityRules'; properties=$rule }
    }
    $preview = @{ status='Succeeded'; changes=@($workspaceChange,$ruleChange) }
    Assert-Phase2WhatIf -Result $preview -GroupId $groupId
    $workspace.properties.publicNetworkAccess = 'Disabled'
    Assert-Phase2Workspace -Workspace $workspace -GroupId $groupId -ExpectedPublicNetworkAccess Disabled
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'configuration differs'
    $workspace.properties.publicNetworkAccess = 'Enabled'
    $workspace.properties.parameters.enableNoPublicIp.value = $false
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'configuration differs'
    $workspace.properties.parameters.enableNoPublicIp.value = $true
    $rule.sourceAddressPrefix = 'Internet'
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'NSG change exceeds'
    $rule.sourceAddressPrefix = '10.41.0.0/23'
    $rule.destinationPortRanges += '3389'
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'NSG change exceeds'
    $rule.destinationPortRanges = @('443','3306','6666','8443-8451')
    $workspaceChange.changeType = 'Modify'
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'may create only'
    $workspaceChange.changeType = 'Delete'
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'may create only'
    $workspaceChange.changeType = 'Create'
    $workspaceChange.resourceId = "$groupId-unrelated/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo"
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'out-of-group'
    $workspaceChange.resourceId = $workspace.id
    $endpoint = @{
        changeType='Create'; resourceId="$groupId/providers/Microsoft.Network/privateEndpoints/pe-advmcp-dbx-ui"
        after=@{ type='Microsoft.Network/privateEndpoints'; properties=@{
            subnet=@{id="$groupId/providers/Microsoft.Network/virtualNetworks/vnet-advmcp-dbx/subnets/snet-dbx-pe"}
            privateLinkServiceConnections=@(@{properties=@{privateLinkServiceId=$workspace.id;groupIds=@('databricks_ui_api')}})
        }}
    }
    $preview.changes += $endpoint
    Assert-Phase2WhatIf -Result $preview -GroupId $groupId
    $endpoint.after.properties.privateLinkServiceConnections[0].properties.groupIds = @('general_access')
    Assert-Throws { Assert-Phase2WhatIf -Result $preview -GroupId $groupId } 'wrong workspace, group or subnet'
    $repair = @{status='Succeeded';changes=@($endpoint)}
    Assert-Throws { Assert-Phase2WhatIf -Result $repair -GroupId $groupId -RepairBrowserAuth } 'must not write'
    $endpoint.resourceId = "$groupId/providers/Microsoft.Network/privateEndpoints/pe-advmcp-dbx-auth"
    $endpoint.after.properties.privateLinkServiceConnections[0].properties.groupIds = @('browser_authentication')
    $endpoint.changeType = 'Modify'
    Assert-Phase2WhatIf -Result $repair -GroupId $groupId -RepairBrowserAuth
    $repair.changes += $workspaceChange
    Assert-Throws { Assert-Phase2WhatIf -Result $repair -GroupId $groupId -RepairBrowserAuth } 'must not write'
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase2.ps1') -Mode Deploy } 'requires -Approve'
    $assignment = [pscustomobject]@{metastore_id='00000000-0000-0000-0000-000000000010';workspace_id=123}
    Assert-Phase2Metastore -Assignment $assignment -WorkspaceId '123'
    $assignment.workspace_id = 124
    Assert-Throws { Assert-Phase2Metastore -Assignment $assignment -WorkspaceId '123' } 'account admin'
    Assert-Throws { Assert-Phase2Metastore -Assignment ([pscustomobject]@{}) -WorkspaceId '123' } 'account admin'
    Assert-Throws { Get-Phase2Metastore -WorkspaceHost 'attacker.example' -WorkspaceId '123' } 'unexpected Databricks hostname'
    $httpFixture = @{ status=200; body='{"workspace_id":123,"metastore_id":"00000000-0000-0000-0000-000000000010"}'; calls=0 }
    function Invoke-AzJson {
        param([string[]]$Arguments)
        if ('get-access-token' -notin $Arguments -or '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' -notin $Arguments -or
            '--subscription' -notin $Arguments) { throw 'Metastore verification did not request the scoped Databricks Entra token.' }
        [pscustomobject]@{accessToken='test-token-not-a-credential'}
    }
    function Invoke-WebRequest {
        param($Uri,$Headers,[switch]$SkipHttpErrorCheck,$TimeoutSec)
        if ($Uri -ne 'https://adb-123.4.azuredatabricks.net/api/2.1/unity-catalog/current-metastore-assignment' -or
            $Headers.Authorization -ne 'Bearer test-token-not-a-credential') { throw 'Metastore request did not use the documented read-only endpoint.' }
        $httpFixture.calls++
        [pscustomobject]@{StatusCode=$httpFixture.status;Content=$httpFixture.body}
    }
    $null = Get-Phase2Metastore -WorkspaceHost 'adb-123.4.azuredatabricks.net' -WorkspaceId '123'
    $httpFixture.status = 403
    $httpFixture.body = 'BODY_MUST_NOT_BE_LOGGED'
    $message = ''
    try { Get-Phase2Metastore -WorkspaceHost 'adb-123.4.azuredatabricks.net' -WorkspaceId '123' } catch { $message = $_.Exception.Message }
    if ($message -notlike '*HTTP 403*' -or $message -like '*BODY_MUST_NOT_BE_LOGGED*' -or $message -like '*test-token*' -or $httpFixture.calls -ne 2) {
        throw 'Metastore denial did not stop with a redacted explicit error.'
    }
    Remove-Item Function:\Invoke-AzJson
    Remove-Item Function:\Invoke-WebRequest
    function Resolve-DnsName {
        param($Name,$Type,[switch]$DnsOnly)
        [pscustomobject]@{Type='A';IPAddress='20.1.2.3'}
    }
    $config = @{workspaceHost='adb-123.4.azuredatabricks.net';records=@(@{host='adb-123.4.azuredatabricks.net';addresses=@('10.41.2.5')})} | ConvertTo-Json -Depth 5 -Compress
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($config))
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Test-DatabricksPrivateNetwork.ps1') -ConfigBase64 $encoded } 'private DNS mismatch'
    Remove-Item Function:\Resolve-DnsName
    Write-Host 'Passed: Phase 2 scope, workspace/SCC/public-state contract, exact NSG update, endpoint-family isolation, approval and metastore stop conditions.'
} finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
}
if ($TemplatePath) {
    $template = Get-Content -Raw $TemplatePath | ConvertFrom-Json -Depth 100
    $module = @($template.resources | Where-Object name -Match 'phase2-workspace')[0]
    $parameters = $module.properties.parameters
    if ($parameters.skuName.value -ne 'premium' -or $parameters.disablePublicIp.value -ne $true -or
        $parameters.publicNetworkAccess.value -ne 'Enabled' -or $parameters.requiredNsgRules.value -ne 'NoAzureDatabricksRules' -or
        $parameters.customPublicSubnetName.value -ne 'snet-dbx-host' -or $parameters.customPrivateSubnetName.value -ne 'snet-dbx-container') {
        throw 'Compiled Phase 2 workspace does not match the approved topology/state.'
    }
    if (@($template.parameters.PSObject.Properties.Name | Where-Object { $_ -match 'password|secret|token' }).Count) {
        throw 'Phase 2 must not require credentials.'
    }
    $endpoints = @($template.resources | Where-Object name -Match 'phase2-endpoints')[0].properties.template
    if (@($endpoints.variables.endpointDefinitions | Where-Object group -eq 'databricks_ui_api').Count -ne 1 -or
        @($endpoints.variables.endpointDefinitions | Where-Object group -eq 'browser_authentication').Count -ne 1 -or
        $endpoints.variables.endpointDefinitions.Count -ne 2) { throw 'Expected exactly the two requested endpoint families.' }
    $loop = @($endpoints.resources | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.PSObject.Properties['copy'] })[0]
    if ($loop.copy.mode -ne 'serial' -or $loop.copy.batchSize -ne 1) { throw 'Databricks endpoint creation must be serialized to avoid ConcurrentUpdateError.' }
    Write-Host 'Passed: compiled Phase 2 preserves Premium/SCC/staged public state and serializes the two required endpoint families.'
}
if ($RepairTemplatePath) {
    $repair = Get-Content -Raw $RepairTemplatePath | ConvertFrom-Json -Depth 100
    if ($repair.resources.Count -ne 1 -or $repair.resources[0].type -ne 'Microsoft.Resources/deployments' -or
        $repair.resources[0].properties.parameters.browserAuthOnly.value -ne $true) {
        throw 'Endpoint repair must contain only the browser-auth-only network module.'
    }
    Write-Host 'Passed: endpoint repair cannot reapply workspace settings, the compute NSG or UI/API endpoint.'
}
