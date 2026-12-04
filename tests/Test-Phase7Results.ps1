#requires -Version 7.0
param([ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp')
$ErrorActionPreference='Stop'
$directory=Join-Path (Split-Path $PSScriptRoot) ".azure\$EnvironmentName"
$matrix=Get-Content -Raw (Join-Path $directory 'phase7-gateway-result.json') | ConvertFrom-Json
$config=Get-Content -Raw (Join-Path $directory 'phase7-config-once-state.json') | ConvertFrom-Json
$support=Get-Content -Raw (Join-Path $directory 'phase7-support-result.json') | ConvertFrom-Json
$telemetry=Get-Content -Raw (Join-Path $directory 'phase7-telemetry-result.json') | ConvertFrom-Json
$jumpbox=Get-Content -Raw (Join-Path $directory 'phase7-jumpbox-state.json') | ConvertFrom-Json
if($jumpbox.stage -ne 'power-restored' -or $jumpbox.run_id -ne $config.run_id) {throw 'Restore the recorded VM power state after guest work before marking completion.'}
if(!$matrix.passed -or !$matrix.users.A.passed -or !$matrix.users.B.passed -or
    !$matrix.expired_token.passed -or !$matrix.expired_token.genuine_signed_token) {throw 'Actual A/B and genuine-expired-token matrix proof is incomplete.'}
foreach($name in @('no_token','wrong_audience','expired_token')) {
    if($matrix.negatives.$name.status -ne 401 -or !$matrix.negatives.$name.bearer_challenge) {throw 'Every required negative must return actual 401/Bearer.'}
}
if(!$matrix.users.A.finance.allowed -or $matrix.users.B.finance.allowed -or !$matrix.users.B.finance.permission_denial_verified) {throw 'Finance asymmetry is unproven.'}
if($config.stage -ne 'config-once-complete' -or !$config.a_b_mcp_verified -or $config.apim_before -ne $config.apim_after -or
    !$matrix.users.A.config_once.passed -or !$matrix.users.B.config_once.passed) {throw 'Config-once needs both actual user calls and final unchanged-APIM verification.'}
if(!$support.passed -or !$support.identical -or !$support.same_principal_verified -or
    $support.private_dns -ne '10.41.2.5' -or $support.run_id -ne $config.run_id) {throw 'Private same-user support-boundary proof is incomplete/stale.'}
foreach($role in @('A','B')) {
    if(!$telemetry.$role.passed -or $telemetry.$role.sensitiveContextCount -ne 0) {throw 'Per-user telemetry/privacy proof is incomplete.'}
}
@{stage='phase7-functional-complete';public_lockdown_proven=$false;phase6='Deferred; must still be applied and verified';
    verifiedAtUtc=[DateTime]::UtcNow.ToString('o');run_id=$config.run_id} |
    ConvertTo-Json | Set-Content (Join-Path $directory 'phase7-state.json')
Write-Host 'Phase 7 functional tests complete. This does not prove private-only isolation or finish deferred Phase 6.'
