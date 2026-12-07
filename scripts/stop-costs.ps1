#requires -Version 7.0
[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param(
    [ValidateSet('Plan','Apply')][string]$Mode='Plan',
    [ValidateSet('All','Warehouse','Jumpbox')][string]$Target='All',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory,
    [switch]$Approve
)
$ErrorActionPreference='Stop'
if($Mode -eq 'Apply' -and !$Approve) {throw 'Stopping costs requires -Mode Apply -Approve after reviewing Plan; no services have been stopped.'}
. (Join-Path $PSScriptRoot 'Phase9.Common.ps1')
$caller=$PSCmdlet
Invoke-Phase9Context $EnvironmentName $AzureConfigDirectory {
    param($context)
    $vm=$null;$warehouse=$null
    if($Target -in @('All','Jumpbox')) {$vm=Get-Phase9Jumpbox $context}
    if($Target -in @('All','Warehouse')) {$warehouse=Invoke-Phase9Warehouse $context}
    $targets=@()
    if($warehouse) {$targets+="Warehouse $($warehouse.Id) ($($warehouse.State))"}
    if($vm) {$targets+="$($vm.Id) ($($vm.Power))"}
    Write-Host ('Targets: '+($targets -join '; '))
    Write-Warning 'This reduces VM/warehouse compute only. APIM, Bastion, NAT, Private Link, disks/storage and telemetry still incur charges; ordinary queries can restart the warehouse.'
    if($Mode -eq 'Plan') {Write-Host 'Read-only Plan complete. No stop/deallocate action was invoked.';return}
    if(!$caller.ShouldProcess(($targets -join '; '),'Stop demo warehouse and/or deallocate exact jumpbox')) {return}
    if($warehouse) {
        $stopped=Invoke-Phase9Warehouse $context -Stop
        Write-Host "Demo warehouse verified $($stopped.State)."
    }
    if($vm -and $vm.Power -ne 'PowerState/deallocated') {
        $current=Get-Phase9Jumpbox $context
        if($current.Power -ne 'PowerState/deallocated') {
            $null=& az vm deallocate --name vm-advmcp-jump --resource-group $context.Group --subscription $context.Subscription --only-show-errors --output none
            if($LASTEXITCODE) {throw 'Jumpbox deallocation failed; no success inferred.'}
        }
        if((Get-Phase9Jumpbox $context).Power -ne 'PowerState/deallocated') {throw 'Jumpbox is not verified deallocated.'}
    }
    if($vm) {Write-Host 'Exact jumpbox verified deallocated. No resources were deleted.'}
}
