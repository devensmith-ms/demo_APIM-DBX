#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase4.Common.ps1')

function Invoke-Phase9Context {
    param(
        [Parameter(Mandatory)][string]$EnvironmentName,
        [Parameter(Mandatory)][string]$AzureConfigDirectory,
        [Parameter(Mandatory)][scriptblock]$Action
    )
    $keys=@('AZURE_CONFIG_DIR','OWNER_TAG')
    $saved=@{}
    foreach($key in $keys) {$saved[$key]=[Environment]::GetEnvironmentVariable($key)}
    try {
        $profile=(Resolve-Path -LiteralPath $AzureConfigDirectory).Path
        if($profile -eq (Join-Path $HOME '.azure')) {throw 'Use an isolated operator profile, never the shared/default Azure profile.'}
        $root=Split-Path $PSScriptRoot
        Push-Location $root
        try {
            $values=& azd env get-values --environment $EnvironmentName --output json
            if($LASTEXITCODE) {throw 'Cannot load the existing azd environment.'}
            $values=$values -join "`n" | ConvertFrom-Json
        } finally {Pop-Location}
        if($values.AZURE_SUBSCRIPTION_ID -ne '82c65f50-9b41-45fe-b9f5-7539278c0f28' -or
            $values.AZURE_TENANT_ID -ne '90c138d3-4b61-4f68-8edd-6af0424b2569' -or
            $values.PREFIX -ne 'advmcp' -or $values.AZURE_LOCATION -ne 'eastus' -or
            [string]::IsNullOrWhiteSpace($values.OWNER_TAG)) {throw 'Lifecycle actions are pinned to the existing East US advmcp demo subscription/tenant/owner.'}
        $env:AZURE_CONFIG_DIR=$profile
        $env:OWNER_TAG=$values.OWNER_TAG
        $account=Invoke-AzJson -Arguments @('account','show')
        if($account.id -ne $values.AZURE_SUBSCRIPTION_ID -or $account.tenantId -ne $values.AZURE_TENANT_ID -or
            $account.state -ne 'Enabled' -or $account.user.type -ne 'user') {throw 'Isolated operator subscription/tenant/user context mismatch.'}
        $context=[pscustomobject]@{
            Subscription=$account.id
            Tenant=$account.tenantId
            Owner=$values.OWNER_TAG
            Group='rg-advmcp-demo'
            GroupId="/subscriptions/$($account.id)/resourceGroups/rg-advmcp-demo"
            WorkspaceHost='https://adb-7405604969099787.7.azuredatabricks.net'
            WarehouseId='3db7736e8cb7e84c'
            Directory=(Join-Path $root ".azure\$EnvironmentName")
        }
        $group=Invoke-AzJson -Arguments @('group','show','--name',$context.Group,'--subscription',$context.Subscription)
        if($group.id -ne $context.GroupId -or $group.location -ne 'eastus' -or
            $group.tags.demo -ne 'advantage-mcp' -or $group.tags.owner -cne $context.Owner) {throw 'The exact demo resource-group identity/location/tags are required.'}
        & $Action $context
    } finally {
        foreach($key in $keys) {
            if($null -eq $saved[$key]) {
                if(Test-Path -LiteralPath "Env:\$key") {Remove-Item -LiteralPath "Env:\$key" -WhatIf:$false -Confirm:$false}
            } else {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
        }
    }
}

function Get-Phase9Jumpbox {
    param([Parameter(Mandatory)]$Context)
    $vm=Invoke-AzJson -Arguments @('vm','get-instance-view','--name','vm-advmcp-jump','--resource-group',$Context.Group,'--subscription',$Context.Subscription)
    if($vm.id -ne "$($Context.GroupId)/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump" -or
        $vm.tags.demo -ne 'advantage-mcp' -or $vm.tags.owner -cne $Context.Owner) {throw 'Refusing a jumpbox that does not match the exact demo ID/tags.'}
    $power=@($vm.instanceView.statuses | Where-Object code -like 'PowerState/*')
    if($power.Count -ne 1 -or $power[0].code -notin @('PowerState/running','PowerState/stopped','PowerState/deallocated')) {
        throw 'Jumpbox must have a stable, known power state before lifecycle actions.'
    }
    [pscustomobject]@{Id=$vm.id;Power=$power[0].code}
}

function Invoke-Phase9Warehouse {
    param([Parameter(Mandatory)]$Context,[switch]$Stop)
    $workspace=Invoke-AzJson -Arguments @('resource','show','--ids',"$($Context.GroupId)/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo",'--api-version','2024-05-01','--subscription',$Context.Subscription)
    if([string]$workspace.properties.workspaceId -ne '7405604969099787' -or
        "https://$($workspace.properties.workspaceUrl)" -ne $Context.WorkspaceHost -or
        $workspace.properties.managedResourceGroupId -ne "/subscriptions/$($Context.Subscription)/resourceGroups/rg-advmcp-dbx-managed") {throw 'Unexpected Databricks workspace identity or managed resource group.'}
    if($workspace.properties.publicNetworkAccess -eq 'Disabled') {
        $addresses=@([Net.Dns]::GetHostAddresses('adb-7405604969099787.7.azuredatabricks.net') | ForEach-Object IPAddressToString | Sort-Object -Unique)
        if($addresses.Count -ne 1 -or $addresses[0] -ne '10.41.2.5') {throw 'Workspace is locked down. Run the Warehouse target privately from the jumpbox, then the Jumpbox target from this laptop. No public/token-relay fallback.'}
    } elseif($workspace.properties.publicNetworkAccess -ne 'Enabled') {throw 'Unknown workspace public-access state.'}
    $saved=@{}
    foreach($item in Get-ChildItem Env: | Where-Object Name -like 'DATABRICKS_*') {$saved[$item.Name]=$item.Value}
    try {
        foreach($key in $saved.Keys) {Remove-Item -LiteralPath "Env:\$key" -WhatIf:$false -Confirm:$false}
        $env:DATABRICKS_HOST=$Context.WorkspaceHost
        $env:DATABRICKS_AUTH_TYPE='azure-cli'
        $env:DATABRICKS_CONFIG_FILE=Join-Path $Context.Directory 'phase3.databrickscfg'
        $warehouse=Invoke-Phase9WarehouseCommand $Context.WarehouseId get
        $tags=@{}
        foreach($tag in $warehouse.tags.custom_tags) {$tags[$tag.key]=$tag.value}
        if($warehouse.id -ne '3db7736e8cb7e84c' -or $warehouse.name -ne 'advmcp-demo-sql' -or
            !$warehouse.enable_serverless_compute -or $tags.demo -ne 'advantage-mcp' -or $tags.owner -cne $Context.Owner) {throw 'Refusing to stop a warehouse that does not match the saved demo ID/name/tags.'}
        if($Stop -and $warehouse.state -ne 'STOPPED') {
            Invoke-Phase9WarehouseCommand $Context.WarehouseId stop
            $warehouse=Invoke-Phase9WarehouseCommand $Context.WarehouseId get
            if($warehouse.id -ne $Context.WarehouseId -or $warehouse.state -ne 'STOPPED') {throw 'The exact demo warehouse is not verified STOPPED.'}
        }
        [pscustomobject]@{Id=$warehouse.id;Name=$warehouse.name;State=$warehouse.state}
    } finally {
        foreach($item in @(Get-ChildItem Env: | Where-Object Name -like 'DATABRICKS_*')) {Remove-Item -LiteralPath "Env:\$($item.Name)" -WhatIf:$false -Confirm:$false}
        foreach($key in $saved.Keys) {[Environment]::SetEnvironmentVariable($key,$saved[$key])}
    }
}

function Invoke-Phase9WarehouseCommand {
    param([Parameter(Mandatory)][string]$WarehouseId,[ValidateSet('get','stop')][string]$Operation)
    if($WarehouseId -ne '3db7736e8cb7e84c') {throw 'Warehouse commands may target only the pinned demo warehouse.'}
    $cli=Join-Path (Split-Path $PSScriptRoot) '.azure\tools\databricks.exe'
    if(!(Test-Path -LiteralPath $cli)) {throw 'The existing verified repository-local Databricks CLI is required.'}
    $arguments=@('warehouses',$Operation,$WarehouseId,'--output','json')
    if($Operation -eq 'stop') {$arguments+=@('--timeout','10m')}
    $output=& $cli @arguments 2>$null
    if($LASTEXITCODE) {throw "Demo warehouse $Operation failed or timed out; inspect isolated operator/private access. Credential/debug output is omitted; no jumpbox deallocation follows a failure."}
    if($Operation -eq 'get') {
        if(!$output) {throw 'Warehouse lookup returned no JSON; no stop is allowed.'}
        return ($output -join "`n" | ConvertFrom-Json)
    }
}

function Get-Phase9Applications {
    param([Parameter(Mandatory)]$Context,[ValidateSet('gateway','client')][string[]]$Kind=@('gateway','client'))
    $state=Get-Content -Raw (Join-Path $Context.Directory 'phase4-state.json') | ConvertFrom-Json
    if($state.tenantId -ne $Context.Tenant -or $state.subscriptionId -ne $Context.Subscription -or
        $state.gatewayAppId -ne '7cf24418-5c51-4056-9484-537cf3d1a01a' -or $state.gatewayObjectId -ne 'aa956727-3d0f-4932-a3c3-cfa3fefe1e72' -or
        $state.clientAppId -ne '53edffaa-d522-476f-a5bb-0a50fab2f8e6' -or $state.clientObjectId -ne '2121a795-74b9-4fc6-a0da-0644e22750f7') {throw 'Saved application IDs differ from the exact two demo registrations; no deletion permitted.'}
    foreach($item in $Kind) {
        $id=if($item -eq 'gateway'){$state.gatewayObjectId}else{$state.clientObjectId}
        $app=Get-Phase4Graph -Path "applications/$id"
        Assert-Phase4Application -Application $app -Kind $item -State $state
        [pscustomobject]@{Id=$app.id;AppId=$app.appId;Name=$app.displayName;Kind=$item}
    }
}
