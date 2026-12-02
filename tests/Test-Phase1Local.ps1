#requires -Version 7.0
param([string]$TemplatePath)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase1.Common.ps1')

function Assert-Throws([scriptblock]$Action, [string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected a failure containing: $Expected"
}

$keys = @('AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'AZURE_ENV_NAME', 'PREFIX', 'OWNER_TAG',
    'PHASE1_DEPLOY_APPROVED', 'JUMPBOX_ADMIN_PASSWORD')
$saved = @{}
foreach ($key in $keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key) }
$oldExitCode = Get-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
try {
    $env:AZURE_SUBSCRIPTION_ID = '00000000-0000-0000-0000-000000000001'
    $env:AZURE_TENANT_ID = '00000000-0000-0000-0000-000000000002'
    $env:AZURE_LOCATION = 'eastus'
    $env:AZURE_ENV_NAME = 'test'
    $env:PREFIX = 'advmcp'
    $env:OWNER_TAG = 'test-owner'
    $script:account = @{ id = $env:AZURE_SUBSCRIPTION_ID; tenantId = $env:AZURE_TENANT_ID; state = 'Enabled' }
    $script:exitCode = 0
    $script:emptyOutput = $false
    function az {
        $script:lastArguments = @($args)
        $global:LASTEXITCODE = $script:exitCode
        if (!$script:emptyOutput) { $script:account | ConvertTo-Json -Compress }
    }

    Assert-Phase1Context
    $index = [Array]::IndexOf($script:lastArguments, '--subscription')
    if ($index -lt 0 -or $script:lastArguments[$index + 1] -ne $env:AZURE_SUBSCRIPTION_ID) {
        throw 'Azure subscription was not explicitly pinned.'
    }
    $script:account.tenantId = 'wrong-tenant'
    Assert-Throws { Assert-Phase1Context } 'mismatch'
    $script:account.tenantId = $env:AZURE_TENANT_ID
    $script:account.state = 'Disabled'
    Assert-Throws { Assert-Phase1Context } 'mismatch'
    $script:account.state = 'Enabled'
    $env:OWNER_TAG = ''
    Assert-Throws { Assert-Phase1Context } 'Missing OWNER_TAG'
    $env:OWNER_TAG = 'test-owner'
    $env:PREFIX = 'other-resources'
    Assert-Throws { Assert-Phase1Context } 'approved only'
    $env:PREFIX = 'advmcp'
    $env:PHASE1_DEPLOY_APPROVED = ''
    $env:JUMPBOX_ADMIN_PASSWORD = New-JumpboxPassword
    Assert-Throws { Assert-Phase1Approval } 'Provisioning is gated'
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -Mode Deploy } 'requires -Approve'
    $env:PHASE1_DEPLOY_APPROVED = 'true'
    $env:JUMPBOX_ADMIN_PASSWORD = ''
    Assert-Throws { Assert-Phase1Approval } 'Provisioning is gated'
    $env:JUMPBOX_ADMIN_PASSWORD = New-JumpboxPassword
    Assert-Phase1Approval
    $script:exitCode = 1
    Assert-Throws { Invoke-AzJson -Arguments @('account', 'show') } 'Azure CLI failed'
    $script:exitCode = 0
    $script:emptyOutput = $true
    Assert-Throws { Invoke-AzJson -Arguments @('account', 'show') } 'no JSON'
    $passwords = @(1..32 | ForEach-Object { New-JumpboxPassword })
    if (@($passwords | Select-Object -Unique).Count -ne 32 -or
        @($passwords | Where-Object { $_.Length -lt 24 -or $_ -cnotmatch '[a-z]' -or $_ -cnotmatch '[A-Z]' -or $_ -notmatch '\d' -or $_ -notmatch '\W' }).Count) {
        throw 'Generated passwords do not satisfy the VM password requirements.'
    }
    Write-Host 'Passed: context pinning, tenant/state/input rejection, provisioning gates, explicit CLI errors, password generation.'
} finally {
    Remove-Item Function:\az
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    if ($null -ne $oldExitCode) {
        $global:LASTEXITCODE = $oldExitCode.Value
    } else {
        Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
    }
}
if ($TemplatePath) {
    $template = Get-Content -Raw -LiteralPath $TemplatePath | ConvertFrom-Json -Depth 100
    $jumpbox = ($template.resources | Where-Object name -Match 'phase1-jumpbox').properties.template
    $commandUpperBound = $jumpbox.variables.bootstrap.Length + $jumpbox.variables.command.Length
    if ($commandUpperBound -ge 8191) { throw "Custom Script command exceeds the Windows command-line limit: $commandUpperBound" }
    Write-Host "Passed: Custom Script command upper bound $commandUpperBound < 8191 characters."
    $network = ($template.resources | Where-Object name -Match 'phase1-network').properties.template
    foreach ($definition in $network.variables.nsgDefinitions) {
        foreach ($rule in $definition.rules) {
            if ($rule.access -eq 'Allow' -and
                ($rule.source -in @('AzurePlatformDNS', 'AzurePlatformIMDS', 'AzurePlatformLKM') -or
                 $rule.destination -in @('AzurePlatformDNS', 'AzurePlatformIMDS', 'AzurePlatformLKM'))) {
                throw "Platform override service tags support Deny rules only: $($rule.name)"
            }
        }
    }
    Write-Host 'Passed: NSG platform override tags are not used in Allow rules.'
}
