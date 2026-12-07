#requires -Version 7.0
param([string]$TemplatePath)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase8.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try {& $Action} catch {
        if($_.Exception.Message -like "*$Expected*") {return}
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Throws {& (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase8.ps1') -Mode Apply -AzureConfigDirectory unused} 'requires -Approve'
Assert-Throws {& (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase8.ps1') -Mode Plan -PrivateWorkspace -AzureConfigDirectory unused} 'post-lockdown Verify'
$root=Split-Path $PSScriptRoot
$candidate=Get-Content -Raw (Join-Path $root 'policies\dbx-mcp.xml')
$before=[xml]$candidate
foreach($node in @($before.SelectNodes('//comment() | /policies/inbound/set-variable[@name="oauthMetadataUrl"]'))) {$null=$node.ParentNode.RemoveChild($node)}
$headers=@($before.SelectNodes('//set-header[@name="WWW-Authenticate"]/value'))
for($index=0;$index -lt $headers.Count;$index++) {$headers[$index].InnerText=if($index -eq 0){'Bearer'}else{'Bearer error="invalid_token"'}}
Assert-Phase8PolicyDelta $before.OuterXml $candidate
$export=[xml]$before.OuterXml
foreach($element in $export.SelectNodes('//*')) {
    foreach($attribute in $element.Attributes) {
        if($attribute.Value.StartsWith('@')) {$attribute.Value=[Net.WebUtility]::HtmlEncode($attribute.Value)}
    }
    if(@($element.SelectNodes('*')).Count -eq 0 -and $element.InnerText.StartsWith('@')) {
        $element.InnerText=[Net.WebUtility]::HtmlEncode($element.InnerText)
    }
}
$cache=$export.SelectSingleNode('//set-variable[@name="cacheSeconds"]')
$cache.value=$cache.value.Replace('@{           var token', "@{`r`n          var token")
Assert-Phase8PolicyDelta (ConvertFrom-Phase8ExportedPolicy $export.OuterXml) $candidate
Assert-Throws {Assert-Phase8PolicyDelta $before.OuterXml ($candidate.Replace('status" value="@(context.Response.StatusCode.ToString())"','status" value="@(&quot;changed&quot;)"'))} 'identical'
Assert-Throws {Assert-Phase8ChallengePolicy ($candidate.Replace('/.well-known/oauth-protected-resource','/wrong-discovery'))} 'exact public discovery'
Assert-Throws {Assert-Phase8ChallengePolicy ($candidate.Replace('resource_metadata=','wrong_metadata='))} 'Every 401'
$service='/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-advmcp-demo/providers/Microsoft.ApiManagement/service/apim-advmcp-demo'
$changes=@(Get-Phase8CreateIds $service | ForEach-Object {@{resourceId=$_;changeType='Create'}})
$change=@{resourceId="$service/apis/dbx-mcp/policies/policy";changeType='Modify';
    before=@{properties=@{value=$before.OuterXml;format='xml'}};
    after=@{properties=@{value=$candidate;format='rawxml'}};
    delta=@(@{path='properties.value'},@{path='properties.format'})}
$preview=@{status='Succeeded';changes=@($changes)+@($change)}
Assert-Phase8WhatIf $preview $service
$changes[0].changeType='Delete'
Assert-Throws {Assert-Phase8WhatIf $preview $service} 'only five metadata'
$changes[0].changeType='Create'
$change.delta=@(@{path='unapproved'})
Assert-Throws {Assert-Phase8WhatIf $preview $service} 'unapproved property'
$change.delta=@(@{path='properties.value'})
$change.resourceId="$service/backends/dbx-mcp-private"
Assert-Throws {Assert-Phase8WhatIf $preview $service} 'only five metadata'
$native=Get-Content -Raw (Join-Path $root '.vscode\mcp.oauth.example.json') | ConvertFrom-Json
$fallback=Get-Content -Raw (Join-Path $root '.vscode\mcp.bearer.example.json') | ConvertFrom-Json
$active=Get-Content -Raw (Join-Path $root '.vscode\mcp.json') | ConvertFrom-Json
if(($active | ConvertTo-Json -Depth 10 -Compress) -cne ($fallback | ConvertTo-Json -Depth 10 -Compress)) {
    throw 'The approved active editor configuration must match the masked-input fallback, never literal credentials.'
}
if(@($native.servers.PSObject.Properties).Count -ne 2 -or $native.PSObject.Properties['inputs']) {throw 'Native OAuth configuration must have only the two requested URL-only servers.'}
foreach($property in $native.servers.PSObject.Properties) {
    if($property.Value.type -ne 'http' -or $property.Value.url -notlike 'https://apim-advmcp-demo.azure-api.net/dbx-mcp/*' -or
        $property.Value.PSObject.Properties['headers'] -or $property.Value.PSObject.Properties['command']) {throw 'Native config must not embed tokens, prompted values or a local server.'}
    $other=$fallback.servers.($property.Name)
    if($other.url -ne $property.Value.url -or $other.headers.Authorization -cne 'Bearer ${input:advmcp-access-token}') {throw 'Fallback must use the same routes and a prompted placeholder only.'}
}
if(@($fallback.inputs).Count -ne 1 -or $fallback.inputs[0].type -ne 'promptString' -or !$fallback.inputs[0].password -or
    $fallback.inputs[0].PSObject.Properties['default']) {throw 'Fallback must hide input and contain no default credential.'}
$metadata=Get-Content -Raw (Join-Path $root 'policies\oauth-metadata.xml')
$document=[xml]$metadata
if($metadata -match 'forward-request|send-request|authentication-managed-identity|set-backend-service|context\.(Request|Response)\.Body|context\.Request\.Headers' -or
    !$metadata.Contains('["bearer_methods_supported"] = new JArray("header")') -or
    !$metadata.Contains('path + uri.Query') -or !$metadata.Contains('https://login.microsoftonline.com/{{tenant-id}}/v2.0')) {throw 'Discovery must be a static, header-bearer-only resource response, never a forwarding/auth bypass.'}
$notFound=$document.SelectSingleNode('/policies/on-error/choose/when')
if(!$notFound -or $notFound.condition -cne '@(context.LastError.Source == "configuration" && context.LastError.Reason == "OperationNotFound")' -or
    $notFound.SelectSingleNode('return-response/set-status').code -ne '404' -or
    $document.SelectSingleNode('/policies/on-error/choose/otherwise/return-response/set-status').code -ne '502') {
    throw 'Only unmatched operations may map to 404; actual metadata policy failures must remain explicit 502 errors.'
}
foreach($relative in @('scripts\Phase8.Common.ps1','scripts\Invoke-Phase8.ps1')) {
    $errors=$null
    $null=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root $relative),[ref]$null,[ref]$errors)
    if($errors.Count) {throw ($errors.Message -join '; ')}
}
if($TemplatePath) {
    $template=Get-Content -Raw $TemplatePath | ConvertFrom-Json
    $resources=@($template.resources)
    if($resources.Count -ne 5 -or @($resources | Where-Object type -notlike 'Microsoft.ApiManagement/service/apis*').Count) {throw 'Template may write only the reviewed child API resources, never service/network/identity resources.'}
    $apis=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service/apis')
    if($apis.Count -ne 1 -or $apis[0].properties.path -ne '.well-known' -or
        $apis[0].properties.PSObject.Properties['serviceUrl'] -or $apis[0].properties.apiType -ne 'http') {throw 'Only one metadata-only HTTP API may be created.'}
    $operations=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service/apis/operations')
    if($operations.Count -ne 1 -or $operations[0].properties.method -ne 'GET' -or
        $operations[0].copy.count -cne "[length(variables('metadataOperationDefinitions'))]" -or
        @($template.variables.metadataOperationDefinitions).Count -ne 2 -or
        @(Compare-Object @('/oauth-protected-resource','/oauth-protected-resource/*') @($template.variables.metadataOperationDefinitions.path)).Count) {throw 'Only two metadata GET operations may be created.'}
    foreach($side in @('frontend','backend')) {
        foreach($direction in @('request','response')) {
            $diagnostic=@($resources | Where-Object type -eq 'Microsoft.ApiManagement/service/apis/diagnostics')[0]
            if($diagnostic.properties.$side.$direction.body.bytes -ne 0 -or @($diagnostic.properties.$side.$direction.headers).Count) {throw 'New metadata diagnostics cannot capture bodies or headers.'}
        }
    }
}
Write-Host 'Passed: Phase 8 approval/write-scope, header-only policy delta, exact discovery, safe client configuration and script/template guards.'
