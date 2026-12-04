#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')

function Get-Phase4Graph {
    param([Parameter(Mandatory)][string]$Path,[hashtable]$Query=@{})
    $guid='[a-fA-F0-9-]{36}'
    if ($Path -notmatch "^(me|policies/authorizationPolicy|users/$guid/transitiveMemberOf/microsoft\.graph\.directoryRole|applications(/$guid(/(federatedIdentityCredentials|owners))?)?|servicePrincipals(/$guid)?|oauth2PermissionGrants)$") {
        throw 'Refusing a Graph path outside the read-only Phase 4 inventory.'
    }
    $arguments=@('rest','--method','get','--url',"https://graph.microsoft.com/v1.0/$Path")
    if($Query.Count) {
        $arguments+='--url-parameters'
        foreach($key in $Query.Keys) { $arguments+="$key=$($Query[$key])" }
    }
    $response=Invoke-AzJson -Arguments $arguments
    if($response.PSObject.Properties['@odata.nextLink'] -and $response.'@odata.nextLink') {
        throw 'Phase 4 Graph inventory is paginated; stop rather than assume the check is complete.'
    }
    return $response
}

function Assert-Phase4Gate {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)]$Result)
    if($State.stage -ne 'phase3-complete' -or !$Result.passed -or $Result.route_fallback -or
        !$Result.identity.user_a_verified -or !$Result.identity.tenant_verified) {
        throw 'Phase 4 requires the persisted real-user Phase 3 Gate A, without an auth/route fallback.'
    }
    $expected=@(
        'https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/functions/adv_mcp_demo/sales',
        "https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/genie/$($State.genieSpaceId)"
    )
    if($Result.endpoints.Count -ne 2) { throw 'Both Gate A endpoints are required.' }
    foreach($url in $expected) {
        $endpoint=@($Result.endpoints | Where-Object url -eq $url)
        if($endpoint.Count -ne 1 -or !$endpoint[0].initialize.passed -or !$endpoint[0].tools_call.passed -or
            $endpoint[0].tools_list.count -lt 1) { throw 'Both Gate A endpoints must pass initialize, discovery and tools/call.' }
    }
}

function Test-Phase4ConsentAuthority {
    param([AllowEmptyCollection()][object[]]$Roles)
    $supported=@(
        '62e90394-69f5-4237-9190-012177145e10',
        'e8611ab8-c189-46e8-94e1-60213ab1f814',
        '9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c',
        '158c047a-c907-4556-b7ef-446551a6b5f7'
    )
    return @($Roles | Where-Object { $_.roleTemplateId -in $supported }).Count -gt 0
}

function Assert-Phase4Ready {
    param([Parameter(Mandatory)]$Plan)
    if($Plan.blockers.Count -or $Plan.status -ne 'ReadyForApproval') {
        throw "Phase 4 blocked before any directory write: $($Plan.blockers -join '; ')"
    }
}

function Assert-Phase4Identity {
    param([Parameter(Mandatory)]$Identity)
    $expected="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-$($env:PREFIX)-demo/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-$($env:PREFIX)-apim"
    if($Identity.id -ne $expected -or $Identity.tenantId -ne $env:AZURE_TENANT_ID -or
        $Identity.tags.demo -ne 'advantage-mcp' -or $Identity.tags.owner -ne $env:OWNER_TAG -or
        $Identity.principalId -notmatch '^[a-fA-F0-9-]{36}$' -or $Identity.clientId -notmatch '^[a-fA-F0-9-]{36}$') {
        throw 'APIM federation must use the exact existing tagged, same-tenant demo managed identity.'
    }
}

function Get-Phase4DatabricksScope {
    param([Parameter(Mandatory)]$Principal)
    if($Principal.appId -ne '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' -or !$Principal.accountEnabled) {
        throw 'The enabled Azure Databricks resource principal is required.'
    }
    $scopes=@($Principal.oauth2PermissionScopes | Where-Object { $_.value -eq 'user_impersonation' -and $_.isEnabled })
    if($scopes.Count -ne 1 -or $scopes[0].id -notmatch '^[a-fA-F0-9-]{36}$') { throw 'Expected exactly one enabled Databricks delegated user_impersonation scope.' }
    return $scopes[0].id
}

function Assert-Phase4Application {
    param([Parameter(Mandatory)]$Application,[ValidateSet('gateway','client')][string]$Kind,[Parameter(Mandatory)]$State,[switch]$Bootstrap)
    $app=$Application
    $expectedId=if($Kind -eq 'gateway'){$State.gatewayAppId}else{$State.clientAppId}
    $objectId=if($Kind -eq 'gateway'){$State.gatewayObjectId}else{$State.clientObjectId}
    if($app.id -ne $objectId -or $app.appId -ne $expectedId -or $app.displayName -ne "advmcp-dbx-mcp-$Kind" -or
        $app.uniqueName -ne "advmcp-dbx-mcp-$Kind" -or $app.signInAudience -ne 'AzureADMyOrg' -or
        'demo=advantage-mcp' -notin $app.tags -or "owner=$($env:OWNER_TAG)" -notin $app.tags -or
        @($app.passwordCredentials).Count -or @($app.keyCredentials).Count -or @($app.appRoles).Count -or
        @($app.web.redirectUris).Count -or @($app.spa.redirectUris).Count -or
        $app.web.implicitGrantSettings.enableAccessTokenIssuance -or $app.web.implicitGrantSettings.enableIdTokenIssuance) {
        throw "Unexpected $Kind app identity, tenancy, credentials, tags, redirects or app roles."
    }
    $required=@($app.requiredResourceAccess)
    $resource=if($Kind -eq 'gateway'){'2ff814a6-3304-4ab8-85cb-cd0e6f879c1d'}else{$State.gatewayAppId}
    $scope=if($Kind -eq 'gateway'){$State.databricksScopeId}else{$State.mcpScopeId}
    if($required.Count -ne 1 -or $required[0].resourceAppId -ne $resource -or
        @($required[0].resourceAccess).Count -ne 1 -or $required[0].resourceAccess[0].type -ne 'Scope' -or
        $required[0].resourceAccess[0].id -ne $scope) { throw "Unexpected $Kind delegated API permissions." }
    if($Kind -eq 'gateway') {
        $scopes=@($app.api.oauth2PermissionScopes)
        if($app.isFallbackPublicClient -eq $true -or @($app.publicClient.redirectUris).Count -or
            $app.api.requestedAccessTokenVersion -ne 2 -or $scopes.Count -ne 1 -or
            $scopes[0].id -ne $State.mcpScopeId -or $scopes[0].value -ne 'mcp.access' -or
            !$scopes[0].isEnabled -or $scopes[0].type -ne 'Admin') { throw 'Gateway v2 API/scope configuration differs from the approved design.' }
        $clients=@($app.api.preAuthorizedApplications)
        if($Bootstrap) {
            if(@($app.identifierUris).Count -or $clients.Count) { throw 'Bootstrap gateway already has configuration; stop for explicit partial-configuration recovery.' }
            return
        }
        if(@($app.identifierUris).Count -ne 1 -or $app.identifierUris[0] -ne "api://$expectedId") { throw 'Gateway identifier URI differs from the approved app ID.' }
        $expected=@('04b07795-8ddb-461a-bbee-02f9e1bf7b46',$State.clientAppId,$State.vscodeAppId)
        if($clients.Count -ne 3 -or @(Compare-Object $expected @($clients.appId)).Count) { throw 'Gateway must preauthorize only the three approved clients.' }
        foreach($client in $clients) {
            if(@($client.delegatedPermissionIds).Count -ne 1 -or $client.delegatedPermissionIds[0] -ne $State.mcpScopeId) { throw 'A preauthorized client has unexpected delegated permissions.' }
        }
    } elseif($app.isFallbackPublicClient -ne $true -or @($app.publicClient.redirectUris).Count -ne 1 -or
        $app.publicClient.redirectUris[0] -ne 'http://localhost' -or @($app.identifierUris).Count -or
        @($app.api.oauth2PermissionScopes).Count) { throw 'Demo client must be a localhost/device-code public client, not another API.' }
}

function Assert-Phase4Federation {
    param([Parameter(Mandatory)]$Credential,[Parameter(Mandatory)]$State)
    if($Credential.name -ne 'advmcp-apim-managed-identity' -or
        $Credential.issuer -cne "https://login.microsoftonline.com/$($State.tenantId)/v2.0" -or
        $Credential.subject -cne $State.managedIdentityPrincipalId -or
        @($Credential.audiences).Count -ne 1 -or $Credential.audiences[0] -cne 'api://AzureADTokenExchange') {
        throw 'Federation must trust the exact managed-identity principal ID, tenant v2 issuer and token-exchange audience.'
    }
}

function Assert-Phase4Consent {
    param([Parameter(Mandatory)]$Grant,[string]$ClientId,[string]$ResourceId,[string]$Scope)
    if($Grant.clientId -ne $ClientId -or $Grant.resourceId -ne $ResourceId -or
        $Grant.consentType -ne 'AllPrincipals' -or $Grant.principalId -or $Grant.scope -cne $Scope) {
        throw 'Delegated admin consent differs from the exact approved client/resource/scope.'
    }
}

function Test-Phase4Configuration {
    param([Parameter(Mandatory)]$State,[switch]$Bootstrap)
    if($State.tenantId -ne $env:AZURE_TENANT_ID -or $State.subscriptionId -ne $env:AZURE_SUBSCRIPTION_ID) { throw 'Saved Phase 4 targets differ from the current context.' }
    foreach($kind in @('gateway','client')) {
        $objectId=if($kind -eq 'gateway'){$State.gatewayObjectId}else{$State.clientObjectId}
        $principalId=if($kind -eq 'gateway'){$State.gatewayPrincipalId}else{$State.clientPrincipalId}
        $app=Get-Phase4Graph -Path "applications/$objectId" -Query @{'$select'='id,appId,displayName,uniqueName,signInAudience,tags,passwordCredentials,keyCredentials,appRoles,web,spa,publicClient,requiredResourceAccess,api,identifierUris,isFallbackPublicClient'}
        Assert-Phase4Application -Application $app -Kind $kind -State $State -Bootstrap:$Bootstrap
        $owners=Get-Phase4Graph -Path "applications/$objectId/owners"
        if($State.operatorObjectId -notin @($owners.value | ForEach-Object id)) { throw "Expected $kind application owner is missing." }
        $principal=Get-Phase4Graph -Path "servicePrincipals/$principalId"
        if($principal.appId -ne $app.appId -or !$principal.accountEnabled -or $principal.appRoleAssignmentRequired -or
            $principal.appOwnerOrganizationId -ne $State.tenantId -or 'demo=advantage-mcp' -notin $principal.tags -or
            "owner=$($env:OWNER_TAG)" -notin $principal.tags -or @($principal.passwordCredentials).Count -or @($principal.keyCredentials).Count) {
            throw "Unexpected $kind service principal."
        }
        $grants=Get-Phase4Graph -Path 'oauth2PermissionGrants' -Query @{'$filter'="clientId eq '$principalId'"}
        if($Bootstrap) {
            if(@($grants.value).Count) { throw 'Bootstrap principal already has delegated grants; stop for explicit recovery.' }
            continue
        }
        if(@($grants.value).Count -ne 1) { throw "Expected exactly one $kind delegated admin grant." }
        if($kind -eq 'gateway') { Assert-Phase4Consent $grants.value[0] $principalId $State.databricksPrincipalId 'user_impersonation' }
        else { Assert-Phase4Consent $grants.value[0] $principalId $State.gatewayPrincipalId 'mcp.access' }
    }
    $credentials=Get-Phase4Graph -Path "applications/$($State.gatewayObjectId)/federatedIdentityCredentials"
    if($Bootstrap) {
        if(@($credentials.value).Count) { throw 'Bootstrap gateway already has federation credentials; stop for explicit recovery.' }
        Write-Host 'Saved bootstrap app/principal identities, permissions, ownership and absence of configuration verified.'
        return
    }
    if(@($credentials.value).Count -ne 1) { throw 'Expected exactly one gateway federation credential.' }
    Assert-Phase4Federation $credentials.value[0] $State
    Write-Host 'Phase 4 Graph read-back passed: two apps/principals, v2 scope, exact preauthorization/federation, public client and two scoped admin grants; no app secrets.'
}
