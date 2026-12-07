#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase5.Common.ps1')

function Get-Phase8TextHash {
    param([Parameter(Mandatory)][string]$Text)
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text))).ToLowerInvariant()
}

function ConvertTo-Phase8CanonicalValue {
    param([AllowNull()]$Value)
    if($Value -is [Collections.IDictionary]) {
        $result=[ordered]@{}
        foreach($key in ($Value.Keys | Sort-Object)) {$result[$key]=ConvertTo-Phase8CanonicalValue $Value[$key]}
        return $result
    }
    if($Value -is [array]) {
        $result=[Collections.Generic.List[object]]::new()
        foreach($item in $Value) {$result.Add((ConvertTo-Phase8CanonicalValue $item))}
        return ,$result.ToArray()
    }
    return $Value
}

function Get-Phase8PolicyCore {
    param([Parameter(Mandatory)][string]$Text)
    $document=[xml]$Text
    foreach($node in @($document.SelectNodes('//comment() | /policies/inbound/set-variable[@name="oauthMetadataUrl"]'))) {$null=$node.ParentNode.RemoveChild($node)}
    foreach($node in $document.SelectNodes('//set-header[@name="WWW-Authenticate"]/value')) {$node.InnerText='BEARER_CHALLENGE'}
    return $document.OuterXml
}

function ConvertFrom-Phase8ExportedPolicy {
    param([Parameter(Mandatory)][string]$Text)
    $document=[xml]$Text
    foreach($element in $document.SelectNodes('//*')) {
        foreach($attribute in $element.Attributes) {
            if($attribute.Value.StartsWith('@')) {
                $attribute.Value=[Net.WebUtility]::HtmlDecode($attribute.Value) -replace '\r\n|[\r\n\t]',' '
            }
        }
        if(@($element.SelectNodes('*')).Count -eq 0 -and $element.InnerText.StartsWith('@')) {
            $element.InnerText=[Net.WebUtility]::HtmlDecode($element.InnerText)
        }
    }
    return $document.DocumentElement.OuterXml
}

function Get-Phase8PolicyText {
    param([Parameter(Mandatory)][string]$Id)
    $response=Get-Phase5Resource $Id -Query @('format=xml')
    ConvertFrom-Phase8ExportedPolicy $response.properties.value
}

function Assert-Phase8ChallengePolicy {
    param([Parameter(Mandatory)][string]$Text)
    Assert-Phase5Policy $Text
    $document=[xml]$Text
    $variables=@($document.SelectNodes('/policies/inbound/set-variable[@name="oauthMetadataUrl"]'))
    $expected='@("https://apim-advmcp-demo.azure-api.net/.well-known/oauth-protected-resource" + new Uri(context.Request.OriginalUrl.ToString()).PathAndQuery)'
    if($variables.Count -ne 1 -or $variables[0].value -cne $expected) {throw 'Expected the exact public discovery URI before inherited policies.'}
    $firstElement=@($document.policies.inbound.ChildNodes | Where-Object NodeType -eq Element)[0]
    if($firstElement -ne $variables[0]) {throw 'Discovery URI must exist before inherited policies can fail.'}
    $plain='@("Bearer resource_metadata=\"" + (string)context.Variables["oauthMetadataUrl"] + "\", scope=\"api://{{gateway-app-id}}/mcp.access\"")'
    $invalid='@("Bearer error=\"invalid_token\", resource_metadata=\"" + (string)context.Variables["oauthMetadataUrl"] + "\", scope=\"api://{{gateway-app-id}}/mcp.access\"")'
    $values=@($document.SelectNodes('//set-header[@name="WWW-Authenticate"]/value') | ForEach-Object InnerText)
    if($values.Count -ne 4 -or @($values | Where-Object {$_ -ceq $plain}).Count -ne 1 -or
        @($values | Where-Object {$_ -ceq $invalid}).Count -ne 3) {throw 'Every 401 challenge must advertise the exact resource metadata and minimal scope.'}
}

function Assert-Phase8PolicyDelta {
    param([Parameter(Mandatory)][string]$Before,[Parameter(Mandatory)][string]$After)
    Assert-Phase5Policy $Before
    Assert-Phase8ChallengePolicy $After
    if((Get-Phase8PolicyCore $Before) -cne (Get-Phase8PolicyCore $After)) {throw 'Phase 8 may change only the discovery variable and Bearer challenge values; OBO and forwarding must remain identical.'}
}

function Get-Phase8CreateIds {
    param([Parameter(Mandatory)][string]$ServiceId)
    $api="$ServiceId/apis/dbx-mcp-oauth-metadata"
    $api
    "$api/operations/root"
    "$api/operations/resource"
    "$api/policies/policy"
    "$api/diagnostics/applicationinsights"
}

function Assert-Phase8WhatIf {
    param([Parameter(Mandatory)]$Result,[Parameter(Mandatory)][string]$ServiceId)
    if($Result.status -ne 'Succeeded') {throw 'Phase 8 what-if failed.'}
    $created=@()
    $modified=@()
    foreach($change in $Result.changes) {
        if($change.changeType -in @('Ignore','NoChange')) {continue}
        if($change.changeType -eq 'Create' -and $change.resourceId -in @(Get-Phase8CreateIds $ServiceId)) {
            $created+=$change.resourceId
        } elseif($change.changeType -eq 'Modify' -and $change.resourceId -eq "$ServiceId/apis/dbx-mcp/policies/policy") {
            $modified+=$change.resourceId
            foreach($delta in @($change.delta)) {
                if($delta.path -notin @('properties.value','properties.format')) {throw 'MCP policy preview contains an unapproved property change.'}
            }
            $before=$change.before.properties.value
            if($change.before.properties.format -eq 'xml') {$before=ConvertFrom-Phase8ExportedPolicy $before}
            Assert-Phase8PolicyDelta $before $change.after.properties.value
        } else {throw 'Phase 8 permits only five metadata creates and one existing MCP policy modification; no other writes or deletes.'}
    }
    if($modified.Count -ne 1 -or @(Compare-Object @(Get-Phase8CreateIds $ServiceId) $created).Count) {throw 'Phase 8 preview must contain exactly five creates and one policy modification.'}
}

function Get-Phase8SourceHash {
    $root=Split-Path $PSScriptRoot
    $hashes=foreach($path in @('infra\phase8.bicep','policies\dbx-mcp.xml','policies\oauth-metadata.xml')) {
        (Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash
    }
    Get-Phase8TextHash ($hashes -join ':')
}

function Get-Phase8PreservedDigest {
    param([Parameter(Mandatory)][string]$GroupId)
    $snapshot=@{}
    foreach($id in @(Get-Phase5ExpectedResourceIds $GroupId)) {
        if($id.EndsWith('/apis/dbx-mcp/policies/policy')) {
            $snapshot[$id]=Get-Phase8PolicyCore (Get-Phase8PolicyText $id)
        } else {
            $data=Get-Phase5Resource $id
            $snapshot[$id]=$data | Select-Object -ExcludeProperty etag,systemData
        }
    }
    $values=$snapshot | ConvertTo-Json -Depth 100 | ConvertFrom-Json -AsHashtable
    Get-Phase8TextHash ((ConvertTo-Phase8CanonicalValue $values) | ConvertTo-Json -Depth 100 -Compress)
}

function Assert-Phase8MetadataConfiguration {
    param([Parameter(Mandatory)][string]$ServiceId)
    $id="$ServiceId/apis/dbx-mcp-oauth-metadata"
    $api=Get-Phase5Resource $id
    if($api.properties.path -ne '.well-known' -or $api.properties.subscriptionRequired -ne $false -or
        ($api.properties.protocols -join ',') -ne 'https' -or
        ($api.properties.PSObject.Properties['serviceUrl'] -and $api.properties.serviceUrl)) {throw 'Discovery must be a public HTTPS metadata-only API without a backend.'}
    foreach($name in @('type','apiType')) {
        if($api.properties.PSObject.Properties[$name] -and $api.properties.$name -and $api.properties.$name -ne 'http') {throw 'Metadata API must remain an ordinary HTTP API.'}
    }
    $operations=Get-Phase5Resource "$id/operations"
    if(@($operations.value).Count -ne 2 -or @($operations.value | Where-Object {$_.properties.method -ne 'GET'}).Count -or
        @(Compare-Object @('/oauth-protected-resource','/oauth-protected-resource/*') @($operations.value.properties.urlTemplate)).Count) {throw 'Only root and wildcard metadata GET operations are allowed.'}
    $policy=Get-Phase8PolicyText "$id/policies/policy"
    $expected=[xml](Get-Content -Raw (Join-Path (Split-Path $PSScriptRoot) 'policies\oauth-metadata.xml'))
    if(([xml]$policy).OuterXml -cne $expected.OuterXml) {throw 'Metadata response policy differs from the reviewed source.'}
    $diagnostic=Get-Phase5Resource "$id/diagnostics/applicationinsights"
    if($diagnostic.properties.loggerId -ne "$ServiceId/loggers/appinsights") {throw 'Metadata diagnostics must use the existing logger.'}
    foreach($side in @('frontend','backend')) {
        foreach($direction in @('request','response')) {
            if($diagnostic.properties.$side.$direction.body.bytes -ne 0 -or @($diagnostic.properties.$side.$direction.headers).Count) {throw 'Metadata diagnostics must capture zero bodies and headers.'}
        }
    }
}
