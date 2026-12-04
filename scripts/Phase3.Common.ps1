#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase2.Common.ps1')

function Assert-Phase3Users {
    param([string]$UserA, [string]$UserB, [string]$Operator)
    foreach ($value in @($UserA,$UserB,$Operator)) {
        if ($value -notmatch '^[A-Za-z0-9._+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') {
            throw 'Real demo user A/B and operator UPNs are required; placeholders, quotes and invalid principals are rejected.'
        }
    }
    if ($UserA -eq $UserB -or $UserA -eq $Operator -or $UserB -eq $Operator) {
        throw 'Demo A, demo B and the setup operator must be three distinct users.'
    }
}

function Get-Phase3UserPlan {
    param([Parameter(Mandatory)][string]$Upn, [Parameter(Mandatory)]$Lookup)
    if (!$Lookup.PSObject.Properties['totalResults'] -or $Lookup.totalResults -notin @(0,1)) {
        throw 'Missing or ambiguous demo user lookup result.'
    }
    $found = @(if ($Lookup.PSObject.Properties['Resources']) { $Lookup.Resources })
    if ($found.Count -ne $Lookup.totalResults) { throw 'Demo user lookup count does not match the returned resources.' }
    if ($Lookup.totalResults -eq 0) { return @{upn=$Upn;existing=$false;id=$null} }
    $user = $found[0]
    if (!$user.PSObject.Properties['id'] -or [string]::IsNullOrWhiteSpace($user.id) -or
        !$user.PSObject.Properties['userName'] -or $user.userName -ne $Upn) {
        throw 'Demo user lookup returned an unexpected principal.'
    }
    $groups = @(if ($user.PSObject.Properties['groups']) { $user.groups })
    if (!$user.PSObject.Properties['active'] -or $user.active -ne $true -or
        @($groups | Where-Object display -eq 'admins').Count) {
        throw 'Demo users must be active non-admin users; do not weaken existing admin/group policy.'
    }
    return @{upn=$Upn;existing=$true;id=$user.id}
}

function Invoke-Phase3Api {
    param(
        [ValidateSet('get','post','patch')][string]$Method = 'get',
        [Parameter(Mandatory)][string]$Path,
        [object]$Body
    )
    $allowed = '^/api/(2\.0/(sql/(warehouses|statements)|genie/spaces|permissions/(warehouses|genie)|preview/scim/v2/(Users|Me))|2\.1/unity-catalog/(catalogs|external-locations|current-metastore-assignment|effective-permissions))(/|$)'
    if ($Path -notmatch $allowed -or $Path -match '\.\.|://') { throw 'Refusing a Databricks API outside the Phase 3 allowlist.' }
    if ($Path -like '/api/2.1/unity-catalog/external-locations*' -and $Method -ne 'get') { throw 'Phase 3 must not modify external storage locations.' }
    $cli = Join-Path (Split-Path $PSScriptRoot) '.azure\tools\databricks.exe'
    if (!(Test-Path -LiteralPath $cli)) { throw 'Repository-local Databricks CLI is missing. Install the checksum-verified CLI documented in the README.' }
    $file = $null
    try {
        $arguments = @('api',$Method,$Path,'--output','json')
        if ($null -ne $Body) {
            $file = [IO.Path]::GetTempFileName()
            $Body | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $file -Encoding utf8
            $arguments += @('--json',"@$file")
        }
        $output = & $cli @arguments 2>$null
        if ($LASTEXITCODE -ne 0) { throw "Databricks CLI $Method $Path failed. Check isolated Azure CLI sign-in and Databricks permissions; debug output/token material is intentionally not logged." }
        if (!$output) { throw "Databricks CLI returned no JSON for $Method $Path." }
        return ($output -join "`n" | ConvertFrom-Json -Depth 50)
    } finally {
        if ($null -ne $file) { Remove-Item -LiteralPath $file }
    }
}

function Get-Phase3GenieSpaces {
    $spaces = @()
    $page = $null
    do {
        $query = @{ page_size=100 }
        if ($page) { $query.page_token=$page }
        $response = Invoke-Phase3Api -Path '/api/2.0/genie/spaces' -Body $query
        if ($response.PSObject.Properties['spaces']) { $spaces += @($response.spaces) }
        $page = if ($response.PSObject.Properties['next_page_token']) { $response.next_page_token } else { $null }
    } while ($page)
    return ,$spaces
}

function Get-Phase3Statements {
    param([Parameter(Mandatory)][string]$ManagedLocation)
    if ($ManagedLocation -notmatch '^abfss://unity-catalog-storage@[a-z0-9]{3,24}\.dfs\.core\.windows\.net/\d+/adv_mcp_demo$') {
        throw 'Invalid workspace-scoped demo managed storage path.'
    }
    $text = Get-Content -Raw (Join-Path (Split-Path $PSScriptRoot) 'sql\phase3-retail.sql')
    $text = $text.Replace('__PHASE3_CATALOG_ROOT__',$ManagedLocation)
    return @($text -split '(?m)^-- phase3:statement\r?\n' | ForEach-Object Trim | Where-Object { $_ })
}

function Get-Phase3CatalogRoot {
    param([Parameter(Mandatory)]$ExternalLocation,[Parameter(Mandatory)][string]$WorkspaceId,
        [Parameter(Mandatory)][string[]]$StorageAccountIds)
    $pattern = '^abfss://unity-catalog-storage@([a-z0-9]{3,24})\.dfs\.core\.windows\.net/(\d+)/?$'
    if ($ExternalLocation.name -ne "dbw_$($env:PREFIX)_demo" -or $ExternalLocation.url -notmatch $pattern) {
        throw 'Expected workspace-managed external location is unavailable; stop for an approved storage design.'
    }
    $account = $Matches[1]
    $locationWorkspace = $Matches[2]
    $expectedId = "/subscriptions/$($env:AZURE_SUBSCRIPTION_ID)/resourceGroups/rg-$($env:PREFIX)-dbx-managed/providers/Microsoft.Storage/storageAccounts/$account"
    if ($locationWorkspace -ne $WorkspaceId -or $expectedId -notin $StorageAccountIds -or
        ($ExternalLocation.PSObject.Properties['read_only'] -and $ExternalLocation.read_only -eq $true)) {
        throw 'Catalog storage must be writable and owned by this exact workspace managed group.'
    }
    return $ExternalLocation.url.TrimEnd('/') + '/adv_mcp_demo'
}

function Get-Phase3PrivilegeNames {
    param([Parameter(Mandatory)]$Response)
    if ($Response.PSObject.Properties['next_page_token'] -and $Response.next_page_token) {
        throw 'Effective privileges are paginated; stop rather than assume the access check is complete.'
    }
    $assignments = @(if ($Response.PSObject.Properties['privilege_assignments']) { $Response.privilege_assignments })
    foreach ($assignment in $assignments) {
        foreach ($privilege in $assignment.privileges) {
            if (!$privilege.PSObject.Properties['privilege']) { throw 'Unexpected effective privilege response shape.' }
            $privilege.privilege
        }
    }
}

function Get-Phase3Grants {
    param([string]$UserA,[string]$UserB,[string]$Operator)
    Assert-Phase3Users $UserA $UserB $Operator
    foreach ($user in @($UserA,$UserB)) {
        $principal = '`' + $user + '`'
        "GRANT USE CATALOG ON CATALOG adv_mcp_demo TO $principal"
        "GRANT USE SCHEMA ON SCHEMA adv_mcp_demo.sales TO $principal"
        "GRANT SELECT ON SCHEMA adv_mcp_demo.sales TO $principal"
        "GRANT EXECUTE ON FUNCTION adv_mcp_demo.sales.top_brands_by_region TO $principal"
        "GRANT EXECUTE ON FUNCTION adv_mcp_demo.sales.sales_summary TO $principal"
    }
    $principalA = '`' + $UserA + '`'
    "GRANT USE SCHEMA ON SCHEMA adv_mcp_demo.finance TO $principalA"
    "GRANT SELECT ON SCHEMA adv_mcp_demo.finance TO $principalA"
}

function Invoke-Phase3Sql {
    param([Parameter(Mandatory)][string]$WarehouseId,[Parameter(Mandatory)][string]$Sql,[object[]]$Parameters=@())
    if ($WarehouseId -notmatch '^[a-f0-9]{16}$') { throw 'Invalid warehouse ID.' }
    $request = @{
        warehouse_id=$WarehouseId; statement=$Sql; parameters=$Parameters
        disposition='INLINE'; format='JSON_ARRAY'; wait_timeout='10s'; on_wait_timeout='CONTINUE'
        row_limit=100; byte_limit=1048576
    }
    $response = Invoke-Phase3Api -Method post -Path '/api/2.0/sql/statements' -Body $request
    $deadline = [DateTime]::UtcNow.AddMinutes(10)
    while ($response.status.state -in @('PENDING','RUNNING')) {
        if ([DateTime]::UtcNow -gt $deadline) {
            $null = Invoke-Phase3Api -Method post -Path "/api/2.0/sql/statements/$($response.statement_id)/cancel" -Body @{}
            throw 'SQL statement timed out and cancellation was requested. Stop for explicit recovery.'
        }
        Start-Sleep -Seconds 3
        $response = Invoke-Phase3Api -Path "/api/2.0/sql/statements/$($response.statement_id)"
    }
    if ($response.status.state -ne 'SUCCEEDED') {
        $code = if ($response.status.PSObject.Properties['error']) { $response.status.error.error_code } else { $response.status.state }
        throw "Databricks SQL failed ($code); statement $($response.statement_id). Inspect this statement in the authorized workspace; bodies/user parameters are not logged."
    }
    if ($response.PSObject.Properties['manifest'] -and $response.manifest.truncated) { throw 'SQL verification result was truncated.' }
    return $response
}

function Get-Phase3WarehouseRequest {
    return @{
        name='advmcp-demo-sql'; cluster_size='Small'; warehouse_type='PRO'; enable_serverless_compute=$true
        enable_photon=$true; min_num_clusters=1; max_num_clusters=1; auto_stop_mins=10
        tags=@{custom_tags=@(@{key='demo';value='advantage-mcp'},@{key='owner';value=$env:OWNER_TAG})}
    }
}

function Get-Phase3GenieRequest {
    param([Parameter(Mandatory)][string]$WarehouseId)
    $space = @{
        version=2
        data_sources=@{tables=@(
            @{identifier='adv_mcp_demo.sales.brands'},@{identifier='adv_mcp_demo.sales.sales_daily'},@{identifier='adv_mcp_demo.sales.stores'}
        )}
        instructions=@{text_instructions=@(@{
            id='00000000000000000000000000000001'
            content=@('Use the sales tables only. Sales are synthetic USD revenue. sales_daily joins stores by store_id and brands by brand_id. Respect the row filter; never expand caller permissions. Always report the region and aggregate revenue, not finance margins.')
        })}
    }
    return @{title='Retail Sales Assistant';description='Synthetic Advantage MCP retail demo';warehouse_id=$WarehouseId;serialized_space=($space | ConvertTo-Json -Depth 15 -Compress)}
}
