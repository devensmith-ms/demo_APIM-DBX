#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory
)
. (Join-Path $PSScriptRoot '..\scripts\Phase5.Common.ps1')
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ".azure\$EnvironmentName"
$matrix=Get-Content -Raw (Join-Path $directory 'phase7-gateway-result.json') | ConvertFrom-Json
$previous=$env:AZURE_CONFIG_DIR
$file=$null
try {
    $env:AZURE_CONFIG_DIR=(Resolve-Path $AzureConfigDirectory).Path
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {throw 'Use the isolated operator profile.'}
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne '82c65f50-9b41-45fe-b9f5-7539278c0f28' -or $account.tenantId -ne '90c138d3-4b61-4f68-8edd-6af0424b2569') {throw 'Unexpected telemetry context.'}
    $workspace=Invoke-AzJson -Arguments @('monitor','log-analytics','workspace','show','--resource-group','rg-advmcp-demo','--workspace-name','log-advmcp-demo','--subscription',$account.id)
    $file=[IO.Path]::GetTempFileName()
    $proof=@{}
    foreach($role in @('A','B')) {
        $user=$matrix.users.$role
        if(!$user.passed -or $user.oid_digest -notmatch '^[a-f0-9]{64}$') {throw 'Actual A/B functional proof is required before telemetry verification.'}
        $start=[DateTimeOffset]::Parse($user.started_at_utc).UtcDateTime.ToString('o')
        $end=[DateTimeOffset]::Parse($user.completed_at_utc).UtcDateTime.AddSeconds(5).ToString('o')
        $query=@'
AppTraces
| where TimeGenerated between (datetime(__START__) .. datetime(__END__))
| where _ResourceId =~ "/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Insights/components/appi-advmcp-demo"
| where Message == "MCP request completed"
| where hash_sha256(tolower(tostring(Properties.userOid))) == "__DIGEST__"
| summarize TraceCount=count(), WithStatus=countif(isnotempty(tostring(Properties.status))), SensitiveContext=countif(strcat(Message,tostring(Properties)) matches regex @"(?i)(authorization|access_token|client_assertion|requestbody|responsebody|eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.)"), Paths=make_set(tostring(Properties.path))
'@
        $query=$query.Replace('__START__',$start).Replace('__END__',$end).Replace('__DIGEST__',$user.oid_digest)
        $deadline=[DateTime]::UtcNow.AddMinutes(10)
        do {
            @{query=$query} | ConvertTo-Json -Compress | Set-Content -LiteralPath $file -Encoding utf8
            $response=Invoke-AzJson -Arguments @('rest','--method','post','--url',"https://api.loganalytics.azure.com/v1/workspaces/$($workspace.customerId)/query",'--resource','https://api.loganalytics.io','--headers','Content-Type=application/json','--body',"@$file")
            if($response.PSObject.Properties['error']) {throw 'Telemetry query failed; do not treat it as missing data or success.'}
            $row=$response.tables[0].rows[0]
            $paths=@($row[3] | ConvertFrom-Json)
            $ready=[long]$row[0] -gt 0 -and $row[0] -eq $row[1] -and @($paths | Where-Object {$_ -like '*/sql'}).Count -and
                @($paths | Where-Object {$_ -like '*/functions/adv_mcp_demo/sales'}).Count -and @($paths | Where-Object {$_ -like '*/genie/*'}).Count
            if([long]$row[2] -ne 0) {throw 'Token/body-like trace context detected; inspect securely before continuing.'}
            if($ready) {break}
            Start-Sleep -Seconds 20
        } while([DateTime]::UtcNow -lt $deadline)
        if(!$ready) {throw 'Expected caller/path/status telemetry did not arrive within the bounded ingestion wait.'}
        $proof[$role]=@{passed=$true;traceCount=$row[0];allHaveStatus=$true;sensitiveContextCount=0;paths=$paths}
    }
    $proof | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $directory 'phase7-telemetry-result.json')
    Write-Host 'Both real user windows contain caller/path/status traces, including SQL/functions/Genie, with no token/body-like trace context.'
} finally {
    if($null -ne $file) {Remove-Item -LiteralPath $file}
    $env:AZURE_CONFIG_DIR=$previous
}
