#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase9.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try {& $Action} catch {
        if($_.Exception.Message -like "*$Expected*") {return}
        throw
    }
    throw "Expected a failure containing $Expected."
}
$root=Split-Path $PSScriptRoot
$stopScript=Join-Path $root 'scripts\stop-costs.ps1'
$deleteScript=Join-Path $root 'scripts\teardown.ps1'
Assert-Throws {& $stopScript -Mode Apply -AzureConfigDirectory unused} 'requires -Mode Apply -Approve'
Assert-Throws {& $deleteScript -Mode Apply -AzureConfigDirectory unused} 'interactive confirmation'
Assert-Throws {Invoke-Phase9WarehouseCommand 'unrelated-warehouse' stop} 'only the pinned'
$profile=Join-Path ([IO.Path]::GetTempPath()) ('phase9-profile-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $profile
$saved=@{}
foreach($key in @('AZURE_CONFIG_DIR','OWNER_TAG','DATABRICKS_HOST','DATABRICKS_TOKEN')) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
$phase9Fixture=@{}
$phase9Fixture.values=@{
    AZURE_SUBSCRIPTION_ID='82c65f50-9b41-45fe-b9f5-7539278c0f28'
    AZURE_TENANT_ID='90c138d3-4b61-4f68-8edd-6af0424b2569'
    PREFIX='advmcp';AZURE_LOCATION='eastus';OWNER_TAG='fixture-owner'
}
$phase9Fixture.groupId="/subscriptions/$($phase9Fixture.values.AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
$phase9Fixture.appState=@{
    subscriptionId=$phase9Fixture.values.AZURE_SUBSCRIPTION_ID;tenantId=$phase9Fixture.values.AZURE_TENANT_ID
    gatewayAppId='7cf24418-5c51-4056-9484-537cf3d1a01a';gatewayObjectId='aa956727-3d0f-4932-a3c3-cfa3fefe1e72'
    clientAppId='53edffaa-d522-476f-a5bb-0a50fab2f8e6';clientObjectId='2121a795-74b9-4fc6-a0da-0644e22750f7'
    mcpScopeId='d0df6b36-70d3-541f-8d25-ced3f625f412';databricksScopeId='739272be-e143-11e8-9f32-f2801f1b9fd1'
    vscodeAppId='aebc6443-996d-45c2-90f0-388ff96faa56'
}
$phase9Fixture.apps=@{}
foreach($kind in @('gateway','client')) {
    $gateway=$kind -eq 'gateway'
    $app=@{
        id=$phase9Fixture.appState["$($kind)ObjectId"];appId=$phase9Fixture.appState["$($kind)AppId"]
        displayName="advmcp-dbx-mcp-$kind";uniqueName="advmcp-dbx-mcp-$kind";signInAudience='AzureADMyOrg'
        tags=@('demo=advantage-mcp','owner=fixture-owner');passwordCredentials=@();keyCredentials=@();appRoles=@()
        web=@{redirectUris=@();implicitGrantSettings=@{enableAccessTokenIssuance=$false;enableIdTokenIssuance=$false}}
        spa=@{redirectUris=@()};publicClient=@{redirectUris=@(if(!$gateway){'http://localhost'})}
        isFallbackPublicClient=(!$gateway);identifierUris=@(if($gateway){"api://$($phase9Fixture.appState.gatewayAppId)"})
        requiredResourceAccess=@(@{
            resourceAppId=if($gateway){'2ff814a6-3304-4ab8-85cb-cd0e6f879c1d'}else{$phase9Fixture.appState.gatewayAppId}
            resourceAccess=@(@{id=if($gateway){$phase9Fixture.appState.databricksScopeId}else{$phase9Fixture.appState.mcpScopeId};type='Scope'})
        })
        api=@{oauth2PermissionScopes=@(if($gateway){@{id=$phase9Fixture.appState.mcpScopeId;value='mcp.access';isEnabled=$true;type='Admin'}})}
    }
    if($gateway) {
        $app.api.requestedAccessTokenVersion=2
        $app.api.preAuthorizedApplications=@(foreach($id in @('04b07795-8ddb-461a-bbee-02f9e1bf7b46',$phase9Fixture.appState.clientAppId,$phase9Fixture.appState.vscodeAppId)) {
            @{appId=$id;delegatedPermissionIds=@($phase9Fixture.appState.mcpScopeId)}
        })
    }
    $phase9Fixture.apps[$app.id]=$app
}
$phase9Fixture.mutations=[Collections.Generic.List[string]]::new()
$phase9Fixture.deletedApps=[Collections.Generic.List[string]]::new()
$phase9Fixture.groupDeleted=$false
$phase9Fixture.checkpoint=$null
$phase9Fixture.confirmation=''
$phase9Fixture.badVm=$false
try {
    function azd {
        if(($args[0..2] -join ' ') -ne 'env get-values --environment') {throw 'Unexpected azd command in lifecycle test.'}
        $global:LASTEXITCODE=0
        $phase9Fixture.values | ConvertTo-Json -Compress
    }
    function Get-Content {
        [CmdletBinding()]
        param([Parameter(Position=0)][string]$Path,[string]$LiteralPath,[switch]$Raw)
        $target=if($LiteralPath){$LiteralPath}else{$Path}
        if($target.EndsWith('phase4-state.json')) {return ($phase9Fixture.appState | ConvertTo-Json -Depth 20)}
        Microsoft.PowerShell.Management\Get-Content @PSBoundParameters
    }
    function Test-Path {
        [CmdletBinding()]
        param([Parameter(Position=0)][string]$Path,[string]$LiteralPath)
        $target=if($LiteralPath){$LiteralPath}else{$Path}
        if($target.EndsWith('phase9-teardown-state.json')) {return $null -ne $phase9Fixture.checkpoint}
        Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
    }
    function Set-Content {
        [CmdletBinding()]
        param([Parameter(Mandatory)][string]$LiteralPath,[Parameter(ValueFromPipeline)]$Value)
        process {
            if(!$LiteralPath.EndsWith('phase9-teardown-state.json')) {throw 'Unexpected file write in lifecycle test.'}
            $phase9Fixture.checkpoint=$Value | ConvertFrom-Json
        }
    }
    function Read-Host {param([string]$Prompt) $phase9Fixture.confirmation}
    function az {
        $a=@($args)
        $global:LASTEXITCODE=0
        $command=$a[0..1] -join ' '
        $result=switch($command) {
            'account show' {@{id=$phase9Fixture.values.AZURE_SUBSCRIPTION_ID;tenantId=$phase9Fixture.values.AZURE_TENANT_ID;state='Enabled';user=@{type='user'}}}
            'group show' {@{id=$phase9Fixture.groupId;location='eastus';tags=@{demo='advantage-mcp';owner='fixture-owner'}}}
            'vm get-instance-view' {
                @{id=if($phase9Fixture.badVm){$phase9Fixture.groupId+'/providers/Microsoft.Compute/virtualMachines/other'}else{$phase9Fixture.groupId+'/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump'}
                    tags=@{demo='advantage-mcp';owner='fixture-owner'}
                    instanceView=@{statuses=@(@{code=if('vm-deallocate' -in $phase9Fixture.mutations){'PowerState/deallocated'}else{'PowerState/running'}})}}
            }
            'resource show' {@{properties=@{workspaceId='7405604969099787';workspaceUrl='adb-7405604969099787.7.azuredatabricks.net';managedResourceGroupId="/subscriptions/$($phase9Fixture.values.AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-dbx-managed";publicNetworkAccess='Enabled'}}}
            'resource list' {,@(@{id=$phase9Fixture.groupId+'/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump';type='Microsoft.Compute/virtualMachines'})}
            'group exists' {$false}
            'group delete' {
                if($a[[array]::IndexOf($a,'--name')+1] -ne 'rg-advmcp-demo' -or
                    $a[[array]::IndexOf($a,'--subscription')+1] -ne $phase9Fixture.values.AZURE_SUBSCRIPTION_ID) {throw 'Out-of-scope group deletion.'}
                $phase9Fixture.mutations.Add('group-delete');$phase9Fixture.groupDeleted=$true;return
            }
            'vm deallocate' {
                if($a[[array]::IndexOf($a,'--name')+1] -ne 'vm-advmcp-jump' -or $a -contains '--no-wait') {throw 'Unexpected VM shutdown scope/wait behavior.'}
                $phase9Fixture.mutations.Add('vm-deallocate');return
            }
            'ad app' {
                $id=$a[[array]::IndexOf($a,'--id')+1]
                if($a[2] -ne 'delete' -or !$phase9Fixture.groupDeleted -or !$phase9Fixture.apps.ContainsKey($id)) {throw 'Unapproved app deletion or ordering.'}
                $phase9Fixture.mutations.Add('app-delete');$phase9Fixture.deletedApps.Add($id);return
            }
            'rest --method' {
                if($a[2] -ne 'get') {throw 'No Graph write is permitted by the inventory mock.'}
                $url=$a[[array]::IndexOf($a,'--url')+1]
                if($url -eq 'https://graph.microsoft.com/v1.0/applications') {
                    $filter=@($a | Where-Object {$_ -like '$filter=*'})[0]
                    @{value=@($phase9Fixture.apps.Values | Where-Object {$filter.Contains($_.appId) -and $_.id -notin $phase9Fixture.deletedApps} | ForEach-Object {@{id=$_.id}})}
                } elseif($url -match '^https://graph.microsoft.com/v1.0/applications/([a-f0-9-]{36})$' -and
                    $phase9Fixture.apps.ContainsKey($Matches[1]) -and $Matches[1] -notin $phase9Fixture.deletedApps) {$phase9Fixture.apps[$Matches[1]]}
                else {throw 'Unexpected Graph inventory path or deleted-app lookup.'}
            }
            default {throw "Blocked unexpected external Azure command: $command"}
        }
        ConvertTo-Json -InputObject $result -Depth 30 -Compress
    }

    $env:AZURE_CONFIG_DIR='caller-profile'
    if(Test-Path Env:\OWNER_TAG) {Remove-Item Env:\OWNER_TAG}
    & $stopScript -AzureConfigDirectory $profile -Target Jumpbox
    & $stopScript -Mode Apply -Approve -WhatIf -AzureConfigDirectory $profile -Target Jumpbox
    if($phase9Fixture.mutations.Count -or $env:AZURE_CONFIG_DIR -ne 'caller-profile' -or
        $null -ne [Environment]::GetEnvironmentVariable('OWNER_TAG')) {throw 'Plan/WhatIf changed resources or failed to restore the caller environment.'}
    $phase9Fixture.badVm=$true
    Assert-Throws {& $stopScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile -Target Jumpbox} 'exact demo ID/tags'
    $phase9Fixture.badVm=$false
    & $stopScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile -Target Jumpbox
    if(($phase9Fixture.mutations -join ',') -ne 'vm-deallocate') {throw 'Approved stop touched more than the exact VM.'}
    $phase9Fixture.mutations.Clear()
    $phase9Fixture.values.AZURE_SUBSCRIPTION_ID='00000000-0000-0000-0000-000000000001'
    Assert-Throws {& $deleteScript -AzureConfigDirectory $profile} 'pinned to the existing'
    $phase9Fixture.values.AZURE_SUBSCRIPTION_ID='82c65f50-9b41-45fe-b9f5-7539278c0f28'

    & $deleteScript -AzureConfigDirectory $profile
    & $deleteScript -Mode Apply -Approve -WhatIf -AzureConfigDirectory $profile
    if($phase9Fixture.mutations.Count -or $null -ne $phase9Fixture.checkpoint) {throw 'Deletion Plan/WhatIf performed a write.'}
    Assert-Throws {& $deleteScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile} 'confirmation did not match'
    $phase9Fixture.apps[$phase9Fixture.appState.clientObjectId].tags=@('demo=advantage-mcp','owner=other-owner')
    Assert-Throws {& $deleteScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile} 'Unexpected client app'
    $phase9Fixture.apps[$phase9Fixture.appState.clientObjectId].tags=@('demo=advantage-mcp','owner=fixture-owner')
    if($phase9Fixture.mutations.Count) {throw 'Bad confirmation/app ownership did not fail before deletion.'}
    $phase9Fixture.confirmation='DELETE rg-advmcp-demo AND BOTH DEMO APPS'
    & $deleteScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile
    if(($phase9Fixture.mutations -join ',') -ne 'group-delete,app-delete,app-delete' -or
        $phase9Fixture.checkpoint.stage -ne 'teardown-complete' -or $phase9Fixture.deletedApps.Count -ne 2) {throw 'Approved teardown did not verify exactly the group then both apps.'}
    Assert-Throws {& $deleteScript -Mode Apply -Approve -Confirm:$false -AzureConfigDirectory $profile} 'checkpoint already exists'

    function Invoke-Phase9WarehouseCommand {
        param([string]$WarehouseId,[string]$Operation)
        if($WarehouseId -ne '3db7736e8cb7e84c' -or $env:DATABRICKS_AUTH_TYPE -ne 'azure-cli' -or
            (Test-Path Env:\DATABRICKS_TOKEN)) {throw 'Warehouse command used an unexpected ID/authentication source.'}
        if($Operation -eq 'stop') {$phase9Fixture.warehouseStopped=$true;return}
        [pscustomobject]@{id=$WarehouseId;name=$phase9Fixture.warehouseName;state=if($phase9Fixture.warehouseStopped){'STOPPED'}else{'RUNNING'}
            enable_serverless_compute=$true;tags=@{custom_tags=@(@{key='demo';value='advantage-mcp'},@{key='owner';value='fixture-owner'})}}
    }
    $phase9Fixture.warehouseName='other-workload';$phase9Fixture.warehouseStopped=$false
    $env:DATABRICKS_TOKEN='fixture-not-a-real-token'
    $context=[pscustomobject]@{GroupId=$phase9Fixture.groupId;Subscription=$phase9Fixture.values.AZURE_SUBSCRIPTION_ID;WorkspaceHost='https://adb-7405604969099787.7.azuredatabricks.net';WarehouseId='3db7736e8cb7e84c';Owner='fixture-owner';Directory=$profile}
    Assert-Throws {Invoke-Phase9Warehouse $context -Stop} 'saved demo ID/name/tags'
    if($phase9Fixture.warehouseStopped -or $env:DATABRICKS_TOKEN -ne 'fixture-not-a-real-token') {throw 'Warehouse guard changed a workload or leaked caller authentication state.'}
    $phase9Fixture.warehouseName='advmcp-demo-sql'
    $oldWhatIf=$WhatIfPreference
    try {
        $WhatIfPreference=$true
        $null=Invoke-Phase9Warehouse $context
    } finally {$WhatIfPreference=$oldWhatIf}
    if($phase9Fixture.warehouseStopped -or $env:DATABRICKS_TOKEN -ne 'fixture-not-a-real-token') {throw 'WhatIf inventory failed to isolate/restore warehouse authentication.'}
    $result=Invoke-Phase9Warehouse $context -Stop
    if($result.State -ne 'STOPPED' -or !$phase9Fixture.warehouseStopped -or $env:DATABRICKS_TOKEN -ne 'fixture-not-a-real-token') {throw 'Exact demo stop/verification/environment restoration failed.'}

    foreach($relative in @('scripts\Phase9.Common.ps1','scripts\stop-costs.ps1','scripts\teardown.ps1')) {
        $errors=$null
        $null=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root $relative),[ref]$null,[ref]$errors)
        if($errors.Count) {throw ($errors.Message -join '; ')}
    }
    Write-Host 'Passed: default Plan/WhatIf no writes; approval/typed-confirmation/identity guards; exact mock shutdown/deletion scope/order; verified outcomes and environment restoration. No real cloud mutation was invoked.'
} finally {
    foreach($name in @('az','azd','Get-Content','Test-Path','Set-Content','Read-Host','Invoke-Phase9WarehouseCommand')) {
        if(Microsoft.PowerShell.Management\Test-Path -LiteralPath "Function:\$name") {Remove-Item -LiteralPath "Function:\$name"}
    }
    foreach($key in $saved.Keys) {
        if($null -eq $saved[$key]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
    Remove-Item -LiteralPath $profile -Force
}
