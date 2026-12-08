#requires -Version 7.0
param([string]$TemplatePath)
. (Join-Path $PSScriptRoot '..\scripts\Phase6.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try {& $Action} catch {
        if($_.Exception.Message -like "*$Expected*") {return}
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Throws {& (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase6.ps1') -Mode Apply} 'requires -Approve'
Assert-Throws {& (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase5.ps1') -Mode Plan -PrivateWorkspace} 'only for explicit post-lockdown'
Assert-Throws {Invoke-Phase6ComputeApi -Method post -Path 'sql/warehouses/99e309bfd6fb235a/stop'} 'restricted to inventory'
$keys=@('AZURE_SUBSCRIPTION_ID','PREFIX','AZURE_LOCATION','OWNER_TAG')
$saved=@{}
foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
try {
    $env:AZURE_SUBSCRIPTION_ID='00000000-0000-0000-0000-000000000001';$env:PREFIX='advmcp';$env:AZURE_LOCATION='eastus';$env:OWNER_TAG='test-owner'
    $group="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $workspace=@{
        id="$group/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo";location='eastus';sku=@{name='premium'}
        tags=[ordered]@{demo='advantage-mcp';owner='test-owner';extra='preserve-me'}
        properties=@{
            workspaceId='7405604969099787';workspaceUrl='adb-7405604969099787.7.azuredatabricks.net';provisioningState='Succeeded'
            managedResourceGroupId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-dbx-managed"
            publicNetworkAccess='Enabled';requiredNsgRules='NoAzureDatabricksRules'
            authorizations=@(@{principalId='provider-principal';roleDefinitionId='provider-role'})
            parameters=@{
                customVirtualNetworkId=@{type='String';value="$group/providers/Microsoft.Network/virtualNetworks/vnet-advmcp-dbx"}
                customPublicSubnetName=@{type='String';value='snet-dbx-host'}
                customPrivateSubnetName=@{type='String';value='snet-dbx-container'}
                enableNoPublicIp=@{type='Bool';value=$true}
                resourceTags=@{type='Object';value=@{demo='advantage-mcp'}}
            }
        }
    } | ConvertTo-Json -Depth 20 | ConvertFrom-Json
    $snapshot=Get-Phase6WorkspaceParameters $workspace
    if($snapshot.workspaceTags.extra -ne 'preserve-me' -or $snapshot.workspaceAuthorizations[0].principalId -ne 'provider-principal' -or
        $snapshot.workspaceParameters.ContainsKey('resourceTags') -or $snapshot.workspaceParameters.enableNoPublicIp.ContainsKey('type')) {throw 'Snapshot dropped writable state or copied server-generated/read-only parameter metadata.'}
    $digest=Get-Phase6SnapshotDigest $snapshot
    $workspace.tags=[pscustomobject][ordered]@{extra='preserve-me';owner='test-owner';demo='advantage-mcp'}
    if((Get-Phase6SnapshotDigest (Get-Phase6WorkspaceParameters $workspace)) -ne $digest) {throw 'Snapshot digest must not depend on tag enumeration order.'}
    $workspace.tags.extra='changed'
    if((Get-Phase6SnapshotDigest (Get-Phase6WorkspaceParameters $workspace)) -eq $digest) {throw 'A changed preserved tag was not detected.'}
    $workspace.tags.extra='preserve-me'
    $workspace.properties | Add-Member -NotePropertyName encryption -NotePropertyValue ([pscustomobject]@{key='must-not-drop'})
    Assert-Throws {Get-Phase6WorkspaceParameters $workspace} 'Unmodeled workspace property'
    $workspace.properties.PSObject.Properties.Remove('encryption')
    $workspace.properties | Add-Member -NotePropertyName privateLinkAssets -NotePropertyValue @()
    if((Get-Phase6SnapshotDigest (Get-Phase6WorkspaceParameters $workspace)) -ne $digest) {throw 'Empty provider-added privateLinkAssets must not change the preserved writable snapshot.'}
    $workspace.properties.privateLinkAssets=@([pscustomobject]@{id='unmodeled-asset'})
    Assert-Throws {Get-Phase6WorkspaceParameters $workspace} 'Unmodeled workspace property'
    $workspace.properties.PSObject.Properties.Remove('privateLinkAssets')
    $before=[pscustomobject]@{properties=[pscustomobject]@{publicNetworkAccess='Enabled';requiredNsgRules='NoAzureDatabricksRules'}}
    $after=[pscustomobject]@{properties=[pscustomobject]@{publicNetworkAccess='Disabled';requiredNsgRules='NoAzureDatabricksRules'}}
    $delta=[pscustomobject]@{path='properties.publicNetworkAccess';propertyChangeType='Modify';before='Enabled';after='Disabled'}
    $change=[pscustomobject]@{resourceId=$workspace.id;changeType='Modify';before=$before;after=$after;delta=@($delta)}
    $preview=[pscustomobject]@{status='Succeeded';changes=@($change)}
    Assert-Phase6WhatIf $preview $workspace.id
    $change.delta+= [pscustomobject]@{path='properties.parameters.resourceTags';propertyChangeType='NoEffect'}
    Assert-Throws {Assert-Phase6WhatIf $preview $workspace.id} 'beyond publicNetworkAccess'
    $change.delta=@($delta);$change.changeType='Create'
    Assert-Throws {Assert-Phase6WhatIf $preview $workspace.id} 'exactly one existing-workspace'
    $change.changeType='Modify';$after.properties.requiredNsgRules='AllRules'
    Assert-Throws {Assert-Phase6WhatIf $preview $workspace.id} 'retain the existing'
    $workspace.properties.publicNetworkAccess='Disabled'
    $null=Get-Phase6WorkspaceParameters $workspace -ExpectedPublicNetworkAccess Disabled
    Assert-Throws {Get-Phase6WorkspaceParameters $workspace} 'configuration differs'
} finally {foreach($key in $keys) {[Environment]::SetEnvironmentVariable($key,$saved[$key])}}
$state=[pscustomobject]@{runId=('a'*32);expectedOidDigest=('b'*64);lockdownCompletedAtUtc='2026-01-01T10:00:00Z'}
$proof=[pscustomobject]@{runId=('a'*32);oidDigest=('b'*64);status=200;principalVerified=$true;privateAddress='10.41.2.5';method='GET';path='/api/2.0/preview/scim/v2/Me';verifiedAtUtc='2026-01-01T10:01:00Z'}
Assert-Phase6GuestProof $proof $state
$proof.oidDigest='c'*64
Assert-Throws {Assert-Phase6GuestProof $proof $state} 'different principal'
$proof.oidDigest='b'*64;$proof.verifiedAtUtc='2026-01-01T09:00:00Z'
Assert-Throws {Assert-Phase6GuestProof $proof $state} 'stale'
$state.lockdownCompletedAtUtc=('{"timestamp":"2026-12-07T22:57:37.6148751Z"}' | ConvertFrom-Json).timestamp
$proof.verifiedAtUtc=('{"timestamp":"2026-12-07T16:09:29.1123256-08:00"}' | ConvertFrom-Json).timestamp
Assert-Phase6GuestProof $proof $state
$proof.verifiedAtUtc=('{"timestamp":"2026-12-07T14:57:37.6148750-08:00"}' | ConvertFrom-Json).timestamp
Assert-Throws {Assert-Phase6GuestProof $proof $state} 'stale'
$powerFixture=@{state='PowerState/deallocated';reads=0}
$previousSubscription=$env:AZURE_SUBSCRIPTION_ID
try {
    $env:AZURE_SUBSCRIPTION_ID='00000000-0000-0000-0000-000000000001'
    function Invoke-AzJson {
        param([string[]]$Arguments)
        if(($Arguments[0..1] -join ' ') -ne 'vm get-instance-view') {throw 'Running-original verification may only read VM state.'}
        $powerFixture.reads++
        [pscustomobject]@{instanceView=[pscustomobject]@{statuses=@([pscustomobject]@{code=$powerFixture.state})}}
    }
    Assert-Throws {Restore-Phase6VmPower ([pscustomobject]@{originalVmState='PowerState/running'})} 'restoration did not verify'
    $powerFixture.state='PowerState/running'
    Restore-Phase6VmPower ([pscustomobject]@{originalVmState='PowerState/running'})
    if($powerFixture.reads -ne 2) {throw 'Original-running power state must be verified, not assumed.'}
} finally {
    Remove-Item Function:\Invoke-AzJson
    if($null -eq $previousSubscription) {
        if(Test-Path Env:\AZURE_SUBSCRIPTION_ID) {Remove-Item Env:\AZURE_SUBSCRIPTION_ID}
    } else {$env:AZURE_SUBSCRIPTION_ID=$previousSubscription}
}
$guest=Join-Path $PSScriptRoot '..\scripts\Test-Phase6PrivateAccess.ps1'
$errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $guest),[ref]$null,[ref]$errors)
if($errors.Count -or ($ast.ParamBlock.Parameters.Name.VariablePath.UserPath -join ',') -ne 'Login') {throw 'The private guest probe must obtain its own token, never accept a bearer argument.'}
if($TemplatePath) {
    $template=Get-Content -Raw $TemplatePath | ConvertFrom-Json
    if(@($template.resources).Count -ne 1 -or $template.resources[0].type -ne 'Microsoft.Databricks/workspaces' -or
        $template.resources[0].properties.publicNetworkAccess -ne 'Disabled' -or
        $template.resources[0].properties.requiredNsgRules -ne 'NoAzureDatabricksRules') {throw 'Lockdown Bicep must contain only the existing workspace, not a Phase 2 stack or network/IAM resource.'}
}
Write-Host 'Passed: approval, preservation/digest, exact one-property preview, public/private mode gates, nonce/principal/time-bound proof and no bearer arguments.'
