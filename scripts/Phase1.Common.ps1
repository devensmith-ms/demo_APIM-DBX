#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-AzJson {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $output = & az @Arguments --only-show-errors --output json
    if ($LASTEXITCODE -ne 0) { throw "Azure CLI failed: az $($Arguments[0..([Math]::Min(2, $Arguments.Count - 1))] -join ' ')" }
    if (!$output) { throw 'Azure CLI returned no JSON response.' }
    return ($output -join "`n" | ConvertFrom-Json -Depth 100)
}

function Assert-Phase1Context {
    foreach ($key in @('AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'AZURE_ENV_NAME', 'PREFIX', 'OWNER_TAG')) {
        if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($key))) { throw "Missing $key." }
    }
    if ($env:PREFIX -ne 'advmcp' -or $env:AZURE_LOCATION -ne 'eastus') {
        throw 'This phase is approved only for prefix advmcp in eastus.'
    }
    $account = Invoke-AzJson -Arguments @('account', 'show', '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    if ($account.id -ne $env:AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $env:AZURE_TENANT_ID -or $account.state -ne 'Enabled') {
        throw 'Azure subscription, tenant, or enabled-state mismatch. No deployment is allowed.'
    }
}

function New-JumpboxPassword {
    return 'Aa1!' + [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(36))
}

function Assert-Phase1Approval {
    if ($env:PHASE1_DEPLOY_APPROVED -ne 'true' -or [string]::IsNullOrWhiteSpace($env:JUMPBOX_ADMIN_PASSWORD)) {
        throw 'Provisioning is gated. Review what-if, obtain a fresh go, then use Invoke-Phase1.ps1 -Mode Deploy -Approve.'
    }
}
