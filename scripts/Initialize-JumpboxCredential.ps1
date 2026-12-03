#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9-]+$')][string]$VaultName,
    [Parameter(Mandatory)][ValidatePattern('^10\.41\.2\.\d{1,3}$')][string]$ExpectedAddress
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$vaultHost = "$VaultName.vault.azure.net"
$addresses = @(Resolve-DnsName -Name $vaultHost -Type A -DnsOnly | Where-Object Type -eq 'A' | ForEach-Object IPAddress)
if ($addresses.Count -eq 0 -or @($addresses | Where-Object { $_ -ne $ExpectedAddress }).Count) {
    throw 'Guest vault DNS does not match the approved private endpoint. No token or secret requested.'
}
$identity = $null
$response = $null
$secret = $null
$securePassword = $null
$headers = $null
try {
    $identity = Invoke-RestMethod -Uri 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net' `
        -Headers @{ Metadata = 'true' } -NoProxy -TimeoutSec 30
    if ([string]::IsNullOrWhiteSpace($identity.access_token)) { throw 'VM managed identity returned no access token.' }
    $headers = @{ Authorization = "Bearer $($identity.access_token)" }
    for ($attempt = 1; $attempt -le 10; $attempt++) {
        $response = Invoke-WebRequest -Uri "https://$vaultHost/secrets/jumpbox-admin-password?api-version=7.4" `
            -Headers $headers -SkipHttpErrorCheck -NoProxy -TimeoutSec 30
        if ([int]$response.StatusCode -eq 200) {
            $secret = $response.Content | ConvertFrom-Json
            break
        }
        if ([int]$response.StatusCode -notin @(403, 429, 503) -or $attempt -eq 10) {
            throw "Private vault read failed with HTTP $([int]$response.StatusCode). Response body redacted."
        }
        Write-Host "Private vault authorization/service not ready; retry $attempt/10."
        Start-Sleep -Seconds 30
    }
    if ($null -eq $secret -or [string]::IsNullOrWhiteSpace($secret.value)) { throw 'Saved password is missing or empty.' }
    $securePassword = ConvertTo-SecureString -String $secret.value -AsPlainText -Force
    Set-LocalUser -Name 'advadmin' -Password $securePassword
    $root = Join-Path $env:ProgramData 'AdvantageMcp'
    New-Item -ItemType Directory -Force $root | Out-Null
    @{
        initialized = $true
        vaultName = $VaultName
        privateIp = $ExpectedAddress
        secretChanged = $false
    } | ConvertTo-Json | Set-Content (Join-Path $root 'credential-initialization.json')
    Write-Output 'Guest credential initialized using the existing private vault password. No secret value was logged or changed.'
} finally {
    if ($null -ne $securePassword) { $securePassword.Dispose() }
    $identity = $null
    $headers = $null
    $response = $null
    $secret = $null
}
