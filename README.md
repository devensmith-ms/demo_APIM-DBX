# Private Databricks MCP demo

This demo puts a private Azure Databricks workspace behind a single Azure API Management route. It is designed to show private access, each caller's own Unity Catalog permissions, and new Databricks tools working without new gateway operations. Phases 1 and 2 are accepted by the user. Phase 3 content/direct Gate A and Phase 4 Entra configuration passed. Phase 5 APIM and real user-A OBO/MCP are deployed and verified, including West-only Genie results and sanitized per-user telemetry. Phase 6 is complete: Databricks public access Disabled, authenticated public network403, same-user private HTTP200, user-confirmed workspace UI, gateway functions/completed Genie SQL and original deallocated VM power restored. See the [build log](docs/BUILD_LOG.md).

![Azure Databricks MCP gateway architecture](docs/architecture-overview.png)

See the [requirements and validation matrix](docs/VALIDATION.md) for all recorded passes, the native OAuth failure, deferred expiry, untested capabilities and user-confirmed versus independently captured proof. It is an evidence snapshot, not a declaration that the original all-tests definition of done is complete.

## Phase 9: demo handoff and lifecycle scripts

Start with the [15-minute demo runbook](docs/DEMO.md) and [deployed Mermaid architecture](docs/ARCHITECTURE.md). They distinguish verified API/SDK proof from user-confirmed browser/Local client results and deferred expiry, and include the support-ownership boundary.

[Stop-costs](scripts/stop-costs.ps1) and [teardown](scripts/teardown.ps1) are **created, not executed**. Both default to read-only `Plan`, pin the existing demo context/IDs/tags and require an isolated operator profile. Apply needs explicit `-Mode Apply -Approve` and ShouldProcess confirmation; teardown additionally requires an exact typed deletion phrase and checkpoints partial state. It deletes only the demo group and two app registrations, never directly purges or edits the managed group/shared principals. Cost-stop affects only the demo warehouse and jumpbox, not APIM/Bastion/network/storage charges. Future private-only operation supports separate `Warehouse`/`Jumpbox` targets.

```powershell
# These defaults only inventory/plan; they do not stop or delete anything.
.\scripts\stop-costs.ps1 -AzureConfigDirectory .\.azure\operator-azure
.\scripts\teardown.ps1 -AzureConfigDirectory .\.azure\operator-azure
# Mock-only guards; no real cloud mutations:
.\tests\Test-Phase9Local.ps1
```

## Phase 8: Local fallback user-confirmed; native sign-in blocked

[VS Code configuration](.vscode/mcp.json), [prompted-token example](.vscode/mcp.bearer.example.json) and [client/Inspector instructions](docs/CLIENTS.md) are available. The approved isolated [Phase 8 template](infra/phase8.bicep) deployed five metadata-only resources and one guarded MCP-policy change. Public RFC9728 metadata, exact endpoint-specific 401 challenges, preserved OBO/cache/backend/streaming and actual user-A SDK functions/completed Genie SQL all pass. A targeted metadata-policy repair preserves unmatched-operation 404 responses instead of incorrectly mapping them to 502; genuine policy errors remain 502.

**Actual native sign-in is blocked:** VS Code reports `invalid_target / AADSTS9010010` because its MCP endpoint resource URL conflicts with the existing Entra app scope, matching [open issue #321249](https://github.com/microsoft/vscode/issues/321249). This is not a password or Databricks permission error. Current Copilot can forward URL-only definitions, but prompted `${input:...}` secrets are editor/Local-only and cannot be forwarded to its SDK harness. No fallback or Entra redesign was silently enabled. Inspector OAuth is unverified and may encounter the same resource/scope conflict; its root-localhost CLI callback addresses only the separate redirect-path requirement. See the [compatibility and safe credential instructions](docs/CLIENTS.md). The later Phase 6 lockdown does not resolve this client issue; expiry stays deferred.

The user subsequently selected the explicit fastest fallback. [The active workspace configuration](.vscode/mcp.json) now uses a masked gateway-token input; [the original native OAuth configuration](.vscode/mcp.oauth.example.json) is preserved as an inactive example. A separate **Local** chat editor was opened. The device-code helper rejected a wrong-account attempt, then validated user A and copied its gateway token to the Windows clipboard without console/file/argument export. Actual editor connections showed **functions Running/3 tools** and **Retail Genie Running/2 tools**; functions required restarting its earlier failed attempt. Local-chat acceptance is recorded below, distinct from startup/discovery and the existing SDK regression. See the [Local-session steps](docs/CLIENTS.md). No APIM, Entra or network change was needed.

**Fallback acceptance:** on December 7, the user confirmed the Local functions test succeeded at **12:52 PM Pacific**, then confirmed the requested Genie test complete at **12:53 PM**. This supersedes the earlier pending handoff. Acceptance is explicitly user-confirmed, not an independently captured Local tool-result payload; native OAuth/SDK forwarding and Inspector OAuth remain unverified. No additional cloud or authentication changes were made to record acceptance.

If chat reports that these servers are not exposed, verify **Local** under the input in the center-editor **Chat** tab. The subsequent failed test conversations were **Copilot sessions**; both servers were confirmed present and checked in the separate Local tab's **Configure Tools**. A running editor connection does not expose prompted-input tools to an SDK/Copilot session. See [the session-mismatch troubleshooting steps](docs/CLIENTS.md#if-chat-says-the-servers-are-not-exposed).

## Phase 7 first: all non-expiry checks passed; expiry deferred

**Historical Phase 7 execution used Enabled public access.** Phase 6 has since disabled it and verified actual public denial plus gateway regression. The tests below preserve the original workflow/evidence; laptop direct/config-once checks now require an authorized private host, not a public-access fallback.

[The real A/B matrix](tests/test_gateway.py) uses the existing demo public client's **device-code flow**, first A then B. It tests original functions/Genie/SQL through APIM, exact visible regions/counts/revenue, zero other-region function rows, top brands and A-finance/B-denial. SQL uses only the discovered `execute_sql_read_only` tool, and Genie/SQL are polled to terminal success. A SQL failure inside MCP `isError=false` is still a failure.

Preparation passed **15 Python fixtures**, PowerShell approval/parser checks, live SQL contract/baseline probes and the read-only [config-once plan](tests/test_config_once.ps1). MSAL `1.39.0` is pinned in [Phase 7 requirements](tests/requirements-phase7.txt) and installed only in the working x64 test environment. Pylance syntax passes; its old selected `.venv` still reports missing packages, so full editor type-check success is not claimed. The approved guest-local creation, private support comparison and both users' new-tool tests have now passed.

The final actual functions, completed Genie SQL and read-only SQL tests passed for both users: **A sees West/12,500 and finance count20; B sees East/12,500 and an actual finance permission denial**. Other-region function results are empty. The new store-count function and **Store Performance** Genie both return **10 West stores for A and 10 East stores for B**. Actual new-tool discovery/calls and final unchanged-APIM verification mark config-once complete.

The same user-A call direct over private DNS and via APIM returned identical West/12,500/revenue3,305,949.12 results. No-token and valid wrong-audience-token requests return 401/Bearer. Fresh telemetry contains **22 A traces and 23 B traces**, all with status and covering functions, SQL and both Genie routes, with no token/body-like context. Current service/API diagnostics capture no bodies or headers. The VM's original power state was already running; it remains running, with recorded restoration and actual-state verification.

**Expiry testing is explicitly deferred by the user.** Its waiting process was stopped, and the saved check is deferred/not passed; overall/full-phase success is not claimed. To rerun the existing-path checks without restarting that wait:

```powershell
# Fast existing-path run: explicit partial result, exit 2, expiry remains unproven.
& '.\.azure\gate-a-venv\Scripts\python.exe' .\tests\test_gateway.py --defer-expired
```

### Config-once and private support tests (verified)

The verified content is one new caller-safe `store_count_by_region()` function and two exact EXECUTE grants, plus one **Store Performance** Genie using only row-filtered sales_daily and two CAN_RUN grants. Existing data/functions/spaces/grants were not replaced. APIM configuration fingerprints match before creation, after creation and after actual A/B discovery/calls. The commands below document the workflow; do not replay initial-create steps against the completed run.

```powershell
# Read-only planning from this laptop:
.\tests\test_config_once.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure
.\scripts\Stage-Phase7JumpboxTests.ps1 -Mode Plan
# Only after fresh go for this exact content and existing-VM/test runtime:
.\scripts\Stage-Phase7JumpboxTests.ps1 -Mode Stage -Approve -AzureConfigDirectory .\.azure\operator-azure
```

Connect through Bastion. Copy the package from the guest path printed by the staging script to a new per-user `LOCALAPPDATA\McpDemo\Phase7-<run-id>` folder, change to that folder, then:

Use **PowerShell 7** inside the jumpbox. For an already-staged run, do not regenerate the host plan or restage: the package and receipts are bound to its existing nonce/APIM hash. Guest Plan uses the staged public configuration and preserves that binding.

```powershell
python -m venv .\.azure\gate-a-venv
& '.\.azure\gate-a-venv\Scripts\python.exe' -m pip install --only-binary=:all: -r .\tests\requirements-phase7.txt
# Setup operator, not A/B: isolated browser login, read-only plan, then approved create.
.\tests\test_config_once.ps1 -Mode Plan -ConfigPath .\phase7-public-config.json `
    -AzureConfigDirectory .\.azure\phase7-operator -Login
.\tests\test_config_once.ps1 -Mode Apply -Approve -ConfigPath .\phase7-public-config.json `
    -AzureConfigDirectory .\.azure\phase7-operator
# Analyst A, not the operator: exact private direct/gateway same-user comparison.
.\tests\test_support_boundary.ps1 -ConfigPath .\phase7-public-config.json `
    -AzureConfigDirectory .\.azure\phase7-user-a -User A -Login
```

The write step requires jumpbox IMDS identity and private DNS; there is no laptop/public fallback. The support test checks both audiences belong to the same analyst and compares identical normalized results. No bearer is staged or forwarded through ARM. Guest caches are ordinary isolated local Azure CLI caches; MSAL matrix tokens stay only in process memory.

Back on this laptop:

```powershell
.\scripts\Stage-Phase7JumpboxTests.ps1 -Mode Collect -AzureConfigDirectory .\.azure\operator-azure
.\scripts\Stage-Phase7JumpboxTests.ps1 -Mode CollectSupport -AzureConfigDirectory .\.azure\operator-azure
# Include both new tools; preserve the user's expiry deferral (expected partial exit 2).
& '.\.azure\gate-a-venv\Scripts\python.exe' .\tests\test_gateway.py --config-once --defer-expired
```

**Do not restart expiry testing unless the user requests it.** A later full run without `--defer-expired` retains the original A token only in memory until its actual expiry plus ten minutes, for up to two hours; a forged/edited JWT is not accepted. With expiry deferred, still finish these operator/hash and telemetry read-backs after both new-tool user results are present:

```powershell
.\tests\test_config_once.ps1 -Mode Verify -AzureConfigDirectory .\.azure\operator-azure
.\tests\test_phase7_telemetry.ps1 -AzureConfigDirectory .\.azure\operator-azure
# Restore the recorded VM power state; an originally running VM stays running.
.\scripts\Stage-Phase7JumpboxTests.ps1 -Mode Restore -AzureConfigDirectory .\.azure\operator-azure
# Do not run while expiry is deferred; every required actual result must pass first.
.\tests\Test-Phase7Results.ps1
```

The final checker refuses to mark functional completion without A/B, finance asymmetry, genuine 401/Bearer negatives, both new endpoints, final unchanged APIM, private support proof and per-user telemetry. No token-lifetime policy, additional Entra permission or network setting is changed. Existing VM/SQL/Genie/test execution remains billable; no new recurring Azure resource is proposed.

### Recovering an older guest shell's Azure CLI boolean error

The [login helper](scripts/Phase7.Common.ps1) now removes originally unset environment variables when restoring the caller's environment. Passing a saved null through the .NET string setter on PowerShell 7.6 instead left empty values; Azure CLI rejects an empty broker/login boolean with `Not a boolean` during token retrieval. Regression tests cover unset and preexisting values on both login success and failure.

After updating an affected helper, clear only the leftover empty process overrides in the existing guest PowerShell session, then retry **Plan** with the same staged public configuration:

```powershell
foreach($name in @('AZURE_CONFIG_DIR','AZURE_CORE_ENABLE_BROKER_ON_WINDOWS','AZURE_CORE_LOGIN_EXPERIENCE_V2')) {
    if((Test-Path -LiteralPath "Env:\$name") -and [Environment]::GetEnvironmentVariable($name) -ceq '') {
        Remove-Item -LiteralPath "Env:\$name"
    }
}
.\tests\test_config_once.ps1 -Mode Plan -ConfigPath .\phase7-public-config.json -AzureConfigDirectory .\.azure\phase7-operator
```

This leaves valid settings and normal isolated authentication caches intact. Do not delete operation state, regenerate the host plan nonce or blindly replay Apply. If Plan succeeds and no partial creation state exists, resume the approved Apply/support steps above.

## Phase 6: complete; private-only access verified

**December 7 execution:** after the fresh **go** at14:49 Pacific, deployment `advmcp-phase6` succeeded at22:56:06Z. Public access is **Disabled**, the writable-state digest is unchanged, and authenticated public requests now return explicit network403. A no-proxy retest verifies both SCIM Me and clusters/list via public DNS. After that denial, real gateway functions and completed Genie SQL still return West/12,500/revenue3,305,949.12. Expiry remains deferred.

The [isolated workspace template](infra/phase6.bicep) and [guarded wrapper](scripts/Invoke-Phase6.ps1) passed live provider validation and what-if: **0 Create, 1 Modify, 0 Delete, 40 Ignore**. The sole property delta was `publicNetworkAccess: Enabled -> Disabled`; `requiredNsgRules` remains `NoAzureDatabricksRules`. **Do not rerun Plan/Apply against this existing run.** Initial verification rejected Azure's newly returned empty `privateLinkAssets` array; a narrow tested correction and exact deployment/digest read-back recovered the checkpoint without another workspace write. Initial public200 during propagation was not counted as success.

**Acceptance completed:** the guest-local user-A private receipt proves SCIM Me HTTP200 through10.41.2.5 at00:09:29Z December8, with matching nonce/principal/request/post-lockdown time. The user confirmed **workspace ui passed** at16:09:51 Pacific December7. A verifier-only UTC/local DateTime correction preserves instants and fractional seconds; fresh private/public/gateway verification then passed. ConfirmBrowser recorded the browser as user-confirmed and restored/verified the jumpbox to **deallocated** at00:20:15Z December8. State is **phase6-complete**; no new workspace update or expiry test.

Databricks' documented PATCH supports tags only, so the template uses a preserved PUT snapshot. Existing writable parameters, top-level tags and provider authorizations are retained and fingerprinted; server-generated/read-only metadata is excluded. No Phase 2 stack replay, managed-group edits, endpoint/DNS/NSG/APIM/identity/role/consent change. Any additional preview delta is rejected.

The same-principal public baseline returned **HTTP 200** as user A on `GET /api/2.0/preview/scim/v2/Me`. The approved Apply workflow:

1. Revalidates, stops **only the saved tagged demo warehouse** if running, and requires no other compute/pools active. It never silently stops another workload.
2. Applies the one-property lockdown and verifies the preserved settings. No automatic public rollback on a failed check.
3. Requires an explicit network-denial **403** publicly, not a bad token, generic timeout or login-page redirect; reruns real user-A gateway OBO/MCP.
4. Starts the existing jumpbox and stages static private-test code plus a nonce/principal-digest configuration. It stays ready for the required Bastion tests; existing VM runtime cost applies until the checks are completed.

**No bearer is forwarded through ARM.** Windows materializes even protected Run Command inputs as arguments, so private proof instead signs in as A locally inside Bastion. Only ordinary isolated Azure CLI caches/local process memory hold tokens. The script never accepts a bearer argument or writes one to its proof file. Private proof must match the laptop's expected tenant/principal digest, exact request, private IP `10.41.2.5`, current nonce and post-lockdown time.

Initial deployment commands below are historical reference, not recovery commands:

```powershell
.\scripts\Invoke-Phase6.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure
# Only after reviewing the exact preview and receiving a fresh Phase 6 go:
.\scripts\Invoke-Phase6.ps1 -Mode Apply -Approve -AzureConfigDirectory .\.azure\operator-azure
```

The following guest command was used for acceptance. Run it from the guest directory printed by the Phase 6 staging step; its path is deployment-specific. A future fresh private test requires explicitly starting/connecting to the currently deallocated jumpbox; do not replay Apply:

```powershell
& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile `
    -File .\Test-Phase6PrivateAccess.ps1 -Login
```

Sign in as **demo user A**, not the operator, then open the workspace UI in jumpbox Edge and complete SSO. No VPN is needed. Do not send tokens or private proof files. In the initial acceptance workflow, the host collected the sanitized proof and recorded the browser gate only after the actual user confirmation:

```powershell
.\scripts\Invoke-Phase6.ps1 -Mode Verify -AzureConfigDirectory .\.azure\operator-azure
# Only after the user confirms the real post-lockdown browser UI:
.\scripts\Invoke-Phase6.ps1 -Mode ConfirmBrowser -AzureConfigDirectory .\.azure\operator-azure
```

`ConfirmBrowser` restores the recorded original VM power state and marks `phase6-complete`; REST/TLS alone cannot do so. Completed-state Verify is configuration-only and starts no VM. For later private-path checks, [Phase 2 verification](scripts/Test-Phase2.ps1) accepts explicit `-ExpectedPublicNetworkAccess Disabled`, and [Phase 5 verification](scripts/Invoke-Phase5.ps1) accepts `-Mode Verify -PrivateWorkspace` with the jumpbox running. Their original public-enabled defaults are unchanged.

Lockdown can interrupt workspace access during the update. No new recurring resources are added; existing APIM/Bastion/network and temporary VM/demo-SQL usage remain billable. Phase 7 tests are not included. Local checks: `.\tests\Test-Phase6Local.ps1 -TemplatePath .\.azure\advmcp\phase6-template.json`.

## Phase 5: private wildcard APIM (deployed and verified)

The [gateway template](infra/phase5.bicep), [policy](policies/dbx-mcp.xml), [guarded wrapper](scripts/Invoke-Phase5.ps1) and [real-user SDK gate](tests/gate5.py) deployed the approved sixteen-create scope. Deployment `advmcp-phase5` succeeded; ignored runtime state is **phase5-complete**.

**Gateway base:** https://apim-advmcp-demo.azure-api.net/dbx-mcp

- Functions: https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales
- Genie: https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1ef68f3b6170aadf8374f146628ac

Both endpoints passed actual user-A gateway-token initialize/tools-list/tools-call with no direct/PAT/identity fallback. The functions call returned West, **12,500** rows and revenue **3,305,949.12**. The same Genie conversation was polled through APIM to **COMPLETED**, SQL **SUCCEEDED**, returning West only with matching revenue. The completed-query evidence is retained in `gate5-result.json`; future pending query responses still require polling.

Configuration read-back confirms classic Developer/External, the existing UAMI/subnet, pinned TLS-validated backend, exact named values/wildcard methods and zero-body/zero-header diagnostics. Anonymous requests return **401** with a Bearer challenge. Jumpbox private DNS/HTTPS checks passed; the temporarily started VM was restored to its original **deallocated** state.

Azure also provisioned its default `echo` sample API. It was not modified/deleted; `dbx-mcp` is the sole Databricks MCP API and still covers every managed endpoint with the same three wildcard operations.

Observed Phase 5 telemetry includes **12** completed traces in its checked window: all match user A and contain path/status, with no token/body-like context. Both service/API diagnostics independently have zero captured body bytes and headers. This is bounded test evidence, not a claim about every future log. Later user-B, SQL, config-once and non-expiry negative checks passed in Phase 7 above; genuine expiry remains deferred.

```powershell
# Current completed deployment: Verify needs the existing jumpbox running.
.\scripts\Invoke-Phase5.ps1 -Mode Verify -AzureConfigDirectory .\.azure\operator-azure
.\scripts\Invoke-Phase5.ps1 -Mode Gate -AzureConfigDirectory .\.azure\operator-azure
# Initial-create workflow only; do not replay against the existing service/state:
# Only for an environment without a configured publisher contact:
azd env set APIM_PUBLISHER_EMAIL <actual-publisher-contact-email>
.\scripts\Invoke-Phase5.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure
# Only after a successful reviewed preview and fresh Phase 5 go:
.\scripts\Invoke-Phase5.ps1 -Mode Apply -Approve -AzureConfigDirectory .\.azure\operator-azure
```

The validated change is **sixteen creates**, all under new `apim-advmcp-demo`: classic Developer capacity one, External injection in the existing subnet, six named values, pinned private backend, one HTTPS/subscription-free HTTP API, GET/POST/DELETE wildcard operations, policy, App Insights logger and explicit zero-body/zero-header service/API diagnostics. No subnet/NSG/DNS edits, customer-owned public IP, new identity/role/consent, per-server MCP registration or AI gateway. Current Microsoft guidance supports a platform-managed public IP for external injection.

The policy saves the caller before managed-identity authentication, URI-encodes assertions, checks the delegated result's oid/tenant/audience/expiry, and caches by tenant/app/user for at most 45 minutes (shorter when token expiry requires). It never reads an MCP body or follows backend redirects, never buffers SSE, and traces only caller oid/path/status, not OBO error bodies or tokens.

Apply verifies private DNS from the existing jumpbox and anonymous 401/Bearer behavior, then runs the real user-A SDK gate through APIM. Only the live gate marks `phase5-complete`; deployment/configuration alone is `configuration-verified-obo-pending`. The cached isolated A session acquired the gateway scope without another sign-in. If a later run requires interaction, stop for the user rather than use the operator or another token family.

Azure read-back differs from create input: service location can be `East US`, and HTTP API GETs can omit the create-only `apiType` marker. The verifier handles those documented shapes while still rejecting other regions/non-HTTP/native-MCP types. Policy reads explicitly request JSON with escaped XML (`format=xml`), avoiding the raw-XML/BOM CLI export issue. These were verifier-only fixes; no APIM redeployment or architecture change was needed.

Observed public East US Developer Unit price: **USD 0.0658/hour**, approximately **USD 48.03/month at 730 hours**, before telemetry/data transfer/taxes. The free Workspace Pack meter is not the service price. Developer has no production SLA; production should use Premium/Premium v2 with the appropriate internal/WAF design. Existing infrastructure/warehouse costs continue. APIM provisioning can take **30-60 minutes**. Phase 6 lockdown is not included.

Local checks:

```powershell
az bicep build --file .\infra\phase5.bicep --outfile .\.azure\advmcp\phase5-template.json
.\tests\Test-Phase5Local.ps1 -TemplatePath .\.azure\advmcp\phase5-template.json
& '.\.azure\gate-a-venv\Scripts\python.exe' -m unittest discover -s .\tests -p test_gate_a.py -v
```

## Phase 4: Entra identities (deployed and verified)

[Native Graph Bicep](infra/phase4.bicep) and the [guarded wrapper](scripts/Invoke-Phase4.ps1) deployed the approved identities. Exact Graph read-back passed, and ignored `phase4-state.json` is **phase4-complete**.

| Identity | Application/client ID |
| --- | --- |
| `advmcp-dbx-mcp-gateway` | `7cf24418-5c51-4056-9484-537cf3d1a01a` |
| `advmcp-dbx-mcp-client` | `53edffaa-d522-476f-a5bb-0a50fab2f8e6` |

Gateway scope: `api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access`.

Verified two single-tenant app registrations and enterprise applications, one gateway `mcp.access` scope configured for v2 tokens, one federation credential trusting the existing APIM UAMI, and exactly two delegated organizational consent grants:

- Gateway -> Azure Databricks `user_impersonation`.
- Demo public client -> gateway `mcp.access`.

The gateway preauthorizes only Azure CLI, the demo client and VS Code (`aebc6443-996d-45c2-90f0-388ff96faa56`, confirmed in [Microsoft's MCP guidance](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-mcp-server-vscode)). The demo client supports device code and `http://localhost`. No secret/certificate, application permission, directory-role assignment, new managed identity or APIM service is included.

```powershell
# Safe verification for the current completed deployment:
.\scripts\Invoke-Phase4.ps1 -Mode Verify -AzureConfigDirectory .\.azure\operator-azure
# Initial-create workflow only; do not replay against the existing apps/state:
.\scripts\Invoke-Phase4.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure
# Only after reviewing the plan and receiving a fresh Phase 4 go:
.\scripts\Invoke-Phase4.ps1 -Mode Apply -Approve -AzureConfigDirectory .\.azure\operator-azure
```

The ignored `phase4-plan.json`, parameters and compiled template are under `.azure\advmcp`. Graph Bicep does not support what-if: the plan uses GET-only inventories and template validation, not a simulated successful directory write. Apply refuses existing app/unique-name/SP collisions or partial saved state instead of adopting or overwriting apps. Successful deployment is followed by exact Graph read-back and saved IDs in `phase4-state.json`; partial deployment requires explicit recovery.

The initial bootstrap succeeded, but configuration validation required a Graph-specific composite FIC resource key (`<application uniqueName>/<credential name>`) even for nested Bicep. The corrected configuration-only module passed Provider validation and deployed successfully as `advmcp-phase4-configuration-repair`, reusing the original app/SP IDs. A transient Graph read-back timeout was resolved by rerunning **Verify only**, not replaying deployment. The final credential's actual name is `advmcp-apim-managed-identity`; its approved trust is unchanged.

Graph uses `api.requestedAccessTokenVersion: 2` for the older manifest's `accessTokenAcceptedVersion` intent. The FIC subject is the UAMI **principal ID**, not its client ID. Its settings do not prove a working OBO exchange; actual managed-identity assertion and per-user OBO tests wait for the separately approved APIM phase. Phase 4 has no new compute charge; existing infrastructure/warehouse costs continue.

Local tests: `.\tests\Test-Phase4Local.ps1 -TemplatePath .\.azure\advmcp\phase4-template.json`.

## Phase 3: content, permissions and direct MCP Gate A

[The Phase 3 wrapper](scripts/Invoke-Phase3.ps1) defaults to a GET-only **Plan**. It does not create/start compute in Plan mode. After a successful plan review and fresh go, Apply creates:

- New **advmcp-demo-sql**, serverless **Small**, min/max one cluster, **10-minute** auto-stop. The existing stopped "Serverless Starter Warehouse" is not reused or edited.
- A new `adv_mcp_demo` catalog with sales/finance/security schemas, 40 stores, 20 brands and exactly **50,000** deterministic sales rows (**12,500 per region**). Its explicit managed location is a validated `/adv_mcp_demo` child of the existing workspace external location; no metastore storage root or new Azure storage is required. [SQL](sql/phase3-retail.sql) is initial-create only: an existing demo catalog/warehouse/space stops the workflow instead of overwriting data or ACLs.
- A mapping-table row filter installed **when sales_daily is created**, before loading data. User A maps to West, user B to East; the setup operator is explicitly mapped to all four regions for verification. There is no generic administrator or shared-identity bypass. Both SQL JSON-returning functions explicitly check `session_user()` too, because SQL UDF table access uses function-owner privileges.
- Workspace/SQL entitlements, CAN USE on the warehouse, CAN RUN on Genie, scoped sales grants and finance SELECT for A only. No raw security mapping access, ownership/admin grant or shared service principal. User additions to a federated workspace also add the supplied users to the Databricks account; tenant identity policy still applies.
- Genie **Retail Sales Assistant**, using the documented serialized-space API over the sales tables. ACLs are patched for these users, never wholesale replaced. Statement failure, partial creation or inherited finance access for B stops the workflow; do not replay Apply as an implicit repair.

### Required inputs and isolated operator sign-in

The two supplied UPNs are now saved in the ignored `advmcp` environment: A is the West analyst with finance access, B is the East analyst without it. Their names do not establish their actual Databricks privileges; the plan checks that they are active non-admin users. Do not use the setup operator as either analyst. For a new environment, supply its real users locally:

```powershell
azd env set DEMO_USER_A_UPN <west-analyst-upn>
azd env set DEMO_USER_B_UPN <east-analyst-upn>
```

The Databricks CLI's `azure-cli` auth consults the current/default Azure CLI user in its selected profile. On this machine that default is not the confirmed demo-user context; a subscription-scoped ARM/REST read succeeding does not fix that CLI context. Do **not** logout/switch the shared default or use a PAT. Sign in as the authorized setup operator in a separate local profile:

```powershell
$previous = $env:AZURE_CONFIG_DIR
try {
    $env:AZURE_CONFIG_DIR = Join-Path $PWD '.azure\operator-azure'
    az login --tenant 90c138d3-4b61-4f68-8edd-6af0424b2569 --scope '2ff814a6-3304-4ab8-85cb-cd0e6f879c1d/.default' --output none
    az account set --subscription <confirmed-subscription-id>
} finally {
    $env:AZURE_CONFIG_DIR = $previous
}
.\scripts\Invoke-Phase3.ps1 -AzureConfigDirectory .\.azure\operator-azure
# Only after reviewing the generated plan and receiving a fresh Phase 3 go:
.\scripts\Invoke-Phase3.ps1 -AzureConfigDirectory .\.azure\operator-azure -Mode Apply -Approve
```

The isolated operator profile is authenticated, and the approved Apply has added both supplied analysts. Live checks confirmed active non-admin users with workspace/SQL entitlements and the intended warehouse, UC and Genie grants; account names were not used to infer privileges. The existing starter warehouse was not reused or edited. The shared/default Azure CLI profile is unchanged. For later runs, refresh sign-in only if required.

The plan is ignored at `.azure\advmcp\phase3-plan.json`. It includes one new Small serverless warehouse, fourteen SQL statements, twelve scoped grant statements, the two analyst users and one Genie space over three sales tables. No ARM what-if is substituted for Databricks data/permission planning. Apply starts billable serverless execution, polls/cancels bounded SQL statements, verifies counts and B's effective finance privileges, and saves non-secret warehouse/Genie IDs and stage in ignored `phase3-state.json`.

**Current state:** `phase3-complete`, warehouse **3db7736e8cb7e84c**, Genie **01f1ef68f3b6170aadf8374f146628ac**. Verified 50,000 sales rows (12,500 each in Central/East/South/West), 40 stores, 20 brands, 20 finance rows, installed row filter, both functions as the operator, both users' scoped grants and Genie CAN RUN. A has effective finance SELECT; B does not. Neither user has effective SELECT on the security mapping table. Live Gate A additionally verified A's MCP acceptance and row-filtered Genie results; B's runtime/negative-access tests are not claimed.

Do not replay Apply against this completed content. The initial storage-root failure was recovered with `-ResumeCatalogCreation`, which reuses the saved warehouse/users only while the catalog and Genie are absent. For that specific failure, run Plan then approved Apply with that switch and the isolated operator profile. A later partial SQL/Genie failure requires explicit surgical recovery, not that switch. Apply now checkpoints `sql-created-genie-pending` before Genie creation. Genie table identifiers must be sorted; the live API enforces this and a local regression test covers it. Serverless execution is billable with ten-minute idle auto-stop.

Local tooling is repository-scoped: official Databricks CLI **1.30.0** at `.azure\tools\databricks.exe`, archive SHA-256 `c0f6611d641d794f5aa542f67f6058b3d77a45b187a63ba7e46100fe4c980938`. It was downloaded after a missing-command failure; PATH and machine-wide installs were not changed. For another machine, download the official Windows amd64 release, verify that digest, and extract to the same ignored directory.

### Gate A: real user A, no token/auth fallback

The [official SDK client](tests/gate_a.py) is pinned to MCP **1.30.0**, using its measured `streamable_http_client` API. It validates user A/tenant/audience/expiry before sending any request, performs initialize, tools/list and one known tools/call for functions and Genie, and returns a failing exit code for HTTP/protocol/tool errors. It records redacted HTTP status/challenge/body evidence, never token-bearing tracebacks. It never authenticates as the operator, obtains a PAT, federates to another token family, or routes through APIM.

Create a separate x64 environment (the existing `C:\Python314\python.exe` is x64; the editor's initial ARM environment could not build a dependency):

```powershell
& 'C:\Python314\python.exe' -m venv .\.azure\gate-a-venv
& '.\.azure\gate-a-venv\Scripts\python.exe' -m pip install --only-binary=:all: -r .\tests\requirements-gate-a.txt
```

After Apply has passed content checks, run the interactive login/test when sign-in is needed:

```powershell
.\scripts\Invoke-GateA.ps1 -Login
```

Sign in **as demo user A**, not the operator. This uses `.azure\advmcp\gate-a-user-a`, restores the original CLI profile, and does not require user A to have subscription RBAC. Sanitized results go to ignored `gate-a-result.json`. The user-A sign-in and live MCP calls have now succeeded. For a cached-session rerun, omit `-Login`; the wrapper accepts completed content and records `phase3-complete` only after a successful client exit.

The initial Windows account-broker attempt was interrupted. Retrying browser sign-in with process-scoped `AZURE_CORE_ENABLE_BROKER_ON_WINDOWS=false` and `AZURE_CORE_LOGIN_EXPERIENCE_V2=off` succeeded, using the same isolated profile and Entra user-token resource. Cached token acquisition was then verified with the normal wrapper environment. A local `az login` error is not evidence that Databricks rejected the token. Do not start overlapping login attempts or substitute the operator/PAT.

**Live Gate A passed:** both the original schema-only functions endpoint and Genie accepted the actual user-A Entra token and completed MCP initialize, tools/list and tools/call, using protocol `2025-11-25`. No function suffix, PAT, alternate token family or gateway was used. Functions exposed both expected tools; `sales_summary('West')` returned 12,500 rows and revenue **3,305,949.12**.

Genie's first call returned `PENDING_WAREHOUSE`, which proves query acceptance, not finished SQL. A separate call to its advertised `poll_response` tool reached `COMPLETED` with SQL `SUCCEEDED`. Its query grouped all visible regions without a West predicate and returned **West only**, revenue **3,305,949.12**. The completion evidence is retained in `gate-a-result.json` under `genie_query_completion`. The standard client records MCP tool success; a future pending Genie response still needs polling before claiming query completion.

The default functions probe is the specification's schema route `/api/2.0/mcp/functions/adv_mcp_demo/sales`, which passed in this workspace. Current docs describe a function-name suffix. If the schema route fails on another run, **STOP** and review the exact response; do not silently fall back. Only after separately approving the documented function route may you use `Invoke-GateA.ps1 -UseApprovedFunctionSuffix`. The Gate A prerequisite is satisfied, but Phase 4/5 and APIM still require their own review and go.

Local validation:

```powershell
.\tests\Test-Phase3Local.ps1
& '.\.azure\gate-a-venv\Scripts\python.exe' -m unittest discover -s .\tests -p test_gate_a.py -v
```

These safety/protocol fixture tests are separate from live evidence. Content/operator SQL checks and real-user-A functions/Genie Gate A have passed, including a completed row-filtered Genie query. This does not claim user B's runtime isolation or all later negative-access tests.

## Phase 2: Databricks workspace

**Live workspace:** [dbw-advmcp-demo](https://adb-7405604969099787.7.azuredatabricks.net/). Open it in jumpbox Edge through Bastion; no laptop VPN is needed. Workspace private DNS is `10.41.2.5`; browser-auth records `eastus.pl-auth` and `eastus-c3.pl-auth` resolve to `10.41.2.6` and `10.41.2.7`. The assigned metastore is `28edc895-8d9a-4bdc-8e12-c84094199675`. Public workspace access is still Enabled intentionally.

The [phase-scoped template](infra/phase2.bicep) creates Premium `dbw-advmcp-demo`, injected into the existing spoke host/container subnets with secure cluster connectivity (no compute public IPs), plus `pe-advmcp-dbx-ui` and `pe-advmcp-dbx-auth`. The service creates `rg-advmcp-dbx-managed`; do not pre-create or modify its provider-owned resources.

This phase intentionally keeps **workspace public access Enabled until Phase 6**. `requiredNsgRules` is `NoAzureDatabricksRules` now because the specified endpoint also serves classic back-end Private Link. Both endpoints use existing `snet-dbx-pe` and `privatelink.azuredatabricks.net`; no new transit/authentication workspace is introduced. One regional browser-authentication endpoint per private DNS zone is allowed; the wrapper refuses an existing auth DNS record rather than replacing it.

The only existing-resource update is TCP **3306** added to the customer-owned compute-to-private-endpoint NSG rule. Source/destination remain `10.41.0.0/23` to `10.41.2.0/24`, with ports 443, 3306, 6666 and 8443-8451. Databricks installs its own compute NSG rules through subnet delegation; this template never rewrites those.

Use the existing ignored azd environment; no additional inputs or secrets are needed:

```powershell
.\scripts\Invoke-Phase2.ps1
# Only after reviewing what-if and receiving a fresh Phase 2 deployment go:
.\scripts\Invoke-Phase2.ps1 -Mode Deploy -Approve
```

The wrapper defaults to what-if and saves ignored `.azure\<environment>\phase2-whatif.json`. It verifies target tags/location, provider registration, subnet NSG/NAT/delegation, DNS links and browser-auth conflicts, then rejects unexpected writes/deletions or wider NSG access. It refuses to replay creation when a workspace or orphaned managed group exists, protecting later public-access lockdown. Use [the verifier](scripts/Test-Phase2.ps1), not the creation wrapper, for subsequent read-only checks. Azure CLI deploys only this entry point in incremental resource-group scope; `azd up` and Phase 1 hooks do not advance phases.

Private endpoints are serialized with `@batchSize(1)` because concurrent endpoint creation can cause a Databricks workspace `ConcurrentUpdateError`. The first deployment hit that conflict; the isolated [browser-auth repair](infra/phase2-endpoint-repair.bicep) completed successfully without reapplying the workspace or UI endpoint. The explicit `-RepairBrowserAuth` wrapper option checks stable existing targets and restricts writes to that auth endpoint/DNS group. Do not replay the full creation template for endpoint repair or later verification.

After deployment, the verifier checks workspace state, private endpoint approval/targets, NIC/DNS record agreement, both VNet links, and private DNS/HTTPS from the existing jumpbox via Azure Run Command. It then uses a subscription-scoped Entra Databricks token to **read** `/api/2.1/unity-catalog/current-metastore-assignment`. A missing assignment, wrong workspace or HTTP error stops verification, with tokens/bodies redacted. An account admin must assign the East US metastore at **Account Console > Catalog > metastore > Workspaces > Assign to workspace**; no automatic assignment or account change is made.

The jumpbox must be running for guest verification. Your laptop needs no VPN; open the workspace UI in jumpbox Edge through Bastion. Endpoint/TLS checks do not prove SSO or MCP tool authentication.

### Phase 2 manual preview gate

As workspace admin, open the workspace, click **username (top bar) > Previews > Managed MCP Servers**, and enable it for the requested `/api/2.0/mcp/...` routes. If absent/unavailable, stop and involve the workspace/account administrator or Databricks contact. Verify Genie availability in the workspace; a Genie space and its warehouse are Phase 3 work. Neither Premium nor Unity Catalog proves this toggle is enabled.

Do **not** substitute Enhanced Unity Gateway or `/ai-gateway/mcp-services/...`. Current docs still require the Managed MCP Servers workspace preview for these legacy routes and document a **function-name suffix** for UC functions. Phase 3 Gate A must test the actual Entra-user MCP handshake/discovery/tool call, including the requested schema-only route, before gateway spend.

Run local checks with `az bicep build --file .\infra\phase2.bicep --outfile .\.azure\phase2-template.json` and `.\tests\Test-Phase2Local.ps1 -TemplatePath .\.azure\phase2-template.json`. No VM, warehouse or cluster is created by Phase 2. Two new private endpoints/DNS processing and provider-managed storage add costs; SQL/Genie/function compute begins only in later approved work.

## Phase 1 access reference

Deployment `advmcp-phase1-network-only` succeeded after the user's go. The approved endpoint `pe-advmcp-kv` is **10.41.2.4**, with matching private DNS. The [vault endpoint](https://kv-advmcp-hkdmtj6s.vault.azure.net/) still has Disabled public access. Access repair `advmcp-phase1-access-repair-only` succeeded; the guest privately read the saved password to initialize its local account, without changing the vault secret or returning its value to this laptop.

**No laptop VPN is required.** Open [vm-advmcp-jump in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump/overview), select **Connect > Bastion > Microsoft Entra ID (Preview)** and sign in with the approved demo-tenant operator account. Verify that the desktop and Edge open. Do not select local-password authentication or retrieve the Key Vault secret. Windows browser Entra RDP is public preview; MFA/Conditional Access still apply. Allow portal/Bastion pop-ups if required.

- [Demo specification](docs/private-mcp-demo-copilot-prompt.md)
- [Deployment plan](.azure/deployment-plan.md)
- [Build log](docs/BUILD_LOG.md)

The demo uses classic APIM Developer in external VNet mode so demo clients can reach the gateway. Developer has no production SLA. For production, evaluate Premium or Premium v2 with private gateway access and, if public ingress is needed, Application Gateway WAF. Verify feature and network parity for the chosen tier.

## Phase 1 foundation

The infrastructure-only [azd project](azure.yaml) uses pinned Azure Verified Modules, [Bicep](infra/main.bicep) and [environment-backed parameters](infra/main.bicepparam). It creates only the demo resource group, monitoring, RBAC Key Vault, APIM managed identity, hub/spoke networks, two NAT Gateways, private DNS links, Bastion Basic and a private Windows jumpbox. Databricks and APIM instances are **not** created by this phase or its hooks.

PowerShell 7, Azure CLI with Bicep, and azd are required locally. Create the local environment once, using the subscription and tenant confirmed in the deployment plan:

```powershell
azd env new advmcp --subscription <subscription-id> --location eastus --no-prompt
azd env set AZURE_TENANT_ID <tenant-id>
azd env set PREFIX advmcp
azd env set OWNER_TAG <owner-tag>
.\scripts\Invoke-Phase1.ps1
```

The default mode is **what-if only**. Review the ignored `.azure\<environment>\phase1-whatif.json` and obtain a fresh deployment `go` before running:

```powershell
.\scripts\Invoke-Phase1.ps1 -Mode Deploy -Approve
```

The wrapper verifies the subscription and tenant without changing the Azure CLI default. It generates the jumpbox password in process memory, passes it through secure ARM parameters, and stores it in Key Vault only. Redeployments reuse the saved password, rather than silently rotating it. Do not use shell transcription or debug logging during provisioning or password retrieval. Direct `azd up` / `azd provision` is blocked by the preprovision hook unless called by the approved wrapper.

### Complete access without a VPN

The [access-only entry point](infra/phase1-access.bicep) creates the planned Bastion Basic and private Windows jumpbox without reapplying existing networks or vault settings:

1. The local wrapper generates a temporary bootstrap password in process memory and passes it as a **secure** ARM parameter. It is not saved locally, output, or written to Key Vault.
2. The VM enables its system-assigned identity and AADLoginForWindows extension. Its identity gets **Key Vault Secrets User only on `jumpbox-admin-password`**, not on the whole vault.
3. After the Custom Script Extension installs tools, a managed guest Run Command verifies private DNS, retrieves the existing password via Private Link, and sets the new VM's local `advadmin` account to that saved password. No password/token is printed, persisted as a script parameter, or returned to the laptop. The vault secret is unchanged. Initialization failure fails deployment.
4. The operator gets **Virtual Machine Administrator Login at this VM only**. In the Azure portal use **VM > Connect > Bastion > Microsoft Entra ID (Preview)**. Your browser uses public HTTPS to Bastion; Bastion reaches the VM privately. You do not need the local VM password.

```powershell
.\scripts\Invoke-Phase1.ps1 -AccessOnly
# After what-if review and explicit go, including the preview and two scoped roles:
.\scripts\Invoke-Phase1.ps1 -AccessOnly -Mode Deploy -Approve
```

The wrapper does not run its laptop data-plane connectivity check for this path. It checks private endpoint readiness through ARM, discovers the operator in the confirmed tenant, and passes only non-secret vault/IP inputs to the guest. The standalone private client check remains useful **inside** a connected VM, not as a requirement for this laptop.

This is an **initial-create-only** path. The jumpbox now exists, so do not rerun it. It stops before deployment rather than assigning a new temporary password. The reviewed repair path is `-AccessOnly -RepairAccess`: it has no password input and can update only the named tools/initialization resources and approved scoped roles, not the VM, NIC, disk, Bastion or vault. Review its what-if and obtain go before any further use; it is not a routine password reset. Existing network-only and connected-runner full-phase paths remain available but are not the no-VPN bootstrap path.

The Entra browser RDP feature is preview and requires a supported tenant user, the VM extension/login role, and tenant device-registration/Conditional Access policies that permit sign-in. No tenant-wide permission, automatic admin consent or policy exception is added. A real user browser login and Edge check remain required before Phase 1 is complete. Bastion/allocated VM/disk billing starts on deployment, in addition to the existing NAT/Private Link/DNS costs.

Automated checks verified VM private IP `10.40.1.4` with no public IP, Bastion Basic readiness, exact role scopes, successful private credential initialization, Entra join/device authentication, installed tools, outbound Entra/ARM HTTPS and an RDP listener. The wrapper merges required tags onto the VM-created OS disk without replacing existing tags. The verifier leaves the policy-owned `MDE.Windows` extension untouched rather than requiring it to have our application tags. VM, Bastion, disk and existing network charges now apply.

### Deploy networking and Key Vault Private Link

The [credential-free continuation](infra/phase1-network.bicep) reuses the network module without deploying Bastion. It finishes the APIM NSG fix, hub VNet, subnets, peering and Databricks private DNS links, and adds [Key Vault Private Link](infra/modules/key-vault-private-link.bicep). It does not inspect a token, generate/read a password, change vault settings, assign roles or create a VM. Azure CLI authenticates normally for ARM operations. Azure creates connection-approval metadata on the existing vault as part of Private Link. Existing spoke and NAT resources are referenced, not reapplied; existing resources are preserved in **incremental** mode.

The demo group, workspace, spoke, both NAT Gateways and exactly one vault must already exist. The wrapper discovers the vault name from scoped ARM inventory and passes it only as a non-secret parameter.

```powershell
.\scripts\Invoke-Phase1.ps1 -NetworkingOnly
# Only after reviewing what-if and receiving a fresh networking-only deployment go:
.\scripts\Invoke-Phase1.ps1 -NetworkingOnly -Mode Deploy -Approve
```

The wrapper saves a separate ignored `.azure\<environment>\phase1-network-whatif.json` and rejects deletion, out-of-group writes, non-network writes (including vault/secret resources), and unresolved writes. It allows the private endpoint and DNS zone group. This path uses resource-group-scoped Azure CLI deployment, not full `azd provision`; it avoids credential-dependent hooks. Deployment runs the shared verifier with `-NetworkingOnly` and does **not** mark Phase 1 complete. No Phase 2 resources are included.

Private Link uses `pe-advmcp-kv` in `snet-dbx-pe`, targets the vault's `vault` group, and attaches `privatelink.vaultcore.azure.net`. Both VNets have registration-disabled links. The DNS zone group manages the vault A record. Existing NSG HTTPS allowances permit the planned jumpbox subnet; RBAC still controls secret access. No public IP or new role is added. Private endpoint hourly/data-processing and DNS charges are additional.

### Direct private-client diagnostics (not a laptop prerequisite)

The endpoint and DNS links **do not connect this laptop to Azure**, and they do not need to. Once the jumpbox exists, it is the private client. A separately connected runner is an alternative, not a requirement. No VPN, hosts-file workaround or broadened subnet NSG is introduced.

From that connected machine, sign in as the authorized operator, configure the same ignored azd environment, and run:

```powershell
# Load non-secret environment values into the current process.
$values = azd env get-values --environment advmcp --output json | ConvertFrom-Json -AsHashtable
foreach ($key in @('AZURE_ENV_NAME', 'AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'PREFIX', 'OWNER_TAG')) {
    [Environment]::SetEnvironmentVariable($key, $values[$key])
}
.\scripts\Test-KeyVaultPrivateLink.ps1 -VaultName <demo-vault-name> -CheckClientAccess
```

The [private-link verifier](scripts/Test-KeyVaultPrivateLink.ps1) checks ARM approval, exact vault/subnet, endpoint NIC IP, A-record agreement, zone group, both DNS links, Disabled public access and RBAC. `-CheckClientAccess` additionally requires client DNS to return only that endpoint IP and an HTTPS unauthenticated 401 challenge, without reading a secret. It is expected to fail on an unconnected laptop. The legacy full Phase 1 path runs it before a saved-password read; **use `-AccessOnly` instead for the no-VPN bootstrap**.

### Network and access

- Hub `10.40.0.0/16`: APIM `10.40.0.0/24`, jumpbox `10.40.1.0/24`, Bastion `10.40.2.0/26`.
- Spoke `10.41.0.0/16`: Databricks host `10.41.0.0/24`, container `10.41.1.0/24`, private endpoints `10.41.2.0/24`.
- The jumpbox is `10.40.1.4`, has no public IP, and allows inbound RDP only from the Bastion subnet. Public IPs belong only to Bastion and the two outbound-only NAT Gateways. NAT adds approximately $66/month before public IPs and data processing; it is not a firewall.
- The APIM subnet has the documented classic VNet NSG rules and a Storage service endpoint. APIM's own network egress will be validated with its tier in Phase 5; no NAT is attached to that subnet.
- The Databricks subnets share a workspace-specific NSG and are delegated to Databricks. The service installs and owns its required rules in Phase 2; Phase 1 deliberately does not counterfeit or take ownership of service-managed rules.
- Key Vault uses RBAC, soft delete, seven-day purge protection and audit diagnostics. Both policy and Bicep keep its public endpoint **Disabled**. The full-phase template uses default-deny network ACLs with no trusted-services bypass. Only the operator gets Secrets User; the APIM identity gets no secret permissions.
- Log Analytics retains logs for 30 days, with a 1 GB/day ingestion cap. Reaching the cap can stop ingestion; this is not a spending guarantee. Bastion audit logs and Key Vault audit/metrics go to the workspace. VM boot diagnostics use managed storage.

### Verification

Run local guard tests with `.\tests\Test-Phase1Local.ps1`. To also verify the Windows extension command-size limit, first build with `az bicep build --file .\infra\main.bicep --outfile .\.azure\phase1-template.json`, then run `.\tests\Test-Phase1Local.ps1 -TemplatePath .\.azure\phase1-template.json`. The postprovision hook checks tags, private VM addressing, peering, DNS links, Bastion/extension readiness, and runs tool/outbound checks in the guest without logging tokens. It does not configure later phases.

To complete Phase 1, use the Azure portal to open **vm-advmcp-jump > Connect > Bastion**, authenticate as `advadmin` using the Key Vault secret `jumpbox-admin-password`, and verify Edge in a real browser RDP session. Retrieve the password through the portal for use in the Bastion password field; never copy it into chat or a tracked file. Record that manual result separately; ARM readiness is not proof of interactive RDP.

The Windows Custom Script Extension starts under Windows PowerShell, so [the installer](scripts/Install-JumpboxTools.ps1) has a minimal 5.1-compatible bootstrap that installs and re-enters PowerShell 7. It installs Azure CLI, Python 3.14.3, Databricks CLI 1.29.0 and Edge if missing. Microsoft/Python installers require valid publisher signatures; the Databricks archive has a pinned SHA-256. Installer failures stop provisioning. Guest version and outbound results are saved as `verification.json` in the installer's deployment-specific ProgramData directory. Installer packages are removed after success.
