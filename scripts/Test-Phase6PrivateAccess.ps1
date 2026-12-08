#requires -Version 7.0
param([switch]$Login)
$ErrorActionPreference='Stop'
$handler=$null;$client=$null;$response=$null
$keys=@('AZURE_CONFIG_DIR','AZURE_CORE_ENABLE_BROKER_ON_WINDOWS','AZURE_CORE_LOGIN_EXPERIENCE_V2')
$saved=@{}
foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
try {
    $config=Get-Content -Raw 'C:\ProgramData\AdvantageMcp\phase6-probe-config.json' | ConvertFrom-Json
    if($config.runId -notmatch '^[a-f0-9]{32}$' -or $config.tenantId -ne '90c138d3-4b61-4f68-8edd-6af0424b2569') { throw 'Invalid probe configuration.' }
    $hostName='adb-7405604969099787.7.azuredatabricks.net'
    $addresses=@(Resolve-DnsName -Name $hostName -Type A -DnsOnly | Where-Object Type -eq 'A' | ForEach-Object IPAddress)
    if($addresses.Count -ne 1 -or $addresses[0] -ne '10.41.2.5') { throw 'Private DNS mismatch.' }
    $env:AZURE_CONFIG_DIR=Join-Path $env:LOCALAPPDATA 'AdvantageMcp\phase6-user-a'
    $env:AZURE_CORE_ENABLE_BROKER_ON_WINDOWS='false'
    $env:AZURE_CORE_LOGIN_EXPERIENCE_V2='off'
    if($Login) {
        New-Item -ItemType Directory -Force $env:AZURE_CONFIG_DIR | Out-Null
        & az login --tenant $config.tenantId --scope '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d/.default' --allow-no-subscriptions --output none
        if($LASTEXITCODE) {throw 'User-A sign-in failed.'}
    }
    $tokenOutput=& az account get-access-token --tenant $config.tenantId --resource '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' --output json
    if($LASTEXITCODE) {throw 'Run this script with -Login and sign in as user A, not the operator.'}
    $accessToken=($tokenOutput -join "`n" | ConvertFrom-Json).accessToken
    $part=$accessToken.Split('.')[1].Replace('-','+').Replace('_','/')
    $part=$part.PadRight([int]([Math]::Ceiling($part.Length/4.0)*4),'=')
    $claims=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($part)) | ConvertFrom-Json
    $users=@(foreach($name in @('upn','preferred_username','unique_name')) {if($claims.PSObject.Properties[$name]){$claims.$name}})
    $oidDigest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(([Guid]::Parse($claims.oid)).ToString()))).ToLowerInvariant()
    if($claims.tid -ne $config.tenantId -or $claims.aud -ne '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d' -or
        $users.Count -eq 0 -or $oidDigest -ne $config.expectedOidDigest -or
        [long]$claims.exp -le [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()+120) {throw 'Private token identity/tenant/audience/lifetime mismatch.'}
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $handler.UseProxy=$false
    $client=[Net.Http.HttpClient]::new($handler)
    $client.Timeout=[TimeSpan]::FromSeconds(60)
    $client.DefaultRequestHeaders.Authorization=[Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$accessToken)
    $response=$client.GetAsync("https://$hostName/api/2.0/preview/scim/v2/Me").GetAwaiter().GetResult()
    if([int]$response.StatusCode -ne 200) { throw 'Authenticated private request was rejected.' }
    $me=$response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if($me.userName -notin $users) { throw 'Private request returned a different principal.' }
    $evidence=@{
        runId=$config.runId;status=200;principalVerified=$true;oidDigest=$oidDigest
        privateAddress='10.41.2.5';method='GET';path='/api/2.0/preview/scim/v2/Me'
        verifiedAtUtc=[DateTime]::UtcNow.ToString('o')
    }
    $directory=Join-Path $env:PUBLIC 'Documents\AdvantageMcp'
    New-Item -ItemType Directory -Force $directory | Out-Null
    $evidence | ConvertTo-Json | Set-Content (Join-Path $directory 'phase6-private-result.json')
    Write-Host 'Authenticated private HTTP 200 passed as user A. Complete the workspace UI check and report back; no token was exported.'
} catch {
    throw 'Private same-user probe failed; token, principal and response content omitted.'
} finally {
    if($null -ne $response) {$response.Dispose()}
    if($null -ne $client) {$client.DefaultRequestHeaders.Authorization=$null;$client.Dispose()}
    if($null -ne $handler) {$handler.Dispose()}
    $accessToken=$null;$tokenOutput=$null;$part=$null;$claims=$null
    foreach($key in $keys) {
        if($null -eq $saved[$key]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
}
