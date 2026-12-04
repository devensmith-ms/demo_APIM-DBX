#requires -Version 7.0
param([string]$TemplatePath)
. (Join-Path $PSScriptRoot '..\scripts\Phase4.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try { & $Action } catch {
        if($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase4.ps1') -Mode Apply } 'requires -Approve'
Assert-Throws { Get-Phase4Graph -Path 'applications/other/addPassword' } 'outside the read-only'
Assert-Throws { Get-Phase4Graph -Path 'https://other.invalid/me' } 'outside the read-only'
if(Test-Phase4ConsentAuthority @([pscustomobject]@{roleTemplateId='f2ef992c-3afb-46b9-b7cf-a126ee74c451'})) { throw 'Global Reader cannot authorize admin consent.' }
if(Test-Phase4ConsentAuthority @()) { throw 'Missing active directory roles must not authorize consent.' }
if(!(Test-Phase4ConsentAuthority @([pscustomobject]@{roleTemplateId='9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c'}))) { throw 'An active Application Administrator should satisfy the consent-role check.' }
Assert-Throws { Assert-Phase4Ready ([pscustomobject]@{status='Blocked';blockers=@('missing consent role')}) } 'before any directory write'
$state=[pscustomobject]@{
    tenantId='00000000-0000-0000-0000-000000000001';managedIdentityPrincipalId='00000000-0000-0000-0000-000000000002'
    managedIdentityClientId='00000000-0000-0000-0000-000000000003';gatewayAppId='00000000-0000-0000-0000-000000000004'
    gatewayObjectId='00000000-0000-0000-0000-000000000005';gatewayPrincipalId='00000000-0000-0000-0000-000000000006'
    clientAppId='00000000-0000-0000-0000-000000000007';mcpScopeId='00000000-0000-0000-0000-000000000008'
    databricksScopeId='00000000-0000-0000-0000-000000000009';vscodeAppId='aebc6443-996d-45c2-90f0-388ff96faa56'
}
$federation=[pscustomobject]@{
    name='advmcp-apim-managed-identity';issuer="https://login.microsoftonline.com/$($state.tenantId)/v2.0"
    subject=$state.managedIdentityPrincipalId;audiences=@('api://AzureADTokenExchange')
}
Assert-Phase4Federation $federation $state
$federation.subject=$state.managedIdentityClientId
Assert-Throws { Assert-Phase4Federation $federation $state } 'principal ID'
$federation.subject=$state.managedIdentityPrincipalId
$federation.audiences+= 'other-audience'
Assert-Throws { Assert-Phase4Federation $federation $state } 'principal ID'
$grant=[pscustomobject]@{clientId='client-sp';resourceId='resource-sp';consentType='AllPrincipals';principalId=$null;scope='mcp.access'}
Assert-Phase4Consent $grant 'client-sp' 'resource-sp' 'mcp.access'
$grant.scope='mcp.access other.scope'
Assert-Throws { Assert-Phase4Consent $grant 'client-sp' 'resource-sp' 'mcp.access' } 'exact approved'
$grant.scope='mcp.access';$grant.clientId=$state.clientAppId
Assert-Throws { Assert-Phase4Consent $grant 'client-sp' 'resource-sp' 'mcp.access' } 'exact approved'
$oldOwner=$env:OWNER_TAG
try {
    $env:OWNER_TAG='test-owner'
    $app=@{
        id=$state.gatewayObjectId;appId=$state.gatewayAppId;displayName='advmcp-dbx-mcp-gateway';uniqueName='advmcp-dbx-mcp-gateway'
        signInAudience='AzureADMyOrg';tags=@('demo=advantage-mcp','owner=test-owner');passwordCredentials=@();keyCredentials=@();appRoles=@()
        web=@{redirectUris=@();implicitGrantSettings=@{enableAccessTokenIssuance=$false;enableIdTokenIssuance=$false}}
        spa=@{redirectUris=@()};publicClient=@{redirectUris=@()};isFallbackPublicClient=$false;identifierUris=@("api://$($state.gatewayAppId)")
        requiredResourceAccess=@(@{resourceAppId='2ff814a6-3304-4ab8-85cb-cd0e6f879c1d';resourceAccess=@(@{id=$state.databricksScopeId;type='Scope'})})
        api=@{requestedAccessTokenVersion=2;oauth2PermissionScopes=@(@{id=$state.mcpScopeId;value='mcp.access';isEnabled=$true;type='Admin'})
            preAuthorizedApplications=@('04b07795-8ddb-461a-bbee-02f9e1bf7b46',$state.clientAppId,$state.vscodeAppId | ForEach-Object {@{appId=$_;delegatedPermissionIds=@($state.mcpScopeId)}})}
    } | ConvertTo-Json -Depth 15 | ConvertFrom-Json
    Assert-Phase4Application $app 'gateway' $state
    $app.requiredResourceAccess[0].resourceAccess[0].type='Role'
    Assert-Throws { Assert-Phase4Application $app 'gateway' $state } 'delegated API permissions'
    $app.requiredResourceAccess[0].resourceAccess[0].type='Scope'
    $app.api.requestedAccessTokenVersion=1
    Assert-Throws { Assert-Phase4Application $app 'gateway' $state } 'v2 API'
    $app.api.requestedAccessTokenVersion=2
    $app.api.preAuthorizedApplications[0].delegatedPermissionIds+= 'another-scope'
    Assert-Throws { Assert-Phase4Application $app 'gateway' $state } 'unexpected delegated'
    $app.api.preAuthorizedApplications=@()
    $app.identifierUris=@()
    Assert-Phase4Application $app 'gateway' $state -Bootstrap
    $app.identifierUris=@('api://unexpected-app')
    Assert-Throws { Assert-Phase4Application $app 'gateway' $state -Bootstrap } 'already has configuration'
} finally { $env:OWNER_TAG=$oldOwner }
$gateState=[pscustomobject]@{stage='phase3-complete';genieSpaceId='test-space'}
$gate=[pscustomobject]@{
    passed=$true;route_fallback=$false;identity=[pscustomobject]@{user_a_verified=$true;tenant_verified=$true}
    endpoints=@(
        'https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/functions/adv_mcp_demo/sales',
        'https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/genie/test-space' |
        ForEach-Object {[pscustomobject]@{url=$_;initialize=[pscustomobject]@{passed=$true};tools_list=[pscustomobject]@{count=1};tools_call=[pscustomobject]@{passed=$true}}}
    )
}
Assert-Phase4Gate $gateState $gate
$gate.route_fallback=$true
Assert-Throws { Assert-Phase4Gate $gateState $gate } 'real-user Phase 3 Gate A'

if($TemplatePath) {
    $template=Get-Content -Raw $TemplatePath | ConvertFrom-Json
    if(@($template.resources).Count -ne 2 -or @($template.resources | Where-Object type -ne 'Microsoft.Resources/deployments').Count) { throw 'Phase 4 may orchestrate only its two Graph modules.' }
    $apps=$template.resources[0].properties.template.resources
    $config=$template.resources[1].properties.template.resources
    if(@($apps.PSObject.Properties).Count -ne 4 -or @($config.PSObject.Properties).Count -ne 4) { throw 'Unexpected Graph resource count.' }
    $all=@($apps.PSObject.Properties | ForEach-Object Value)+@($config.PSObject.Properties | ForEach-Object Value)
    if(@($all | Where-Object {$_.type -notin @('Microsoft.Graph/applications@v1.0','Microsoft.Graph/servicePrincipals@v1.0','Microsoft.Graph/applications/federatedIdentityCredentials@v1.0','Microsoft.Graph/oauth2PermissionGrants@v1.0')}).Count) { throw 'Unexpected non-Phase-4 Graph resource.' }
    $json=$all | ConvertTo-Json -Depth 50
    if($json -match '"(passwordCredentials|keyCredentials|appRoles)"') { throw 'Phase 4 must not define secrets, certificates or application roles.' }
    if($apps.gateway.properties.requiredResourceAccess[0].resourceAccess[0].type -ne 'Scope' -or
        $apps.client.properties.requiredResourceAccess[0].resourceAccess[0].type -ne 'Scope') { throw 'Only delegated API permissions are allowed.' }
    if($config.'gateway::federation'.properties.subject -ne "[parameters('managedIdentityPrincipalId')]" -or
        $config.'gateway::federation'.properties.audiences[0] -ne 'api://AzureADTokenExchange') { throw 'Federation must bind to the UAMI principal, not its client ID.' }
    if($config.'gateway::federation'.properties.name -notmatch '/') { throw 'Graph federation resource keys require a parent/child name even for nested Bicep resources.' }
    if($config.databricksConsent.properties.scope -ne 'user_impersonation' -or $config.gatewayConsent.properties.scope -ne 'mcp.access' -or
        $config.databricksConsent.properties.clientId -ne "[parameters('gatewayPrincipalId')]" -or
        $config.gatewayConsent.properties.resourceId -ne "[parameters('gatewayPrincipalId')]") { throw 'Admin consent must use service-principal object IDs and exactly the two approved scopes.' }
}
function Invoke-AzJson {
    param([string[]]$Arguments)
    if($Arguments[2] -ne 'get') { throw 'Graph inventory attempted a write.' }
    [pscustomobject]@{'@odata.nextLink'='https://graph.microsoft.com/v1.0/applications?$skiptoken=more';value=@()}
}
Assert-Throws { Get-Phase4Graph -Path 'applications' } 'paginated'
Write-Host 'Passed: approval/read-only boundaries, active-role gate, real Gate A prerequisite, exact federation principal, v2/delegated-only app permissions, scoped admin consent and Graph template isolation.'
