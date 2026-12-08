#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply','Verify','ConfirmBrowser')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [string]$AzureConfigDirectory,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase6.Common.ps1')
if($Mode -eq 'Apply' -and !$Approve) {throw 'Phase 6 Apply requires -Approve after reviewed validation/what-if and a fresh go; laptop direct workspace access will stop.'}
if(!$AzureConfigDirectory) {throw 'Supply the explicitly isolated operator AzureConfigDirectory.'}
$root=Split-Path $PSScriptRoot
$keys=@('AZURE_SUBSCRIPTION_ID','AZURE_TENANT_ID','AZURE_LOCATION','AZURE_ENV_NAME','PREFIX','OWNER_TAG','AZURE_CONFIG_DIR')
$saved=@{}
foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
Push-Location $root
try {
    $values=& azd env get-values --environment $EnvironmentName --output json
    if($LASTEXITCODE) {throw 'Cannot load the azd environment.'}
    $values=$values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach($key in $keys[0..5]) {
        if(!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) {throw "Missing $key in the azd environment."}
        [Environment]::SetEnvironmentVariable($key,$values[$key])
    }
    if(!$values.ContainsKey('DEMO_USER_A_UPN')) {throw 'The confirmed user-A identity is required.'}
    $env:AZURE_CONFIG_DIR=(Resolve-Path -LiteralPath $AzureConfigDirectory).Path
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {throw 'Do not use the shared/default Azure profile.'}
    Assert-Phase1Context
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne $env:AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $env:AZURE_TENANT_ID -or $account.user.type -ne 'user') {throw 'Isolated operator context differs from the confirmed demo.'}
    $directory=Join-Path $root ".azure\$EnvironmentName"
    $statePath=Join-Path $directory 'phase6-state.json'
    $groupId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $phase5=Get-Content -Raw (Join-Path $directory 'phase5-state.json') | ConvertFrom-Json
    $gate=Get-Content -Raw (Join-Path $directory 'gate5-result.json') | ConvertFrom-Json
    if($phase5.stage -ne 'phase5-complete' -or $phase5.tenantId -ne $env:AZURE_TENANT_ID -or
        $phase5.apimResourceId -ne "$groupId/providers/Microsoft.ApiManagement/service/apim-advmcp-demo" -or
        !$gate.passed -or !$gate.identity.user_a_verified -or !$gate.identity.gateway_audience_verified -or $gate.route_fallback) {throw 'Exact persisted live user-A gateway/OBO success is required before lockdown.'}
    $workspace=Get-Phase6Workspace
    if($Mode -in @('Verify','ConfirmBrowser')) {
        $state=Get-Content -Raw $statePath | ConvertFrom-Json
        if($state.stage -notin @('lockdown-applied-private-browser-pending','private-verified-browser-pending','phase6-complete')) {throw 'Deployment is partial; inspect state before verification or another workspace write.'}
        if($state.workspaceId -ne $workspace.id -or $state.tenantId -ne $env:AZURE_TENANT_ID) {throw 'Saved Phase 6 context differs from the live workspace.'}
        $snapshot=Get-Phase6WorkspaceParameters $workspace -ExpectedPublicNetworkAccess Disabled
        if((Get-Phase6SnapshotDigest $snapshot) -ne $state.snapshotDigest) {throw 'Workspace parameters/tags/provider authorizations changed beyond lockdown.'}
        if($Mode -eq 'ConfirmBrowser') {
            if($state.stage -notin @('private-verified-browser-pending','phase6-complete') -or !$state.privateProof.principalVerified -or
                !$state.publicProbe.networkDenialVerified -or !$state.gatewayPassed) {throw 'Private/public/gateway proof must pass before recording the user-confirmed browser gate.'}
            Restore-Phase6VmPower $state
            $state.stage='phase6-complete'
            $state | Add-Member -NotePropertyName browserUserConfirmedAtUtc -NotePropertyValue ([DateTime]::UtcNow.ToString('o')) -Force
            $state | ConvertTo-Json -Depth 20 | Set-Content $statePath
            Write-Host 'Phase 6 complete: browser gate recorded as user-confirmed; original jumpbox state restored. No Phase 7 changes.'
            return
        }
        if($state.stage -eq 'phase6-complete') {
            Write-Host 'Completed lockdown configuration remains unchanged; no VM was started. Use the private-workspace/gateway verification tools for fresh runtime tests.'
            return
        }
        & (Join-Path $PSScriptRoot 'Test-Phase2.ps1') -ExpectedPublicNetworkAccess Disabled -ControlPlaneOnly
        Initialize-Phase6GuestProof $state $statePath
        $access=Get-Phase6UserAccess (Join-Path $directory 'gate-a-user-a') $values.DEMO_USER_A_UPN
        try {
            if($access.oidDigest -ne $state.expectedOidDigest) {throw 'Public/private probe principal changed.'}
            $public=Test-Phase6PublicAccess $access Denied
        } finally {$access=$null}
        $private=Get-Phase6GuestProof $state
        & (Join-Path $PSScriptRoot 'Invoke-Phase5.ps1') -Mode Gate -EnvironmentName $EnvironmentName -AzureConfigDirectory $env:AZURE_CONFIG_DIR
        $gateway=Get-Content -Raw (Join-Path $directory 'gate5-result.json') | ConvertFrom-Json
        if(!$gateway.passed) {throw 'Gateway failed after public access was disabled.'}
        Copy-Item -LiteralPath (Join-Path $directory 'gate5-result.json') -Destination (Join-Path $directory 'phase6-gateway-result.json')
        $state | Add-Member -NotePropertyName publicProbe -NotePropertyValue $public -Force
        $state | Add-Member -NotePropertyName privateProof -NotePropertyValue $private -Force
        $state | Add-Member -NotePropertyName gatewayPassed -NotePropertyValue $true -Force
        if($state.stage -ne 'phase6-complete') {$state.stage='private-verified-browser-pending'}
        $state | ConvertTo-Json -Depth 20 | Set-Content $statePath
        Write-Warning 'Authenticated private HTTP 200, public network-denial and real gateway MCP passed. Confirm actual workspace UI through Bastion before ConfirmBrowser/Phase 7.'
        return
    }
    if(Test-Path $statePath) {throw 'Saved Phase 6 state exists. Use verification/recovery, never replay the initial lockdown automatically.'}
    $snapshot=Get-Phase6WorkspaceParameters $workspace
    & (Join-Path $PSScriptRoot 'Test-Phase2.ps1') -ControlPlaneOnly
    Assert-Phase6ComputeStopped -AllowDemoWarehouse
    $access=Get-Phase6UserAccess (Join-Path $directory 'gate-a-user-a') $values.DEMO_USER_A_UPN
    try {
        $baseline=Test-Phase6PublicAccess $access Allowed
        $oidDigest=$access.oidDigest
    } finally {$access=$null}
    $parameterValues=@{}
    foreach($key in $snapshot.Keys) {$parameterValues[$key]=@{value=$snapshot[$key]}}
    $parameters=Join-Path $directory 'phase6-parameters.json'
    @{parameters=$parameterValues} | ConvertTo-Json -Depth 30 | Set-Content $parameters
    $template=Join-Path $directory 'phase6-template.json'
    & az bicep build --file .\infra\phase6.bicep --outfile $template --only-show-errors
    if($LASTEXITCODE) {throw 'Workspace lockdown Bicep compilation failed.'}
    $scope=@('--resource-group','rg-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $arguments=@('--template-file',$template,'--parameters',"@$parameters")
    $validation=Invoke-AzJson -Arguments (@('deployment','group','validate')+$scope+$arguments)
    if($validation.error) {throw 'Workspace lockdown provider validation failed.'}
    $preview=Invoke-AzJson -Arguments (@('deployment','group','what-if')+$scope+$arguments+@('--mode','Incremental','--no-pretty-print'))
    $preview | ConvertTo-Json -Depth 100 | Set-Content (Join-Path $directory 'phase6-whatif.json')
    Assert-Phase6WhatIf $preview $workspace.id
    @{status='ReadyForApproval';workspaceId=$workspace.id;change='publicNetworkAccess Enabled -> Disabled only';snapshotDigest=(Get-Phase6SnapshotDigest $snapshot);
        publicBaseline=$baseline;compute='Apply stops only tagged advmcp-demo-sql if needed; no unrelated workload shutdown'
        guestProof='Local interactive user-A sign-in inside Bastion; no bearer forwarded through ARM';browser='Explicit post-lockdown human confirmation required'} |
        ConvertTo-Json -Depth 8 | Set-Content (Join-Path $directory 'phase6-plan.json')
    Write-Host 'Phase 6 preview: exactly one existing-workspace modification, only publicNetworkAccess Enabled -> Disabled; no creates/deletes.'
    if($Mode -eq 'Plan') {return}
    $state=[pscustomobject]@{
        stage='deployment-started';workspaceId=$workspace.id;tenantId=$env:AZURE_TENANT_ID;runId=[Guid]::NewGuid().ToString('N')
        expectedOidDigest=$oidDigest;snapshotDigest=(Get-Phase6SnapshotDigest $snapshot)
    }
    $state | ConvertTo-Json -Depth 20 | Set-Content $statePath
    Stop-Phase6DemoWarehouse
    $deployment=Invoke-AzJson -Arguments (@('deployment','group','create')+$scope+$arguments+@('--name','advmcp-phase6','--mode','Incremental'))
    if($deployment.properties.provisioningState -ne 'Succeeded') {throw 'Lockdown update failed; inspect saved state. Do not automatically reenable public access.'}
    $updated=Get-Phase6Workspace
    $after=Get-Phase6WorkspaceParameters $updated -ExpectedPublicNetworkAccess Disabled
    if((Get-Phase6SnapshotDigest $after) -ne $state.snapshotDigest) {throw 'Post-update workspace state changed beyond the approved public ingress setting.'}
    $state.stage='lockdown-applied-private-browser-pending'
    $state | Add-Member -NotePropertyName lockdownCompletedAtUtc -NotePropertyValue ([DateTime]::UtcNow.ToString('o'))
    $state | ConvertTo-Json -Depth 20 | Set-Content $statePath
    $access=Get-Phase6UserAccess (Join-Path $directory 'gate-a-user-a') $values.DEMO_USER_A_UPN
    try {
        $public=Test-Phase6PublicAccess $access Denied
        $state | Add-Member -NotePropertyName publicProbe -NotePropertyValue $public -Force
    } finally {$access=$null}
    $state | ConvertTo-Json -Depth 20 | Set-Content $statePath
    & (Join-Path $PSScriptRoot 'Invoke-Phase5.ps1') -Mode Gate -EnvironmentName $EnvironmentName -AzureConfigDirectory $env:AZURE_CONFIG_DIR
    Copy-Item -LiteralPath (Join-Path $directory 'gate5-result.json') -Destination (Join-Path $directory 'phase6-gateway-result.json')
    Initialize-Phase6GuestProof $state $statePath
    Write-Warning 'Lockdown/public-denial/gateway checks passed. Jumpbox is running for the required local user-A API and browser checks. Complete them through Bastion, then run Verify and explicitly confirm the browser gate.'
} finally {
    foreach($key in $keys) {
        if($null -eq $saved[$key]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
    Pop-Location
}
