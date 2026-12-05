#requires -Version 7.0
$ErrorActionPreference='Stop'
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try {& $Action} catch {
        if($_.Exception.Message -like "*$Expected*") {return}
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Throws {& (Join-Path $PSScriptRoot 'test_config_once.ps1') -Mode Apply -AzureConfigDirectory 'unused'} 'needs -Approve'
Assert-Throws {& (Join-Path $PSScriptRoot '..\scripts\Stage-Phase7JumpboxTests.ps1') -Mode Stage} 'requires -Approve'
. (Join-Path $PSScriptRoot '..\scripts\Phase7.Common.ps1')
Assert-Throws {Invoke-Phase7Login 'unused' 'other-tenant'} 'restricted to the confirmed'
$keys=@('AZURE_CONFIG_DIR','AZURE_CORE_ENABLE_BROKER_ON_WINDOWS','AZURE_CORE_LOGIN_EXPERIENCE_V2')
$saved=@{}
foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
$oldExitCode=Get-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
$loginDirectory=Join-Path ([IO.Path]::GetTempPath()) ('phase7-login-'+[guid]::NewGuid().ToString('N'))
try {
    function az {
        if($args[0] -ne 'login' -or $env:AZURE_CORE_ENABLE_BROKER_ON_WINDOWS -ne 'false' -or
            $env:AZURE_CORE_LOGIN_EXPERIENCE_V2 -ne 'off' -or $env:AZURE_CONFIG_DIR -ne $loginDirectory) {
            throw 'Login did not use the expected isolated environment.'
        }
        $global:LASTEXITCODE=$script:loginExitCode
    }
    foreach($unset in @($true,$false)) {
        foreach($script:loginExitCode in @(0,1)) {
            $expected=@{AZURE_CONFIG_DIR=$loginDirectory;AZURE_CORE_ENABLE_BROKER_ON_WINDOWS='true';AZURE_CORE_LOGIN_EXPERIENCE_V2='on'}
            foreach($key in $keys) {
                if($unset) {
                    if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
                } else {[Environment]::SetEnvironmentVariable($key,$expected[$key])}
            }
            if($script:loginExitCode) {
                Assert-Throws {Invoke-Phase7Login $loginDirectory '90c138d3-4b61-4f68-8edd-6af0424b2569'} 'Isolated sign-in failed'
            } else {Invoke-Phase7Login $loginDirectory '90c138d3-4b61-4f68-8edd-6af0424b2569'}
            foreach($key in $keys) {
                $actual=[Environment]::GetEnvironmentVariable($key)
                if(($unset -and $null -ne $actual) -or (!$unset -and $actual -cne $expected[$key])) {
                    throw "Login failed to restore $key (unset=$unset, exit=$script:loginExitCode)."
                }
            }
        }
    }
} finally {
    Remove-Item Function:\az
    foreach($key in $keys) {
        if($null -eq $saved[$key]) {
            if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key"}
        } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
    if($null -ne $oldExitCode) {$global:LASTEXITCODE=$oldExitCode.Value}
    else {Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue}
    if(Test-Path -LiteralPath $loginDirectory) {Remove-Item -LiteralPath $loginDirectory -Recurse -Force}
}
$root=Split-Path $PSScriptRoot
foreach($relative in @('scripts\Phase7.Common.ps1','scripts\Stage-Phase7JumpboxTests.ps1','tests\test_config_once.ps1','tests\test_support_boundary.ps1')) {
    $errors=$null
    $null=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $relative),[ref]$null,[ref]$errors)
    if($errors.Count) {throw ($errors.Message -join '; ')}
}
$ddl=Get-Content -Raw (Join-Path $root 'sql\phase7-store-count.sql')
if($ddl -notmatch '^CREATE FUNCTION adv_mcp_demo.sales.store_count_by_region\(\)' -or
    $ddl -notmatch 'session_user\(\)' -or $ddl -notmatch 'security.user_region' -or
    $ddl -match '(?i)\b(DROP|REPLACE|TRUNCATE|is_account_group_member)\b') {throw 'The new initial-create function must preserve the querying user region boundary.'}
Write-Host 'Passed: config-once/staging approval, isolated tenant sign-in, script parsing and caller-safe initial-create SQL.'
