#requires -Version 7.0
[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param(
    [ValidateSet('Plan','Apply')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory,
    [switch]$Approve
)
$ErrorActionPreference='Stop'
if($Mode -eq 'Apply' -and !$Approve) {throw 'Teardown requires -Mode Apply -Approve and interactive confirmation; nothing has been deleted.'}
. (Join-Path $PSScriptRoot 'Phase9.Common.ps1')
$caller=$PSCmdlet
Invoke-Phase9Context $EnvironmentName $AzureConfigDirectory {
    param($context)
    $statePath=Join-Path $context.Directory 'phase9-teardown-state.json'
    if(Test-Path -LiteralPath $statePath) {throw 'A teardown checkpoint already exists. Inspect it and recover explicitly; do not blindly replay a partial deletion.'}
    $apps=@(Get-Phase9Applications $context)
    $resources=@(Invoke-AzJson -Arguments @('resource','list','--resource-group',$context.Group,'--subscription',$context.Subscription))
    foreach($resource in $resources) {
        if(!$resource.id.StartsWith("$($context.GroupId)/",[StringComparison]::OrdinalIgnoreCase)) {throw 'Resource inventory contains an out-of-group resource; refusing deletion.'}
    }
    Write-Host "DELETE resource group: $($context.GroupId)"
    $resources | Select-Object id,type | Format-List | Out-Host
    $apps | Format-Table Name,Id,AppId -AutoSize | Out-Host
    Write-Warning 'This destroys the demo, including workspace-managed data as Azure deletes the workspace. The provider controls managed-RG cleanup. Account-level Unity Catalog metadata or external data may survive. Key Vault/APIM soft-delete retention is not purged. No shared Databricks, VS Code or Azure CLI app/principal will be deleted.'
    if($Mode -eq 'Plan') {Write-Host 'Read-only deletion Plan complete; no deletes or stop actions were invoked.';return}
    if(!$caller.ShouldProcess(($context.GroupId+' and demo application objects '+($apps.Id -join ', ')),'Delete demo resource group, then exactly two Entra app registrations')) {return}
    $phrase='DELETE rg-advmcp-demo AND BOTH DEMO APPS'
    if((Read-Host "Type exactly '$phrase' to proceed") -cne $phrase) {throw 'Teardown confirmation did not match; nothing was deleted.'}
    $state=[pscustomobject]@{stage='group-delete-started';groupId=$context.GroupId;tenantId=$context.Tenant;applicationIds=@($apps.Id);deletedApplicationIds=@();startedAtUtc=[DateTime]::UtcNow.ToString('o')}
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath
    $null=& az group delete --name $context.Group --subscription $context.Subscription --yes --only-show-errors --output none
    if($LASTEXITCODE) {throw 'Demo group deletion failed. Preserve the checkpoint; no application deletion was attempted.'}
    $exists=Invoke-AzJson -Arguments @('group','exists','--name',$context.Group,'--subscription',$context.Subscription)
    if($exists -isnot [bool] -or $exists) {throw 'Demo group absence is not verified; app registrations were preserved.'}
    $state.stage='group-deleted-apps-pending'
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath
    foreach($app in $apps) {
        $fresh=@(Get-Phase9Applications $context -Kind $app.Kind)
        if($fresh.Count -ne 1 -or $fresh[0].Id -ne $app.Id -or $fresh[0].AppId -ne $app.AppId) {throw 'App identity changed after confirmation; preserve checkpoint and inspect.'}
        $null=& az ad app delete --id $app.Id --only-show-errors --output none
        if($LASTEXITCODE) {throw 'Exact demo application deletion failed. Preserve the checkpoint for explicit recovery.'}
        $deadline=[DateTime]::UtcNow.AddMinutes(1)
        do {
            $remaining=Get-Phase4Graph -Path applications -Query @{'$filter'="appId eq '$($app.AppId)'";'$select'='id'}
            if(!@($remaining.value).Count) {break}
            Start-Sleep -Seconds 3
        } while([DateTime]::UtcNow -lt $deadline)
        if(@($remaining.value).Count) {throw 'Application absence was not verified within one minute; inspect propagation/checkpoint before further deletion.'}
        $state.deletedApplicationIds+= $app.Id
        $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath
    }
    $state.stage='teardown-complete'
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath
    Write-Host 'Exact demo resource group and both app registrations verified absent. No purge, shared-principal or direct managed-RG deletion was performed.'
}
