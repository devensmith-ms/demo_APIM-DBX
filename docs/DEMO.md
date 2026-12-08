# Private Databricks MCP: 15-minute demo runbook

## Status and promises

This runbook describes the deployed demo as of December 7, 2026, not an unexecuted target architecture.

For the complete per-phase pass/fail and deferred/untested breakdown, see the [requirements and validation matrix](VALIDATION.md).

| Requirement | What can be shown now | Honest boundary |
|---|---|---|
| 1. Databricks stays private | PNA Disabled; authenticated public network403, same-user private HTTP200, gateway functions/completed Genie SQL and workspace UI acceptance | Phase6 complete; UI is user-confirmed rather than independently captured browser output. Jumpbox restored to deallocated; explicitly start it before a fresh private demonstration. |
| 2. Each user's own permissions | Actual SDK A/B tests: West/East isolation and finance allowed/denied; Local VS Code fallback accepted by the user | Native OAuth has AADSTS9010010; the prompted-token fallback works in **Local**, not this SDK harness. |
| 3. Configure once | New store-count function and Store Performance Genie worked for A/B without changing the MCP gateway configuration | Creation already happened. Show the recorded proof and live tools; never replay initial-create scripts. Phase 8 later intentionally added OAuth discovery. |

Genuine-expired-token testing remains deferred; no-token and wrong-audience 401/Bearer tests passed. Inspector instructions are in [CLIENTS.md](CLIENTS.md); Inspector OAuth is not verified. Local client results were user-confirmed; independently captured SDK outputs and safe receipts are distinct evidence.

## Before the 15-minute clock

Use **PowerShell 7** in a fresh laptop terminal:

```powershell
Set-Location 'C:\Users\devensmith\source\apim-dbx'
$ErrorActionPreference = 'Stop'
$python = (Resolve-Path '.\.azure\gate-a-venv\Scripts\python.exe').Path
$operator = (Resolve-Path '.\.azure\operator-azure').Path
```

The existing ignored azd environment and pinned x64 environment are required. No package install, deployment, app/grant change or token-file creation is part of the customer walkthrough. Never use root `azd up` or blindly replay a phase.

Check the isolated operator login without changing the shared CLI profile:

```powershell
$previous = $env:AZURE_CONFIG_DIR
try {
    $env:AZURE_CONFIG_DIR = $operator
    az account show --query '{subscription:id,tenant:tenantId}' --output json
    if ($LASTEXITCODE) { throw 'Refresh the isolated setup-operator login before the demo.' }
} finally {
    if ($null -eq $previous) { Remove-Item Env:\AZURE_CONFIG_DIR -ErrorAction SilentlyContinue }
    else { $env:AZURE_CONFIG_DIR = $previous }
}
.\scripts\Invoke-Phase8.ps1 -Mode Verify -AzureConfigDirectory $operator
```

If that operator cache requires sign-in, set `AZURE_CONFIG_DIR` to `$operator` only in this terminal and run `az login --tenant 90c138d3-4b61-4f68-8edd-6af0424b2569`. Confirm the demo subscription is selected **inside that isolated profile**, then restore the previous environment value. Never log out or switch the shared/default profile.

Warm up both users' read-only gateway paths before presenting:

```powershell
& $python .\tests\test_gateway.py --environment advmcp --defer-expired
if ($LASTEXITCODE -ne 2) { throw 'Expected partial exit 2 with expiry deferred; inspect the safe report before presenting.' }
$matrix = Get-Content -Raw .\.azure\advmcp\phase7-gateway-result.json | ConvertFrom-Json
if (!$matrix.users.A.passed -or !$matrix.users.B.passed -or
    $matrix.negatives.no_token.status -ne 401 -or $matrix.negatives.wrong_audience.status -ne 401 -or
    $matrix.expired_token.status -ne 'deferred' -or $matrix.PSObject.Properties['error']) {
    throw 'The actual functional/auth-negative evidence is incomplete.'
}
.\tests\test_phase7_telemetry.ps1 -AzureConfigDirectory $operator
```

Complete device codes as **A=data-Admin@MngEnvMCAP657782.onmicrosoft.com**, then **B=data-engineer@MngEnvMCAP657782.onmicrosoft.com**. Do not use the setup operator. This command refreshes the gateway report; it does not recreate content or assert a new configure-once fingerprint. Keep the December 4 configure-once proof/build log as historical evidence. Warehouse cold-start, Genie completion, sign-in/MFA and telemetry ingestion are outside the 15-minute budget.

Prepare VS Code Local:

```powershell
& $python .\tests\phase8_clients.py --copy-token --user A
if ($LASTEXITCODE) { throw 'Expected analyst token was not copied; do not start a fallback with another identity.' }
```

Use the correct analyst on the device page. Open the **center-editor Chat tab**, choose **Local** under its input, and verify both servers in **Configure Tools**. Start functions and Retail Genie from [the workspace configuration](../.vscode/mcp.json), paste the clipboard token only into the masked input, then clear the clipboard. Do not paste it into chat, a file, an environment variable or a terminal command. Refresh the short-lived input if it later returns401.

Have the existing Bastion session ready if showing live private access. Starting the VM, if needed, is a separate deliberate action; neither this runbook nor Phase 9 script creation starts/stops it. Use [the existing client/support instructions](CLIENTS.md) and [architecture](ARCHITECTURE.md).

## 0:00-3:00 -- requirement 1: private backend, with the current caveat

**Say:** "The public entry point is APIM. APIM reaches Databricks through Private Link, and the VM has no public IP. Workspace public ingress is disabled: the same user's authenticated laptop request receives network403 while gateway calls still succeed. The private API receipt passed, the user confirmed the workspace UI, and the jumpbox was restored to deallocated."

Open [ARCHITECTURE.md](ARCHITECTURE.md). Show the current setting:

```powershell
$previous = $env:AZURE_CONFIG_DIR
try {
    $env:AZURE_CONFIG_DIR = $operator
    az resource show --ids '/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Databricks/workspaces/dbw-advmcp-demo' `
        --api-version 2024-05-01 --query '{publicAccess:properties.publicNetworkAccess,nsgMode:properties.requiredNsgRules}' --output json
    if ($LASTEXITCODE) { throw 'Workspace read-back failed.' }
} finally {
    if ($null -eq $previous) { Remove-Item Env:\AZURE_CONFIG_DIR -ErrorAction SilentlyContinue }
    else { $env:AZURE_CONFIG_DIR = $previous }
}
```

Expect Disabled / NoAzureDatabricksRules. In PowerShell **inside the jumpbox**:

```powershell
Resolve-DnsName 'adb-7405604969099787.7.azuredatabricks.net' -Type A -DnsOnly
```

Expect private workspace API address **10.41.2.5**. DNS/TLS alone is not authenticated access proof. Show the saved post-lockdown public-denial, same-user private HTTP200 and completed-gateway receipts in the [validation matrix](VALIDATION.md), alongside the explicitly user-confirmed browser gate. The earlier same-user support receipt below remains historical; the separate Phase6 receipt proves post-lockdown private acceptance.

## 3:00-8:00 -- requirement 2: caller identity survives the gateway

**Say:** "The incoming gateway token is validated before cache lookup. APIM obtains a managed-identity assertion, exchanges on behalf of that same user, and Databricks applies Unity Catalog permissions. No PAT, client secret or shared Databricks service principal substitutes for the user."

In the **Local** chat, not the right-hand SDK conversation:

> Use only advmcpFunctions. Call adv_mcp_demo__sales__sales_summary with region West and adv_mcp_demo__sales__store_count_by_region with no arguments. Show actual tool results. Do not change data or configuration.

Review normal tool approvals. Expect **West, 12,500 sales rows, revenue3,305,949.12; store count10**.

Then:

> Use only advmcpRetailGenie. Show my sales by region using sales_daily. Poll its response until completed SQL succeeds. Show the actual result; change nothing.

Expect West only with the same aggregate. A query being accepted or `EXECUTING_QUERY` is not completion.

Show the real A/B matrix prepared above:

```powershell
$matrix = Get-Content -Raw .\.azure\advmcp\phase7-gateway-result.json | ConvertFrom-Json
foreach ($role in 'A','B') {
    $user = $matrix.users.$role
    [pscustomobject]@{
        User = $role
        Region = $user.sql.results.region
        SalesRows = $user.sql.results.row_count
        Revenue = $user.sql.results.total_sales
        FinanceAllowed = $user.finance.allowed
        Passed = $user.passed
    }
}
$matrix.negatives | ConvertTo-Json
```

| Check | A | B |
|---|---|---|
| Visible region | West | East |
| Sales rows | 12,500 | 12,500 |
| Revenue | 3,305,949.12 | 3,304,187.14 |
| Finance | Allowed, count20 | Actual SQL permission denial |

The matrix selects only `execute_sql_read_only`, never broad SQL execution. Permission failure can be inside an MCP-success envelope; it must specifically be a permission denial, not a syntax/network error. This display is recorded SDK proof from the warm-up, not a second live B login in the Local chat.

## 8:00-12:00 -- requirement 3: new tools, no new MCP gateway routes

**Say:** "We added this function and second Genie on Databricks, granted only the two analysts access, then called both through the existing gateway. The wildcard operations did not change."

```powershell
$content = Get-Content -Raw .\.azure\advmcp\phase7-config-once-state.json | ConvertFrom-Json
$content | Select-Object stage,function,genie_space_id,apim_before,apim_after,a_b_mcp_verified
if ($content.stage -ne 'config-once-complete' -or !$content.a_b_mcp_verified -or
    $content.apim_before -ne $content.apim_after) { throw 'Historical configure-once proof is incomplete.' }
$previous = $env:AZURE_CONFIG_DIR
try {
    $env:AZURE_CONFIG_DIR = $operator
    az rest --method get --url 'https://management.azure.com/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.ApiManagement/service/apim-advmcp-demo/apis/dbx-mcp/operations?api-version=2024-05-01' `
        --query 'value[].properties.{method:method,path:urlTemplate}' --output table
    if ($LASTEXITCODE) { throw 'Wildcard operation inventory failed.' }
} finally {
    if ($null -eq $previous) { Remove-Item Env:\AZURE_CONFIG_DIR -ErrorAction SilentlyContinue }
    else { $env:AZURE_CONFIG_DIR = $previous }
}
```

Expect GET/POST/DELETE, all `/*`. The new function is already discovered by the functions server; show its real store-count result. The created Store Performance Genie is **01f1f0407eaa150d9f4e21c5c28c5641**, available at:

`https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1f0407eaa150d9f4e21c5c28c5641`

Recorded A/B new-tool results were **West/10 and East/10** for both function and new Genie. The current two-server Local configuration intentionally uses the original Retail Genie. Do not imply that it already connects to the second space.

**Important:** do not rerun config-once Apply/Plan or regenerate its staged nonce. Do not run its old whole-APIM Verify after Phase 8: OAuth discovery intentionally changed APIM later. The equal before/after hashes prove the original content addition, not an assertion that APIM never changes for other requirements. Current protected MCP/OBO settings are separately guarded by Phase 8 verification.

## 12:00-15:00 -- support boundary and privacy

```powershell
Get-Content -Raw .\.azure\advmcp\phase7-support-result.json | ConvertFrom-Json |
    Select-Object passed,identical,same_principal_verified,private_dns,region,row_count,total_sales,verified_at_utc
Get-Content -Raw .\.azure\advmcp\phase7-telemetry-result.json | ConvertFrom-Json |
    ConvertTo-Json -Depth 6
```

**Say:** "The support test used the same user and same read-only MCP request once privately/directly and once through APIM. Business results matched. This gives support a reproducible way to separate gateway issues from endpoint/data issues."

These are saved, timestamped receipts, not live calls made by displaying them. To refresh the private comparison before a session, first change to the existing jumpbox's per-user package directory for run `556da171dbdb436380a365e846c6ef43`, using the path from your staging session, then run:

```powershell
.\tests\test_support_boundary.ps1 -ConfigPath .\phase7-public-config.json `
    -AzureConfigDirectory .\.azure\phase7-user-a -User A -Login
```

Complete analyst A's local login; no bearer is relayed through ARM. Do not rerun any guest content creation. An identical result is bounded evidence, not proof that every future error belongs to one vendor.

### Slide-ready support ownership

- **Microsoft:** APIM gateway/policy execution, Microsoft Entra authentication/OBO/federation, Azure networking and Private Link.
- **Databricks:** the managed MCP endpoint, SQL/Genie execution and Unity Catalog enforcement/data permissions.
- **Reproduction:** same principal, same MCP path/tool/arguments, direct over private DNS versus through APIM; compare normalized completed results, timestamps and status.
- **Privacy:** App Insights records caller `oid`, MCP path and status; frontend/backend diagnostics capture **0 body bytes and no headers**. Never share tokens, OBO payloads or unredacted query/data logs in a support packet.

## After the session: create-only lifecycle handoff

Phase 9 **created** these scripts; it did not execute their mutations. Their default mode is a read-only plan:

```powershell
.\scripts\stop-costs.ps1 -AzureConfigDirectory $operator
.\scripts\teardown.ps1 -AzureConfigDirectory $operator
```

Both require the exact tagged demo group, confirmed subscription/tenant, and isolated profile. Teardown also validates the pinned two app objects, displays resource inventory, supports `-WhatIf`, and requires `-Mode Apply -Approve`, ShouldProcess confirmation and an exact typed phrase. Deletion creates a safe checkpoint; partial failures require explicit recovery, not removing that checkpoint and retrying.

The following are **future opt-in examples, not part of this demo execution**:

```powershell
# Only after a separate stop approval:
# .\scripts\stop-costs.ps1 -Mode Apply -Approve -AzureConfigDirectory $operator
# Preview an approved apply without invoking mutations:
# .\scripts\stop-costs.ps1 -Mode Apply -Approve -WhatIf -AzureConfigDirectory $operator
#
# Only after a separate destructive approval and a backup/retention review:
# .\scripts\teardown.ps1 -Mode Apply -Approve -AzureConfigDirectory $operator
```

Stopping deallocates only **vm-advmcp-jump** and stops only **advmcp-demo-sql / 3db7736e8cb7e84c**. Queries can start the warehouse again. APIM Developer, Bastion, NAT, Private Link, disks/storage and telemetry still cost money; this is not a zero-cost switch.

With Phase 6 lockdown now applied, run the `Warehouse` target from an already-authorized private host/jumpbox, then the `Jumpbox` target from the laptop. Both use the same static scripts and their own isolated local operator sign-in; do not relay a token. Do not deallocate the VM hosting your only operator session before finishing warehouse work.

```powershell
# Private host, plan first:
# .\scripts\stop-costs.ps1 -Target Warehouse -AzureConfigDirectory .\.azure\operator-azure
# Laptop, plan first:
# .\scripts\stop-costs.ps1 -Target Jumpbox -AzureConfigDirectory $operator
```

Teardown deletes **rg-advmcp-demo**, then exactly the gateway and demo-client app registrations. Azure Databricks controls the workspace managed-RG cleanup; the script never directly deletes that group. Workspace-managed storage/data can be lost. Account-level Unity Catalog metadata or external data may survive and need separately scoped review. Key Vault purge protection/soft-delete and APIM retention may retain names/resources; no purge, policy exemption, lock removal or shared Databricks/VS Code/Azure CLI principal deletion is automated.

## Remaining gates

- Phase 6 is complete, including private/browser acceptance and original VM power restoration. Do not replay Apply; later private demonstrations need an explicitly started jumpbox.
- Genuine expiry: explicitly deferred, not passed.
- Native VS Code/Inspector OAuth: resource/scope compatibility unresolved; Local fallback is the accepted current route.
- Optional Copilot Studio, Unity Gateway rate limit and claude.ai: not authorized or implemented.

Use [BUILD_LOG.md](BUILD_LOG.md) for proof chronology and [CLIENTS.md](CLIENTS.md) for client troubleshooting. Do not claim the original private-only/all-tests definition of done until the remaining gates actually pass.
