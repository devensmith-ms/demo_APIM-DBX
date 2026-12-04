#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Plan','Apply')][string]$Mode='Plan',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$')][string]$EnvironmentName='advmcp',
    [string]$AzureConfigDirectory,
    [switch]$ResumeCatalogCreation,
    [switch]$Approve
)
. (Join-Path $PSScriptRoot 'Phase3.Common.ps1')
if ($Mode -eq 'Apply' -and !$Approve) { throw 'Phase 3 Apply requires -Approve after review and a fresh go; serverless execution incurs charges.' }
$root = Split-Path $PSScriptRoot
$keys = @('AZURE_SUBSCRIPTION_ID','AZURE_TENANT_ID','AZURE_LOCATION','AZURE_ENV_NAME','PREFIX','OWNER_TAG',
    'DEMO_USER_A_UPN','DEMO_USER_B_UPN','AZURE_CONFIG_DIR','DATABRICKS_HOST','DATABRICKS_AUTH_TYPE','DATABRICKS_CONFIG_FILE',
    'DATABRICKS_TOKEN','DATABRICKS_ACCOUNT_ID','DATABRICKS_CLIENT_ID','DATABRICKS_CLIENT_SECRET','DATABRICKS_AZURE_RESOURCE_ID','AZURE_TENANT_ID')
$saved = @{}
foreach ($key in $keys) { $saved[$key]=[Environment]::GetEnvironmentVariable($key) }
Push-Location $root
try {
    $values = & azd env get-values --environment $EnvironmentName --output json
    if ($LASTEXITCODE) { throw 'Unable to load the azd environment.' }
    $values = $values -join "`n" | ConvertFrom-Json -AsHashtable
    foreach ($key in $keys[0..7]) {
        if (!$values.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($values[$key])) { throw "Missing $key in the ignored azd environment. No Phase 3 changes allowed." }
        [Environment]::SetEnvironmentVariable($key,$values[$key])
    }
    if ($AzureConfigDirectory) { $env:AZURE_CONFIG_DIR=(Resolve-Path -LiteralPath $AzureConfigDirectory).Path }
    Assert-Phase1Context
    $default = Invoke-AzJson -Arguments @('account','show')
    if ($default.id -ne $env:AZURE_SUBSCRIPTION_ID -or $default.tenantId -ne $env:AZURE_TENANT_ID -or $default.user.type -ne 'user') {
        throw 'Databricks Azure CLI auth requires the confirmed demo-user context. Use an isolated AZURE_CONFIG_DIR, sign in to the demo tenant and select the target subscription there; do not switch/logout the shared default profile.'
    }
    foreach ($key in @('DATABRICKS_TOKEN','DATABRICKS_ACCOUNT_ID','DATABRICKS_CLIENT_ID','DATABRICKS_CLIENT_SECRET')) { [Environment]::SetEnvironmentVariable($key,$null) }
    $env:DATABRICKS_AUTH_TYPE='azure-cli'
    $env:DATABRICKS_CONFIG_FILE=Join-Path $root ".azure\$EnvironmentName\phase3.databrickscfg"
    if (!(Test-Path $env:DATABRICKS_CONFIG_FILE)) { Set-Content -LiteralPath $env:DATABRICKS_CONFIG_FILE -Value '' }
    $env:AZURE_TENANT_ID=$env:AZURE_TENANT_ID
    $groupId="/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-$($env:PREFIX)-demo"
    $workspaceId="$groupId/providers/Microsoft.Databricks/workspaces/dbw-$($env:PREFIX)-demo"
    $workspace=Invoke-AzJson -Arguments @('rest','--method','get','--url',"https://management.azure.com$workspaceId`?api-version=2024-05-01",'--subscription',$env:AZURE_SUBSCRIPTION_ID)
    Assert-Phase2Workspace -Workspace $workspace -GroupId $groupId
    if ($workspace.properties.workspaceUrl -notmatch '^adb-\d+\.\d+\.azuredatabricks\.net$') { throw 'Refusing an unexpected workspace hostname.' }
    $env:DATABRICKS_HOST="https://$($workspace.properties.workspaceUrl)"
    $env:DATABRICKS_AZURE_RESOURCE_ID=$workspaceId
    $me=Invoke-Phase3Api -Path '/api/2.0/preview/scim/v2/Me'
    Assert-Phase3Users $env:DEMO_USER_A_UPN $env:DEMO_USER_B_UPN $me.userName
    $metastore=Invoke-Phase3Api -Path '/api/2.1/unity-catalog/current-metastore-assignment'
    Assert-Phase2Metastore -Assignment $metastore -WorkspaceId ([string]$workspace.properties.workspaceId)
    $warehouses=Invoke-Phase3Api -Path '/api/2.0/sql/warehouses'
    $existingWarehouses=@(if($warehouses.PSObject.Properties['warehouses']) { $warehouses.warehouses | Where-Object name -eq 'advmcp-demo-sql' })
    if (!$ResumeCatalogCreation -and $existingWarehouses.Count) { throw 'The demo warehouse already exists; stop for explicit recovery, not an implicit edit or duplicate.' }
    $warehouse=$null
    if ($ResumeCatalogCreation) {
        $statePath=".\.azure\$EnvironmentName\phase3-state.json"
        if (!(Test-Path $statePath)) { throw 'Catalog recovery requires the saved warehouse-created state.' }
        $previousState=Get-Content -Raw $statePath | ConvertFrom-Json
        if ($previousState.stage -ne 'warehouse-created' -or $existingWarehouses.Count -ne 1 -or
            $existingWarehouses[0].id -ne $previousState.warehouseId) { throw 'Catalog recovery does not match the saved initial failure stage/warehouse.' }
        $warehouse=Invoke-Phase3Api -Path "/api/2.0/sql/warehouses/$($previousState.warehouseId)"
        $requested=Get-Phase3WarehouseRequest
        foreach($key in @('name','cluster_size','enable_serverless_compute','auto_stop_mins','min_num_clusters','max_num_clusters')) {
            if ($warehouse.$key -ne $requested[$key]) { throw "Recovery warehouse configuration differs: $key" }
        }
        $tags=@{}
        foreach($tag in $warehouse.tags.custom_tags) { $tags[$tag.key]=$tag.value }
        if($tags.demo -ne 'advantage-mcp' -or $tags.owner -ne $env:OWNER_TAG) { throw 'Recovery warehouse tags do not match the approved demo.' }
    }
    $catalogs=Invoke-Phase3Api -Path '/api/2.1/unity-catalog/catalogs' -Body @{max_results=1000}
    if ($catalogs.PSObject.Properties['next_page_token']) { throw 'Catalog inventory is paginated; stop rather than assume the demo catalog is absent.' }
    if ($catalogs.PSObject.Properties['catalogs'] -and @($catalogs.catalogs | Where-Object name -eq 'adv_mcp_demo').Count) { throw 'The demo catalog already exists. Never overwrite its tables, row filter or grants; use an explicit recovery plan.' }
    $spaces=Get-Phase3GenieSpaces
    if (@($spaces | Where-Object title -eq 'Retail Sales Assistant').Count) { throw 'A matching Genie space already exists; do not replace it or its ACL.' }
    $users=@()
    foreach ($upn in @($env:DEMO_USER_A_UPN,$env:DEMO_USER_B_UPN)) {
        $lookup=Invoke-Phase3Api -Path '/api/2.0/preview/scim/v2/Users' -Body @{filter="userName eq `"$upn`"";count=100}
        $users+=Get-Phase3UserPlan -Upn $upn -Lookup $lookup
    }
    $externalLocation=Invoke-Phase3Api -Path "/api/2.1/unity-catalog/external-locations/dbw_$($env:PREFIX)_demo"
    $storageAccounts=@(Invoke-AzJson -Arguments @('resource','list','--resource-group',"rg-$($env:PREFIX)-dbx-managed",
        '--resource-type','Microsoft.Storage/storageAccounts','--subscription',$env:AZURE_SUBSCRIPTION_ID))
    $managedLocation=Get-Phase3CatalogRoot -ExternalLocation $externalLocation -WorkspaceId ([string]$workspace.properties.workspaceId) `
        -StorageAccountIds @($storageAccounts | ForEach-Object id)
    $statements=Get-Phase3Statements -ManagedLocation $managedLocation
    $grants=@(Get-Phase3Grants $env:DEMO_USER_A_UPN $env:DEMO_USER_B_UPN $me.userName)
    $plan=@{
        mode='Plan';workspace=$env:DATABRICKS_HOST;metastoreId=$metastore.metastore_id
        warehouse=(Get-Phase3WarehouseRequest);users=$users;sqlStatements=$statements;grants=$grants
        genie=(Get-Phase3GenieRequest -WarehouseId '<created-warehouse-id>')
        gateA='Requires isolated interactive user A Entra sign-in; not run by Apply.'
        operatorMappings='Setup operator explicitly maps to all four regions for verification; there is no generic admin bypass.'
        catalogManagedLocation=$managedLocation
        reuseWarehouseId=if($ResumeCatalogCreation){$warehouse.id}else{$null}
    }
    $plan | ConvertTo-Json -Depth 30 | Set-Content ".\.azure\$EnvironmentName\phase3-plan.json"
    $warehouseAction=if($ResumeCatalogCreation){"reuse saved warehouse $($warehouse.id)"}else{'new Small serverless warehouse'}
    Write-Host "Phase 3 plan: $warehouseAction, $($statements.Count) SQL statements, 50,000 sales rows, two demo principals and one Genie space."
    if ($Mode -eq 'Plan') { Write-Host "Review ignored .azure\$EnvironmentName\phase3-plan.json; no Databricks write or compute start performed."; return }
    if (!$ResumeCatalogCreation) { $warehouse=Invoke-Phase3Api -Method post -Path '/api/2.0/sql/warehouses' -Body (Get-Phase3WarehouseRequest) }
    if ($warehouse.id -notmatch '^[a-f0-9]{16}$') { throw 'Warehouse create returned an invalid ID; stop for recovery.' }
    @{warehouseId=$warehouse.id;stage='warehouse-created'} | ConvertTo-Json | Set-Content ".\.azure\$EnvironmentName\phase3-state.json"
    foreach ($user in $users) {
        if (!$user.existing) {
            $created=Invoke-Phase3Api -Method post -Path '/api/2.0/preview/scim/v2/Users' -Body @{
                schemas=@('urn:ietf:params:scim:schemas:core:2.0:User');userName=$user.upn;active=$true
                entitlements=@(@{value='workspace-access'},@{value='databricks-sql-access'})
            }
            $user.id=$created.id
        } else {
            $null=Invoke-Phase3Api -Method patch -Path "/api/2.0/preview/scim/v2/Users/$($user.id)" -Body @{
                schemas=@('urn:ietf:params:scim:api:messages:2.0:PatchOp')
                Operations=@(@{op='add';path='entitlements';value=@(@{value='workspace-access'},@{value='databricks-sql-access'})})
            }
        }
    }
    foreach ($statement in $statements) {
        $parameters=@()
        if ($statement -match ':user_a') { $parameters=@(
            @{name='user_a';value=$env:DEMO_USER_A_UPN;type='STRING'},@{name='user_b';value=$env:DEMO_USER_B_UPN;type='STRING'},@{name='operator';value=$me.userName;type='STRING'}
        )}
        $null=Invoke-Phase3Sql -WarehouseId $warehouse.id -Sql $statement -Parameters $parameters
    }
    foreach ($grant in $grants) { $null=Invoke-Phase3Sql -WarehouseId $warehouse.id -Sql $grant }
    $acl=@($users | ForEach-Object { @{user_name=$_.upn;permission_level='CAN_USE'} })
    $null=Invoke-Phase3Api -Method patch -Path "/api/2.0/permissions/warehouses/$($warehouse.id)" -Body @{access_control_list=$acl}
    @{warehouseId=$warehouse.id;stage='sql-created-genie-pending'} |
        ConvertTo-Json | Set-Content ".\.azure\$EnvironmentName\phase3-state.json"
    $genie=Invoke-Phase3Api -Method post -Path '/api/2.0/genie/spaces' -Body (Get-Phase3GenieRequest $warehouse.id)
    if ($genie.space_id -notmatch '^[a-f0-9]{32}$') { throw 'Genie creation returned an invalid ID; stop for recovery.' }
    @{warehouseId=$warehouse.id;genieSpaceId=$genie.space_id;stage='genie-created-grants-pending'} |
        ConvertTo-Json | Set-Content ".\.azure\$EnvironmentName\phase3-state.json"
    $acl=@($users | ForEach-Object { @{user_name=$_.upn;permission_level='CAN_RUN'} })
    $null=Invoke-Phase3Api -Method patch -Path "/api/2.0/permissions/genie/$($genie.space_id)" -Body @{access_control_list=$acl}
    $counts=Invoke-Phase3Sql -WarehouseId $warehouse.id -Sql 'SELECT region, count(*) FROM adv_mcp_demo.sales.sales_daily GROUP BY region ORDER BY region'
    $rows=@($counts.result.data_array)
    if ($rows.Count -ne 4 -or @($rows | Where-Object { [long]$_[1] -ne 12500 }).Count) { throw 'Synthetic data verification failed: expected exactly 12,500 rows in each of four regions.' }
    $effective=Invoke-Phase3Api -Path '/api/2.1/unity-catalog/effective-permissions/table/adv_mcp_demo.finance.brand_margin' -Body @{principal=$env:DEMO_USER_B_UPN}
    $privileges=@(Get-Phase3PrivilegeNames -Response $effective)
    if (@($privileges | Where-Object { $_ -in @('SELECT','ALL_PRIVILEGES','OWN') }).Count) { throw 'User B has effective finance access through existing privileges. Stop; do not silently revoke unrelated/inherited grants.' }
    @{warehouseId=$warehouse.id;genieSpaceId=$genie.space_id;stage='content-created-gate-a-pending';rowCount=50000} |
        ConvertTo-Json | Set-Content ".\.azure\$EnvironmentName\phase3-state.json"
    Write-Host "Phase 3 content created. Warehouse $($warehouse.id), Genie $($genie.space_id), 50,000 rows verified."
    Write-Warning 'STOP before Phase 4/5: run Gate A with a separate user-A Azure CLI profile. Neither admin SQL success nor CLI auth proves MCP Entra-token acceptance.'
} finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
    Pop-Location
}
