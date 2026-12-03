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

function Get-Phase1OperatorObjectId {
    $token = Invoke-AzJson -Arguments @('account', 'get-access-token', '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    $payload = $token.accessToken.Split('.')[1].Replace('-', '+').Replace('_', '/')
    $payload = $payload.PadRight([int]([Math]::Ceiling($payload.Length / 4.0) * 4), '=')
    $claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json
    if ($claims.tid -ne $env:AZURE_TENANT_ID) { throw 'ARM token is from the wrong tenant.' }
    return $claims.oid
}

function Set-JumpboxDiskTags {
    Assert-Phase1Context
    $vm = Invoke-AzJson -Arguments @('vm', 'show', '--name', "vm-$($env:PREFIX)-jump",
        '--resource-group', "rg-$($env:PREFIX)-demo", '--subscription', $env:AZURE_SUBSCRIPTION_ID)
    $expectedId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-$($env:PREFIX)-demo/providers/Microsoft.Compute/disks/osdisk-$($env:PREFIX)-jump"
    if ($vm.storageProfile.osDisk.managedDisk.id -ne $expectedId) { throw 'Refusing to tag an unexpected OS disk.' }
    & az tag update --resource-id $expectedId --operation Merge --tags 'demo=advantage-mcp' `
        "owner=$($env:OWNER_TAG)" "azd-env-name=$($env:AZURE_ENV_NAME)" --subscription $env:AZURE_SUBSCRIPTION_ID --only-show-errors --output none
    if ($LASTEXITCODE -ne 0) { throw 'Unable to apply required tags to the VM-created OS disk.' }
}

function Assert-Phase1Approval {
    if ($env:PHASE1_DEPLOY_APPROVED -ne 'true' -or [string]::IsNullOrWhiteSpace($env:JUMPBOX_ADMIN_PASSWORD)) {
        throw 'Provisioning is gated. Review what-if, obtain a fresh go, then use Invoke-Phase1.ps1 -Mode Deploy -Approve.'
    }
}

function Assert-Phase1WhatIf {
    param(
        [Parameter(Mandatory)]$Result,
        [Parameter(Mandatory)][string]$ResourceGroupId,
        [switch]$NetworkingOnly,
        [switch]$AccessOnly,
        [switch]$RepairAccess
    )
    if ($Result.status -ne 'Succeeded') { throw 'What-if did not succeed.' }
    $networkTypes = @(
        'Microsoft.Network/networkSecurityGroups',
        'Microsoft.Network/networkSecurityGroups/securityRules',
        'Microsoft.Network/natGateways',
        'Microsoft.Network/publicIPAddresses',
        'Microsoft.Network/virtualNetworks',
        'Microsoft.Network/virtualNetworks/subnets',
        'Microsoft.Network/virtualNetworks/virtualNetworkPeerings',
        'Microsoft.Network/privateDnsZones',
        'Microsoft.Network/privateDnsZones/virtualNetworkLinks',
        'Microsoft.Network/privateEndpoints',
        'Microsoft.Network/privateEndpoints/privateDnsZoneGroups'
    )
    $accessTypes = @(
        'Microsoft.Compute/virtualMachines',
        'Microsoft.Compute/disks',
        'Microsoft.Compute/virtualMachines/extensions',
        'Microsoft.Compute/virtualMachines/runCommands',
        'Microsoft.Network/networkInterfaces',
        'Microsoft.Network/bastionHosts',
        'Microsoft.Network/publicIPAddresses',
        'Microsoft.Insights/diagnosticSettings',
        'Microsoft.Authorization/roleAssignments'
    )
    foreach ($change in $Result.changes) {
        if ($change.resourceId -ne $ResourceGroupId -and !$change.resourceId.StartsWith("$ResourceGroupId/", [StringComparison]::OrdinalIgnoreCase)) {
            throw "What-if includes an out-of-scope change: $($change.resourceId)"
        }
        if ($change.changeType -eq 'Delete') { throw "What-if includes a deletion: $($change.resourceId)" }
        if ($NetworkingOnly -and $change.changeType -notin @('Ignore', 'NoChange')) {
            if ($change.changeType -notin @('Create', 'Modify') -or $change.after.type -notin $networkTypes) {
                throw "Networking-only what-if includes an unexpected or unresolved write: $($change.resourceId)"
            }
        }
        if ($AccessOnly -and $change.changeType -notin @('Ignore', 'NoChange')) {
            $vmId = "$ResourceGroupId/providers/Microsoft.Compute/virtualMachines/vm-$($env:PREFIX)-jump"
            $isRepairUpdate = $RepairAccess -and $change.changeType -eq 'Modify' -and
                $change.resourceId -in @("$vmId/extensions/install-jumpbox-tools", "$vmId/runCommands/initialize-saved-credential")
            if ((!$isRepairUpdate -and $change.changeType -ne 'Create') -or $change.after.type -notin $accessTypes) {
                throw "Access-only what-if includes an unexpected or non-create write: $($change.resourceId)"
            }
            if ($RepairAccess -and $change.after.type -notin @('Microsoft.Compute/virtualMachines/extensions',
                    'Microsoft.Compute/virtualMachines/runCommands', 'Microsoft.Authorization/roleAssignments')) {
                throw 'Access repair must not write the VM, NIC, disk, Bastion or public IP.'
            }
            if ($RepairAccess -and $change.after.type -eq 'Microsoft.Compute/virtualMachines/extensions' -and
                $change.resourceId -ne "$vmId/extensions/install-jumpbox-tools") {
                throw 'Access repair may update only the named tools extension.'
            }
            if ($RepairAccess -and $change.after.type -eq 'Microsoft.Compute/virtualMachines/runCommands' -and
                $change.resourceId -ne "$vmId/runCommands/initialize-saved-credential") {
                throw 'Access repair may execute only the named credential initialization command.'
            }
            if ($change.after.type -eq 'Microsoft.Authorization/roleAssignments') {
                $role = $change.after.properties.roleDefinitionId.Split('/')[-1]
                # ARM what-if omits principalType and unresolved new-VM principal IDs.
                if ($change.after.properties -is [Collections.IDictionary]) {
                    $principalType = $change.after.properties['principalType']
                } else {
                    $typeProperty = $change.after.properties.PSObject.Properties['principalType']
                    $principalType = if ($null -ne $typeProperty) { $typeProperty.Value } else { $null }
                }
                $secretId = "$ResourceGroupId/providers/Microsoft.KeyVault/vaults/$($env:AZURE_KEY_VAULT_NAME)/secrets/jumpbox-admin-password"
                $isLogin = $change.resourceId.StartsWith("$vmId/providers/Microsoft.Authorization/roleAssignments/", [StringComparison]::OrdinalIgnoreCase) -and
                    $role -eq '1c0163c0-47e6-4577-8991-ea5c82e286e4' -and
                    $change.after.properties.principalId -eq $env:OPERATOR_OBJECT_ID -and ($null -eq $principalType -or $principalType -eq 'User')
                $isSecretReader = $change.resourceId.StartsWith("$secretId/providers/Microsoft.Authorization/roleAssignments/", [StringComparison]::OrdinalIgnoreCase) -and
                    $role -eq '4633458b-17de-408a-b874-0445c86b69e6' -and ($null -eq $principalType -or $principalType -eq 'ServicePrincipal')
                if (!$isLogin -and !$isSecretReader) { throw 'Access-only role assignment exceeds the approved VM-login or single-secret scope.' }
            }
        }
    }
}

function Assert-PrivateEndpointResolution {
    param(
        [Parameter(Mandatory)][string]$ExpectedAddress,
        [AllowEmptyCollection()][string[]]$Addresses = @()
    )
    if ($Addresses.Count -eq 0 -or @($Addresses | Where-Object { $_ -ne $ExpectedAddress }).Count) {
        throw "Client DNS does not resolve exclusively to the approved private endpoint $ExpectedAddress. Use an IT-approved private runner or VPN with the linked private DNS; no secret read was attempted."
    }
}
