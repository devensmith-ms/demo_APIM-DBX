#requires -Version 7.0
param([string]$TemplatePath, [string]$RepairTemplatePath)
$ErrorActionPreference = 'Stop'
$guest = Join-Path $PSScriptRoot '..\scripts\Initialize-JumpboxCredential.ps1'
$state = @{}
$fixture = 'Saved-Test-Password-Not-A-Real-Secret-123!'

function Assert-Throws([scriptblock]$Action, [string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected failure containing $Expected."
}
function Resolve-DnsName {
    param($Name, $Type, [switch]$DnsOnly)
    [pscustomobject]@{ Type = 'A'; IPAddress = $state.ip }
}
function Invoke-RestMethod {
    param($Uri, $Headers, [switch]$NoProxy, $TimeoutSec)
    if ($Uri -notlike 'http://169.254.169.254/metadata/identity/*' -or $Headers.Metadata -ne 'true' -or !$NoProxy) {
        throw 'Unexpected token request.'
    }
    $state.tokens++
    @{ access_token = 'fake-managed-identity-token' }
}
function Invoke-WebRequest {
    param($Uri, $Headers, [switch]$SkipHttpErrorCheck, [switch]$NoProxy, $TimeoutSec)
    if ($Uri -ne 'https://test-vault.vault.azure.net/secrets/jumpbox-admin-password?api-version=7.4' -or
        !$NoProxy -or $Headers.Authorization -ne 'Bearer fake-managed-identity-token') {
        throw 'Unexpected secret request.'
    }
    $state.reads++
    $status = if ($state.deny -or ($state.retryOnce -and $state.reads -eq 1)) { 403 } else { 200 }
    [pscustomobject]@{ StatusCode = $status; Content = (@{ value = $fixture } | ConvertTo-Json -Compress) }
}
function Set-LocalUser {
    param($Name, [Security.SecureString]$Password)
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    try {
        if ($Name -ne 'advadmin' -or [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer) -ne $fixture) {
            throw 'The local account was not set to the saved fixture password.'
        }
    } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
    $state.sets++
}
function Start-Sleep { param($Seconds) }
function New-Item { param($ItemType, [switch]$Force, [Parameter(Position = 0)]$Path) }
function Set-Content {
    param([Parameter(Position = 0)]$Path, [Parameter(ValueFromPipeline)]$Value)
    process {
        if ($Value -like "*$fixture*") { throw 'Secret value was persisted.' }
        $state.marker = $true
    }
}
try {
    $state = @{ ip = '20.1.2.3'; tokens = 0; reads = 0; sets = 0; marker = $false; deny = $false; retryOnce = $false }
    Assert-Throws { & $guest -VaultName test-vault -ExpectedAddress '10.41.2.4' } 'Guest vault DNS'
    if ($state.tokens -or $state.reads -or $state.sets) { throw 'Public DNS did not stop before token/secret use.' }
    $state.ip = '10.41.2.4'
    $state.retryOnce = $true
    $output = & $guest -VaultName test-vault -ExpectedAddress '10.41.2.4'
    if ($state.reads -ne 2 -or $state.sets -ne 1 -or !$state.marker -or ($output -join "`n") -like "*$fixture*") {
        throw 'Private bootstrap did not preserve the saved password, retry authorization, or redact output.'
    }
    $state = @{ ip = '10.41.2.4'; tokens = 0; reads = 0; sets = 0; marker = $false; deny = $true; retryOnce = $false }
    Assert-Throws { & $guest -VaultName test-vault -ExpectedAddress '10.41.2.4' } 'Private vault read failed'
    if ($state.reads -ne 10 -or $state.sets -or $state.marker) { throw 'Denied secret access did not fail closed after bounded retries.' }
    Write-Host 'Passed: public DNS blocks token/secret use; private bootstrap preserves the saved password; denied access fails closed and secrets are not persisted/output.'
} finally {
    foreach ($name in @('Resolve-DnsName','Invoke-RestMethod','Invoke-WebRequest','Set-LocalUser','Start-Sleep','New-Item','Set-Content')) {
        Remove-Item -LiteralPath "Function:\$name"
    }
}
if ($TemplatePath) {
    $template = Get-Content -Raw $TemplatePath | ConvertFrom-Json -Depth 100
    if ($template.parameters.bootstrapAdminPassword.type -ne 'secureString') { throw 'Bootstrap password must remain a secure ARM parameter.' }
    $configuration = @($template.resources | Where-Object name -Match 'access-configuration')[0]
    if ($configuration.properties.parameters.vmPrincipalId.value -notlike '*outputs.principalId.value*') {
        throw 'Initial access configuration must use the created VM identity.'
    }
    $access = $configuration.properties.template
    $roles = @($access.resources | Where-Object type -eq 'Microsoft.Authorization/roleAssignments')
    if ($roles.Count -ne 2) { throw 'Expected only VM login and single-secret reader roles.' }
    $reader = @($roles | Where-Object { $_.properties.principalType -eq 'ServicePrincipal' })[0]
    if ($reader.scope -notlike '*jumpbox-admin-password*' -or
        $reader.properties.roleDefinitionId -notlike '*4633458b-17de-408a-b874-0445c86b69e6*' -or
        $reader.properties.principalId -ne "[parameters('vmPrincipalId')]") {
        throw 'Managed identity reader must be scoped to the saved password secret only.'
    }
    $run = @($access.resources | Where-Object type -eq 'Microsoft.Compute/virtualMachines/runCommands')[0]
    if (!$run.properties.treatFailureAsDeploymentFailure -or $run.properties.asyncExecution -or
        $run.properties.source.scriptShell -ne 'Powershell7') { throw 'Guest initialization must block deployment and use the installed PowerShell 7.' }
    if (@($template.resources | Where-Object type -in @('Microsoft.KeyVault/vaults','Microsoft.KeyVault/vaults/secrets')).Count) {
        throw 'Access-only deployment must not create or replace a vault/secret.'
    }
    $vmModule = @($template.resources | Where-Object name -Match 'access-jumpbox')[0]
    if ($vmModule.properties.parameters.enableEntraLogin.value -ne $true) { throw 'No-VPN VM must enable its system identity and Entra login.' }
    $vmConfiguration = @($vmModule.properties.template.resources | Where-Object name -Match 'jumpbox-vm')[0]
    if (($vmConfiguration.properties.parameters.managedIdentities | ConvertTo-Json -Depth 4 -Compress) -notlike '*systemAssigned*') {
        throw 'The AVM requires an explicit managedIdentities input to enable the VM system identity.'
    }
    Write-Host 'Passed: secure bootstrap parameter, exact secret-reader scope, Entra login, failure-propagating guest command and no vault/secret writes.'
}
if ($RepairTemplatePath) {
    $repair = Get-Content -Raw $RepairTemplatePath | ConvertFrom-Json -Depth 100
    if (@($repair.parameters.PSObject.Properties.Name | Where-Object { $_ -match 'password' }).Count) {
        throw 'Repair must not take any password parameter.'
    }
    function Assert-RepairResources($Template) {
        foreach ($resource in $Template.resources) {
            if ($resource.type -eq 'Microsoft.Resources/deployments') {
                Assert-RepairResources $resource.properties.template
            } elseif ($resource.type -notin @('Microsoft.Compute/virtualMachines/extensions',
                    'Microsoft.Compute/virtualMachines/runCommands','Microsoft.Authorization/roleAssignments')) {
                throw "Repair includes an unexpected resource write: $($resource.type)"
            }
        }
    }
    Assert-RepairResources $repair
    Write-Host 'Passed: repair has no password input and cannot redeploy the VM, NIC, disk, vault or Bastion.'
}
