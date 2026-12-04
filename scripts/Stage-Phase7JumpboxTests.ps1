#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Stage','Collect','CollectSupport','Restore')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [string]$AzureConfigDirectory,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase5.Common.ps1')
. (Join-Path $PSScriptRoot 'Phase7.Common.ps1')
if($Mode -eq 'Stage' -and !$Approve) {throw 'Staging/starting the existing jumpbox requires -Approve after review and fresh Phase 7 go.'}
$root=Split-Path $PSScriptRoot
$config=Get-Phase7PublicConfig $EnvironmentName
$directory=Join-Path $root ".azure\$EnvironmentName"
$plan=Get-Content -Raw (Join-Path $directory 'phase7-config-once-plan.json') | ConvertFrom-Json
if($plan.run_id -notmatch '^[a-f0-9]{32}$' -or $plan.apim_before -notmatch '^[a-f0-9]{64}$') {throw 'Run the current read-only config-once Plan first.'}
$config.run_id=$plan.run_id
$config.approved_apim_hash=$plan.apim_before
$files=@(
    'tests\gate_a.py','tests\gate5.py','tests\phase7_common.py','tests\phase7_admin.py','tests\support_boundary.py',
    'tests\test_config_once.ps1','tests\test_support_boundary.ps1','tests\requirements-gate-a.txt','tests\requirements-phase7.txt',
    'scripts\Phase7.Common.ps1','sql\phase7-store-count.sql'
)
if($Mode -in @('Plan','Stage')) {
    foreach($file in $files) {if(!(Test-Path -LiteralPath (Join-Path $root $file))) {throw "Missing allowlisted package file: $file"}}
}
if($Mode -eq 'Plan') {
    Write-Host 'Jumpbox plan: start only the existing VM; stage an allowlisted code/public-config package, never caches/tokens. User runs operator and analyst sign-ins locally. Collect returns only nonce/object IDs/config hashes.'
    return
}
if(!$AzureConfigDirectory) {throw 'An explicitly isolated operator AzureConfigDirectory is required.'}
$previous=$env:AZURE_CONFIG_DIR
$zip=$null;$scriptFile=$null
try {
    $env:AZURE_CONFIG_DIR=(Resolve-Path $AzureConfigDirectory).Path
    if($env:AZURE_CONFIG_DIR -eq (Join-Path $HOME '.azure')) {throw 'Do not use the shared/default Azure profile.'}
    $account=Invoke-AzJson -Arguments @('account','show')
    if($account.id -ne $config.subscription -or $account.tenantId -ne $config.tenant) {throw 'Unexpected staging operator subscription/tenant.'}
    $scope=@('--name','vm-advmcp-jump','--resource-group','rg-advmcp-demo','--subscription',$config.subscription)
    if($Mode -eq 'Restore') {
        $stagePath=Join-Path $directory 'phase7-jumpbox-state.json'
        $state=Get-Content -Raw $stagePath | ConvertFrom-Json
        if($state.originalVmState -notin @('PowerState/running','PowerState/stopped','PowerState/deallocated')) {throw 'Original VM state is missing/unsupported.'}
        if($state.originalVmState -ne 'PowerState/running') {
            $operation=if($state.originalVmState -eq 'PowerState/deallocated'){'deallocate'}else{'stop'}
            & az vm $operation @scope --only-show-errors --output none
            if($LASTEXITCODE) {throw 'Could not restore the existing VM power state.'}
            $vm=Invoke-AzJson -Arguments (@('vm','get-instance-view')+$scope)
            if(@($vm.instanceView.statuses | Where-Object code -eq $state.originalVmState).Count -ne 1) {throw 'VM power restoration was not verified.'}
        }
        $state.stage='power-restored'
        $state | ConvertTo-Json | Set-Content $stagePath
        Write-Host 'Original VM power state restored; test objects/profiles/package were not deleted.'
        return
    }
    if($Mode -eq 'CollectSupport') {
        $script=@'
$ErrorActionPreference='Stop'
try {
    $state=Get-Content -Raw 'C:\Users\Public\Documents\AdvantageMcp\phase7-support-result.json' | ConvertFrom-Json
    if($state.run_id -notmatch '^[a-f0-9]{32}$' -or !$state.passed -or !$state.identical -or
        !$state.same_principal_verified -or $state.private_dns -ne '10.41.2.5' -or $state.role -notin @('A','B')) {throw 'Invalid receipt.'}
    $region=if($state.role -eq 'A'){'West'}else{'East'}
    $revenue=if($state.role -eq 'A'){[decimal]3305949.12}else{[decimal]3304187.14}
    foreach($result in @($state.direct_result,$state.gateway_result)) {
        if($result.region -ne $region -or $result.row_count -ne 12500 -or [decimal]$result.total_sales -ne $revenue) {throw 'Invalid result.'}
    }
    $safe=@{run_id=$state.run_id;passed=$true;identical=$true;same_principal_verified=$true;private_dns='10.41.2.5';
        role=$state.role;region=$region;row_count=12500;total_sales=$revenue.ToString([Globalization.CultureInfo]::InvariantCulture);
        verified_at_utc=([DateTimeOffset]::Parse($state.verified_at_utc).ToUniversalTime().ToString('o'))}
    Write-Output ('PHASE7_SUPPORT '+($safe | ConvertTo-Json -Compress))
} catch {throw 'Private support receipt missing/invalid; no file content returned.'}
'@
    } elseif($Mode -eq 'Collect') {
        if(Test-Path (Join-Path $directory 'phase7-config-once-state.json')) {throw 'Receipt is already collected; do not overwrite local user-proof state. Use Verify.'}
        $script=@'
$ErrorActionPreference='Stop'
try {
    $state=Get-Content -Raw 'C:\Users\Public\Documents\AdvantageMcp\phase7-config-once-state.json' | ConvertFrom-Json
    if($state.run_id -notmatch '^[a-f0-9]{32}$' -or $state.genie_space_id -notmatch '^[a-f0-9]{32}$' -or
        $state.apim_before -notmatch '^[a-f0-9]{64}$' -or $state.apim_after -ne $state.apim_before -or
        $state.function -ne 'adv_mcp_demo.sales.store_count_by_region' -or
        $state.stage -ne 'content-created-user-proof-pending') {throw 'Invalid receipt.'}
    $safe=@{stage=$state.stage;run_id=$state.run_id;function=$state.function;genie_space_id=$state.genie_space_id;
        apim_before=$state.apim_before;apim_after=$state.apim_after}
    Write-Output ('PHASE7_RECEIPT '+($safe | ConvertTo-Json -Compress))
} catch {throw 'Config-once receipt missing/invalid; no file content returned.'}
'@
    } else {
        $vm=Invoke-AzJson -Arguments (@('vm','get-instance-view')+$scope)
        $power=@($vm.instanceView.statuses | Where-Object code -like 'PowerState/*')
        if($power.Count -ne 1 -or $power[0].code -notin @('PowerState/running','PowerState/stopped','PowerState/deallocated')) {throw 'Unexpected VM state.'}
        $stagePath=Join-Path $directory 'phase7-jumpbox-state.json'
        if(Test-Path $stagePath) {throw 'A staged package already has saved state. Do not lose its original power-state record.'}
        $remote="C:\ProgramData\AdvantageMcp\Phase7-$($plan.run_id)"
        @{originalVmState=$power[0].code;remotePackage=$remote;run_id=$plan.run_id;stage='staging'} | ConvertTo-Json | Set-Content $stagePath
        & az vm start @scope --only-show-errors --output none
        if($LASTEXITCODE) {throw 'Existing jumpbox start failed.'}
        $zip=[IO.Path]::GetTempFileName()
        $archive=[IO.Compression.ZipArchive]::new([IO.File]::Open($zip,[IO.FileMode]::Create),[IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach($file in $files) {
                [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,(Join-Path $root $file),$file.Replace('\','/')) | Out-Null
            }
            $entry=$archive.CreateEntry('phase7-public-config.json')
            $writer=[IO.StreamWriter]::new($entry.Open(),[Text.UTF8Encoding]::new($false))
            try {$writer.Write(($config | ConvertTo-Json -Depth 10))} finally {$writer.Dispose()}
        } finally {$archive.Dispose()}
        $encoded=[Convert]::ToBase64String([IO.File]::ReadAllBytes($zip))
        $script=@'
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$target='__TARGET__'
if(Test-Path $target) {throw 'Package target already exists; no overwrite.'}
$zip=$target+'.zip'
try {
    [IO.File]::WriteAllBytes($zip,[Convert]::FromBase64String('__ZIP__'))
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$target)
} finally {if(Test-Path $zip) {Remove-Item -LiteralPath $zip}}
Write-Output 'PHASE7_PACKAGE_READY'
'@
        $script=$script.Replace('__TARGET__',$remote).Replace('__ZIP__',$encoded)
    }
    $scriptFile=[IO.Path]::GetTempFileName()
    Set-Content -LiteralPath $scriptFile -Value $script -Encoding utf8
    $result=Invoke-AzJson -Arguments (@('vm','run-command','invoke','--command-id','RunPowerShellScript','--scripts',"@$scriptFile")+$scope)
    $text=($result.value | ForEach-Object message) -join "`n"
    if($text -match '\[stderr\]\s*\S') {throw 'Guest staging/collection action failed; output omitted.'}
    if($Mode -eq 'CollectSupport') {
        if($text -notmatch '(?m)^PHASE7_SUPPORT (\{[^\r\n]*\})\s*$') {throw 'No support receipt returned.'}
        $receipt=$Matches[1] | ConvertFrom-Json
        if($receipt.run_id -ne $plan.run_id) {throw 'Support receipt nonce differs from the current host plan.'}
        $receipt | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $directory 'phase7-support-result.json')
        Write-Host 'Collected verified same-user/private-DNS/identical-business-result support proof.'
    } elseif($Mode -eq 'Collect') {
        if($text -notmatch '(?m)^PHASE7_RECEIPT (\{[^\r\n]*\})\s*$') {throw 'No allowlisted receipt returned.'}
        $receipt=$Matches[1] | ConvertFrom-Json
        if($receipt.run_id -ne $plan.run_id -or $receipt.apim_before -ne $plan.apim_before) {throw 'Receipt does not match the reviewed host plan.'}
        $receipt | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $directory 'phase7-config-once-state.json')
        Write-Host 'Collected exact new object IDs and unchanged-APIM receipt. A/B MCP proofs are still required.'
    } else {
        if($text -notmatch 'PHASE7_PACKAGE_READY') {throw 'Package readiness not confirmed.'}
        $state=Get-Content -Raw $stagePath | ConvertFrom-Json
        $state.stage='staged'
        $state | ConvertTo-Json | Set-Content $stagePath
        Write-Host "Public code/config package staged at $remote. Copy it to your LOCALAPPDATA before setup/sign-in; no caches or tokens were staged."
    }
} finally {
    if($null -ne $scriptFile) {Remove-Item -LiteralPath $scriptFile}
    if($null -ne $zip) {Remove-Item -LiteralPath $zip}
    $env:AZURE_CONFIG_DIR=$previous
}
