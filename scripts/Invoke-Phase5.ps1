#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply','Verify','Gate')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [string]$AzureConfigDirectory,
    [switch]$PrivateWorkspace,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase5.Common.ps1')
if($PrivateWorkspace -and $Mode -ne 'Verify') { throw '-PrivateWorkspace is only for explicit post-lockdown verification, never initial provisioning.' }
if($Mode -eq 'Apply' -and !$Approve) { throw 'Phase 5 Apply requires -Approve after review and a fresh go; classic APIM Developer is billable.' }
if(!$AzureConfigDirectory) { throw 'Supply the explicitly isolated operator AzureConfigDirectory.' }
$root=Split-Path $PSScriptRoot
$keys=@('AZURE_SUBSCRIPTION_ID','AZURE_TENANT_ID','AZURE_LOCATION','AZURE_ENV_NAME','PREFIX','OWNER_TAG','AZURE_CONFIG_DIR')
$saved=@{}
foreach($key in $keys) { $saved[$key]=[Environment]::GetEnvironmentVariable($key) }
Push-Location $root
try {
    $values=& azd env get-values --environment $EnvironmentName --output json
    if($LASTEXITCODE) { throw 'Cannot load the azd environment.' }
    $values=$values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach($key in $keys[0..5]) {
        if(!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) { throw "Missing $key in the azd environment." }
        [Environment]::SetEnvironmentVariable($key,$values[$key])
    }
    $env:AZURE_CONFIG_DIR=(Resolve-Path -LiteralPath $AzureConfigDirectory).Path
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) { throw 'Do not use the shared/default Azure profile.' }
    Assert-Phase1Context
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne $env:AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $env:AZURE_TENANT_ID -or $account.user.type -ne 'user') { throw 'The isolated operator context differs from the approved subscription/tenant.' }
    $directory=".\.azure\$EnvironmentName"
    $phase4=Get-Content -Raw "$directory\phase4-state.json" | ConvertFrom-Json
    if($phase4.stage -ne 'phase4-complete') { throw 'Verified Phase 4 is required before APIM spend.' }
    Assert-Phase4Gate (Get-Content -Raw "$directory\phase3-state.json" | ConvertFrom-Json) (Get-Content -Raw "$directory\gate-a-result.json" | ConvertFrom-Json)
    $scope=@('--resource-group','rg-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $groupId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $identity=Invoke-AzJson -Arguments (@('identity','show','--name','id-advmcp-apim')+$scope)
    Assert-Phase4Identity $identity
    if($identity.clientId -ne $phase4.managedIdentityClientId -or $identity.principalId -ne $phase4.managedIdentityPrincipalId) { throw 'The approved federation identity changed.' }
    Test-Phase4Configuration $phase4
    $statePath="$directory\phase5-state.json"
    if($Mode -eq 'Gate') {
        $python=Join-Path $root '.azure\gate-a-venv\Scripts\python.exe'
        if(!(Test-Path $python)) { throw 'The verified Gate A x64 SDK environment is required.' }
        & $python (Join-Path $root 'tests\gate5.py') --environment $EnvironmentName
        if($LASTEXITCODE) { throw 'Actual user-A gateway OBO/MCP failed. Preserve the sanitized gate5 result; no fallback or Phase 6.' }
        return
    }
    if($Mode -eq 'Verify') {
        $state=Get-Content -Raw $statePath | ConvertFrom-Json
        Test-Phase5Configuration $state $identity $phase4
        $expectedAccess=if($PrivateWorkspace){'Disabled'}else{'Enabled'}
        & (Join-Path $PSScriptRoot 'Test-Phase2.ps1') -ExpectedPublicNetworkAccess $expectedAccess
        $response=Invoke-WebRequest -Uri "$($state.apiUrl)/functions/adv_mcp_demo/sales" -Method Post -Body '{}' -ContentType 'application/json' -MaximumRedirection 0 -SkipHttpErrorCheck -TimeoutSec 60
        if($response.StatusCode -ne 401 -or !$response.Headers['WWW-Authenticate']) { throw 'Unauthenticated gateway requests must return 401 with a Bearer challenge.' }
        if($state.stage -ne 'phase5-complete') { $state.stage='configuration-verified-obo-pending' }
        $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
        Write-Warning 'Configuration/private DNS/unauthenticated checks passed; actual user-A gateway OBO and MCP tests are still required. Do not start Phase 6.'
        return
    }
    if(Test-Path $statePath) { throw 'Saved Phase 5 state exists. Use Verify or explicit partial-deployment recovery, never a blind initial-create replay.' }
    $inventory=@(Invoke-AzJson -Arguments (@('resource','list','--resource-type','Microsoft.ApiManagement/service')+$scope))
    if($inventory.Count) { throw 'An APIM service already exists in the target group; do not overwrite or duplicate it.' }
    $publisher=if($values.ContainsKey('APIM_PUBLISHER_EMAIL')){$values.APIM_PUBLISHER_EMAIL}else{''}
    Assert-Phase5Publisher $publisher
    $group=Invoke-AzJson -Arguments (@('group','show')+$scope)
    if($group.location -ne 'eastus' -or $group.tags.demo -ne 'advantage-mcp' -or $group.tags.owner -ne $env:OWNER_TAG) { throw 'Target RG differs from the approved demo.' }
    $subnet=Invoke-AzJson -Arguments (@('network','vnet','subnet','show','--vnet-name','vnet-advmcp-hub','--name','snet-apim')+$scope)
    if($subnet.addressPrefix -ne '10.40.0.0/24' -or @($subnet.delegations).Count -or
        $subnet.networkSecurityGroup.id -ne "$groupId/providers/Microsoft.Network/networkSecurityGroups/nsg-advmcp-apim" -or
        ($subnet.PSObject.Properties['ipConfigurations'] -and @($subnet.ipConfigurations).Count)) { throw 'APIM requires the exact unused, undelegated subnet with its approved NSG.' }
    $availability=Invoke-AzJson -Arguments @('apim','check-name','--name','apim-advmcp-demo','--subscription',$env:AZURE_SUBSCRIPTION_ID)
    if(!$availability.nameAvailable) { throw 'The approved APIM name is unavailable. Stop for a reviewed name change.' }
    Assert-Phase5Policy (Get-Content -Raw .\policies\dbx-mcp.xml)
    $parameters=@{
        prefix=$env:PREFIX;location=$env:AZURE_LOCATION;owner=$env:OWNER_TAG;publisherEmail=$publisher
        gatewayAppId=$phase4.gatewayAppId;demoClientAppId=$phase4.clientAppId;vscodeClientAppId=$phase4.vscodeAppId;managedIdentityClientId=$identity.clientId
    }
    $parameterValues=@{}
    foreach($key in $parameters.Keys) { $parameterValues[$key]=@{value=$parameters[$key]} }
    $parameterFile="$directory\phase5-parameters.json"
    @{parameters=$parameterValues} | ConvertTo-Json -Depth 8 | Set-Content $parameterFile
    $template="$directory\phase5-template.json"
    & az bicep build --file .\infra\phase5.bicep --outfile $template --only-show-errors
    if($LASTEXITCODE) { throw 'Phase 5 Bicep compilation failed.' }
    $arguments=@('--template-file',$template,'--parameters',"@$parameterFile")
    $validation=Invoke-AzJson -Arguments (@('deployment','group','validate')+$scope+$arguments)
    if($validation.error) { throw 'Phase 5 provider validation failed.' }
    $preview=Invoke-AzJson -Arguments (@('deployment','group','what-if')+$scope+$arguments+@('--mode','Incremental','--no-pretty-print'))
    $preview | ConvertTo-Json -Depth 100 | Set-Content "$directory\phase5-whatif.json"
    Assert-Phase5WhatIf $preview $groupId
    Write-Host 'Phase 5 preview: sixteen exact APIM creates, zero edits/deletes. Review ignored phase5-whatif.json.'
    if($Mode -eq 'Plan') { return }
    $state=@{
        stage='deployment-started';apimResourceId="$groupId/providers/Microsoft.ApiManagement/service/apim-advmcp-demo"
        apiUrl='https://apim-advmcp-demo.azure-api.net/dbx-mcp';subnetId=$subnet.id
        tenantId=$env:AZURE_TENANT_ID;gatewayAppId=$phase4.gatewayAppId;demoClientAppId=$phase4.clientAppId
    }
    $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
    $deployment=Invoke-AzJson -Arguments (@('deployment','group','create')+$scope+$arguments+@('--name','advmcp-phase5','--mode','Incremental'))
    if($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Phase 5 provisioning failed. Preserve partial state; do not replay initial-create.' }
    $state.stage='deployed-verification-pending'
    $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
    & (Join-Path $PSScriptRoot 'Invoke-Phase5.ps1') -Mode Verify -EnvironmentName $EnvironmentName -AzureConfigDirectory $env:AZURE_CONFIG_DIR
    & (Join-Path $PSScriptRoot 'Invoke-Phase5.ps1') -Mode Gate -EnvironmentName $EnvironmentName -AzureConfigDirectory $env:AZURE_CONFIG_DIR
} finally {
    foreach($key in $keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
    Pop-Location
}
