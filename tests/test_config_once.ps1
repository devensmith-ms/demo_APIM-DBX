#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply','Verify')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory,
    [string]$ConfigPath,
    [switch]$Login,
    [switch]$Approve
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase7.Common.ps1')
if($Mode -eq 'Apply' -and !$Approve) {throw 'Config-once Apply needs -Approve after review/fresh go; run writes only from the jumpbox.'}
$root=Split-Path $PSScriptRoot
if($Login) {
    $config=if($ConfigPath){Get-Content -Raw $ConfigPath | ConvertFrom-Json}else{[pscustomobject](Get-Phase7PublicConfig $EnvironmentName)}
    Invoke-Phase7Login $AzureConfigDirectory $config.tenant
}
$arguments=@((Join-Path $root 'tests\phase7_admin.py'),'--mode',$Mode,'--environment',$EnvironmentName,'--azure-config-dir',(Resolve-Path $AzureConfigDirectory).Path)
if($ConfigPath) {$arguments+=@('--config',(Resolve-Path $ConfigPath).Path)}
if($Approve) {$arguments+='--approve'}
if($Mode -eq 'Apply') {$arguments+='--publish-receipt'}
& (Get-Phase7Python) @arguments
if($LASTEXITCODE) {throw 'Config-once operator step failed. Preserve partial state; no overwrite, implicit recovery or APIM edit.'}
