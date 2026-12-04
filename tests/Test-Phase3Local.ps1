#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\scripts\Phase3.Common.ps1')
function Assert-Throws([scriptblock]$Action,[string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected a failure containing $Expected."
}
Assert-Phase3Users 'west@example.invalid' 'east@example.invalid' 'operator@example.invalid'
Assert-Throws { Assert-Phase3Users '' 'east@example.invalid' 'operator@example.invalid' } 'Real demo user'
Assert-Throws { Assert-Phase3Users 'west@example.invalid' 'west@example.invalid' 'operator@example.invalid' } 'distinct'
Assert-Throws { Assert-Phase3Users 'operator@example.invalid' 'east@example.invalid' 'operator@example.invalid' } 'distinct'
Assert-Throws { Assert-Phase3Users 'west`@example.invalid' 'east@example.invalid' 'operator@example.invalid' } 'Real demo user'
$missing = Get-Phase3UserPlan -Upn 'west@example.invalid' -Lookup ([pscustomobject]@{totalResults=0})
if ($missing.existing -ne $false -or $null -ne $missing.id) { throw 'A zero-result SCIM lookup without Resources must plan a new user.' }
$existing = [pscustomobject]@{totalResults=1;Resources=@([pscustomobject]@{id='123';userName='west@example.invalid';active=$true})}
$planned = Get-Phase3UserPlan -Upn 'west@example.invalid' -Lookup $existing
if (!$planned.existing -or $planned.id -ne '123') { throw 'An active matching user without groups must be preserved.' }
Assert-Throws { Get-Phase3UserPlan -Upn 'west@example.invalid' -Lookup ([pscustomobject]@{totalResults=1}) } 'count does not match'
Assert-Throws { Get-Phase3UserPlan -Upn 'east@example.invalid' -Lookup $existing } 'unexpected principal'
$existing.Resources[0] | Add-Member -NotePropertyName groups -NotePropertyValue @([pscustomobject]@{display='admins'})
Assert-Throws { Get-Phase3UserPlan -Upn 'west@example.invalid' -Lookup $existing } 'active non-admin'
Assert-Throws { & (Join-Path $PSScriptRoot '..\scripts\Invoke-Phase3.ps1') -Mode Apply } 'requires -Approve'
Assert-Throws { Invoke-Phase3Api -Method post -Path 'https://other.invalid/api/2.0/sql/warehouses' } 'outside the Phase 3'
Assert-Throws { Invoke-Phase3Api -Method patch -Path '/api/2.0/workspace-conf' } 'outside the Phase 3'
$grants=@(Get-Phase3Grants 'west@example.invalid' 'east@example.invalid' 'operator@example.invalid')
if (@($grants | Where-Object { $_ -match 'finance' -and $_ -match 'east@' }).Count -or
    @($grants | Where-Object { $_ -match 'security|ALL PRIVILEGES|MODIFY|OWNER' }).Count) {
    throw 'Demo grants expose finance to B, security metadata, writes or ownership.'
}
if (@($grants | Where-Object { $_ -match 'finance' -and $_ -match 'west@' }).Count -ne 2) { throw 'User A lacks the intended finance grants.' }
$managedLocation='abfss://unity-catalog-storage@teststorage.dfs.core.windows.net/123/adv_mcp_demo'
$sql=Get-Phase3Statements -ManagedLocation $managedLocation
if($sql[0] -notlike "*MANAGED LOCATION '$managedLocation'*") { throw 'Catalog creation must use its validated explicit workspace storage location.' }
Assert-Throws { Get-Phase3Statements -ManagedLocation "abfss://other.invalid/root' injected" } 'Invalid workspace-scoped'
$oldPrefix=$env:PREFIX
$oldSubscription=$env:AZURE_SUBSCRIPTION_ID
try {
    $env:PREFIX='advmcp'
    $env:AZURE_SUBSCRIPTION_ID='00000000-0000-0000-0000-000000000001'
    $accountId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-advmcp-dbx-managed/providers/Microsoft.Storage/storageAccounts/teststorage"
    $location=[pscustomobject]@{name='dbw_advmcp_demo';url='abfss://unity-catalog-storage@teststorage.dfs.core.windows.net/123';read_only=$false}
    if((Get-Phase3CatalogRoot $location '123' @($accountId)) -ne $managedLocation) { throw 'Catalog managed location was not scoped to the demo path.' }
    Assert-Throws { Get-Phase3CatalogRoot $location '456' @($accountId) } 'exact workspace'
    Assert-Throws { Get-Phase3CatalogRoot $location '123' @('other-account') } 'exact workspace'
} finally {
    $env:PREFIX=$oldPrefix
    $env:AZURE_SUBSCRIPTION_ID=$oldSubscription
}
$effective=[pscustomobject]@{privilege_assignments=@([pscustomobject]@{privileges=@([pscustomobject]@{privilege='SELECT';inherited_from_type='SCHEMA'})})}
if('SELECT' -notin @(Get-Phase3PrivilegeNames $effective)) { throw 'Object-shaped inherited effective SELECT was not detected.' }
$joined=$sql -join "`n"
if ($joined -match '(?i)\b(DROP|REPLACE|TRUNCATE|is_account_group_member)\b') { throw 'Initial-create SQL must not overwrite data or add an admin bypass.' }
$create=@($sql | Where-Object { $_ -match '^CREATE TABLE adv_mcp_demo.sales.sales_daily' })
if ($create.Count -ne 1 -or $create[0] -notmatch 'WITH ROW FILTER') { throw 'sales_daily must be protected at creation, not after its first load.' }
if ($joined -notmatch 'range\(50000\)' -or $joined -notmatch 'lower\(session_user\(\)\)') { throw 'Synthetic row count or session-identity policy is missing.' }
if (@($sql | Where-Object { $_ -match '^CREATE FUNCTION adv_mcp_demo.sales' -and $_ -match 'EXISTS' -and $_ -match 'session_user\(\)' }).Count -ne 2) {
    throw 'Both owner-authorized SQL functions must explicitly enforce session-region mappings.'
}
$genie=Get-Phase3GenieRequest -WarehouseId '0123456789abcdef'
$tables=@(($genie.serialized_space | ConvertFrom-Json).data_sources.tables.identifier)
if (($tables -join "`n") -cne (($tables | Sort-Object -CaseSensitive) -join "`n")) {
    throw 'Genie rejects data source tables not sorted by identifier.'
}
function Invoke-Phase3Api {
    param($Method,$Path,$Body)
    if ($Path -ne '/api/2.0/sql/statements') { throw 'Unexpected SQL request.' }
    if ($Body.disposition -ne 'INLINE') { throw 'SQL must not return credential-bearing external result links.' }
    [pscustomobject]@{statement_id='test-statement';status=[pscustomobject]@{state='FAILED';error=[pscustomobject]@{error_code='BAD_REQUEST'}}}
}
Assert-Throws { Invoke-Phase3Sql -WarehouseId '0123456789abcdef' -Sql 'SELECT 1' } 'SQL failed'
Write-Host 'Passed: real/distinct principals, initial-create/approval/API boundaries, scoped grants, filter-before-load, session-safe functions and failed-SQL rejection.'
