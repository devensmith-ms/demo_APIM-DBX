#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply','Verify')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [string]$AzureConfigDirectory,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase4.Common.ps1')
if($Mode -eq 'Apply' -and !$Approve) { throw 'Phase 4 Apply requires -Approve after review and a fresh go for the directory objects/admin consent.' }
if(!$AzureConfigDirectory) { throw 'Use an explicitly isolated operator AzureConfigDirectory; never switch the shared profile.' }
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
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {
        throw 'Phase 4 requires a separate operator profile, not the shared/default Azure profile.'
    }
    Assert-Phase1Context
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne $env:AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $env:AZURE_TENANT_ID -or $account.user.type -ne 'user') { throw 'The isolated operator must be a user in the confirmed demo subscription/tenant.' }
    $cloud=Invoke-AzJson -Arguments @('cloud','show')
    if($cloud.name -ne 'AzureCloud') { throw 'The approved federation/client configuration targets Azure public cloud only.' }
    $directory=".\.azure\$EnvironmentName"
    $phase3=Get-Content -Raw "$directory\phase3-state.json" | ConvertFrom-Json
    $gate=Get-Content -Raw "$directory\gate-a-result.json" | ConvertFrom-Json
    Assert-Phase4Gate $phase3 $gate
    $group="rg-$($env:PREFIX)-demo"
    $scope=@('--resource-group',$group,'--subscription',$env:AZURE_SUBSCRIPTION_ID)
    $resourceGroup=Invoke-AzJson -Arguments (@('group','show')+$scope)
    if($resourceGroup.location -ne $env:AZURE_LOCATION -or $resourceGroup.tags.demo -ne 'advantage-mcp' -or
        $resourceGroup.tags.owner -ne $env:OWNER_TAG) { throw 'The target group differs from the approved demo.' }
    $identity=Invoke-AzJson -Arguments (@('identity','show','--name',"id-$($env:PREFIX)-apim")+$scope)
    Assert-Phase4Identity $identity
    $statePath="$directory\phase4-state.json"
    if($Mode -eq 'Verify') {
        $state=Get-Content -Raw $statePath | ConvertFrom-Json
        if($state.stage -notin @('deployed-verification-pending','phase4-complete')) { throw 'Phase 4 deployment is partial. Inspect the saved deployment before explicit recovery; do not replay Apply or assume app IDs exist.' }
        if($state.managedIdentityPrincipalId -ne $identity.principalId) { throw 'The saved federation identity changed.' }
        Test-Phase4Configuration $state
        $state.stage='phase4-complete'
        $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
        return
    }
    if(Test-Path $statePath) { throw 'Phase 4 has saved deployment state. Use Verify or an explicit partial-deployment recovery, not an implicit replay.' }
    foreach($kind in @('gateway','client')) {
        $name="$($env:PREFIX)-dbx-mcp-$kind"
        foreach($property in @('displayName','uniqueName')) {
            $apps=Get-Phase4Graph -Path 'applications' -Query @{'$filter'="$property eq '$name'";'$select'='id,appId,displayName,uniqueName'}
            if(@($apps.value).Count) { throw "A matching $kind application already exists. Stop rather than adopt/overwrite it." }
        }
        $principals=Get-Phase4Graph -Path 'servicePrincipals' -Query @{'$filter'="displayName eq '$name'";'$select'='id,appId'}
        if(@($principals.value).Count) { throw "A matching $kind enterprise application exists; explicit recovery is required." }
    }
    $me=Get-Phase4Graph -Path 'me' -Query @{'$select'='id'}
    $roles=Get-Phase4Graph -Path "users/$($me.id)/transitiveMemberOf/microsoft.graph.directoryRole" -Query @{'$select'='displayName,roleTemplateId'}
    $policy=Get-Phase4Graph -Path 'policies/authorizationPolicy'
    $databricks=Get-Phase4Graph -Path 'servicePrincipals' -Query @{'$filter'="appId eq '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d'"}
    if(@($databricks.value).Count -ne 1) { throw 'Expected exactly one existing Azure Databricks resource principal.' }
    $databricksScope=Get-Phase4DatabricksScope $databricks.value[0]
    $blockers=@()
    if(!(Test-Phase4ConsentAuthority @($roles.value))) {
        $blockers+='The operator has no supported active tenant-wide admin-consent role. Use an authorized Cloud Application Administrator/Application Administrator (or approved higher role); custom/scoped roles require explicit review. No automatic elevation.'
    }
    if(!$policy.defaultUserRolePermissions.allowedToCreateApps -and !(Test-Phase4ConsentAuthority @($roles.value))) { $blockers+='Default app creation is disabled for this operator.' }
    $parameters=@{
        prefix=$env:PREFIX;tenantId=$env:AZURE_TENANT_ID;owner=$env:OWNER_TAG;operatorObjectId=$me.id
        managedIdentityPrincipalId=$identity.principalId;databricksPrincipalId=$databricks.value[0].id
        databricksScopeId=$databricksScope;vscodeClientId='aebc6443-996d-45c2-90f0-388ff96faa56'
    }
    $parameterFile="$directory\phase4-parameters.json"
    $parameterValues=@{}
    foreach($key in $parameters.Keys) { $parameterValues[$key]=@{value=$parameters[$key]} }
    @{parameters=$parameterValues} | ConvertTo-Json -Depth 8 | Set-Content $parameterFile
    $template="$directory\phase4-template.json"
    & az bicep build --file .\infra\phase4.bicep --outfile $template --only-show-errors
    if($LASTEXITCODE) { throw 'Microsoft Graph Bicep compilation failed; no directory write allowed.' }
    $validation=Invoke-AzJson -Arguments (@('deployment','group','validate')+$scope+@('--template-file',$template,'--parameters',"@$parameterFile",'--validation-level','Template'))
    if($validation.error) { throw 'Phase 4 template validation failed.' }
    $plan=@{
        status=if($blockers.Count){'Blocked'}else{'ReadyForApproval'};blockers=$blockers
        tenantId=$env:AZURE_TENANT_ID;subscriptionId=$env:AZURE_SUBSCRIPTION_ID
        parameters=$parameters;activeRoles=@($roles.value | ForEach-Object displayName);templateValidation='Passed (template only; not a Graph permission/write test)'
        changes=@('Create two single-tenant app registrations and their two enterprise applications',
            'Expose v2 api://<gatewayAppId>/mcp.access; preauthorize Azure CLI, demo client and VS Code',
            'Configure one FIC trusting only the existing APIM UAMI principal',
            'Grant gateway -> AzureDatabricks user_impersonation (AllPrincipals)',
            'Grant demo client -> gateway mcp.access (AllPrincipals)')
        exclusions=@('No secrets, certificates, application permissions or directory-role changes',
            'No APIM, managed-identity attachment, Key Vault, Databricks/network or public-ingress changes')
        whatIf='Microsoft Graph Bicep does not support what-if. This is a GET-only inventory plus compiled/template-validated change plan.'
        obo='Credential settings only; actual APIM managed-identity assertion/OBO exchange is untested until Phase 5.'
    }
    $plan | ConvertTo-Json -Depth 15 | Set-Content "$directory\phase4-plan.json"
    Write-Host "Phase 4 plan: two apps, two enterprise applications, one FIC, two delegated admin grants. Status: $($plan.status)."
    Assert-Phase4Ready $plan
    if($Mode -eq 'Plan') { Write-Host "Review ignored $directory\phase4-plan.json; no directory or Azure resource changes made."; return }
    $deploymentName="$($env:PREFIX)-phase4"
    @{stage='deployment-started';deploymentName=$deploymentName;tenantId=$env:AZURE_TENANT_ID} |
        ConvertTo-Json | Set-Content $statePath
    $deployment=Invoke-AzJson -Arguments (@('deployment','group','create')+$scope+
        @('--name',$deploymentName,'--template-file',$template,'--parameters',"@$parameterFile",'--mode','Incremental'))
    if($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Phase 4 deployment failed; preserve partial objects and inspect the saved deployment before explicit recovery.' }
    $state=@{
        stage='deployed-verification-pending';tenantId=$env:AZURE_TENANT_ID;subscriptionId=$env:AZURE_SUBSCRIPTION_ID
        managedIdentityPrincipalId=$identity.principalId;managedIdentityClientId=$identity.clientId
        operatorObjectId=$me.id;databricksPrincipalId=$databricks.value[0].id;databricksScopeId=$databricksScope
    }
    foreach($property in $deployment.properties.outputs.PSObject.Properties) { $state[$property.Name]=$property.Value.value }
    $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
    Test-Phase4Configuration ([pscustomobject]$state)
    $state.stage='phase4-complete'
    $state | ConvertTo-Json -Depth 10 | Set-Content $statePath
    Write-Host "Phase 4 complete: gateway $($state.gatewayAppId), demo client $($state.clientAppId). STOP before Phase 5/APIM spend."
} finally {
    foreach($key in $keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
    Pop-Location
}
