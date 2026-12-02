#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('WhatIf', 'Deploy')][string]$Mode = 'WhatIf',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName = 'advmcp',
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
if ($Mode -eq 'Deploy' -and !$Approve) { throw 'Deployment requires -Approve after review and a fresh go.' }
$root = Split-Path $PSScriptRoot
$keys = @('AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'AZURE_ENV_NAME', 'PREFIX', 'OWNER_TAG',
    'OPERATOR_OBJECT_ID', 'JUMPBOX_ADMIN_PASSWORD', 'PHASE1_DEPLOY_APPROVED')
$saved = @{}
foreach ($key in $keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key) }
Push-Location $root
try {
    $values = & azd env get-values --environment $EnvironmentName --output json
    if ($LASTEXITCODE -ne 0) { throw 'Cannot load the azd environment.' }
    $values = $values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach ($key in $keys[0..5]) {
        if (!$values.ContainsKey($key)) { throw "The selected azd environment is missing $key." }
        [Environment]::SetEnvironmentVariable($key, $values[$key])
    }
    Assert-Phase1Context
    $token = Invoke-AzJson -Arguments @('account', 'get-access-token', '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    $payload = $token.accessToken.Split('.')[1].Replace('-', '+').Replace('_', '/')
    $payload = $payload.PadRight([int]([Math]::Ceiling($payload.Length / 4.0) * 4), '=')
    $claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json
    if ($claims.tid -ne $env:AZURE_TENANT_ID) { throw 'ARM token is from the wrong tenant.' }
    $env:OPERATOR_OBJECT_ID = $claims.oid
    $token = $null
    $claims = $null
    $env:JUMPBOX_ADMIN_PASSWORD = New-JumpboxPassword
    $env:PHASE1_DEPLOY_APPROVED = $null
    $group = "rg-$($env:PREFIX)-demo"
    $exists = Invoke-AzJson -Arguments @('group', 'exists', '--name', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    if ($exists) {
        $existingGroup = Invoke-AzJson -Arguments @('group', 'show', '--name', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
        if ($existingGroup.tags.demo -ne 'advantage-mcp' -or $existingGroup.tags.owner -ne $env:OWNER_TAG) {
            throw 'The resource group exists but does not have the expected demo and owner tags.'
        }
        $inventory = @(Invoke-AzJson -Arguments @('resource', 'list', '--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
        if (@($inventory | Where-Object type -In @('Microsoft.ApiManagement/service', 'Microsoft.Databricks/workspaces')).Count) {
            throw 'Later-phase resources already exist. Do not reapply the Phase 1-only template; use the current phase plan.'
        }
        $hasSavedPassword = $false
        $vaults = @(Invoke-AzJson -Arguments @('keyvault', 'list', '--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
        if ($vaults.Count -gt 1) { throw 'Unexpected multiple vaults in the demo resource group.' }
        if ($vaults.Count -eq 1) {
            $vaultState = Invoke-AzJson -Arguments @('keyvault', 'show', '--name', $vaults[0].name,
                '--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
            if ($vaultState.properties.publicNetworkAccess -eq 'Disabled') {
                throw 'Key Vault public access is disabled; the saved password is unreachable from this machine. Stop for an approved access repair. No replacement password will be deployed.'
            }
            $secrets = @(Invoke-AzJson -Arguments @('keyvault', 'secret', 'list', '--vault-name', $vaults[0].name, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
            if (@($secrets | ForEach-Object name) -contains 'jumpbox-admin-password') {
                $secret = Invoke-AzJson -Arguments @('keyvault', 'secret', 'show', '--vault-name', $vaults[0].name,
                    '--name', 'jumpbox-admin-password', '--subscription', $env:AZURE_SUBSCRIPTION_ID)
                $env:JUMPBOX_ADMIN_PASSWORD = $secret.value
                $secret = $null
                $hasSavedPassword = $true
            }
        }
        if (!$hasSavedPassword -and @($inventory | Where-Object type -eq 'Microsoft.Compute/virtualMachines').Count) {
            throw 'An existing VM has no saved password. Stop for explicit recovery; do not rotate it implicitly.'
        }
    }
    if ($Mode -eq 'WhatIf') {
        & az deployment sub what-if --subscription $env:AZURE_SUBSCRIPTION_ID --location $env:AZURE_LOCATION `
            --name "$($env:PREFIX)-phase1" --parameters .\infra\main.bicepparam --no-pretty-print `
            --only-show-errors --output json |
            Set-Content (Join-Path $root ".azure\$EnvironmentName\phase1-whatif.json")
        if ($LASTEXITCODE -ne 0) { throw 'Phase 1 what-if failed. No resources were provisioned.' }
        $result = Get-Content -Raw (Join-Path $root ".azure\$EnvironmentName\phase1-whatif.json") | ConvertFrom-Json -Depth 100
        if ($result.status -ne 'Succeeded') { throw 'What-if did not succeed.' }
        $allowedScope = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group"
        foreach ($change in $result.changes) {
            if ($change.resourceId -ne $allowedScope -and !$change.resourceId.StartsWith("$allowedScope/", [StringComparison]::OrdinalIgnoreCase)) {
                throw "What-if includes an out-of-scope change: $($change.resourceId)"
            }
            if ($change.changeType -eq 'Delete') { throw "What-if includes a deletion: $($change.resourceId)" }
        }
        $result.changes | Group-Object changeType | Select-Object Name, Count | Format-Table
        Write-Host "Review .azure\$EnvironmentName\phase1-whatif.json. Provisioning requires a separate go."
    } else {
        $env:PHASE1_DEPLOY_APPROVED = 'true'
        & azd provision --environment $EnvironmentName --no-prompt
        if ($LASTEXITCODE -ne 0) { throw 'Phase 1 provisioning or postprovision verification failed.' }
    }
} finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    Pop-Location
}
