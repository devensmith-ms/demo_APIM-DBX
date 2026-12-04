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
