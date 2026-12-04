#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$ConfigBase64)
$ErrorActionPreference = 'Stop'
$config = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($ConfigBase64)) | ConvertFrom-Json
foreach ($record in $config.records) {
    if ($record.host -notmatch '^[a-zA-Z0-9.-]+\.azuredatabricks\.net$') { throw 'Unexpected guest DNS probe hostname.' }
    $addresses = @(Resolve-DnsName -Name $record.host -Type A -DnsOnly | Where-Object Type -eq 'A' | ForEach-Object IPAddress)
    if ($addresses.Count -eq 0 -or @(Compare-Object @($record.addresses | Sort-Object -Unique) @($addresses | Sort-Object -Unique)).Count) {
        throw "Guest private DNS mismatch for $($record.host)."
    }
}
$handler = [Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$handler.UseProxy = $false
$client = [Net.Http.HttpClient]::new($handler)
$client.Timeout = [TimeSpan]::FromSeconds(30)
$response = $null
try {
    $response = $client.GetAsync("https://$($config.workspaceHost)/", [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    if ([int]$response.StatusCode -notin @(200,301,302,303,307,308,401)) {
        throw "Workspace private HTTPS returned unexpected HTTP $([int]$response.StatusCode); body not logged."
    }
    Write-Output 'Databricks private DNS and HTTPS probes passed. No token, response body, SSO session or compute was used.'
} finally {
    if ($null -ne $response) { $response.Dispose() }
    $client.Dispose()
    $handler.Dispose()
}
