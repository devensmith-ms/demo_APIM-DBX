#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [Parameter(Mandatory)][string]$AzureConfigDirectory,
    [ValidateSet('A','B')][string]$User='A',
    [string]$ConfigPath,
    [switch]$Login
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase7.Common.ps1')
$root=Split-Path $PSScriptRoot
if($Login) {
    $config=if($ConfigPath){Get-Content -Raw $ConfigPath | ConvertFrom-Json}else{[pscustomobject](Get-Phase7PublicConfig $EnvironmentName)}
    Invoke-Phase7Login $AzureConfigDirectory $config.tenant
}
$arguments=@((Join-Path $root 'tests\support_boundary.py'),'--environment',$EnvironmentName,'--azure-config-dir',(Resolve-Path $AzureConfigDirectory).Path,'--user',$User,'--publish-receipt')
if($ConfigPath) {$arguments+=@('--config',(Resolve-Path $ConfigPath).Path)}
& (Get-Phase7Python) @arguments
if($LASTEXITCODE) {throw 'Private same-user support-boundary proof failed. No public/laptop or identity fallback.'}
