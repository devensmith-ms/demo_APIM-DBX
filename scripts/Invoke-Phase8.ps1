#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply','Verify')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory,
    [switch]$PrivateWorkspace,
    [switch]$Approve
)
$ErrorActionPreference='Stop'
if($Mode -eq 'Apply' -and !$Approve) {throw 'Phase 8 Apply requires -Approve after reviewed validation/what-if and a fresh go.'}
if($PrivateWorkspace -and $Mode -ne 'Verify') {throw '-PrivateWorkspace is only for explicit post-lockdown Verify, never Phase 8 Plan/Apply.'}
. (Join-Path $PSScriptRoot 'Phase8.Common.ps1')
$root=Split-Path $PSScriptRoot
$keys=@('AZURE_SUBSCRIPTION_ID','AZURE_TENANT_ID','AZURE_LOCATION','AZURE_ENV_NAME','PREFIX','OWNER_TAG','AZURE_CONFIG_DIR')
$saved=@{}
foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
Push-Location $root
try {
    $values=& azd env get-values --environment $EnvironmentName --output json
    if($LASTEXITCODE) {throw 'Cannot load the existing azd environment.'}
    $values=$values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach($key in $keys[0..5]) {
        if(!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) {throw "Missing $key in the confirmed environment."}
        [Environment]::SetEnvironmentVariable($key,$values[$key])
    }
    $env:AZURE_CONFIG_DIR=(Resolve-Path -LiteralPath $AzureConfigDirectory).Path
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {throw 'Use the explicitly isolated operator profile, not shared/default Azure credentials.'}
    Assert-Phase1Context
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne $env:AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $env:AZURE_TENANT_ID -or $account.user.type -ne 'user') {throw 'Unexpected Phase 8 operator context.'}
    $directory=Join-Path $root ".azure\$EnvironmentName"
    $phase4=Get-Content -Raw (Join-Path $directory 'phase4-state.json') | ConvertFrom-Json
    $phase5=Get-Content -Raw (Join-Path $directory 'phase5-state.json') | ConvertFrom-Json
    $matrix=Get-Content -Raw (Join-Path $directory 'phase7-gateway-result.json') | ConvertFrom-Json
    $content=Get-Content -Raw (Join-Path $directory 'phase7-config-once-state.json') | ConvertFrom-Json
    if($phase4.stage -ne 'phase4-complete' -or $phase5.stage -ne 'phase5-complete' -or
        !$matrix.users.A.config_once.passed -or !$matrix.users.B.config_once.passed -or $content.stage -ne 'config-once-complete') {throw 'Completed Phase 4/5 and actual Phase 7 A/B new-tool proof are required; expiry may remain deferred.'}
    $scope=@('--resource-group','rg-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $groupId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $serviceId="$groupId/providers/Microsoft.ApiManagement/service/apim-advmcp-demo"
    if($phase5.apimResourceId -ne $serviceId) {throw 'Refusing a different APIM service.'}
    $identity=Invoke-AzJson -Arguments (@('identity','show','--name','id-advmcp-apim')+$scope)
    Test-Phase5Configuration $phase5 $identity $phase4
    $workspace=Invoke-AzJson -Arguments @('resource','show','--ids',"$groupId/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo",'--api-version','2024-05-01')
    $expectedAccess=if($PrivateWorkspace){'Disabled'}else{'Enabled'}
    if($workspace.properties.publicNetworkAccess -ne $expectedAccess) {throw 'Public access differs from the explicitly requested verification mode; Phase 8 does not apply or undo Phase 6.'}
    $statePath=Join-Path $directory 'phase8-state.json'
    $planPath=Join-Path $directory 'phase8-plan.json'
    if($Mode -eq 'Verify') {
        $state=Get-Content -Raw $statePath | ConvertFrom-Json
        if($state.apimResourceId -ne $serviceId -or $state.sourceHash -ne (Get-Phase8SourceHash)) {throw 'Saved Phase 8 state/source differs; do not silently adopt new policy changes.'}
        if((Get-Phase8PreservedDigest $groupId) -ne $state.preservedDigest) {throw 'Protected MCP configuration changed beyond discovery headers.'}
        Assert-Phase8MetadataConfiguration $serviceId
        $policy=Get-Phase8PolicyText "$serviceId/apis/dbx-mcp/policies/policy"
        Assert-Phase8ChallengePolicy $policy
        & (Join-Path $root '.azure\gate-a-venv\Scripts\python.exe') (Join-Path $root 'tests\phase8_clients.py') --environment $EnvironmentName
        if($LASTEXITCODE) {throw 'Actual public discovery/challenge validation failed; no alternate endpoint or auth fallback.'}
        $state.stage='configuration-verified-client-proof-pending'
        $state | ConvertTo-Json -Depth 12 | Set-Content $statePath
        Write-Host 'Phase 8 configuration/discovery verified. Actual VS Code client sign-in/tool calls are still required.'
        return
    }
    if(Test-Path -LiteralPath $statePath) {throw 'Phase 8 state exists; verify/recover instead of replaying initial creation.'}
    $apis=Get-Phase5Resource "$serviceId/apis"
    if(@($apis.value | Where-Object {$_.name -eq 'dbx-mcp-oauth-metadata' -or $_.properties.path -like '.well-known*'}).Count) {throw 'A discovery API/path already exists; do not overwrite or adopt it.'}
    $current=Get-Phase8PolicyText "$serviceId/apis/dbx-mcp/policies/policy"
    $candidate=Get-Content -Raw .\policies\dbx-mcp.xml
    Assert-Phase8PolicyDelta $current $candidate
    $digest=Get-Phase8PreservedDigest $groupId
    $sourceHash=Get-Phase8SourceHash
    $priorPlan=$null
    if($Mode -eq 'Apply') {
        $priorPlan=Get-Content -Raw $planPath | ConvertFrom-Json
        if($priorPlan.sourceHash -ne $sourceHash -or $priorPlan.preservedDigest -ne $digest) {throw 'Reviewed Phase 8 source or live baseline changed; run Plan and review a new preview.'}
    }
    $template=Join-Path $directory 'phase8-template.json'
    & az bicep build --file .\infra\phase8.bicep --outfile $template --only-show-errors
    if($LASTEXITCODE) {throw 'Phase 8 Bicep compilation failed.'}
    $arguments=@('--template-file',$template,'--parameters','prefix=advmcp')
    $validation=Invoke-AzJson -Arguments (@('deployment','group','validate')+$scope+$arguments)
    if($validation.error) {throw 'Phase 8 provider validation failed.'}
    $preview=Invoke-AzJson -Arguments (@('deployment','group','what-if')+$scope+$arguments+@('--mode','Incremental','--no-pretty-print'))
    $preview | ConvertTo-Json -Depth 100 | Set-Content (Join-Path $directory 'phase8-whatif.json')
    Assert-Phase8WhatIf $preview $serviceId
    @{stage='ReadyForApproval';apimResourceId=$serviceId;sourceHash=$sourceHash;preservedDigest=$digest;verifiedAtUtc=[DateTime]::UtcNow.ToString('o');
        change='Five metadata-only creates; one MCP policy discovery-variable/Bearer-challenge modification. No OBO, backend, Entra or network change.'} |
        ConvertTo-Json -Depth 8 | Set-Content $planPath
    Write-Host 'Phase 8 preview passed: exactly five metadata creates and one header-only MCP policy modification. No deployment approval inferred.'
    if($Mode -eq 'Plan') {return}
    $state=[pscustomobject]@{stage='deployment-started';apimResourceId=$serviceId;sourceHash=$sourceHash;preservedDigest=$digest}
    $state | ConvertTo-Json -Depth 12 | Set-Content $statePath
    $deployment=Invoke-AzJson -Arguments (@('deployment','group','create')+$scope+$arguments+@('--name','advmcp-phase8','--mode','Incremental'))
    if($deployment.properties.provisioningState -ne 'Succeeded') {throw 'Phase 8 deployment failed. Preserve state; no blind replay or automatic policy rollback.'}
    $state.stage='deployed-client-proof-pending'
    $state | ConvertTo-Json -Depth 12 | Set-Content $statePath
    & $PSCommandPath -Mode Verify -EnvironmentName $EnvironmentName -AzureConfigDirectory $env:AZURE_CONFIG_DIR
} finally {
    foreach($key in $keys) {
        if($null -eq $saved[$key]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
    Pop-Location
}
