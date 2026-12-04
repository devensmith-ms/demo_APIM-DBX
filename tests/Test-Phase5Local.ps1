#requires -Version 7.0
param([string]$TemplatePath)
. (Join-Path $PSScriptRoot '..\scripts\Phase5.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try { & $Action } catch {
        if($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase5.ps1') -Mode Apply } 'requires -Approve'
Assert-Throws { Assert-Phase5Publisher '' } 'actual publisher'
Assert-Throws { Assert-Phase5Publisher 'publisher@example.invalid' } 'actual publisher'
$oldOwner=$env:OWNER_TAG
try {
    $env:OWNER_TAG='test-owner'
    $identity=[pscustomobject]@{id='test-identity'}
    $state=[pscustomobject]@{subnetId='test-subnet'}
    $service=@{
        location='East US';sku=@{name='Developer';capacity=1};tags=@{demo='advantage-mcp';owner='test-owner'}
        properties=@{provisioningState='Succeeded';virtualNetworkType='External';virtualNetworkConfiguration=@{subnetResourceId='test-subnet'}}
        identity=@{type='UserAssigned';userAssignedIdentities=@{'test-identity'=@{}}}
    } | ConvertTo-Json -Depth 10 | ConvertFrom-Json
    Assert-Phase5Service $service $state $identity
    $service.location='eastus'
    Assert-Phase5Service $service $state $identity
    $service.location='West US'
    Assert-Throws { Assert-Phase5Service $service $state $identity } 'SKU, network, identity or tags'
} finally { $env:OWNER_TAG=$oldOwner }
$api=[pscustomobject]@{properties=[pscustomobject]@{path='dbx-mcp';subscriptionRequired=$false;protocols=@('https');isAgent=$false;mcpProperties=$null}}
Assert-Phase5Api $api
$api.properties | Add-Member -NotePropertyName type -NotePropertyValue 'mcp'
Assert-Throws { Assert-Phase5Api $api } 'non-HTTP API'
$api.properties.type='http'
$api.properties.mcpProperties=[pscustomobject]@{serverUrl='https://example.invalid'}
Assert-Throws { Assert-Phase5Api $api } 'Native MCP/agent'
$text=Get-Content -Raw (Join-Path $PSScriptRoot '..\policies\dbx-mcp.xml')
Assert-Phase5Policy $text
Assert-Throws { Assert-Phase5Policy ($text.Replace('buffer-response="false"','buffer-response="true"')) } 'unbuffered'
Assert-Throws { Assert-Phase5Policy ($text.Replace('follow-redirects="false"','follow-redirects="true"')) } 'unbuffered'
Assert-Throws { Assert-Phase5Policy ($text.Replace('name="userAssertion"','name="lostCaller"')) } 'Capture the caller'
Assert-Throws { Assert-Phase5Policy ($text.Replace('Math.Min(2700','Math.Min(7200')) } '45 minutes'
Assert-Throws { Assert-Phase5Policy ($text.Replace('<audience>{{gateway-app-id}}</audience>','<audience>other-api</audience>')) } 'Unexpected caller applications'
$unsafe=[xml]$text
$unsafe.SelectSingleNode('//outbound/trace/message').InnerText='@(((IResponse)context.Variables["oboResponse"]).Body.As<string>())'
Assert-Throws { Assert-Phase5Policy $unsafe.OuterXml } 'sensitive token or body'
$group='/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-advmcp-demo'
$preview=@{status='Succeeded';changes=@(Get-Phase5ExpectedResourceIds $group | ForEach-Object {@{resourceId=$_;changeType='Create'}})}
Assert-Phase5WhatIf $preview $group
$preview.changes[0].changeType='Modify'
Assert-Throws { Assert-Phase5WhatIf $preview $group } 'only the approved'
$preview.changes[0].changeType='Create'
$preview.changes[0].resourceId+='/unapproved'
Assert-Throws { Assert-Phase5WhatIf $preview $group } 'only the approved'
$preview.changes[0].resourceId='/subscriptions/other/resourceGroups/other/providers/Microsoft.ApiManagement/service/other'
Assert-Throws { Assert-Phase5WhatIf $preview $group } 'out-of-group'
$preview.changes=@(Get-Phase5ExpectedResourceIds $group | Select-Object -Skip 1 | ForEach-Object {@{resourceId=$_;changeType='Create'}})
Assert-Throws { Assert-Phase5WhatIf $preview $group } 'sixteen expected'
if($TemplatePath) {
    $template=Get-Content -Raw $TemplatePath | ConvertFrom-Json
    $resources=@($template.resources)
    if(@($resources | Where-Object {$_.type -notlike 'Microsoft.ApiManagement/service*'}).Count -or $resources.Count -ne 9) { throw 'Phase 5 must not write network, identity, monitoring, Entra or Databricks resources.' }
    $service=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service')
    if($service.Count -ne 1 -or $service[0].sku.name -ne 'Developer' -or $service[0].sku.capacity -ne 1 -or
        $service[0].properties.virtualNetworkType -ne 'External' -or $service[0].identity.type -ne 'UserAssigned' -or
        $service[0].properties.PSObject.Properties['publicIpAddressId']) { throw 'Expected classic Developer External with only the existing UAMI and platform-managed public IP.' }
    $api=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service/apis')
    if($api.Count -ne 1 -or $api[0].properties.apiType -ne 'http' -or $api[0].properties.path -ne 'dbx-mcp' -or
        $api[0].properties.subscriptionRequired -ne $false -or ($api[0].properties.protocols -join ',') -ne 'https') { throw 'Only one HTTPS wildcard HTTP API is permitted.' }
    $operation=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service/apis/operations')
    if($operation.Count -ne 1 -or $operation[0].properties.urlTemplate -ne '/*') { throw 'Operations must remain wildcard, not per MCP server.' }
    $diagnostic=@($resources | Where-Object {$_.type -like '*/diagnostics'})
    if($diagnostic.Count -ne 2) { throw 'Both service and API diagnostics must be explicit.' }
    $settings=$template.variables.diagnosticProperties
    foreach($side in @('frontend','backend')) {
        foreach($direction in @('request','response')) {
            if($settings.$side.$direction.body.bytes -ne 0 -or @($settings.$side.$direction.headers).Count) { throw 'Diagnostic capture must be zero body bytes and zero headers.' }
        }
    }
}
$oldSubscription=$env:AZURE_SUBSCRIPTION_ID
try {
    $env:AZURE_SUBSCRIPTION_ID='00000000-0000-0000-0000-000000000001'
    function Invoke-AzJson {
        param([string[]]$Arguments)
        if('Accept=application/json' -notin $Arguments -or 'format=xml' -notin $Arguments) { throw 'Policy read-back must request JSON and escaped XML, not raw export.' }
        [pscustomobject]@{properties=[pscustomobject]@{format='xml';value='<policies />'}}
    }
    $null=Get-Phase5Resource "$group/providers/Microsoft.ApiManagement/service/apim-advmcp-demo/apis/dbx-mcp/policies/policy" -Query @('format=xml')
} finally { $env:AZURE_SUBSCRIPTION_ID=$oldSubscription }
Write-Host 'Passed: publisher/approval guards, streaming/privacy/caller-preservation/expiry checks, exact create-only scope and APIM template/read-back contracts.'
