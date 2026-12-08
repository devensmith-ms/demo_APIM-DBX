#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase5.Common.ps1')
. (Join-Path $PSScriptRoot 'Phase2.Common.ps1')

function Get-Phase6Workspace {
    $id="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo"
    return Invoke-AzJson -Arguments @('rest','--method','get','--url',"https://management.azure.com$id`?api-version=2024-05-01",'--subscription',$env:AZURE_SUBSCRIPTION_ID)
}

function Get-Phase6WorkspaceParameters {
    param([Parameter(Mandatory)]$Workspace,[ValidateSet('Enabled','Disabled')][string]$ExpectedPublicNetworkAccess='Enabled')
    Assert-Phase2Workspace $Workspace "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo" -ExpectedPublicNetworkAccess $ExpectedPublicNetworkAccess
    if([string]$Workspace.properties.workspaceId -ne '7405604969099787' -or $Workspace.properties.workspaceUrl -ne 'adb-7405604969099787.7.azuredatabricks.net') {throw 'Refusing a different workspace identity/hostname.'}
    if($Workspace.properties.provisioningState -ne 'Succeeded' -or $Workspace.tags.demo -ne 'advantage-mcp' -or $Workspace.tags.owner -ne $env:OWNER_TAG) { throw 'Only the exact ready, tagged demo workspace may be locked down.' }
    $supported=@('authorizations','createdBy','createdDateTime','isUcEnabled','managedResourceGroupId','parameters','privateEndpointConnections','provisioningState','publicNetworkAccess','requiredNsgRules','updatedBy','workspaceId','workspaceUrl')
    foreach($property in $Workspace.properties.PSObject.Properties) {
        # The provider adds an empty array after lockdown; populated assets still require review.
        if($property.Name -eq 'privateLinkAssets' -and $property.Value -is [array] -and $property.Value.Count -eq 0) {continue}
        if($property.Name -notin $supported -and $null -ne $property.Value) { throw "Unmodeled workspace property must be preserved/reviewed before PUT: $($property.Name)" }
    }
    $supportedParameters=@('customPrivateSubnetName','customPublicSubnetName','customVirtualNetworkId','enableFedRampCertification','enableNoPublicIp','prepareEncryption','requireInfrastructureEncryption','resourceTags','storageAccountName','storageAccountSkuName')
    $parameters=@{}
    foreach($property in $Workspace.properties.parameters.PSObject.Properties) {
        if($property.Name -notin $supportedParameters) { throw "Unmodeled workspace parameter: $($property.Name)" }
        if($property.Name -eq 'resourceTags') { continue }
        $parameters[$property.Name]=@{value=$property.Value.value}
    }
    return @{
        workspaceTags=$Workspace.tags;workspaceParameters=$parameters
        workspaceAuthorizations=@($Workspace.properties.authorizations)
    }
}

function Get-Phase6SnapshotDigest {
    param([Parameter(Mandatory)]$Snapshot)
    $snapshotValues=$Snapshot | ConvertTo-Json -Depth 30 | ConvertFrom-Json -AsHashtable
    $ordered=[ordered]@{
        tags=@($snapshotValues.workspaceTags.GetEnumerator() | Sort-Object Key | ForEach-Object {[ordered]@{key=$_.Key;value=$_.Value}})
        parameters=@($snapshotValues.workspaceParameters.GetEnumerator() | Sort-Object Key | ForEach-Object {[ordered]@{key=$_.Key;value=$_.Value.value}})
        authorizations=@($snapshotValues.workspaceAuthorizations | Sort-Object principalId,roleDefinitionId | ForEach-Object {[ordered]@{principalId=$_.principalId;roleDefinitionId=$_.roleDefinitionId}})
    }
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(($ordered | ConvertTo-Json -Depth 30 -Compress)))).ToLowerInvariant()
}

function Invoke-Phase6ComputeApi {
    param([ValidateSet('get','post')][string]$Method='get',[Parameter(Mandatory)][string]$Path)
    if(($Method -eq 'get' -and $Path -notin @('sql/warehouses','clusters/list','instance-pools/list','sql/warehouses/3db7736e8cb7e84c')) -or
        ($Method -eq 'post' -and $Path -ne 'sql/warehouses/3db7736e8cb7e84c/stop')) {throw 'Compute helper is restricted to inventory and stopping only the saved demo warehouse.'}
    $keys=@('DATABRICKS_HOST','DATABRICKS_AUTH_TYPE','DATABRICKS_CONFIG_FILE','DATABRICKS_TOKEN','DATABRICKS_CLIENT_ID','DATABRICKS_CLIENT_SECRET','DATABRICKS_ACCOUNT_ID','DATABRICKS_AZURE_RESOURCE_ID')
    $saved=@{}
    foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
    try {
        $env:DATABRICKS_HOST='https://adb-7405604969099787.7.azuredatabricks.net'
        $env:DATABRICKS_AUTH_TYPE='azure-cli'
        $env:DATABRICKS_CONFIG_FILE=Join-Path (Split-Path $PSScriptRoot) '.azure\advmcp\phase3.databrickscfg'
        foreach($key in $keys[3..7]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        }
        $cli=Join-Path (Split-Path $PSScriptRoot) '.azure\tools\databricks.exe'
        $output=& $cli api $Method "/api/2.0/$Path" --output json 2>$null
        if($LASTEXITCODE) {throw "Compute API $Method $Path failed; no token/debug output logged."}
        if($Method -eq 'post') {return}
        if(!$output) {throw 'Compute inventory returned no JSON.'}
        return ($output -join "`n" | ConvertFrom-Json)
    } finally {
        foreach($key in $keys) {
            if($null -eq $saved[$key]) {
                if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
            } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
        }
    }
}

function Assert-Phase6ComputeStopped {
    param([switch]$AllowDemoWarehouse)
    foreach($inventory in @(@{path='sql/warehouses';field='warehouses'},@{path='clusters/list';field='clusters'},@{path='instance-pools/list';field='instance_pools'})) {
        $response=Invoke-Phase6ComputeApi -Path $inventory.path
        if($response.PSObject.Properties['next_page_token'] -and $response.next_page_token) {throw 'Compute inventory is paginated; do not assume there are no active workloads.'}
        $items=@(if($response.PSObject.Properties[$inventory.field]) {$response.($inventory.field)})
        $active=@(switch($inventory.field) {
            'warehouses' {$items | Where-Object {$_.state -ne 'STOPPED' -and !($AllowDemoWarehouse -and $_.id -eq '3db7736e8cb7e84c')}}
            'clusters' {$items | Where-Object state -ne 'TERMINATED'}
            'instance_pools' {$items}
        })
        if($active.Count) {throw 'Non-demo or classic compute/pools require explicit shutdown/review. No unrelated workloads were stopped automatically.'}
    }
    if($AllowDemoWarehouse) {Write-Host 'No non-demo compute is active. Approved Apply will stop only the saved demo warehouse if needed.'}
    else {Write-Host 'All workspace compute readiness checks passed; no active warehouse/classic compute.'}
}

function Stop-Phase6DemoWarehouse {
    $warehouse=Invoke-Phase6ComputeApi -Path 'sql/warehouses/3db7736e8cb7e84c'
    $tags=@{}
    foreach($tag in $warehouse.tags.custom_tags) {$tags[$tag.key]=$tag.value}
    if($warehouse.id -ne '3db7736e8cb7e84c' -or $warehouse.name -ne 'advmcp-demo-sql' -or !$warehouse.enable_serverless_compute -or
        $tags.demo -ne 'advantage-mcp' -or $tags.owner -ne $env:OWNER_TAG) {throw 'Refusing to stop a warehouse that does not match the saved tagged demo.'}
    if($warehouse.state -ne 'STOPPED') {
        Invoke-Phase6ComputeApi -Method post -Path 'sql/warehouses/3db7736e8cb7e84c/stop'
        $deadline=[DateTime]::UtcNow.AddMinutes(10)
        do {
            Start-Sleep -Seconds 5
            $warehouse=Invoke-Phase6ComputeApi -Path 'sql/warehouses/3db7736e8cb7e84c'
        } while($warehouse.state -ne 'STOPPED' -and [DateTime]::UtcNow -lt $deadline)
        if($warehouse.state -ne 'STOPPED') {throw 'The demo warehouse did not stop; no workspace write is allowed.'}
    }
    Assert-Phase6ComputeStopped
}

function Assert-Phase6WhatIf {
    param([Parameter(Mandatory)]$Result,[Parameter(Mandatory)][string]$WorkspaceId)
    if($Result.status -ne 'Succeeded') { throw 'Phase 6 what-if did not succeed.' }
    $writes=@($Result.changes | Where-Object changeType -notin @('Ignore','NoChange'))
    if($writes.Count -ne 1 -or $writes[0].resourceId -ne $WorkspaceId -or $writes[0].changeType -ne 'Modify') { throw 'Phase 6 permits exactly one existing-workspace modification, no creates/deletes/other writes.' }
    $change=$writes[0]
    if($change.before.properties.publicNetworkAccess -ne 'Enabled' -or $change.after.properties.publicNetworkAccess -ne 'Disabled' -or
        $change.before.properties.requiredNsgRules -ne 'NoAzureDatabricksRules' -or $change.after.properties.requiredNsgRules -ne 'NoAzureDatabricksRules') { throw 'Phase 6 must only disable public access and retain the existing NSG-rule mode.' }
    $deltas=@($change.delta)
    if($deltas.Count -ne 1 -or $deltas[0].path -ne 'properties.publicNetworkAccess' -or $deltas[0].propertyChangeType -ne 'Modify' -or
        $deltas[0].before -ne 'Enabled' -or $deltas[0].after -ne 'Disabled') { throw 'Workspace preview includes changes beyond publicNetworkAccess; do not silently ignore drift.' }
}

function Get-Phase6UserAccess {
    param([Parameter(Mandatory)][string]$Directory,[Parameter(Mandatory)][string]$ExpectedUser)
    $previous=$env:AZURE_CONFIG_DIR
    try {
        $env:AZURE_CONFIG_DIR=(Resolve-Path -LiteralPath $Directory).Path
        if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure') -or $env:AZURE_CONFIG_DIR -eq $previous) { throw 'Use the separate confirmed user-A profile, not the operator.' }
        $token=Invoke-AzJson -Arguments @('account','get-access-token','--tenant',$env:AZURE_TENANT_ID,'--resource','2ff814a6-3304-4ab8-85cb-cd0e6f879c1d')
        $part=$token.accessToken.Split('.')[1].Replace('-','+').Replace('_','/')
        $part=$part.PadRight([int]([Math]::Ceiling($part.Length/4.0)*4),'=')
        $claims=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($part)) | ConvertFrom-Json
        $users=@(foreach($name in @('upn','preferred_username','unique_name')) {if($claims.PSObject.Properties[$name]){$claims.$name}})
        if($claims.tid -ne $env:AZURE_TENANT_ID -or $claims.aud -ne '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' -or
            $ExpectedUser -notin $users -or !$claims.oid -or [long]$claims.exp -le [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()+120) { throw 'User-A token identity/tenant/audience/lifetime check failed. No network probe sent.' }
        $oidDigest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(([Guid]::Parse($claims.oid)).ToString()))).ToLowerInvariant()
        return @{accessToken=$token.accessToken;expectedUser=$ExpectedUser;oidDigest=$oidDigest}
    } finally { $env:AZURE_CONFIG_DIR=$previous }
}

function Test-Phase6PublicAccess {
    param([Parameter(Mandatory)]$Access,[ValidateSet('Allowed','Denied')][string]$Expected)
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $client=[Net.Http.HttpClient]::new($handler)
    $client.Timeout=[TimeSpan]::FromSeconds(60)
    $response=$null
    try {
        $client.DefaultRequestHeaders.Authorization=[Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$Access.accessToken)
        $response=$client.GetAsync('https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/preview/scim/v2/Me').GetAwaiter().GetResult()
        $body=$response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        $status=[int]$response.StatusCode
        if($Expected -eq 'Allowed') {
            if($status -ne 200) { throw "Expected public baseline HTTP 200; received $status. Body/token omitted." }
            $me=$body | ConvertFrom-Json
            if($me.userName -ne $Access.expectedUser) { throw 'Public baseline returned a different principal.' }
        } elseif($status -ne 403 -or $body -notmatch '(?i)network|private.?link|ip.?access') {
            throw "Expected explicit network-denial HTTP 403; received $status or unrecognized denial. Transport/auth failures do not prove lockdown."
        }

        return @{method='GET';path='/api/2.0/preview/scim/v2/Me';status=$status;expectedPrincipalVerified=($Expected -eq 'Allowed');networkDenialVerified=($Expected -eq 'Denied')}
    } finally {
        if($null -ne $response) { $response.Dispose() }
        $client.Dispose();$handler.Dispose()
    }
}

function Invoke-Phase6GuestAction {
    param([Parameter(Mandatory)][string]$Script)
    $file=[IO.Path]::GetTempFileName()
    try {
        Set-Content -LiteralPath $file -Value $Script -Encoding utf8
        $result=Invoke-AzJson -Arguments @('vm','run-command','invoke','--name','vm-advmcp-jump','--resource-group','rg-advmcp-demo',
            '--subscription',$env:AZURE_SUBSCRIPTION_ID,'--command-id','RunPowerShellScript','--scripts',"@$file")
        $output=($result.value | ForEach-Object message) -join "`n"
        if($output -match '\[stderr\]\s*\S' -or @($result.value | Where-Object code -like '*/failed').Count) {throw 'Guest verification action failed; output omitted.'}
        return $output
    } finally {Remove-Item -LiteralPath $file}
}

function Initialize-Phase6GuestProof {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)][string]$StatePath)
    $scope=@('--name','vm-advmcp-jump','--resource-group','rg-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    if(!$State.PSObject.Properties['originalVmState']) {
        $vm=Invoke-AzJson -Arguments (@('vm','get-instance-view')+$scope)
        $power=@($vm.instanceView.statuses | Where-Object code -like 'PowerState/*')
        if($power.Count -ne 1 -or $power[0].code -notin @('PowerState/running','PowerState/stopped','PowerState/deallocated')) {throw 'Unexpected VM state; cannot safely restore it later.'}
        $State | Add-Member -NotePropertyName originalVmState -NotePropertyValue $power[0].code
        $State | ConvertTo-Json -Depth 20 | Set-Content $StatePath
    }
    & az vm start @scope --only-show-errors --output none
    if($LASTEXITCODE) {throw 'Existing jumpbox start failed.'}
    $config=@{runId=$State.runId;tenantId=$env:AZURE_TENANT_ID;expectedOidDigest=$State.expectedOidDigest;notBeforeUtc=$State.lockdownCompletedAtUtc}
    $configBytes=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($config | ConvertTo-Json -Compress)))
    $scriptBytes=[Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'Test-Phase6PrivateAccess.ps1')))
    $bootstrap=@'
$ErrorActionPreference='Stop'
$directory='C:\ProgramData\AdvantageMcp'
New-Item -ItemType Directory -Force $directory | Out-Null
[IO.File]::WriteAllBytes((Join-Path $directory 'Test-Phase6PrivateAccess.ps1'),[Convert]::FromBase64String('__SCRIPT__'))
[IO.File]::WriteAllBytes((Join-Path $directory 'phase6-probe-config.json'),[Convert]::FromBase64String('__CONFIG__'))
Write-Output 'PHASE6_FILES_READY'
'@
    $bootstrap=$bootstrap.Replace('__SCRIPT__',$scriptBytes).Replace('__CONFIG__',$configBytes)
    $output=Invoke-Phase6GuestAction $bootstrap
    if($output -notmatch 'PHASE6_FILES_READY') {throw 'Private verification files were not staged.'}
    Write-Host 'Jumpbox ready for Bastion. Run C:\ProgramData\AdvantageMcp\Test-Phase6PrivateAccess.ps1 -Login in guest PowerShell 7 as demo user A, then test the workspace UI.'
}

function Get-Phase6GuestProof {
    param([Parameter(Mandatory)]$State)
    $reader=@'
$ErrorActionPreference='Stop'
try {
    $proof=Get-Content -Raw 'C:\Users\Public\Documents\AdvantageMcp\phase6-private-result.json' | ConvertFrom-Json
    if($proof.runId -notmatch '^[a-f0-9]{32}$' -or $proof.oidDigest -notmatch '^[a-f0-9]{64}$' -or
        $proof.status -ne 200 -or !$proof.principalVerified -or $proof.privateAddress -ne '10.41.2.5' -or
        $proof.method -ne 'GET' -or $proof.path -ne '/api/2.0/preview/scim/v2/Me') {throw 'Invalid proof.'}
    $safe=@{runId=$proof.runId;oidDigest=$proof.oidDigest;status=200;principalVerified=$true;privateAddress='10.41.2.5';
        method='GET';path='/api/2.0/preview/scim/v2/Me';verifiedAtUtc=([DateTimeOffset]$proof.verifiedAtUtc).ToUniversalTime().ToString('o')}
    Write-Output ('PHASE6_PROOF '+($safe | ConvertTo-Json -Compress))
} catch {throw 'Private proof missing/invalid. Run the user-A guest verification; no file content returned.'}
'@
    $output=Invoke-Phase6GuestAction $reader
    if($output -notmatch '(?m)^PHASE6_PROOF (\{[^\r\n]*\})\s*$') {throw 'No private proof returned. Complete the staged guest script in Bastion first.'}
    $proof=$Matches[1] | ConvertFrom-Json
    Assert-Phase6GuestProof $proof $State
    return $proof
}

function Assert-Phase6GuestProof {
    param([Parameter(Mandatory)]$Proof,[Parameter(Mandatory)]$State)
    if($Proof.runId -ne $State.runId -or $Proof.oidDigest -ne $State.expectedOidDigest -or $Proof.status -ne 200 -or
        !$Proof.principalVerified -or $Proof.privateAddress -ne '10.41.2.5' -or $Proof.method -ne 'GET' -or
        $Proof.path -ne '/api/2.0/preview/scim/v2/Me' -or
        ([DateTimeOffset]$Proof.verifiedAtUtc) -lt ([DateTimeOffset]$State.lockdownCompletedAtUtc)) {
        throw 'Private proof is stale, a different principal/request or not the expected private workspace.'
    }
}

function Restore-Phase6VmPower {
    param([Parameter(Mandatory)]$State)
    if(!$State.PSObject.Properties['originalVmState'] -or $State.originalVmState -notin @('PowerState/running','PowerState/stopped','PowerState/deallocated')) {throw 'Original jumpbox state is missing/unsupported; do not assume a power operation.'}
    $scope=@('--name','vm-advmcp-jump','--resource-group','rg-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    if($State.originalVmState -ne 'PowerState/running') {
        $operation=if($State.originalVmState -eq 'PowerState/deallocated'){'deallocate'}else{'stop'}
        & az vm $operation @scope --only-show-errors --output none
        if($LASTEXITCODE) {throw 'Could not restore the original jumpbox power state.'}
    }
    $vm=Invoke-AzJson -Arguments (@('vm','get-instance-view')+$scope)
    if(@($vm.instanceView.statuses | Where-Object code -eq $State.originalVmState).Count -ne 1) {throw 'Original jumpbox state restoration did not verify.'}
}
