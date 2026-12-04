#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [switch]$Login,
    [switch]$UseApprovedFunctionSuffix
)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$values=& azd env get-values --environment $EnvironmentName --output json
if ($LASTEXITCODE) { throw 'Unable to load the azd environment.' }
$values=$values -join "`n" | ConvertFrom-Json -AsHashtable
foreach ($key in @('AZURE_TENANT_ID','DEMO_USER_A_UPN')) {
    if (!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) { throw "Missing $key in the ignored environment." }
}
$statePath=Join-Path $root ".azure\$EnvironmentName\phase3-state.json"
if (!(Test-Path $statePath)) { throw 'Phase 3 content must be created and verified before Gate A.' }
$state=Get-Content -Raw $statePath | ConvertFrom-Json
if ($state.stage -notin @('content-created-gate-a-pending','phase3-complete')) { throw 'Phase 3 content is incomplete; stop for recovery before Gate A.' }
$directory=Join-Path $root ".azure\$EnvironmentName\gate-a-user-a"
if ($Login) {
    New-Item -ItemType Directory -Force $directory | Out-Null
    $previous=$env:AZURE_CONFIG_DIR
    try {
        $env:AZURE_CONFIG_DIR=$directory
        & az login --tenant $values.AZURE_TENANT_ID --scope '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d/.default' --allow-no-subscriptions --output none
        if ($LASTEXITCODE) { throw 'Interactive demo-user-A Azure login failed. No auth fallback is allowed.' }
    } finally { $env:AZURE_CONFIG_DIR=$previous }
}
$python=Join-Path $root '.azure\gate-a-venv\Scripts\python.exe'
if (!(Test-Path $python)) { throw 'Create the documented x64 Gate A venv and install tests\requirements-gate-a.txt first.' }
$arguments=@((Join-Path $root 'tests\gate_a.py'),'--azure-config-dir',$directory,
    '--tenant',$values.AZURE_TENANT_ID,'--user-a',$values.DEMO_USER_A_UPN,'--genie-space-id',$state.genieSpaceId,
    '--output',(Join-Path $root ".azure\$EnvironmentName\gate-a-result.json"))
if ($UseApprovedFunctionSuffix) { $arguments+='--approved-function-suffix' }
& $python @arguments
if ($LASTEXITCODE) { throw 'Gate A failed. STOP before Phase 4/5. Review the sanitized result; do not change auth or endpoint families without approval.' }
$state.stage='phase3-complete'
$state | ConvertTo-Json | Set-Content -LiteralPath $statePath
Write-Host 'Gate A passed direct Entra-user functions and Genie initialize/discovery/tool calls. No gateway was used.'
