#requires -Version 7.0
param([string]$TemplatePath, [string]$NetworkTemplatePath)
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
    'PHASE1_DEPLOY_APPROVED', 'JUMPBOX_ADMIN_PASSWORD', 'AZURE_KEY_VAULT_NAME', 'OPERATOR_OBJECT_ID')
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
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -NetworkingOnly -Mode Deploy } 'requires -Approve'
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -AccessOnly -Mode Deploy } 'requires -Approve'
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -AccessOnly -NetworkingOnly } 'Select only one'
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
    $scope = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-demo"
    $preview = @{
        status = 'Succeeded'
        changes = @(
            @{ resourceId = "$scope/providers/Microsoft.Network/virtualNetworks/vnet-advmcp-hub"; changeType = 'Create'; after = @{ type = 'Microsoft.Network/virtualNetworks' } },
            @{ resourceId = "$scope/providers/Microsoft.KeyVault/vaults/existing"; changeType = 'Ignore' }
        )
    }
    Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly
    $change = $preview.changes[0]
    $change.after.type = 'Microsoft.KeyVault/vaults'
    Assert-Throws { Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly } 'unexpected or unresolved write'
    $change.after.type = 'Microsoft.Network/bastionHosts'
    Assert-Throws { Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly } 'unexpected or unresolved write'
    $change.after.type = 'Microsoft.Network/virtualNetworks'
    $change.changeType = 'Deploy'
    Assert-Throws { Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly } 'unexpected or unresolved write'
    $change.changeType = 'Delete'
    Assert-Throws { Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly } 'deletion'
    $change.changeType = 'Create'
    $change.resourceId = "$scope-unrelated/providers/Microsoft.Network/virtualNetworks/other"
    Assert-Throws { Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly } 'out-of-scope'
    $change.resourceId = "$scope/providers/Microsoft.Network/privateEndpoints/pe-advmcp-kv"
    $change.after.type = 'Microsoft.Network/privateEndpoints'
    Assert-Phase1WhatIf -Result $preview -ResourceGroupId $scope -NetworkingOnly
    Assert-PrivateEndpointResolution -ExpectedAddress '10.41.2.4' -Addresses @('10.41.2.4')
    foreach ($addresses in @(
        @{ values = @() },
        @{ values = @('20.1.2.3') },
        @{ values = @('10.41.2.5') },
        @{ values = @('10.41.2.4', '20.1.2.3') }
    )) {
        Assert-Throws { Assert-PrivateEndpointResolution -ExpectedAddress '10.41.2.4' -Addresses $addresses.values } 'Client DNS'
    }
    Write-Host 'Passed: private access accepts only the exact endpoint IP and rejects public, wrong, mixed or empty DNS answers.'
    Write-Host 'Passed: networking-only preview rejects vault/Bastion writes, unresolved writes, deletions and out-of-scope changes.'
    $env:AZURE_KEY_VAULT_NAME = 'kv-advmcp-test'
    $env:OPERATOR_OBJECT_ID = '00000000-0000-0000-0000-000000000003'
    $vmId = "$scope/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump"
    $secretId = "$scope/providers/Microsoft.KeyVault/vaults/kv-advmcp-test/secrets/jumpbox-admin-password"
    $accessChange = @{
        changeType = 'Create'
        resourceId = "$vmId/providers/Microsoft.Authorization/roleAssignments/test-login"
        after = @{
            type = 'Microsoft.Authorization/roleAssignments'
            properties = @{
                roleDefinitionId = 'roles/1c0163c0-47e6-4577-8991-ea5c82e286e4'
                principalId = $env:OPERATOR_OBJECT_ID
                principalType = 'User'
            }
        }
    }
    $accessPreview = @{ status = 'Succeeded'; changes = @($accessChange) }
    Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly
    $accessChange.after.properties.principalType = 'ServicePrincipal'
    Assert-Throws { Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly } 'exceeds the approved'
    $accessChange.after.properties.Remove('principalType')
    Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly
    $accessChange.after.properties.principalType = 'User'
    $accessChange.after.properties.principalId = 'another-user'
    Assert-Throws { Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly } 'exceeds the approved'
    $accessChange.resourceId = "$secretId/providers/Microsoft.Authorization/roleAssignments/test-reader"
    $accessChange.after.properties.roleDefinitionId = 'roles/4633458b-17de-408a-b874-0445c86b69e6'
    $accessChange.after.properties.principalType = 'ServicePrincipal'
    Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly
    $accessChange.resourceId = "$scope/providers/Microsoft.Authorization/roleAssignments/broad-reader"
    Assert-Throws { Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly } 'exceeds the approved'
    $accessChange.resourceId = "$secretId/providers/Microsoft.Authorization/roleAssignments/test-reader"
    $accessChange.changeType = 'Modify'
    Assert-Throws { Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly } 'non-create write'
    $accessChange.resourceId = "$vmId/extensions/install-jumpbox-tools"
    $accessChange.after.type = 'Microsoft.Compute/virtualMachines/extensions'
    Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly -RepairAccess
    $accessChange.resourceId = $vmId
    $accessChange.after.type = 'Microsoft.Compute/virtualMachines'
    Assert-Throws { Assert-Phase1WhatIf -Result $accessPreview -ResourceGroupId $scope -AccessOnly -RepairAccess } 'non-create write'
    Write-Host 'Passed: access-only roles are restricted to the verified operator VM login and VM single-secret read scope; modifications are rejected.'
    $diskFixture = @{
        account = $script:account
        id = "$scope/providers/Microsoft.Compute/disks/osdisk-advmcp-jump"
        mergeArguments = @()
    }
    function az {
        $global:LASTEXITCODE = 0
        switch ($args[0..1] -join ' ') {
            'account show' { $diskFixture.account | ConvertTo-Json -Compress }
            'vm show' {
                @{ storageProfile = @{ osDisk = @{ managedDisk = @{ id = $diskFixture.id } } } } | ConvertTo-Json -Depth 5 -Compress
            }
            'tag update' { $diskFixture.mergeArguments = @($args) }
            default { throw 'Unexpected operation during disk-tag verification.' }
        }
    }
    Set-JumpboxDiskTags
    if ('Merge' -notin $diskFixture.mergeArguments -or 'demo=advantage-mcp' -notin $diskFixture.mergeArguments -or
        'owner=test-owner' -notin $diskFixture.mergeArguments) { throw 'Disk tag application must merge required tags, not replace existing tags.' }
    $diskFixture.id = "$scope/providers/Microsoft.Compute/disks/unrelated"
    $diskFixture.mergeArguments = @()
    Assert-Throws { Set-JumpboxDiskTags } 'unexpected OS disk'
    if ($diskFixture.mergeArguments.Count) { throw 'An unexpected disk was modified.' }
    Write-Host 'Passed: OS-disk tags merge without removing existing tags; an unexpected disk is rejected before modification.'
    $networkMocks = @{
        Values = @{}
        Account = $script:account
        PreviewRequested = $false
        PreviewPath = ''
        IncludeVm = $false
        Preview = @{
            status = 'Succeeded'
            changes = @(@{
                resourceId = "$scope/providers/Microsoft.Network/virtualNetworks/vnet-advmcp-hub"
                changeType = 'Create'
                after = @{ type = 'Microsoft.Network/virtualNetworks' }
            })
        }
    }
    foreach ($key in $keys[0..5]) { $networkMocks.Values[$key] = [Environment]::GetEnvironmentVariable($key) }
    function azd {
        if (($args[0..1] -join ' ') -ne 'env get-values') { throw 'Networking-only must not call azd provision.' }
        $global:LASTEXITCODE = 0
        $networkMocks.Values | ConvertTo-Json -Compress
    }
    function az {
        $command = $args[0..1] -join ' '
        $subscriptionIndex = [Array]::IndexOf($args, '--subscription')
        if ($subscriptionIndex -lt 0 -or $args[$subscriptionIndex + 1] -ne $networkMocks.Values.AZURE_SUBSCRIPTION_ID) {
            throw 'Networking-only Azure CLI call is not subscription-pinned.'
        }
        $global:LASTEXITCODE = 0
        switch ($command) {
            'account show' { $networkMocks.Account | ConvertTo-Json -Compress }
            'group exists' { 'true' }
            'group show' { @{ location = 'eastus'; tags = @{ demo = 'advantage-mcp'; owner = 'test-owner' } } | ConvertTo-Json -Compress }
            'resource list' {
                $inventory = @(
                    @{ type = 'Microsoft.OperationalInsights/workspaces'; name = 'log-advmcp-demo' },
                    @{ type = 'Microsoft.Network/virtualNetworks'; name = 'vnet-advmcp-dbx' },
                    @{ type = 'Microsoft.Network/natGateways'; name = 'nat-advmcp-hub' },
                    @{ type = 'Microsoft.Network/natGateways'; name = 'nat-advmcp-dbx' },
                    @{ type = 'Microsoft.KeyVault/vaults'; name = 'kv-advmcp-test' }
                )
                if ($networkMocks.IncludeVm) { $inventory += @{ type = 'Microsoft.Compute/virtualMachines'; name = 'vm-advmcp-jump' } }
                ConvertTo-Json -InputObject $inventory -Compress
            }
            'deployment group' {
                if ($args[2] -ne 'what-if' -or '.\infra\phase1-network.bicepparam' -notin $args -or 'Incremental' -notin $args) {
                    throw 'Networking-only preview used the wrong action, parameters or mode.'
                }
                $networkMocks.PreviewRequested = $true
                $networkMocks.Preview | ConvertTo-Json -Depth 10 -Compress
            }
            default { throw "Forbidden networking-only operation: $command" }
        }
    }
    function Set-Content {
        param([Parameter(Position = 0)][string]$Path, [Parameter(ValueFromPipeline)]$Value)
        process { $networkMocks.PreviewPath = $Path }
    }
    $passwordBefore = $env:JUMPBOX_ADMIN_PASSWORD
    & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -NetworkingOnly -EnvironmentName test
    if (!$networkMocks.PreviewRequested -or $networkMocks.PreviewPath -notlike '*phase1-network-whatif.json' -or $env:JUMPBOX_ADMIN_PASSWORD -ne $passwordBefore) {
        throw 'Networking-only preview failed to isolate its output or preserve the caller environment.'
    }
    $networkMocks.IncludeVm = $true
    Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase1.ps1') -AccessOnly -EnvironmentName test } 'initial-create only'
    Write-Host 'Passed: networking-only wrapper reaches what-if without token retrieval, secret/password operations or provisioning.'
    Write-Host 'Passed: context pinning, tenant/state/input rejection, provisioning gates, explicit CLI errors, password generation.'
} finally {
    Remove-Item Function:\az
    if (Test-Path Function:\azd) { Remove-Item Function:\azd }
    if (Test-Path Function:\Set-Content) { Remove-Item Function:\Set-Content }
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    if ($null -ne $oldExitCode) {
        $global:LASTEXITCODE = $oldExitCode.Value
    } else {
        Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
    }
}
if ($NetworkTemplatePath) {
        $template = Get-Content -Raw -LiteralPath $NetworkTemplatePath | ConvertFrom-Json -Depth 100
        if (@($template.parameters.PSObject.Properties.Name | Where-Object { $_ -match 'password|secret|operator' }).Count) {
            throw 'Networking-only entry point must not have credential parameters.'
        }
        $networkModule = @($template.resources | Where-Object name -Match 'phase1-network')[0]
        if ($networkModule.properties.parameters.deployBastion.value -ne $false) {
            throw 'Networking-only entry point must explicitly defer Bastion.'
        }
        if ($networkModule.properties.parameters.reuseExistingSpokeAndEgress.value -ne $true) {
            throw 'Networking-only entry point must reference existing spoke and egress resources.'
        }
        $network = $networkModule.properties.template
        $bastion = @($network.resources | Where-Object name -Match 'bastion')
        if ($bastion.Count -ne 1 -or $bastion[0].condition -ne "[parameters('deployBastion')]") {
            throw 'Bastion must be conditionally omitted from networking-only deployment.'
        }
        function Assert-NetworkTemplate($Value) {
            if ($null -eq $Value -or $Value -is [string] -or $Value -is [ValueType]) { return }
            if ($Value -is [array]) {
                foreach ($item in $Value) { Assert-NetworkTemplate $item }
            } else {
                foreach ($property in $Value.PSObject.Properties) {
                    if ($property.Name -eq 'type' -and $property.Value -is [string] -and
                        $property.Value -match '^Microsoft\.(KeyVault|Compute|ApiManagement|Databricks)/') {
                        throw "Networking-only template includes an unexpected resource: $($property.Value)"
                    }
                    Assert-NetworkTemplate $property.Value
                }
            }
        }
        Assert-NetworkTemplate $template
        $privateLinkModule = @($template.resources | Where-Object name -Match 'vault-private-link')[0]
        $privateLink = $privateLinkModule.properties.template
        $endpoint = @($privateLink.resources | Where-Object name -Match 'kv-private-endpoint')[0]
        $endpointParams = $endpoint.properties.parameters
        if ($endpointParams.privateLinkServiceConnections.value[0].properties.groupIds[0] -ne 'vault' -or
            $endpointParams.privateLinkServiceConnections.value[0].properties.privateLinkServiceId -ne "[parameters('vaultResourceId')]" -or
            $endpointParams.subnetResourceId.value -notlike '*snet-dbx-pe*' -or
            $endpointParams.privateDnsZoneGroup.value.privateDnsZoneGroupConfigs.Count -ne 1) {
            throw 'Private Link must target the vault group and approved subnet with one DNS zone group.'
        }
        $dns = @($privateLink.resources | Where-Object name -Match 'kv-private-dns')[0]
        if ($dns.properties.parameters.name.value -ne 'privatelink.vaultcore.azure.net' -or
            $dns.properties.parameters.virtualNetworkLinks.value.Count -ne 2 -or
            @($dns.properties.parameters.virtualNetworkLinks.value | Where-Object registrationEnabled -ne $false).Count) {
            throw 'Vault DNS must use the documented zone and two registration-disabled VNet links.'
        }
        Write-Host 'Passed: credential-free continuation omits vault/VM writes, defers Bastion, and wires the private endpoint/DNS.'
}
if ($TemplatePath) {
    $template = Get-Content -Raw -LiteralPath $TemplatePath | ConvertFrom-Json -Depth 100
    $jumpbox = ($template.resources | Where-Object name -Match 'phase1-jumpbox').properties.template
    $tools = @($jumpbox.resources | Where-Object name -Match 'jumpbox-tools')[0].properties.template
    $commandUpperBound = $tools.variables.bootstrap.Length + $tools.variables.command.Length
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
    $security = @($template.resources | Where-Object name -Match 'phase1-security')[0].properties.template
    $vault = @($security.resources | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match '-vault' })[0]
    if ($vault.properties.parameters.publicNetworkAccess.value -ne 'Disabled' -or
        $vault.properties.parameters.networkAcls.value.defaultAction -ne 'Deny' -or
        $vault.properties.parameters.networkAcls.value.bypass -ne 'None') {
        throw 'Full Phase 1 must preserve private-only vault access with no trusted-services bypass.'
    }
}
