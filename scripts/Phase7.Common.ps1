#requires -Version 7.0
function Get-Phase7Python {
    $path=Join-Path (Split-Path $PSScriptRoot) '.azure\gate-a-venv\Scripts\python.exe'
    if(!(Test-Path $path)) {throw 'Create the isolated x64 test environment and install tests\requirements-phase7.txt first.'}
    return $path
}

function Get-Phase7PublicConfig {
    param([string]$EnvironmentName='advmcp')
    $root=Split-Path $PSScriptRoot
    $output=& azd env get-values --environment $EnvironmentName --output json
    if($LASTEXITCODE) {throw 'Cannot load the azd environment.'}
    $values=$output -join "`n" | ConvertFrom-Json -AsHashtable
    $phase3=Get-Content -Raw (Join-Path $root ".azure\$EnvironmentName\phase3-state.json") | ConvertFrom-Json
    $phase4=Get-Content -Raw (Join-Path $root ".azure\$EnvironmentName\phase4-state.json") | ConvertFrom-Json
    $phase5=Get-Content -Raw (Join-Path $root ".azure\$EnvironmentName\phase5-state.json") | ConvertFrom-Json
    if($phase4.stage -ne 'phase4-complete' -or $phase5.stage -ne 'phase5-complete' -or
        $values.AZURE_SUBSCRIPTION_ID -ne '82c65f50-9b41-45fe-b9f5-7539278c0f28' -or $values.AZURE_TENANT_ID -ne '90c138d3-4b61-4f68-8edd-6af0424b2569') {throw 'Verified demo context is required.'}
    return @{
        tenant=$values.AZURE_TENANT_ID;subscription=$values.AZURE_SUBSCRIPTION_ID;gateway=$phase5.apiUrl
        gateway_app=$phase4.gatewayAppId;client_app=$phase4.clientAppId;space_id=$phase3.genieSpaceId
        user_a=$values.DEMO_USER_A_UPN;user_b=$values.DEMO_USER_B_UPN
        operator_oid=$phase4.operatorObjectId;warehouse_id=$phase3.warehouseId
    }
}

function Invoke-Phase7Login {
    param([Parameter(Mandatory)][string]$Directory,[Parameter(Mandatory)][string]$Tenant)
    if($Tenant -ne '90c138d3-4b61-4f68-8edd-6af0424b2569') {throw 'Sign-in is restricted to the confirmed demo tenant.'}
    $keys=@('AZURE_CONFIG_DIR','AZURE_CORE_ENABLE_BROKER_ON_WINDOWS','AZURE_CORE_LOGIN_EXPERIENCE_V2')
    $saved=@{}
    foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
    try {
        New-Item -ItemType Directory -Force $Directory | Out-Null
        $env:AZURE_CONFIG_DIR=(Resolve-Path $Directory).Path
        if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {throw 'Do not sign into the shared/default Azure profile.'}
        $env:AZURE_CORE_ENABLE_BROKER_ON_WINDOWS='false'
        $env:AZURE_CORE_LOGIN_EXPERIENCE_V2='off'
        & az login --tenant $Tenant --scope '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d/.default' --allow-no-subscriptions --output none
        if($LASTEXITCODE) {throw 'Isolated sign-in failed; no alternate identity/token flow.'}
    } finally {
        foreach($key in $keys) {
            if($null -eq $saved[$key]) {
                if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
            } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
        }
    }
}
