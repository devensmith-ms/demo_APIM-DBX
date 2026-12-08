# Requirements and validation matrix

**Compiled December 7, 2026.** This is an evidence reconciliation, not a new live test run or a production certification. It covers the [original phased requirements](advantage-mcp-demo-copilot-prompt.md) and their agreed changes. Later successful recovery supersedes an earlier failed attempt; the [build log][Log] retains the failure history.

**Overall: Phase 6 is complete and the selected Local-client demo path is accepted.** Public ingress is disabled, authenticated laptop requests are denied, the same-user private API receipt passed, the workspace UI is user-confirmed and the jumpbox is restored to deallocated. Genuine-expiry testing is deferred, native OAuth remains blocked, and the original all-tests definition of done is not yet met.

## Status and evidence legend

| Result | Meaning |
|---|---|
| PASS | The stated check or deliverable has supporting evidence, within the scope in its row. |
| FAIL | An actual attempted check failed and the limitation remains unresolved. |
| DEFERRED | Required work was deliberately postponed; this is not a successful test or an observed test failure. |
| UNTESTED | No completed execution/rehearsal evidence; do not infer success from configuration. |
| UNSUPPORTED | A documented/observed client capability is unavailable in this configuration. |
| N/A | Optional/out-of-scope work, or an operation explicitly not authorized to run. |

Evidence types: **Live** = independently captured service/tool execution; **Config** = read-back or source/contract validation; **Test** = local fixtures/mocks/parser checks; **User** = explicit user confirmation without independently captured client-result payload; **File** = deliverable exists. A PASS for Config/Test/File does not claim Live behavior.

### Snapshot totals

| Result | Rows |
|---|---:|
| PASS | 89 |
| FAIL | 1 |
| DEFERRED | 3 |
| UNTESTED | 4 |
| UNSUPPORTED | 1 |
| N/A | 5 |
| **Total** | **103** |

These are traceability-row counts, including overlapping top-level summaries, not103 independent live tests or a pass percentage. The89 passes include configuration checks, tested script safety, delivered files and explicitly identified user confirmations.

Dates below are Pacific dates unless UTC is specified. The main A/B/new-tool live run was December 4 Pacific / December 5 UTC. Post-Phase-8 SDK/discovery checks and Local-client acceptance were December 7. Earlier quota/role checks are historical observations, not current reservations or PIM-role guarantees.

## 1. Three primary requirements

| ID | Requirement | Result | Evidence and qualification |
|---|---|---|---|
| R1 | Databricks has private-only ingress; direct laptop access is blocked | PASS | Live PNA Disabled plus authenticated no-proxy public SCIM Me and clusters/list network403; APIM functions/completed Genie SQL still work. Same-user private HTTP200 receipt verified, actual UI user-confirmed and original VM power restored; Phase6 complete. [LockdownState] [LockdownPublic] [LockdownRuntime] |
| R2 | Each caller retains their own Unity Catalog permissions | PASS | Live A/B gateway functions, completed Genie SQL and read-only SQL show West/East isolation and finance asymmetry; no shared Databricks identity substitutes for the user. [Matrix] |
| R3 | New functions/Genie spaces work without changing the MCP gateway configuration | PASS | Live A/B calls to the added function and second Genie, with equal before/after/final APIM fingerprints at creation time. Phase 8 later intentionally changed discovery, not content-specific routes. [ConfigureOnce] |

## 2. Phase 0 -- preflight

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P0-01 | Correct Azure subscription, tenant and isolated operator context | PASS | Live/Config; explicit demo context verified, with shared CLI profile preserved. [Log] |
| P0-02 | Azure deployment authority | PASS | Live historical check: inherited Owner and required ARM permissions. Not a guarantee of current role activation. [Log] |
| P0-03 | Entra app/FIC and admin-consent prerequisites resolved | PASS | Initial consent blocker was resolved by user-activated administrative authority; actual app/FIC/grant creation and read-back subsequently passed. No role was assigned by the assistant. [Log] [Identity] |
| P0-04 | All eight required resource providers registered | PASS | Live provider registration/read-back; only the missing APIM provider needed registration. [Log] |
| P0-05 | Region, VM quota/SKU and tools checked | PASS | Historical Config/Live checks; restricted VM SKU replaced by an approved available SKU, tools installed/verified and target services later exercised. No capacity reservation implied. [Log] |

## 3. Phase 1 -- foundation and no-VPN management

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P1-01 | Demo resource group, App Insights and Log Analytics | PASS | Live deployment/read-back and later telemetry queries. [Log] [Telemetry] |
| P1-02 | Key Vault public access Disabled, RBAC and Private Link | PASS | Config/Live private endpoint10.41.2.4; vault remains password-only. Laptop public-secret access was not bypassed. [Log] |
| P1-03 | Jumpbox password privately initialized without exposing/changing the saved secret | PASS | Live guest command Succeeded/exit0; marker secretChanged=false. No password returned to laptop/chat. [Log] |
| P1-04 | Exact APIM user-assigned managed identity | PASS | Config read-back and subsequent successful MI/FIC/OBO execution. [Identity] [PostUpdate] |
| P1-05 | Hub/spoke VNets, peering, subnets, NSGs and explicit NAT egress | PASS | Config and guest verification; reviewed customer-owned network scope. [Log] [Architecture] |
| P1-06 | Private DNS zone links and endpoint agreement | PASS | Config/Live checks across both VNets; private A-records match endpoint NICs. [Log] |
| P1-07 | Jumpbox has no public IP; Bastion Basic and Entra device/login setup | PASS | Config/Live VM, AADLogin extension, Entra join/device checks and scoped roles. [Log] |
| P1-08 | Browser Bastion desktop/Edge access | PASS | User-confirmed acceptance, followed by actual guest-local work in later phases. Not post-lockdown browser proof. [Log] |
| P1-09 | Required guest tools and outbound HTTPS | PASS | Live PowerShell, Azure CLI, Python, Databricks CLI, Edge and Entra/ARM connectivity checks. [Log] |

## 4. Phase 2 -- Databricks workspace and private endpoints

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P2-01 | Premium VNet-injected workspace, SCC/no public compute IPs | PASS | Config/Live workspace and enableNoPublicIp read-back. Serverless SQL is distinct from customer-subnet compute. [Log] [Architecture] |
| P2-02 | Approved UI/API and browser-authentication private endpoints | PASS | Config read-back: both Approved/Succeeded, correct subnet and DNS zone groups. [Log] |
| P2-03 | Private workspace and browser-auth DNS/HTTPS | PASS | Live jumpbox probes; API10.41.2.5, browser auth10.41.2.6/.7. DNS/TLS is not itself authenticated UI proof. [Log] |
| P2-04 | Unity Catalog enabled/metastore assigned | PASS | Live read-only metastore assignment GET; later actual catalog/UC operations. [Log] |
| P2-05 | Managed MCP/Genie availability and initial workspace browser access | PASS | User-confirmed workspace/preview acceptance; subsequent real managed MCP/Genie calls independently passed. [Log] [GateA] |
| P2-06 | Provider-owned managed-RG boundary preserved | PASS | Config/implementation scope: managed resources were not directly edited; lifecycle scripts do not directly delete the managed group. [Log] [Teardown] |

## 5. Phase 3 -- data, analysts and direct Gate A

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P3-01 | Small serverless demo warehouse, ten-minute auto-stop | PASS | Live creation/read-back of3db7736e8cb7e84c; starter warehouse not repurposed. [Log] |
| P3-02 | Demo catalog and sales/finance/security schemas with valid managed storage | PASS | Live SQL/metadata checks after explicit-location recovery; no metastore/storage-credential redesign. [Log] |
| P3-03 | Synthetic retail data shape and counts | PASS | Live checks:50,000 sales rows,12,500 per region,40 stores,20 brands and20 finance rows. [Log] |
| P3-04 | Two distinct active non-admin analysts and narrow grants | PASS | Config/effective-permission read-back: workspace/warehouse/Genie access, sales SELECT and function EXECUTE; A-only finance SELECT. [Log] |
| P3-05 | User-region map, sales row filter and caller-safe UC functions | PASS | Config and later Live A/B results; functions explicitly use session_user mapping rather than assume owner-authorized calls inherit row filters. [Log] [Matrix] |
| P3-06 | Analysts lack effective raw security-map SELECT/ownership | PASS | Config/effective-permission read-back. This row does not claim a fresh direct SELECT attempt by both analysts. [Log] |
| P3-07 | Original Retail Sales Assistant Genie and analyst CAN_RUN grants | PASS | Live creation and permissions read-back, using the intended warehouse/sales sources. [Log] |
| P3-08 | Direct functions MCP accepts Entra user token | PASS | Live Gate A initialize/list/call on the schema-only route, West/12,500/revenue3,305,949.12; no suffix/PAT/token-family fallback. [GateA] |
| P3-09 | Direct Genie MCP completes SQL under the real user | PASS | Live Gate A polling to COMPLETED/SQL SUCCEEDED, West-only aggregate. Accepted/pending work was not counted as completion. [GateA] [Log] |

## 6. Phase 4 -- Entra applications and federation

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P4-01 | Exact two single-tenant app registrations and service principals | PASS | Live Graph deployment/read-back, expected ownership/tags and no duplicate objects. [Identity] [Log] |
| P4-02 | Gateway identifier, delegated mcp.access and v2 tokens | PASS | Config/Live read-back; actual delegated v2 gateway tokens accepted later. [Identity] [Matrix] |
| P4-03 | Only the intended CLI/demo/VS Code clients preauthorized | PASS | Live Graph read-back of exact three clients and one scope. [Log] |
| P4-04 | Exact two delegated admin-consent grants | PASS | Live Graph read-back: gateway-to-Databricks user_impersonation and public-client-to-gateway mcp.access. [Log] |
| P4-05 | MI-backed FIC issuer/subject/audience correct | PASS | Config/Live: principal ID, tenant-v2 issuer and AzureADTokenExchange audience; actual OBO independently passed. [Log] [PostUpdate] |
| P4-06 | No app secrets/certificates or application-role workaround | PASS | Config/Live credential/role inventories and deployed secretless policy. Not a blanket repository-wide security audit. [Log] |

## 7. Phase 5 -- APIM gateway and privacy configuration

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P5-01 | Classic Developer/External APIM in the intended hub subnet/UAMI | PASS | Live service read-back and successful deployment. Platform-managed public IP accepted; no customer PIP required. [Log] |
| P5-02 | One Databricks forwarding API with GET/POST/DELETE wildcard operations | PASS | Config read-back; no per-function/Genie registration. Echo sample untouched; Phase8 adds a separate metadata-only API, not another forwarding API. [Log] [Architecture] |
| P5-03 | Exact named values, private workspace backend and backend TLS validation | PASS | Config read-back against verified app/MI IDs; private DNS/HTTPS probes. [Log] |
| P5-04 | Incoming caller tenant/client/audience/scope/v2 validation before cache | PASS | Config/policy guards plus successful expected-user and negative-auth calls. This is not exhaustive fuzzing of every claim combination. [Log] [Matrix] |
| P5-05 | MI/FIC on-behalf-of exchange actually works | PASS | Live real-user gateway MCP calls; post-update functions and completed Genie SQL still pass. [PostUpdate] |
| P5-06 | Per-tenant/app/oid cache key and bounded token lifetime configured | PASS | Config/Test: at most2,700 seconds and backend expiry minus60 seconds; caller assertion preserved before MI auth. [GatewayPolicy] [Log] |
| P5-07 | No MCP body reads/caching/retry buffering; streaming settings preserved | PASS | Config/Test: unbuffered forwarding, no redirects and no MCP body inspection. Not a sustained-load or long-stream test. [GatewayPolicy] [Log] |
| P5-08 | Long-duration SSE, disconnect/cancellation and large-stream reliability | UNTESTED | Successful short MCP calls and buffer-response=false do not establish this behavior. [Architecture] |
| P5-09 | Service/API diagnostics capture no bodies or headers | PASS | Config read-back: frontend/backend request/response body bytes0, headers empty; rechecked in later fingerprints. [Log] |

## 8. Phase 6 -- lockdown

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P6-01 | Isolated lockdown code/provider validation/exact preview | PASS | Config/Test:0 Create,1 Modify,0 Delete,40 Ignore; only PNA Enabled-to-Disabled. Preserved writable digest matches after deployment. Empty provider-added privateLinkAssets handled narrowly; populated assets/unknown settings still rejected. [Lockdown] [Log] |
| P6-02 | Workspace publicNetworkAccess actually Disabled | PASS | Live deployment advmcp-phase6 Succeeded at22:56:06Z December7; exact workspace read-back Disabled/Succeeded and unchanged writable digest. Final state phase6-complete; VM independently verified deallocated. [LockdownState] [Log] |
| P6-03 | Authenticated laptop call denied by network after lockdown | PASS | Live expected-user baseline200 before update; after propagation, network403 at23:02:15Z. Explicit no-proxy retest at23:06:26Z gives network403 for both SCIM Me and clusters/list via public52.234.168.243. Initial post-update200 was not counted as isolation success. [LockdownPublic] [Log] |
| P6-04 | Same-user private request succeeds after lockdown | PASS | Live guest-local expected-user-A SCIM Me HTTP200 via10.41.2.5 at2026-12-08T00:09:29.1123256Z; collected nonce/principal/request/post-lockdown timestamp all match. UTC/local DateTime comparison repaired with subsecond precision preserved, not by accepting stale proof. [LockdownState] [Log] |
| P6-05 | Actual browser UI works privately after lockdown | PASS | User explicitly reported "workspace ui passed" at16:09:51 Pacific December7. Recorded as user-confirmed, not independently captured browser payload. ConfirmBrowser completed at00:20:15Z December8 and restored/verified original deallocated VM state. [LockdownState] [Log] |
| P6-06 | Gateway regression succeeds after disabling public ingress | PASS | Live user-A SDK at23:05:35Z--23:06:10Z, after verified public denial: functions and completed Genie SQL both West/12,500/revenue3,305,949.12; zero other-region function rows/top brands3. Protected APIM digest unchanged. [LockdownRuntime] [LockdownPublic] |

## 9. Phase 7 -- actual end-to-end proofs

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P7-01 | Actual device-code A/B sign-ins are the expected distinct principals | PASS | Live identity guards/different actor digests; wrong-account attempts are rejected, not substituted. [Matrix] |
| P7-02 | Functions initialize/list/call for A and B through APIM | PASS | Live official SDK; expected functions and caller-specific results. [Matrix] |
| P7-03 | Retail Genie initialize/list/call and completed SQL for A/B | PASS | Live async polling and terminal SQL results; no pending-only pass. [Matrix] |
| P7-04 | SQL MCP initialize/list/read-only calls for A/B | PASS | Live execute_sql_read_only and polling; no broad SQL tool or REST fallback. [Matrix] |
| P7-05 | A sees West/12,500/revenue3,305,949.12 | PASS | Live matching functions/Genie/SQL aggregates. [Matrix] |
| P7-06 | B sees East/12,500/revenue3,304,187.14 | PASS | Live matching functions/Genie/SQL aggregates. [Matrix] |
| P7-07 | Finance: A allowed, B genuinely denied | PASS | Live A count20; B verified SQL permission denial, not an arbitrary tool/transport error. [Matrix] |
| P7-08 | Cross-region function results empty; top brands return3 | PASS | Live both analysts; correct region/count checks. [Matrix] |
| P7-09 | New store_count_by_region created with only the intended EXECUTE grants | PASS | Live jumpbox/operator creation, Config read-back and nonce-bound receipt. [ConfigureOnce] [Log] |
| P7-10 | Store Performance Genie created with fact-only source and two CAN_RUN grants | PASS | Live creation/Config read-back; no visibility inference from unfiltered stores dimension. [ConfigureOnce] [Log] |
| P7-11 | Both new tools work for A/B through the unchanged MCP route | PASS | Live function and second Genie each return West/10 and East/10 stores. [Matrix] |
| P7-12 | APIM before/after/final fingerprint identical for the content addition | PASS | Live historical configure-once proof, final operator verification after A/B calls. Not compared to the intentionally changed Phase8 whole-service configuration. [ConfigureOnce] |
| P7-13 | Same user/request direct privately versus gateway produces identical results | PASS | Live nonce-bound A proof, private DNS10.41.2.5, West/12,500/revenue3,305,949.12. [Support] |
| P7-14 | Missing token returns401 with Bearer challenge | PASS | Live negative-auth request; Phase8 also validates current discovery challenge. [Matrix] [Discovery] |
| P7-15 | Valid wrong-audience token returns401 with Bearer challenge | PASS | Live genuine Databricks-audience user token rejected at the gateway. [Matrix] |
| P7-16 | Genuine signed expired token rejected | DEFERRED | Waiting process was stopped at the user's request; saved expiry status deferred/passed=false. No forged JWT substituted. [Matrix] |
| P7-17 | Per-user caller/path/status telemetry without token/body-like context | PASS | Live bounded windows:22 A traces,23 B traces, four paths, all status-bearing, sensitiveContextCount0. Not a guarantee for every future log. [Telemetry] |
| P7-18 | Guest work preserves/restores recorded original VM power | PASS | Live Phase7 power-restored evidence. Original then was running; later Phase9 Plan independently observed deallocated. Historical receipt is not a current-power assertion. [Jumpbox] [Log] |
| P7-19 | Strict result aggregator refuses incomplete expiry/full-phase success | PASS | Test/actual checker behavior: intentionally refuses full completion; no phase7-state.json. This safety pass does not complete all Phase7 requirements. [Log] [Aggregator] |

## 10. Phase 8 -- discovery and client experiences

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P8-01 | Exact guarded discovery deployment succeeded | PASS | Live five metadata-only creates and one original-policy discovery update; protected OBO/cache/backend/streaming digest preserved. [Phase8] [Log] |
| P8-02 | Root and dynamic endpoint RFC9728 metadata | PASS | Live six cases, exact resource/tenant/scope/header-bearer method, including a dynamic new-space-shaped path. Dynamic metadata success does not prove that arbitrary space exists. [Discovery] |
| P8-03 | No/malformed-token401 advertises exact resource_metadata and scope | PASS | Live discovery/challenge probe. Not a native OAuth token-acquisition pass. [Discovery] |
| P8-04 | Unrelated metadata path/non-GET handled without forwarding | PASS | Live404 checks after narrow OperationNotFound repair; genuine policy errors remain502. [Discovery] [Log] |
| P8-05 | Existing user-A MCP behavior preserved after Phase8 | PASS | Live December7 functions and completed Genie SQL: West/12,500/revenue3,305,949.12; no route/identity fallback. [PostUpdate] |
| P8-06 | Preferred native Entra OAuth login from VS Code | FAIL | Observed invalid_target/AADSTS9010010 resource/scope conflict; no gateway token issued by that flow. Changing passwords is not a remedy. [Phase8] [ClientGuide] |
| P8-07 | Prompted-token fallback configured without literal credentials | PASS | Config/Test: password-masked placeholder, validated analyst token delivered only through clipboard stdin, wrong-account guard exercised. [McpConfig] [ClientGuide] |
| P8-08 | Editor-managed Local connections initialize/discover tools | PASS | Live editor logs/UI: functions3 tools, Retail Genie2 tools. This alone is not a data call. [Editor] |
| P8-09 | Tools available/checked in the intended Local chat | PASS | Actual UI observation. Failed test conversations were Copilot sessions; both tools were already checked in the separate Local tab. [Editor] [ClientGuide] |
| P8-10 | Local functions sales-summary/store-count calls | PASS | User-confirmed successful December7 at12:52 PM. Raw Local result payload was not independently captured. [Editor] |
| P8-11 | Local Retail Genie visible-sales/completed-SQL test | PASS | User-confirmed complete December7 at12:53 PM after the explicit polling instruction. Raw Local result payload was not independently captured. [Editor] |
| P8-12 | Prompted-input fallback forwarded into Copilot SDK harness | UNSUPPORTED | Current harness rejects input-based definitions; Local success does not make them available in SDK sessions. [ClientGuide] |
| P8-13 | MCP Inspector connection/safe-credential instructions delivered | PASS | File/Config: pinned version/runtime, static-client/root-localhost callback, memory-only secret store and no bearer arguments/files. [ClientGuide] |
| P8-14 | Actual Inspector OAuth login and tool call | UNTESTED | No measured successful Inspector session; it may encounter the same resource/scope conflict. Do not equate instructions with a pass. [ClientGuide] |

## 11. Phase 9 -- handoff and lifecycle safety

| ID | Validation or requirement | Result | Type / evidence |
|---|---|---|---|
| P9-01 | Fifteen-minute runbook with exact fresh-terminal commands and three requirements | PASS | File/Test: separate pre-warm budget, status caveats, all PowerShell snippets parse and relative links resolve. Not a timed live rehearsal. [Runbook] [Log] |
| P9-02 | Slide-ready Microsoft/Databricks support ownership and same-user reproduction | PASS | File plus Live support-boundary receipt; owner statements distinguish platform from managed endpoint/data execution. [Runbook] [Support] |
| P9-03 | As-built Mermaid architecture and rendered overview | PASS | File: actual components/paths and explicit public-enabled caveat. PNG is a logical illustration; Mermaid/details are the precise placement/connection reference. [Architecture] |
| P9-04 | Cost-stop script created, not run against live resources | PASS | File/Test: defaults Plan; pinned warehouse/VM, approval/ShouldProcess, verified outcomes, split private/laptop targets and continuing-cost warning. [StopCosts] [LifecycleTests] |
| P9-05 | Teardown script created with confirmation, not run live | PASS | File/Test: exact group/two app objects, default Plan, typed phrase, checkpoints, no purge/direct managed-RG/shared-principal deletion. [Teardown] [LifecycleTests] |
| P9-06 | Lifecycle Plan/WhatIf and failure-safety scenarios | PASS | Test: mocked mutations only; wrong identity/tags/phrase rejected, exact operation order, post-state verification, caller auth/environment restoration. [LifecycleTests] [Log] |
| P9-07 | Real read-only lifecycle plans work against deployed resources | PASS | Live reads only. Inventory found warehouse already STOPPED and VM already deallocated; Phase9 did not stop either. [Log] |
| P9-08 | Actual shutdown/deletion executed as validation | N/A | Explicitly not authorized: user asked to create scripts without stopping/deleting services. No real teardown checkpoint was created. [Log] |
| P9-09 | Entire fifteen-minute script independently rehearsed from a fresh terminal | UNTESTED | Example parsing and prior component success do not establish a full timed end-to-end rehearsal. [Runbook] |

## 12. Additional scope and original definition of done

| ID | Requirement or capability | Result | Evidence and boundary |
|---|---|---|---|
| X-01 | Vector Search managed MCP workload exercised through gateway | UNTESTED | Wildcard design is intended to cover managed paths; no live Vector Search workload/tool proof was recorded. [Architecture] |
| X-02 | Optional Copilot Studio client | N/A | Ask-first optional item; not authorized/implemented. [Requirements] |
| X-03 | Optional Unity Gateway QPM rate limit | N/A | Ask-first optional item; not authorized/implemented. Unity Gateway was not substituted for the measured MCP route. [Requirements] |
| X-04 | Optional claude.ai connector | N/A | Ask-first stretch goal; no completed connector/authentication proof. [Requirements] |
| X-05 | Production SLA, Premium/WAF/transit-network design implemented | N/A | Developer/External demo only; production guidance documented, not deployed/tested. [Architecture] |
| DOD-01 | All Phase7 checks pass, including genuine expiry | DEFERRED | Both users/non-expiry checks passed; overall gateway report remains passed=false because expiry is deferred. [Matrix] |
| DOD-02 | Validation output/IDs/chronology saved in the build log | PASS | File: successes, corrected failures, deferred gates and user-confirmed versus independently captured evidence are preserved. [Log] |
| DOD-03 | Full original private-only demo runnable as proven from a fresh terminal | DEFERRED | Phase6 including private/browser acceptance and VM restoration is complete; genuine expiry and an independent full rehearsal remain incomplete. Accepted Local fallback is not represented as native OAuth. [Runbook] |

## 13. Corrected historical failures -- not current open failures

| Earlier issue | Resolution and verified disposition |
|---|---|
| DNS NSG service-tag rejection | Correct DNS address/rules and scoped networking continuation; later deployment/guest network checks passed. [Log] |
| Public Key Vault blocked by policy/no laptop VPN | Approved vault Private Link/DNS and Bastion/private jumpbox initialization; no policy bypass or public secret relay. [Log] |
| Concurrent Databricks endpoint update conflict | Serialized endpoint deployment and browser-auth-only repair; both endpoints verified. [Log] |
| No metastore storage root for catalog | Explicit catalog managed child path under existing approved workspace external location; actual content creation passed. [Log] |
| Genie source identifiers unsorted | Sorted sources, regression and missing-Genie-only recovery passed. [Log] |
| Graph FIC parent/child key format | Correct composite deployment resource key; existing apps reused, exact FIC/read-back passed. [Log] |
| APIM GET/export shape and escaped policy expressions | Verifier-only contract fixes/normalization, strict preserved-core comparison and regressions. [Log] |
| Guest Azure CLI Not a boolean after login | Restored originally unset environment values by removal; failing-before/passing-after tests and successful subsequent guest flow. [Log] |
| Metadata POST mapped to502 | Exact OperationNotFound maps to404; conditional single-policy repair and live verification passed. [Log] |
| Wrong analyst/account selected on device page | Expected-identity guard rejected it before clipboard/MCP access; fresh correct A sign-in succeeded. [Log] |
| Connected MCP servers not exposed to a test chat | Actual UI identified Copilot-versus-Local mismatch; Local tools checked and user subsequently confirmed data tests. [Editor] [Log] |
| Post-lockdown verifier rejected provider-added privateLinkAssets | Actual value was an empty array. Failing-before/passing-after regression permits only that empty property; exact writable digest verified and succeeded deployment recovered without another PUT. [Log] |
| Public HTTP200 immediately after successful lockdown update | Bounded read-only recheck reached explicit network403 after propagation, then repeated without a proxy on two authenticated API paths. No public rollback or alternate access rule. [LockdownPublic] [Log] |
| Valid private receipt incorrectly classified stale | Parsing deserialized DateTime values as strings lost UTC/local kind and fractional seconds. DateTimeOffset casts preserve both; focused regression failed before/passed after, including rejection of a receipt100ns before lockdown. Actual receipt then passed unchanged. [LockdownState] [Log] |

Unresolved native OAuth remains **FAIL P8-06**, not a corrected historical issue.

## How to read or refresh the evidence

- Source-of-truth precedence: completed live result/receipt and later accepted recovery, then detailed build log, then configuration/tests. A bare deployment success or old "pending" paragraph does not override newer runtime evidence.
- The runtime JSON links below are **ignored local evidence**, not committed customer artifacts. A fresh clone will not contain them; use the durable build log and runbook, and obtain scoped authorization before rerunning any live action.
- Do not replay initial-create content, regenerate staged nonces, run shutdown/teardown, or apply lockdown merely to refresh this table.
- The configure-once hash equality was proved **before** the intentional Phase8 discovery change. Phase8 separately preserved the protected MCP/OBO core. The two hashes have different scopes and dates; do not overwrite historical receipts to make them match.
- `actual_tool_result_verified=false` and `raw_tool_results_captured=false` in the editor receipt intentionally coexist with `user_confirmed_success=true`. This records acceptance without claiming the assistant captured the Local tool payloads.
- No aggregate pass percentage is presented: checks overlap, configuration and execution are different evidence, and one unmet core requirement cannot be outvoted by many smaller passes.

### Next gates

Phase6 is complete; do not replay Apply or start the VM just to refresh this table.

1. Resume genuine expiry only if requested; obtain a real signed expired token rejection, then rerun the strict full aggregator.
2. Keep the accepted Local fallback or separately approve a native OAuth compatibility redesign; do not weaken audience/scope validation.
3. Rehearse the full runbook under its actual chosen scope. Inspector OAuth and optional clients remain outside the verified path.

[Requirements]: advantage-mcp-demo-copilot-prompt.md
[Log]: BUILD_LOG.md
[Architecture]: ARCHITECTURE.md
[Runbook]: DEMO.md
[ClientGuide]: CLIENTS.md
[GateA]: ../.azure/advmcp/gate-a-result.json
[Identity]: ../.azure/advmcp/phase4-state.json
[GatewayPolicy]: ../policies/dbx-mcp.xml
[Lockdown]: ../.azure/advmcp/phase6-plan.json
[LockdownState]: ../.azure/advmcp/phase6-state.json
[LockdownPublic]: ../.azure/advmcp/phase6-public-result.json
[LockdownRuntime]: ../.azure/advmcp/phase6-runtime-result.json
[Matrix]: ../.azure/advmcp/phase7-gateway-result.json
[ConfigureOnce]: ../.azure/advmcp/phase7-config-once-state.json
[Support]: ../.azure/advmcp/phase7-support-result.json
[Telemetry]: ../.azure/advmcp/phase7-telemetry-result.json
[Jumpbox]: ../.azure/advmcp/phase7-jumpbox-state.json
[Discovery]: ../.azure/advmcp/phase8-discovery-result.json
[PostUpdate]: ../.azure/advmcp/phase8-runtime-result.json
[Phase8]: ../.azure/advmcp/phase8-state.json
[Editor]: ../.azure/advmcp/phase8-editor-result.json
[McpConfig]: ../.vscode/mcp.json
[Aggregator]: ../tests/Test-Phase7Results.ps1
[StopCosts]: ../scripts/stop-costs.ps1
[Teardown]: ../scripts/teardown.ps1
[LifecycleTests]: ../tests/Test-Phase9Local.ps1
