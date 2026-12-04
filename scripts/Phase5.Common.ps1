#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase4.Common.ps1')

function Assert-Phase5Publisher {
    param([string]$Email)
    if($Email -notmatch '^[A-Za-z0-9._+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' -or $Email -match '\.invalid$') {
        throw 'Missing/invalid APIM_PUBLISHER_EMAIL. Supply the actual publisher contact in ignored azd configuration; do not infer it from the owner.'
    }
}

function Assert-Phase5Policy {
    param([Parameter(Mandatory)][string]$Text)
    $document=[xml]$Text
    if($document.DocumentElement.Name -ne 'policies' -or
        ($document.policies.ChildNodes | Where-Object NodeType -eq Element | ForEach-Object Name) -join ',' -ne 'inbound,backend,outbound,on-error') { throw 'Unexpected APIM policy sections.' }
    if($Text -match '(?i)context\.(Response|Request)\.Body|log-to-eventhub|cache-(lookup|store)\s|validate-content|client_secret|grant_type=client_credentials') {
        throw 'Policy must not consume/log/cache MCP bodies or use a shared-client credential.'
    }
    $forward=@($document.SelectNodes('//forward-request'))
    if($forward.Count -ne 1 -or $forward[0].'buffer-response' -ne 'false' -or
        $forward[0].'follow-redirects' -ne 'false' -or $forward[0].'buffer-request-body' -ne 'false') { throw 'Exactly one unbuffered, non-redirecting forward request is required.' }
    $capture=$document.SelectSingleNode('/policies/inbound/set-variable[@name="userAssertion"]')
    $mi=$document.SelectSingleNode('//authentication-managed-identity')
    if(!$capture -or !$mi -or $capture.value -notlike '*Authorization*' -or
        $Text.IndexOf('name="userAssertion"') -gt $Text.IndexOf('<authentication-managed-identity') -or
        $mi.resource -ne 'api://AzureADTokenExchange' -or $mi.'client-id' -ne '{{obo-mi-client-id}}' -or $mi.'ignore-error' -ne 'false') { throw 'Capture the caller before requesting the exact managed-identity assertion.' }
    foreach($trace in $document.SelectNodes('//trace')) {
        if($trace.OuterXml -match '(?i)Body|dbxToken|ficAssertion|userAssertion|Authorization|LastError\.Message') { throw 'Trace contains sensitive token or body context.' }
    }
    $validator=$document.SelectSingleNode('/policies/inbound/validate-azure-ad-token')
    if(!$validator -or $validator.'tenant-id' -ne '{{tenant-id}}' -or $validator.'header-name' -ne 'Authorization' -or
        @($validator.SelectNodes('client-application-ids/application-id')).Count -ne 3 -or
        $validator.SelectSingleNode('required-claims/claim[@name="scp"]/value').InnerText -ne 'mcp.access' -or
        $validator.SelectSingleNode('required-claims/claim[@name="ver"]/value').InnerText -ne '2.0' -or
        $Text.IndexOf('<validate-azure-ad-token') -gt $Text.IndexOf('<cache-lookup-value')) { throw 'Caller tenant/client/audience/delegated-scope validation is required before cache lookup.' }
    if(@(Compare-Object @('{{demo-client-app-id}}','{{vscode-client-app-id}}','04b07795-8ddb-461a-bbee-02f9e1bf7b46') @($validator.SelectNodes('client-application-ids/application-id') | ForEach-Object InnerText)).Count -or
        @(Compare-Object @('{{gateway-app-id}}','api://{{gateway-app-id}}') @($validator.SelectNodes('audiences/audience') | ForEach-Object InnerText)).Count) { throw 'Unexpected caller applications or token audiences.' }
    $key=$document.SelectSingleNode('/policies/inbound/set-variable[@name="cacheKey"]').value
    $duration=$document.SelectSingleNode('//set-variable[@name="cacheSeconds"]').value
    if($key -notlike '*{{tenant-id}}*{{gateway-app-id}}*userOid*' -or
        $duration -notlike '*Math.Min(2700*' -or $duration -notlike '*ExpirationTime*DateTime.UtcNow*60*') { throw 'Token caching must be per tenant/app/user and bounded by 45 minutes and token expiry.' }
    $body=$document.SelectSingleNode('//send-request/set-body').InnerText
    if($body -notlike '*on_behalf_of*' -or $body -notlike '*UrlEncode*ficAssertion*' -or $body -notlike '*UrlEncode*userAssertion*') { throw 'OBO requires the preserved caller and URI-encoded assertions.' }
    if($document.SelectSingleNode('/policies/inbound/set-backend-service').'backend-id' -ne 'dbx-mcp-private' -or
        !$document.SelectSingleNode('//set-header[@name="WWW-Authenticate"]')) { throw 'Pinned backend and explicit Bearer challenges are required.' }
}

function Get-Phase5ExpectedResourceIds {
    param([Parameter(Mandatory)][string]$GroupId)
    $service="$GroupId/providers/Microsoft.ApiManagement/service/apim-advmcp-demo"
    $service
    foreach($name in @('tenant-id','gateway-app-id','demo-client-app-id','vscode-client-app-id','obo-mi-client-id','dbx-resource-id')) { "$service/namedValues/$name" }
    "$service/backends/dbx-mcp-private"
    "$service/apis/dbx-mcp"
    foreach($method in @('get','post','delete')) { "$service/apis/dbx-mcp/operations/$method" }
    "$service/apis/dbx-mcp/policies/policy"
    "$service/loggers/appinsights"
    "$service/diagnostics/applicationinsights"
    "$service/apis/dbx-mcp/diagnostics/applicationinsights"
}

function Assert-Phase5WhatIf {
    param([Parameter(Mandatory)]$Result,[Parameter(Mandatory)][string]$GroupId)
    if($Result.status -ne 'Succeeded') { throw 'Phase 5 what-if did not succeed.' }
    $expected=@(Get-Phase5ExpectedResourceIds $GroupId)
    $created=@()
    foreach($change in $Result.changes) {
        if(!$change.resourceId.StartsWith("$GroupId/",[StringComparison]::OrdinalIgnoreCase)) { throw 'Phase 5 what-if includes an out-of-group resource.' }
        if($change.changeType -in @('Ignore','NoChange')) { continue }
        if($change.changeType -ne 'Create' -or $change.resourceId -notin $expected) { throw 'Phase 5 may create only the approved APIM service and exact wildcard API resources; no edits/deletes/network changes.' }
        $created+=$change.resourceId
    }
    if(@(Compare-Object $expected $created).Count) { throw 'Phase 5 preview does not contain exactly the sixteen expected creates.' }
}

function Get-Phase5Resource {
    param([Parameter(Mandatory)][string]$Id,[string[]]$Query=@())
    $root="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo/providers/Microsoft.ApiManagement/service/apim-advmcp-demo"
    if($Id -match '\.\.|://' -or ($Id -ne $root -and !$Id.StartsWith("$root/",[StringComparison]::OrdinalIgnoreCase))) { throw 'Refusing a read outside the exact demo APIM service.' }
    $arguments=@('rest','--method','get','--url',"https://management.azure.com$Id`?api-version=2024-05-01",'--subscription',$env:AZURE_SUBSCRIPTION_ID,'--headers','Accept=application/json')
    if($Query.Count) { $arguments+='--url-parameters';$arguments+=$Query }
    $response=Invoke-AzJson -Arguments $arguments
    if($response.PSObject.Properties['nextLink'] -and $response.nextLink) { throw 'APIM verification is paginated; do not assume the inventory is complete.' }
    return $response
}

function Assert-Phase5Service {
    param([Parameter(Mandatory)]$Service,[Parameter(Mandatory)]$State,[Parameter(Mandatory)]$Identity)
    if($Service.properties.provisioningState -ne 'Succeeded' -or $Service.location -notin @('eastus','East US') -or
        $Service.sku.name -ne 'Developer' -or $Service.sku.capacity -ne 1 -or $Service.properties.virtualNetworkType -ne 'External' -or
        $Service.properties.virtualNetworkConfiguration.subnetResourceId -ne $State.subnetId -or
        $Service.identity.type -ne 'UserAssigned' -or @($Service.identity.userAssignedIdentities.PSObject.Properties).Count -ne 1 -or
        !$Service.identity.userAssignedIdentities.PSObject.Properties[$Identity.id] -or $Service.tags.demo -ne 'advantage-mcp' -or $Service.tags.owner -ne $env:OWNER_TAG) { throw 'APIM service SKU, network, identity or tags differ from the approved configuration.' }
}

function Assert-Phase5Api {
    param([Parameter(Mandatory)]$Api)
    if($Api.properties.path -ne 'dbx-mcp' -or $Api.properties.subscriptionRequired -ne $false -or
        @($Api.properties.protocols).Count -ne 1 -or $Api.properties.protocols[0] -ne 'https') { throw 'Expected a subscription-free HTTPS HTTP API.' }
    # HTTP is the default GET contract; apiType is a create property and may be omitted on reads.
    foreach($name in @('apiType','type')) {
        $property=$Api.properties.PSObject.Properties[$name]
        if($property -and $property.Value -and $property.Value -ne 'http') { throw 'A non-HTTP API type was returned.' }
    }
    foreach($name in @('isAgent','agent','mcpProperties','jsonRpcProperties')) {
        $property=$Api.properties.PSObject.Properties[$name]
        if($property -and $property.Value) { throw 'Native MCP/agent registration must not replace the wildcard HTTP API.' }
    }
}

function Test-Phase5Configuration {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)]$Identity,[Parameter(Mandatory)]$Phase4)
    $id=$State.apimResourceId
    Assert-Phase5Service (Get-Phase5Resource $id) $State $Identity
    $api=Get-Phase5Resource "$id/apis/dbx-mcp"
    Assert-Phase5Api $api
    $operations=Get-Phase5Resource "$id/apis/dbx-mcp/operations"
    if(@($operations.value).Count -ne 3 -or @(Compare-Object @('GET','POST','DELETE') @($operations.value.properties.method)).Count -or
        @($operations.value | Where-Object {$_.properties.urlTemplate -ne '/*'}).Count) { throw 'APIM must contain exactly the three wildcard operations.' }
    $backend=Get-Phase5Resource "$id/backends/dbx-mcp-private"
    if($backend.properties.url -ne 'https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp' -or
        !$backend.properties.tls.validateCertificateChain -or !$backend.properties.tls.validateCertificateName) { throw 'Backend URL or TLS validation differs from the private workspace contract.' }
    $values=@{
        'tenant-id'=$env:AZURE_TENANT_ID;'gateway-app-id'=$Phase4.gatewayAppId;'demo-client-app-id'=$Phase4.clientAppId
        'vscode-client-app-id'=$Phase4.vscodeAppId;'obo-mi-client-id'=$Identity.clientId;'dbx-resource-id'='2ff814a6-3304-4ab8-85cb-cd0e6f879c1d'
    }
    foreach($name in $values.Keys) {
        $value=Get-Phase5Resource "$id/namedValues/$name"
        if($value.properties.secret -ne $false -or $value.properties.value -ne $values[$name]) { throw "APIM named value differs from verified identities: $name" }
    }
    $logger=Get-Phase5Resource "$id/loggers/appinsights"
    if($logger.properties.loggerType -ne 'applicationInsights' -or $logger.properties.isBuffered -ne $false -or
        $logger.properties.resourceId -ne "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo/providers/Microsoft.Insights/components/appi-advmcp-demo") { throw 'APIM must use the existing Application Insights logger.' }
    foreach($path in @('diagnostics/applicationinsights','apis/dbx-mcp/diagnostics/applicationinsights')) {
        $diagnostic=Get-Phase5Resource "$id/$path"
        if($diagnostic.properties.loggerId -ne "$id/loggers/appinsights" -or $diagnostic.properties.verbosity -ne 'information') { throw 'Expected Application Insights trace diagnostics are missing.' }
        foreach($side in @('frontend','backend')) {
            foreach($direction in @('request','response')) {
                if($diagnostic.properties.$side.$direction.body.bytes -ne 0 -or @($diagnostic.properties.$side.$direction.headers).Count) { throw 'APIM diagnostics must not capture bodies or headers.' }
            }
        }
    }
    $policy=Get-Phase5Resource "$id/apis/dbx-mcp/policies/policy" -Query @('format=xml')
    Assert-Phase5Policy $policy.properties.value
    Write-Host 'APIM configuration read-back passed. This is not yet a runtime OBO/MCP test.'
}
