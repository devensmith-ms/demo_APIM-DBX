#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('WhatIf', 'Deploy')][string]$Mode = 'WhatIf',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName = 'advmcp',
    [switch]$NetworkingOnly,
    [switch]$AccessOnly,
    [switch]$RepairAccess,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
if ($NetworkingOnly -and $AccessOnly) { throw 'Select only one continuation scope.' }
if ($RepairAccess -and !$AccessOnly) { throw '-RepairAccess requires -AccessOnly.' }
if ($Mode -eq 'Deploy' -and !$Approve) { throw 'Deployment requires -Approve after review and a fresh go.' }
$root = Split-Path $PSScriptRoot
$keys = @('AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'AZURE_ENV_NAME', 'PREFIX', 'OWNER_TAG',
    'OPERATOR_OBJECT_ID', 'JUMPBOX_ADMIN_PASSWORD', 'PHASE1_DEPLOY_APPROVED', 'AZURE_KEY_VAULT_NAME',
    'BOOTSTRAP_ADMIN_PASSWORD', 'KEY_VAULT_PRIVATE_IP', 'VM_PRINCIPAL_ID')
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
    }
    $allowedScope = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/$group"
    if ($NetworkingOnly -or $AccessOnly) {
        if (!$exists) { throw 'Networking-only continuation requires the existing demo resource group.' }
        if ($existingGroup.location -ne $env:AZURE_LOCATION) { throw 'The demo resource group is in the wrong region.' }
        if (@($inventory | Where-Object { $_.type -eq 'Microsoft.OperationalInsights/workspaces' -and $_.name -eq "log-$($env:PREFIX)-demo" }).Count -ne 1) {
            throw 'Networking-only continuation requires the existing demo monitoring workspace.'
        }
        foreach ($required in @(
            @{ type = 'Microsoft.Network/virtualNetworks'; name = "vnet-$($env:PREFIX)-dbx" },
            @{ type = 'Microsoft.Network/natGateways'; name = "nat-$($env:PREFIX)-hub" },
            @{ type = 'Microsoft.Network/natGateways'; name = "nat-$($env:PREFIX)-dbx" }
        )) {
            if (@($inventory | Where-Object { $_.type -eq $required.type -and $_.name -eq $required.name }).Count -ne 1) {
                throw "Networking-only continuation requires the existing resource: $($required.name)"
            }
        }
        $vaults = @($inventory | Where-Object type -eq 'Microsoft.KeyVault/vaults')
        if ($vaults.Count -ne 1) { throw 'Private Link continuation requires exactly one existing demo Key Vault.' }
        $env:AZURE_KEY_VAULT_NAME = $vaults[0].name
        $continuation = if ($RepairAccess) { 'access-repair' } elseif ($AccessOnly) { 'access' } else { 'network' }
        $parameters = ".\infra\phase1-$continuation.bicepparam"
        $previewPath = Join-Path $root ".azure\$EnvironmentName\phase1-$continuation-whatif.json"
        if ($AccessOnly) {
            $existingJumpboxes = @($inventory | Where-Object { $_.type -eq 'Microsoft.Compute/virtualMachines' -and $_.name -eq "vm-$($env:PREFIX)-jump" })
            if (!$RepairAccess -and $existingJumpboxes.Count) {
                throw 'Access-only bootstrap is initial-create only. An existing jumpbox requires an explicit repair plan; its password will not be reset.'
            }
            if ($RepairAccess) {
                if ($existingJumpboxes.Count -ne 1) { throw 'Access repair requires the existing jumpbox.' }
                $vm = Invoke-AzJson -Arguments @('vm', 'show', '--ids', $existingJumpboxes[0].id, '--subscription', $env:AZURE_SUBSCRIPTION_ID)
                if ($vm.identity.type -notlike '*SystemAssigned*' -or [string]::IsNullOrWhiteSpace($vm.identity.principalId)) {
                    throw 'Access repair requires the approved VM system identity to be enabled first.'
                }
                $env:VM_PRINCIPAL_ID = $vm.identity.principalId
            }
            $link = & (Join-Path $PSScriptRoot 'Test-KeyVaultPrivateLink.ps1') -VaultName $env:AZURE_KEY_VAULT_NAME
            $env:KEY_VAULT_PRIVATE_IP = $link.privateIp
            $env:OPERATOR_OBJECT_ID = Get-Phase1OperatorObjectId
            if (!$RepairAccess) { $env:BOOTSTRAP_ADMIN_PASSWORD = New-JumpboxPassword }
        }
        $arguments = @('deployment', 'group', 'what-if', '--subscription', $env:AZURE_SUBSCRIPTION_ID,
            '--resource-group', $group, '--name', "$($env:PREFIX)-phase1-$continuation-only",
            '--parameters', $parameters, '--mode', 'Incremental', '--no-pretty-print')
        $result = Invoke-AzJson -Arguments $arguments
        $result | ConvertTo-Json -Depth 100 | Set-Content $previewPath
        Assert-Phase1WhatIf -Result $result -ResourceGroupId $allowedScope -NetworkingOnly:$NetworkingOnly -AccessOnly:$AccessOnly -RepairAccess:$RepairAccess
        $result.changes | Group-Object changeType | Select-Object Name, Count | Format-Table
        if ($Mode -eq 'Deploy') {
            $deployment = Invoke-AzJson -Arguments @('deployment', 'group', 'create', '--subscription', $env:AZURE_SUBSCRIPTION_ID,
                '--resource-group', $group, '--name', "$($env:PREFIX)-phase1-$continuation-only",
                '--parameters', $parameters, '--mode', 'Incremental')
            if ($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Continuation deployment did not succeed.' }
            Write-Host "Continuation deployment: $($deployment.id)"
            if ($AccessOnly) { Set-JumpboxDiskTags }
            & (Join-Path $PSScriptRoot 'Test-Phase1.ps1') -NetworkingOnly:$NetworkingOnly -AccessOnly:$AccessOnly
        } else {
            Write-Host "Review $previewPath; deployment requires a fresh go and -Mode Deploy -Approve."
        }
        return
    }
    $env:OPERATOR_OBJECT_ID = Get-Phase1OperatorObjectId
    $env:JUMPBOX_ADMIN_PASSWORD = New-JumpboxPassword
    if ($exists) {
        $hasSavedPassword = $false
        $vaults = @(Invoke-AzJson -Arguments @('keyvault', 'list', '--resource-group', $group, '--subscription', $env:AZURE_SUBSCRIPTION_ID))
        if ($vaults.Count -gt 1) { throw 'Unexpected multiple vaults in the demo resource group.' }
        if ($vaults.Count -eq 1) {
            $null = & (Join-Path $PSScriptRoot 'Test-KeyVaultPrivateLink.ps1') -VaultName $vaults[0].name -CheckClientAccess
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
        Assert-Phase1WhatIf -Result $result -ResourceGroupId $allowedScope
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
