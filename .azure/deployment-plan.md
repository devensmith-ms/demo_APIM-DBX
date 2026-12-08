# Private Databricks MCP demo deployment plan

Status: Deployed and verified - Phase 6 complete; original deallocated VM state restored; expiry remains deferred

## Phase 6 completion refresh (December 7)

- The user explicitly requested **complete phase 6**, superseding the earlier public-access deferral. Genuine expiry remains deferred and native OAuth remains a separate limitation.
- Reuse the standalone preserved-workspace Bicep and guarded Phase6 workflow. Revalidate exact subscription/tenant, workspace/tags/writable parameters, endpoint/DNS/NSG state, current compute and expected user-A public baseline.
- Require exactly one modification, `publicNetworkAccess: Enabled -> Disabled`, with no new/deleted resources and no APIM/Entra/network changes. Stop only the tagged demo warehouse if necessary before applying; do not stop unrelated workloads.
- After the reviewed-preview go: deploy through azure-deploy, prove authenticated public network-denial, actual gateway functions and completed Genie SQL, nonce/principal/time-bound private HTTP200 and actual workspace browser UI through Bastion. Record/restore the VM's current original power state.
- No bearer/caches forwarded through ARM or CLI arguments; user A signs in locally inside Bastion. Update the matrix/runbook/architecture only to the status actually proved.
- Fresh post-preview **go** received December 7 at **14:49 Pacific**. Isolated subscription/group read-back matches the existing approved East US demo. Guarded Apply regenerated and accepted the same sole-property preview before starting the deployment; no root-stack replay.

- [x] Fresh Plan, provider validation and exact preview
- [x] Focused/dependent tests and azure-validate workflow
- [x] Reviewed scope go and isolated workspace Apply
- [x] Actual authenticated public network403 and gateway functions/completed Genie SQL
- [x] Actual public/private/gateway/browser proof and original VM power restoration

- [x] All refreshed validation checks pass (AZCLI recipe)
  - [x] Current Plan: exact 0 Create / 1 Modify / 0 Delete / 40 Ignore, only publicNetworkAccess
  - [x] Expected user-A public HTTP200 baseline; endpoints/DNS/NSG control plane verified
  - [x] Focused Phase6 plus dependent Phase2/5 guards and PowerShell parser checks
  - [x] Required shared CLI/auth/build/provider/what-if helper
  - [x] Policy scope: existing one-property update; no new roles, identity, network or service resources
  - [x] Docker / Azure-hosted Node.js runtime / new capacity: not applicable
  - [x] Static role/scope review and validation proof recorded through the authorized workflow status update

Preserved workspace digest remains `b7f71213ac6597f33ddf16a9f477b8f6f8c09ee47f987eae4b980e50f77a7350` after deployment. The VM's original **deallocated** state was recorded immediately before the approved start and is now **restored and independently verified**. Phase6 guest/wrapper environment cleanup uses explicit variable removal for saved-null values, matching the proven Phase7 login fix. Phase8 APIM source is not modified.

### Phase 6 live outcome (December 7)

- `advmcp-phase6` **Succeeded** at `2026-12-07T22:56:06.559199Z`, correlation `1f3c3519-b790-4de5-9913-74f87f342217`. Live PNA is **Disabled**, requiredNsgRules unchanged, writable digest equal. The exact tagged demo warehouse was verified STOPPED before the update; its helper could stop only that warehouse if needed. No unrelated compute action.
- The provider GET added `privateLinkAssets: []`, which stopped the strict post-write verifier. A failing-before/passing-after regression now permits only this empty array; populated assets and other unknown properties still stop. Recovery checked the exact succeeded deployment/live digest, then advanced only the local checkpoint; no second workspace PUT.
- Public SCIM Me/clusters/list initially returned200 during propagation (no success claimed). Actual expected-user public SCIM network403 passed at `23:02:15Z`. Explicit no-proxy retest of both APIs at `23:06:26Z` returned network403 via public `52.234.168.243`. Safe evidence: `phase6-public-result.json`.
- After effective public denial, actual user-A SDK functions and **completed Genie SQL** passed `23:05:35Z--23:06:10Z`: West/12,500/revenue3,305,949.12, zero other-region function rows and top brands3. Safe evidence: `phase6-runtime-result.json`. Protected APIM digest/source still match Phase8; live UAMI service-scope roles remain empty as expected for MI/FIC federation with no new Azure RBAC.
- Guest-local expected-user-A receipt now verified: SCIM Me HTTP200 via10.41.2.5 at `2026-12-08T00:09:29.1123256Z`, with exact nonce/principal/request and time after lockdown. No bearer/cache transported. The user explicitly confirmed **workspace ui passed** at `2026-12-08T00:09:51.690Z` (December7 16:09:51 Pacific); browser evidence is user-confirmed.
- Receipt verification initially exposed DateTimeOffset.Parse converting already-deserialized UTC/Local DateTime values through strings, losing kind/subsecond precision and falsely reporting stale proof. Narrow casts preserve actual instants and fractions in collection/comparison. A focused regression failed before/passed after, including rejection100ns before the cutoff; the unchanged actual receipt then passed. Fresh public403, private200, Graph and gateway checks passed.
- ConfirmBrowser completed at `2026-12-08T00:20:15.868035Z`, restored/read back **PowerState/deallocated** and wrote **phase6-complete**. Independent final workspace/VM/state read-back agrees. Existing terminal Genie SQL proof is retained separately from the fresh Phase5 gate's pending-only Genie response; no pending-only result is promoted to completed SQL.
- Current matrix reconciles103 rows:89PASS,1FAIL,3DEFERRED,4UNTESTED,1UNSUPPORTED,5N/A. Expiry/native OAuth/full rehearsal remain outside this change.

## Phase 9 create-only handoff

- Consolidated [requirements/validation matrix](../docs/VALIDATION.md) reconciles103 uniquely identified requirements/check rows against the actual saved evidence:83PASS,1FAIL,9DEFERRED,4UNTESTED,1UNSUPPORTED,5N/A. These overlap and mix evidence types; not a claim of103 live tests or overall completion. No deployment/retest/lifecycle action was needed to compile it.
- Created `docs\DEMO.md`: fifteen-minute walkthrough organized by all three requirements, fresh-terminal/pre-warm commands, real A/B/finance expectations, Local-versus-SDK instructions, configure-once historical hash boundary and slide-ready Microsoft/Databricks support ownership.
- Created `docs\ARCHITECTURE.md`: Mermaid as-built hub/spoke, private endpoints/DNS, public APIM, metadata-only API, MI/FIC OBO, Bastion/jumpbox, private vault, telemetry and provider-owned managed-resource boundary. Explicitly labels workspace PNA Enabled and serverless compute separately from delegated workspace subnets.
- Created `scripts\stop-costs.ps1`, `scripts\teardown.ps1` and their shared `Phase9.Common.ps1`. Both default to read-only Plan; exact existing group/subscription/tenant/owner/IDs are verified using isolated local credentials. No root azd provisioning, token relay, blanket shutdown, purge, shared-principal or direct managed-group action.
- Cost Apply requires Approve/ShouldProcess, validates the one tagged serverless warehouse, waits for STOPPED, then deallocates/verifies the one VM. Separate Warehouse/Jumpbox targets support guest-then-laptop execution after a future lockdown. Teardown Apply additionally requires typed confirmation, displays full inventory, checkpoints deletion, verifies group absence then each exact app; partial state blocks blind replay.
- Local mock-only scenarios verify default Plan and WhatIf cause no lifecycle writes; unapproved Apply, wrong context/VM/app/warehouse and wrong confirmation fail closed; approved mock actions target only the specified objects and verify results. Tests cover caller-environment restoration including unset values under WhatIf and rejection of an inherited Databricks token.
- Real **read-only** plans pass for both scripts. At inventory time, the warehouse was already observed **STOPPED** and the jumpbox **PowerState/deallocated**; no stop/deallocate action was invoked. Both exact tagged apps and demo resources still exist. This phase did not change power, compute, public access, identities or service configuration.
- All new script parses, relative links and PowerShell examples in the two deliverable docs pass validation. Mermaid structure is authored/reviewed; no external renderer received repository content. No shutdown/deletion runtime success is claimed: only mocked mutation paths were executed.
- Original completion limitations remain explicit: Phase6 public-only-denial/private/browser proof and genuine-expiry gate deferred; native VSCode/Inspector OAuth unresolved. Phase9 creation does not mark those passed.

## Phase 8 client experiences plan

- User requested Phase 8 before Phase 6. Keep Databricks public access Enabled and expiry testing deferred.
- Recipe: **AZCLI**, resource-group-scoped standalone `infra\phase8.bicep` with the existing isolated operator profile. Never use root `azd up` or replay `infra\main.bicep` for this subset.
- Create the requested `.vscode/mcp.json` with URL-only native OAuth connections for existing functions and Retail Sales Assistant Genie. Current VS Code 1.149 can forward these editor-managed definitions to Copilot; its SDK harness does not directly read this file. Do not add a competing workspace-root/native configuration or modify global settings.
- Provide a separate prompted-bearer example and clipboard-only token helper using the existing delegated public client. Password inputs are editor/Local-only and cannot be forwarded to the SDK harness. Never silently substitute credentials, persist tokens in source/custom files, print them or place them in process arguments.
- Preferred native Entra sign-in is supported by official VS Code/Microsoft guidance. Live GETs confirm v2 gateway scope and all three existing preauthorized clients, including VS Code. No app, grant, redirect, identity, network or backend change is planned.
- Serve RFC9728 metadata with an exact per-endpoint resource identifier: `/.well-known/oauth-protected-resource/dbx-mcp/<path>`, plus the required root document. One **metadata-only HTTP API** at `.well-known` uses root and wildcard GET operations, a static-response policy and zero-capture API diagnostics. This is not a per-MCP registration or another MCP forwarding API.
- The standalone Phase 8 template may create only those five metadata resources and modify only the existing MCP API policy. Its permitted policy delta is one public discovery-URI variable and the four 401 Bearer challenges. Preserve all authentication, caller assertions, OBO/cache, forwarding/streaming, diagnostics and original wildcard operations. Do not replay the Phase 5 service template.
- Inspector package metadata is `2.17.0`; installed Node `26.13.0` satisfies its `>=26.12.1` requirement. Document its current CLI OAuth/static-client flow with a root localhost callback matching the already-registered `http://localhost` URI. Its web callback `/oauth/callback` is not currently registered; do not silently add redirects. Use memory-only Inspector secret storage and no credential headers in files/CLI arguments.
- Add focused policy-scope/configuration/discovery regressions and GET-only live preflight. Run the required Azure validation workflow, show an exact five-Create/one-Modify preview, and obtain a fresh go before Apply. Actual native client sign-in remains a separate verification gate, not inferred from metadata deployment.
- The requested phase authorizes preparation against the existing approved architecture. The supplemental scope form was unavailable; no form answer or live-update approval is inferred. No optional Copilot Studio, rate-limit or claude.ai work is included.

- [x] Inspect existing contracts and current official client/authentication documentation
- [x] Finalize Phase 8 preparation scope from the explicit phase request; live change remains gated
- [x] Implement client configuration, Inspector instructions and focused regressions
- [x] Complete Azure validation before any live gateway update
- [x] Approved live update and actual public-discovery/protected-configuration checks
- [x] Actual post-update delegated SDK functions and completed Genie SQL regression
- [x] User-confirmed Local fallback functions and Genie tests; raw client result payloads not independently captured
- [ ] Native VS Code/Inspector client proof (observed AADSTS9010010 compatibility blocker; no silent fallback)

### Phase 8 live outcome (2026-12-07)

- Final approved-fallback acceptance: user replied **this was successful** after the Local functions sales-summary/store-count instructions at `2026-12-07T12:52:34.317-08:00`, then **complete** after the Genie visible-sales/completed-SQL instructions at `2026-12-07T12:53:42.443-08:00`. Recorded as **user-confirmed**, not independently captured raw tool-result proof. Current state is **phase8-fallback-user-confirmed**; native OAuth and Inspector OAuth are not marked passed. No cloud changes or Phase6/expiry restart.
- User **go** approved the exact reviewed update. Deployment `advmcp-phase8` **Succeeded**, correlation `08384f06-d76d-4859-98b2-cb5a98305644`, timestamp `2026-12-07T18:08:16.435255Z`. Created only metadata API/root+wildcard GET/policy/zero-capture diagnostic and changed only original MCP discovery/challenge values. No service/backend/OBO/Entra/network deployment.
- The first verifier caught POST metadata returning502: the metadata on-error policy incorrectly wrapped APIM's built-in `configuration/OperationNotFound`. Official error-handling docs confirmed its reason. Repaired only that mapping to404, retaining502 for genuine errors. An ETag-conditional single-policy PUT verified exact previous source and unchanged protected digest before writing and exact new read-back afterward; no resource-create replay or state deletion.
- Final `Invoke-Phase8.ps1 -Mode Verify` passes: all six root/path/dynamic metadata resources have exact URL/tenant/scope; no-token/malformed-token MCP requests return401 with exact discovery/scope; unrelated path and POST metadata return404; Entra OIDC issuer matches. Protected digest stays `84880b0fd14193b556538bddfb61e8273c34e8acdf244852975c5f2ec9ef2e45`; repaired source hash is `ae4148f29a7dec6177852694eed70db1665d1857d72ca59d59fa052e2101e138`.
- Actual delegated user-A SDK runtime at `2026-12-07T18:42:18.485142Z--18:42:51.760063Z` passes functions and completed Genie SQL, both West/12,500/revenue3,305,949.12; other-region function rows zero/top brands3. Gateway audience/user/scope verified, no route/identity fallback. Evidence is ignored `phase8-runtime-result.json`. This is not native VS Code proof.
- The actual VS Code notification reports `invalid_target/AADSTS9010010` at `2026-12-07T18:29:32Z`, correlation `1f9edd08-e767-42bd-a72c-5977451b682d`, trace `99b695fb-1d22-4067-a5d8-1787d4670902`: MCP endpoint URL resource conflicts with `api://<gatewayApp>/mcp.access`. Open VS Code issue #321249 matches exactly. Metadata resource remains RFC9728-correct; no app aliases, scope/validator relaxation, OAuth proxy or credential fallback introduced. User reported inability to log in; the choice of editor-only fallback versus native redesign was unavailable, so no choice was fabricated.
- Phase 8 state remains **configuration-verified-client-proof-pending**. Native client login/tool use and Inspector OAuth are not complete; Inspector may hit the same RFC8707/Entra mismatch. Public access Enabled, Phase6/expiry deferred, historical Phase7 proof preserved. Existing APIM UAMI live role query at the service returns no role assignments, as expected for MI/FIC federation without new RBAC; runtime OBO independently passes.

### Phase 8 explicit editor fallback continuation (2026-12-07)

- User selected **okay lets do the fastest route** after the editor/Local-only prompted-token option was explained. The active `.vscode/mcp.json` now matches the masked-input bearer example; the former native configuration is preserved as inactive `.vscode/mcp.oauth.example.json`. No literal credential, environment token file, native OAuth redesign or new cloud deployment.
- Updated the focused configuration guard to require the exact masked-input active configuration and preserve the original URL-only example. PowerShell policy/configuration/template guards and all five Python discovery/secret-transport regressions pass.
- The first `--copy-token --user A` device-code flow returned the wrong principal and was explicitly rejected before clipboard/MCP access. A fresh exact-user-A device flow succeeded; validated delegated gateway token reached Windows `clip.exe` only through stdin. No token was printed, stored in source/custom token files, or passed as a process argument.
- Actual UI inspection confirmed the SDK-session server picker excludes input-based definitions as documented. Opened a separate **New Chat Editor**, selected its **Local** harness, then used the functions **Start** CodeLens. The editor displayed the intended masked gateway-token prompt. No current SDK session, global setting, credential storage, app grant or backend authentication was changed by UI automation.
- The user must paste/confirm the clipboard token in the masked prompt and perform actual Local tool calls. The handoff form was unavailable; no input-storage approval, token paste, server-startup or tool-call success is inferred. Native OAuth remains blocked, public access stays Enabled, Phase6/expiry stay deferred.
- Subsequent actual editor logs confirm LocalProcess connections: Retail Genie **Running/discovered2 tools at11:50:37.500 Pacific**, functions **Running/discovered3 tools at11:52:13.483 Pacific** after one restart of the earlier native-error attempt. No bearer was read from UI/clipboard or put in source/logs. Discovery is now proven; expected data results in the Local chat remain pending. A request to send the exact bounded test prompt was unavailable, so no message was sent on the user's behalf. Safe receipt is ignored `phase8-editor-result.json`, stage **editor-connected-tool-calls-pending**, no full-phase success.
- At the next handoff the user reported no exposed session tools. Actual VS Code inspection identifies both failed **Regional sales results** and **Retail sales results** as **Copilot sessions**, distinct from the separate center-editor **Local** Chat tab. In the Local tab's Configure Tools both Databricks servers are present and checked. Closed the picker without applying global changes and left Local selected. This is a chat-harness mismatch, not evidence of gateway denial or missing tool discovery. The bounded-message approval was unavailable; no message/data call was sent, no credential refresh attempted and actual data proof remains pending.

Research: [MCP 2025-11-25 authorization](https://modelcontextprotocol.io/specification/2025-11-25/basic/authorization), [RFC9728 section 3.3](https://www.rfc-editor.org/rfc/rfc9728.html#section-3.3), [VS Code configuration/forwarding](https://code.visualstudio.com/docs/agents/reference/mcp-configuration), [Microsoft Entra/VS Code MCP](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-mcp-server-vscode), [Inspector authentication/configuration](https://modelcontextprotocol.io/docs/2026-07-28/tools/inspector/authorization), [Entra localhost matching](https://learn.microsoft.com/en-us/entra/identity-platform/reply-url). Stable APIM schemas `2024-05-01` were checked through the Bicep schema tools.

- [x] All Phase 8 preparation validation checks pass
  - [x] AZCLI recipe core helper: CLI/auth/build/provider validation/what-if against phase8.bicep only
  - [x] Docker build: not applicable (no containerized component)
  - [x] Azure Policy assignment inventory reviewed; provider validation reports no denial for this exact change
  - [x] Existing subscription/tenant, preauthorization, native redirect and public-access context verified read-only
  - [x] Bicep compilation and provider validation
  - [x] Exact what-if: 5 Create, 1 Modify, 0 Delete, 41 Ignore; only discovery resources and protected policy delta
  - [x] Header-only/core-preservation, scope/approval, client-config, export-format and template regressions
  - [x] Python discovery/credential-transport regressions and Pylance syntax
  - [x] Existing Phase 5 policy/streaming/privacy guards remain passing
  - [x] Static role/scope review: no new IAM/Graph/identity/network/service writes or data-plane permissions
  - [x] Azure Node.js app/Docker/new infrastructure quota checks: not applicable; local Inspector runtime satisfies package engine

## Phase 7 hybrid-first implementation plan

- The user approved running functional validation before network lockdown. Leave workspace public access Enabled; do not invoke Phase 6 Apply, stop its compute or mark private-only isolation complete.
- Prepare actual user-A/user-B official-SDK tests through the existing wildcard gateway for functions, Genie and SQL, with region/finance access assertions and explicit negative-auth results.
- Discover the live SQL MCP tool contract and current Genie async behavior before selecting safe calls. Never substitute SQL REST APIs or another endpoint/token family if the specified MCP route fails.
- Prepare initial-create-only config-once tests for one new function and one new Genie space, and same-user direct-versus-gateway support-boundary tests from the jumpbox. Preserve all existing data/grants and APIM configuration.
- Validate code and read-only plans before a fresh go for new Databricks objects/billable execution. User device-code sign-ins and genuine-expired-token evidence remain real gates, not fixture passes or forged-token substitutes.

Implementation decisions:

- The live original `/dbx-mcp/sql` endpoint passes SDK initialize/list and advertises `execute_sql_read_only(query)` plus `poll_sql_result(statement_id)`. Use only that explicitly read-only tool for the end-user matrix, not `execute_sql`, Unity Gateway or SQL REST fallback.
- Measured real SQL results use `PROTOBUF_ARRAY/data_typed_array/values[].str`; completed Genie uses JSON-array/string-value cells. Both normalize to complete rows, with truncation/chunk/count checks. Real permission denial can be MCP `isError=false` with SQL `FAILED/BAD_REQUEST/42501`; that is detected explicitly, not treated as tool success.
- A/B device-code flows use the existing demo public client and isolated in-memory MSAL caches. Require distinct expected users/oid values and v2 gateway scope. A must see West/12,500/revenue 3,305,949.12 and finance count20; B East/12,500/revenue3,304,187.14 and an actual permission denial on finance. Both get zero other-region function rows; Genie must complete SQL rather than only accept work.
- New content plan: exactly one `store_count_by_region()` function, two EXECUTE grants, one "Store Performance" Genie over row-filtered sales_daily only and two CAN_RUN grants. No original data/function/space overwrite or unrelated grant change. Writes are refused unless IMDS confirms the existing jumpbox and all workspace addresses are private `10.41.2.5`.
- The operator plan records an APIM configuration digest. Guest Apply is nonce-bound to that reviewed digest, compares before/after, checkpoints partial state and publishes only allowlisted object IDs/hashes. After actual A/B calls to both new endpoints, final operator verification must confirm the same APIM digest before config-once is complete.
- No bearer crosses ARM or script/CLI arguments. Staging copies only eleven allowlisted source/manifest files and public configuration. Operator and support analyst sign in locally using separate guest CLI directories; support compares the same normalized user/request result direct over private DNS and via APIM. Static code is copied into per-user LOCALAPPDATA before setup; no source cache/profile is copied.
- Negative auth requires actual 401/Bearer for no token, a valid wrong-audience DBX user token and a **genuine signed expired gateway token**. Default full run holds A's token in memory until its real expiry plus ten minutes (two-hour bound); `--defer-expired` is explicitly partial/exit2 and cannot complete the phase. Do not forge an expired JWT, alter policy/token lifetimes or write bearer files to accelerate it.
- Telemetry uses each real user's digest and exact test time window, queries only aggregate caller/path/status/privacy evidence with a bounded ingestion wait. Final result aggregation requires both users, new-tool proofs, final unchanged-APIM check, private support boundary, all real negatives and telemetry; it never marks deferred Phase 6 complete.
- Local test runtime is the existing x64 environment with MSAL `1.39.0` added by a pinned manifest; dependency consistency and fifteen focused/legacy fixtures pass. Pylance syntax passes. Its selected editor interpreter still resolves to the older incomplete `.venv` despite an update attempt, so unresolved-import diagnostics remain an editor-environment limitation; no full Pylance type-check pass is claimed or ARM environment package install attempted.
- A preliminary existing-path `--defer-expired` matrix was started, but user A's device authorization was not completed; it ended `authorization_pending`, with zero users and **passed=false**. No A/B or expiry pass is inferred from that attempt. New function/Genie and VM staging have not run.
- After the user's **okay proceed**, a fresh existing-path run verified real user A and completed functions, Genie and SQL assertions at `2026-12-04T22:17:56.545482Z`: West only, 12,500 rows, revenue 3,305,949.12; zero other-region function rows, three top brands and finance count20. The separate B device-code authorization is pending; overall result remains **passed=false**, with no negative-auth passes. Workspace ARM read-back remains **Enabled**. No new content/staging or configuration changes were made.
- That attempt subsequently exited **1** after B did not complete device authorization within the sign-in window (`authorization_pending / AADSTS70016`, `2026-12-04T22:32:54Z`). A's completed proof remains saved, B has no runtime result and auth-negative checks did not run. The device code is no longer usable; do not infer a B permission/gateway failure or restart authorization unattended. Fresh interactive authorization is required to continue.
- After the user explicitly offered a B login, a B-only continuation through the existing helpers verified a distinct B principal and retained A's real earlier time window. B completed at `2026-12-04T22:53:01.465001Z`: functions/completed Genie SQL/read-only SQL each East only, 12,500 rows, revenue 3,304,187.14; cross-region function rows zero, top brands three and actual finance permission denial. No-token and valid wrong-audience-token requests both returned 401/Bearer. Actual per-user telemetry passed with sixteen status-bearing traces each, all three routes and no token/body-like context; current service/API diagnostics independently have zero body capture and no headers.
- Genuine expiry is now waiting on B's real signed token held only in process memory, because the earlier A process ended. The actual expiry-plus-ten-minute check is scheduled for `2026-12-05T00:24:43Z` (December 4, 4:24:43 PM Pacific); overall gateway result remains **passed=false** until verified. Current workspace read-back is still **Enabled**. The scoped new-content/staging approval form was unavailable, so no new objects, grants, VM work or configuration changes were authorized/performed by this continuation.
- The user subsequently deferred expiry testing for now. Stopped the waiting process before the scheduled request; saved expiry status is **deferred / passed=false**, not a negative-auth pass. Other actual A/B, auth-negative and telemetry evidence is preserved. No new-content/staging approval is inferred.
- The user's subsequent **Continue** follows the exact remaining-work proposal and is the fresh go for scoped guest staging/new demo content and non-expiry testing. Refreshed read-only content/privacy/fingerprint Plan and staging Plan pass; nine focused Python tests and PowerShell approval/parser/SQL guards pass. Scope/context reconfirmation via form was unavailable; no form answer is fabricated. Guest writes still require the recorded setup operator and explicit local `Apply -Approve`.
- Staged eleven allowlisted source/manifest files plus public configuration in the deployment-specific guest directory for `Phase7-556da171dbdb436380a365e846c6ef43`; the exact path is recorded in host jumpbox state. Saved nonce is `556da171dbdb436380a365e846c6ef43`; do not regenerate the host Plan after staging. The VM was already **PowerState/running**, so preserve that state instead of deallocating a VM started outside this operation. File-based guest readiness verifies twelve files, matching nonce, workspace DNS exactly `10.41.2.5`, and Python `3.14.3`. No caches/tokens staged and no new function/Genie/grants or APIM/Entra/network changes yet. Await guest-local operator and analyst sign-ins.
- The guest reported Azure CLI `Not a boolean` during token retrieval. Reproduced the exact failure: PowerShell 7.6.10 restores a saved null via the .NET string setter as an empty process variable; an empty broker boolean crashes Azure CLI. Fixed only the shared Phase 7 login helper to remove originally unset variables explicitly, preserving existing values. A new regression failed before the fix and now passes unset/preexisting settings on both login success and failure. Real CLI token retrieval succeeds after clearing blank overrides, with no token output.
- Hash-guarded repair updated only the staged and per-user helper source copies to SHA256 `13FDF3BE634E2F85C36C9A6767ACFFE789ADD1383D8EF672B84C87A88C5A7B57`. Nonce, public config, caches and operation state were not changed; both guest creation-state files are absent. Read-only workspace inventory confirms neither new object exists and APIM still matches the staged fingerprint. The old interactive shell needs one-time empty-override cleanup, then read-only Plan; Computer Use is unavailable unattended. No Apply replay or new-content success is inferred.
- The user subsequently completed the guest-local steps. Collected actual nonce-bound creation and support receipts: new function `adv_mcp_demo.sales.store_count_by_region`, Store Performance Genie `01f1f0407eaa150d9f4e21c5c28c5641`, and identical same-user A direct/private-versus-gateway West/12,500/revenue3,305,949.12 proof at `10.41.2.5`. APIM hash before/after creation is `de80e31bd1038fd3d812090da041845c8801546c8c6f5a4048b696f4b989abb3`.
- Fresh actual `--config-once --defer-expired` A/B run completed: A at `2026-12-05T00:19:47.462407Z`, B at `2026-12-05T00:31:32.940612Z`. Original functions/completed Genie SQL/read-only SQL preserve region/revenue/finance asymmetry; both new endpoints return A West/10 and B East/10 stores. Both no-token and valid wrong-audience requests return 401/Bearer. Exit2 and overall `passed=false` are intentional for deferred expiry, not a functional failure.
- Final operator Verify after both users confirms exact new-object metadata/source and unchanged APIM; config-once state is **config-once-complete**. Fresh telemetry verifies A22/B23 status-bearing traces, all four route paths and zero sensitive contexts. Guest work/receipt collection is finished; **power-restored** records the original running state and actual VM running state is independently confirmed. Current workspace PNA remains **Enabled**.
- At `2026-12-05T00:33:56.9750256Z`, the strict full checker was verified to refuse deferred expiry and write no full Phase 7 state. All user-approved non-expiry work is verified; genuine expiry/full aggregation are explicitly deferred, and no Phase 6 public-denial/private-only claim is made. Do not replay creation, restage/regenerate the nonce, restart expiry or apply Phase 6 without fresh user direction.

- [x] All Phase 7 preparation validation checks pass
  - [x] Actual SDK contract discovery and safe read-only SQL A baseline/finance/permission shapes
  - [x] Fifteen Python regressions, PowerShell approval/shape/parser checks and Pylance syntax
  - [x] Read-only operator plan: no new objects exist, caller-safe initial-create SQL, exact narrow grants/new data sources and live APIM privacy/config digest
  - [x] Jumpbox code/public-config staging plan and local-auth/no-token-relay gates
  - [x] Final scope/permission review and preparation proof recorded
  - [x] Node.js, Docker and Azure infrastructure what-if: not applicable (no new infrastructure)
- [x] Fresh go for scoped guest staging/new demo content and billable non-expiry test execution
- [x] Current plan/guards, public package staging and private guest readiness; original VM state recorded
- [x] Actual existing-path user A device-code/functions/Genie/SQL/finance checks
- [x] Actual existing-path user B device-code/functions/Genie/SQL/finance-denial checks, with distinct principal
- [x] No-token and valid wrong-audience-token 401/Bearer negatives
- [x] Actual A/B per-user telemetry and current diagnostic privacy checks
- [x] New function/Genie creation, both users' new-tool MCP proof and final unchanged-APIM verification
- [x] Nonce-bound private same-user support comparison and exact business-result equality
- [x] Recorded original VM power restoration and actual running-state confirmation
- [ ] Genuine expiry and strict full completion aggregation (explicitly deferred; no full completion state)

## Phase 6 implementation plan (preparation only)

- Preserve the verified Phase 5 gateway and all existing identity, data, network and Key Vault configuration.
- Prepare an exact workspace-only change: `publicNetworkAccess: Disabled`, retaining `requiredNsgRules: NoAzureDatabricksRules`. Do not replay the Phase 2 stack or update managed resource-group resources.
- Research the current workspace update API and validate the smallest allowed change before a fresh Phase 6 go.
- Prove authenticated direct access fails from this laptop, the same authorized call works privately from the jumpbox, and user-A gateway MCP still works. Browser UI verification through Bastion remains a real human gate, not inferred from TLS.
- No VPN, new permanent resources/roles/identities/consent, APIM reconfiguration or Phase 7 data/grant changes. Start the existing jumpbox for the required Bastion verification and restore its recorded original power state after the user confirms the browser check.

Research decisions:

- Stable `2024-05-01` PATCH is documented for **tags only**. Use a standalone native Bicep workspace PUT with the exact current tags, authorization entries and parameter values preserved. Reject preview drift: zero creates/deletes and exactly one workspace modification, only `properties.publicNetworkAccess: Enabled -> Disabled`. `requiredNsgRules` is already `NoAzureDatabricksRules` and must remain so.
- Existing Premium/VNet/SCC configuration, workspace/managed RG IDs, both approved endpoints, browser-authentication DNS and hub/spoke zone links must pass read-only checks before approval. Do not copy read-only workspace fields into the update or recreate private endpoints.
- Inventory compute without starting it. No non-demo warehouses/classic clusters/pools are active. The saved demo warehouse was subsequently observed RUNNING; approved Apply may stop only tagged `advmcp-demo-sql` ID `3db7736e8cb7e84c`, then require all compute stopped before the workspace PUT. No other workload is stopped or deleted. Gateway verification can subsequently restart the same demo warehouse through ordinary use.
- Same-user network proof uses identical `GET /api/2.0/preview/scim/v2/Me` requests: baseline public success as A before lockdown; after lockdown A is denied publicly while the same principal succeeds privately at `10.41.2.5`. Independent local tokens are used on each machine; no bearer is exported. Do not count invalid/expired credentials, generic timeouts or unauthenticated login-page TLS as authenticated success.
- Researching protected VM parameters revealed that Windows materializes them as script arguments, so they are **not used** for bearer forwarding. The existing no-secret Run Command action stages static code and a nonce/tenant/principal-digest configuration only. The user signs in as A locally inside Bastion through an isolated guest Azure CLI profile. Private evidence contains only nonce, principal digest, HTTP status, private IP, method/path and time, read back with an allowlist. No token in ARM, guest/operator CLI arguments, custom output or token files; only normal Azure CLI caches/local process memory.
- Browser UI remains a separate explicit human gate after automated private/public/gateway checks. Do not mark the phase complete or start Phase 7 solely from REST/HTTPS success.
- Public workspace access is not disabled during Plan. After live validation/what-if and focused tests, obtain a fresh go covering the lockdown, demo-only compute stop and existing-VM/Bastion verification. No automatic public-access rollback if a check fails; preserve the secure state and diagnose.
- Exclude server-generated `parameters.resourceTags` and parameter `type` metadata from writable PUT input while preserving actual top-level tags and all writable parameter values. Including `resourceTags` produced a rejected extra `NoEffect` delta; excluding that read-only field yields exactly the one real PNA delta. A stable sorted digest verifies preserved writable state after update.
- Existing Phase 2/5 tools retain their public-enabled defaults. Post-lockdown callers must explicitly opt into `ExpectedPublicNetworkAccess Disabled` / `PrivateWorkspace`; private mode intentionally omits the impossible laptop-side metastore read and never pretends that omission is authenticated private proof.

References: [workspace PATCH (tags only)](https://learn.microsoft.com/en-us/rest/api/databricks/workspaces/update?view=rest-databricks-2024-05-01), [workspace PUT](https://learn.microsoft.com/en-us/rest/api/databricks/workspaces/create-or-update?view=rest-databricks-2024-05-01), [inbound Private Link](https://learn.microsoft.com/en-us/azure/databricks/security/network/front-end/front-end-private-connect), [managed Run Command protected parameters](https://learn.microsoft.com/en-us/azure/virtual-machines/windows/run-command-managed), [Run Command 2025-04-01 contract](https://learn.microsoft.com/en-us/azure/templates/microsoft.compute/2025-04-01/virtualmachines/runcommands).

- [x] All Phase 6 validation checks pass
  - [x] Documented API contracts and preserved PUT shape; no unsupported property PATCH
  - [x] Exact endpoints, DNS/NSG, workspace and persisted gateway/control-plane gates
  - [x] Bicep/provider validation and exact one-field what-if
  - [x] Actual authenticated public baseline as user A
  - [x] Focused/dependent tests and parser verification recorded in final validation workflow
  - [x] Role/policy review and validation proof recorded
  - [x] Node.js, Docker and packaging: not applicable
- [ ] Fresh Phase 6 go; no ingress change yet
- [ ] Post-lockdown public denial, user-executed private proof and actual gateway regression
- [ ] Actual browser UI confirmation, then VM power restoration and phase completion

## Phase 5 deployed result

- `advmcp-phase5` Succeeded, correlation `269504eb-0176-4d9f-a448-eadd75e0c942`, timestamp `2026-12-04T18:22:56.574761Z`. Service `apim-advmcp-demo`, classic Developer/capacity one, External, platform `stv2.1`; existing UAMI and subnet only.
- Gateway base `https://apim-advmcp-demo.azure-api.net/dbx-mcp`. All sixteen planned IaC creates succeeded without modifying networking, identities/roles/consent, monitoring resources, Key Vault or Databricks settings. Service inventory also contains Azure's automatically provisioned `echo` sample API, left untouched; no per-managed-endpoint MCP registration was added.
- Actual Graph/APIM read-back passed. Verifier-only fixes handle APIM's `East US` display location, omitted default-HTTP GET type marker and the JSON/escaped-XML policy export contract. Region/type rejection remains strict. No service/policy redeployment was used.
- Jumpbox private DNS/HTTPS and anonymous gateway 401/Bearer checks passed. The preexisting jumpbox was temporarily started from deallocated for the guest probe, then restored and verified deallocated.
- Both actual user-A gateway MCP endpoints accepted the v2 `mcp.access` token and passed initialize/list/call, protocol `2025-11-25`. Functions returned West/12,500/3,305,949.12. Same Genie conversation subsequently completed through APIM with SQL success and only West/matching revenue. No PAT, direct route or alternate identity/token-family fallback.
- At `2026-12-04T18:42:48.0616893Z`, the bounded telemetry query verified twelve completed traces, all matching user A and containing path/status, with zero token/body-like context. Service/API frontend/backend body bytes are zero and captured headers empty. Evidence is ignored `gate5-result.json` and `phase5-telemetry-evidence.json`; state is `phase5-complete`.
- Remaining later gates: no Phase 6 lockdown yet, no claim of full Phase 7 user-B/SQL/negative-access coverage or measured long-duration SSE behavior. Existing Developer cost continues; no production SLA.

## Phase 5 implementation plan

- Preserve completed Phases 1-4 and the confirmed subscription/tenant/East US group.
- Prepare classic APIM Developer, external VNet injection into existing `snet-apim`, existing APIM UAMI, private Databricks backend, one wildcard HTTP API and zero-body Application Insights diagnostics.
- Validate current APIM network/public-IP/schema/policy requirements and secretless user-preserving OBO before finalizing implementation. Do not copy the specification's token-error-body trace or read/consume streaming responses.
- Use Bicep and guarded PowerShell, with focused policy/scope tests and provider validation/what-if. No Phase 6 Databricks lockdown.
- Present the validated exact changes, cost and runtime-test gates for a fresh Phase 5 go before provisioning APIM.

Research decisions:

- Keep classic **Developer**, capacity one, **External** injection, existing `10.40.0.0/24` subnet/NSG and the existing UAMI. Official current guidance confirms Developer injection support and an optional customer-owned public IP; omit that extra resource and use the platform-managed public IP. No subnet, NSG, NAT or DNS changes are required by the observed configuration.
- Use native, narrowly scoped `Microsoft.ApiManagement` Bicep resources at stable API `2024-05-01`, supported by the live provider. Existing monitoring and private DNS are references only. No AI gateway resource or per-MCP registration.
- Preserve the caller bearer token before the managed-identity policy can overwrite Authorization; URI-encode both assertions. Use OBO only, and fail closed on token/MI/exchange errors. Never trace the OBO response body or tokens. Check the returned token's user/tenant/audience/expiry before forwarding.
- Cache tokens internally by tenant/gateway app/user oid, for at most 2,700 seconds and never beyond backend-token expiry minus a safety margin. Authenticate every incoming request, even on a cache hit. Do not cache MCP responses.
- Use one HTTPS-only, subscription-free HTTP API with only GET/POST/DELETE wildcard operations. Backend certificate name/chain verification stays enabled. Disable redirect-following and response/request retry buffering; never inspect a backend MCP response body.
- Service/API diagnostics capture zero body bytes and no headers. Explicit traces contain caller oid, path, status only; auth errors return a Bearer challenge without leaking upstream error bodies. No logging of query strings or caller Authorization.
- Phase 5 Apply verification must distinguish ARM configuration/DNS/negative-auth checks from actual MI assertion/OBO and real-user MCP success. No claim of working OBO from a FIC or deployment alone. Reuse the jumpbox private-DNS verifier; no laptop VPN.
- Retail price lookup returned **USD 0.0658/hour** for East US **Developer Unit**, approximately **USD 48.03 per 730-hour month** before telemetry/data transfer/taxes. Excluded the free Developer Workspace Pack meter. Existing infrastructure/warehouse costs continue. Developer has no production SLA; production should use Premium/Premium v2 and the appropriate internal/WAF design.
- **Publisher input resolved:** the user supplied the actual contact, saved only in ignored azd configuration. No owner/operator address was inferred or fictitious contact used. Live provider validation/what-if now pass with that real input; no contact value is copied into tracked files.

References checked: [classic external VNet injection/public IP](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-vnet), [NSG dependencies](https://learn.microsoft.com/en-us/azure/api-management/virtual-network-reference), [stable service API](https://learn.microsoft.com/en-us/azure/templates/microsoft.apimanagement/2024-05-01/service), [Entra validation](https://learn.microsoft.com/en-us/azure/api-management/validate-azure-ad-token-policy), [MI policy](https://learn.microsoft.com/en-us/azure/api-management/authentication-managed-identity-policy), [SSE constraints](https://learn.microsoft.com/en-us/azure/api-management/how-to-server-sent-events), [diagnostics schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.apimanagement/2024-05-01/service/apis/diagnostics).

- [x] All Phase 5 validation checks pass
  - [x] Existing state/context, stable API, unused subnet/NSG/monitoring, public-IP requirements and global-name inventory
  - [x] Warning-free Bicep compilation, XML/PowerShell parsing and focused policy/template/create-only tests
  - [x] Six SDK/identity/result fixture tests; Pylance signature compatibility and new-client syntax checks
  - [x] Static review: existing UAMI only, no new Azure/Entra roles or delegated permissions, no MCP-body reads/logging/response caching
  - [x] Actual publisher email provided in ignored environment
  - [x] Live provider validation and structured what-if: exactly sixteen creates, zero edits/deletes
  - [x] Node.js, Docker and application packaging: not applicable

- [x] Fresh Phase 5 deployment go after reviewed preview and costs

The wrapper defaults to Plan and does not infer a publisher email. It rechecks Phase 3/4 gates and real Graph settings before provisioning. Apply is initial-create-only and records partial state rather than replaying failed services. Verification separates ARM settings, jumpbox DNS and anonymous 401 challenges from actual per-user MI/OBO/MCP. The separate SDK gate uses the existing isolated user-A profile and gateway audience; it never replaces direct Gate A, uses no PAT and tests the known West summary result. Phase 5's actual tests have now passed; Genie completion was additionally polled rather than inferred from acceptance.

## Phase 4 deployed result

- Gateway app ID `7cf24418-5c51-4056-9484-537cf3d1a01a`, app object ID `aa956727-3d0f-4932-a3c3-cfa3fefe1e72`, SP ID `c0cd4038-a493-4485-8456-58e0c0b291d7`.
- Demo client app ID `53edffaa-d522-476f-a5bb-0a50fab2f8e6`, app object ID `2121a795-74b9-4fc6-a0da-0644e22750f7`, SP ID `5ac433a6-f810-44de-bd91-e3cdad505763`.
- Scope `api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access`, scope ID `d0df6b36-70d3-541f-8d25-ced3f625f412`, v2 token configuration. Exact Azure CLI/demo client/VS Code preauthorization and localhost/device-code public client read back successfully.
- FIC `3a1acfde-7969-4d91-be1a-5fd472bbb7f7`, actual name `advmcp-apim-managed-identity`, trusts only UAMI principal `6d60f6be-623d-44f9-a0c8-4c12721c6bcc`, tenant v2 issuer and `api://AzureADTokenExchange`. No secrets/certificates or application roles.
- Both exact delegated `AllPrincipals` grants are present: gateway -> Databricks `user_impersonation`, demo client -> gateway `mcp.access`. No directory/Azure role grant or broader scope was added.
- Initial app bootstrap succeeded; parent `advmcp-phase4` failed in configuration validation because Graph required a composite parent/child FIC resource key. Corrected source/test, verified untouched bootstrap objects, and Provider-validated/deployed **only** configuration as `advmcp-phase4-configuration-repair`. Successful repair correlation `97873ccf-01b5-4054-b484-3644f0d55105`; timestamp `2026-12-04T17:16:56.022704Z`. Initial failed history is retained, not hidden/replayed.
- A transient Graph connection timeout interrupted post-deployment reads. `Invoke-Phase4.ps1 -Mode Verify` subsequently passed all exact checks without repeating any directory write. No duplicate apps/SPs; ignored state is `phase4-complete`. Focused tests pass and shared/default Azure login remains unchanged.
- Phase 4 is complete. Actual APIM managed-identity assertion/OBO and gateway tests are **not** claimed; Phase 5 requires its own preparation/validation/go. No APIM service, identity attachment, Databricks/network/Key Vault modification or lockdown was performed.

## Phase 4 implementation plan

Phase 3 and real-user Gate A passed. The user requested the next phase and then confirmed activation of an application-admin role. A fresh Graph check now finds a supported active consent role (Global Administrator); the agent did not activate or assign it.

- Use the native Microsoft Graph Bicep extension, pinned `v1.0:1.0.0`, which compiles with installed Bicep `0.46.1`. No CLI fallback or new deployment identity is necessary.
- Create only `advmcp-dbx-mcp-gateway` and `advmcp-dbx-mcp-client` plus their enterprise applications in the confirmed demo tenant. Both are single-tenant and tagged with demo/owner strings (Entra tags are not ARM key-value tags). The first-party Databricks principal already exists and is read-only.
- Gateway: v2 access tokens (`api.requestedAccessTokenVersion: 2`, the Graph equivalent of the older manifest property), `api://<appId>/mcp.access`, and one delegated AzureDatabricks `user_impersonation` permission. No application permission, app role, secret or certificate.
- Client: device-code/public-client flow plus only `http://localhost`, with delegated gateway `mcp.access`. No implicit grants, SPA/web redirect, client secret or Databricks application role.
- Preauthorize only Azure CLI `04b07795-8ddb-461a-bbee-02f9e1bf7b46`, the new demo client and the current documented VS Code client `aebc6443-996d-45c2-90f0-388ff96faa56`, for only the new gateway scope. These first-party clients need no separate tenant service-principal creation during this phase.
- Trust the existing `id-advmcp-apim` UAMI: principal ID `6d60f6be-623d-44f9-a0c8-4c12721c6bcc`, tenant v2 issuer and audience `api://AzureADTokenExchange`. Its client ID `c353b3ef-84c8-4471-9129-85e76eb8fef6` is not the FIC subject. Do not attach this identity to another compute resource just to test it.
- Admin consent creates exactly two `AllPrincipals` delegated grants: gateway -> Databricks `user_impersonation`, and demo client -> gateway `mcp.access`. These are organizational consent grants for these named app/resource/scope pairs, not directory permissions or a bypass of Databricks caller privileges.
- Use sequential bootstrap/configuration modules to avoid app-ID/preauthorization cycles. No integration into earlier `azd` hooks. The wrapper requires persisted Gate A, the isolated operator profile, confirmed RG/identity, absent app/unique-name/SP collisions and active consent authority before Apply.
- Plan is GET-only Graph/ARM inventory plus Bicep compilation and ARM **Template-level** validation. Graph Bicep does not support what-if; do not describe the template check as a successful Graph write or OBO test. Apply saves deployment state and reads back both apps/SPs, exact scope/preauthorization/FIC and both consent grants; partial deployment cannot be blindly replayed.
- No APIM spend, managed-identity assignment change, Key Vault, Databricks/network setting, policy exception or Phase 6 lockdown. Actual managed-identity client assertion and OBO runtime validation wait for the separately approved APIM phase.

Phase 4 recipe: resource-group-scoped Azure CLI orchestration of native Graph Bicep, existing isolated operator credentials, no Node.js/application runtime or Docker.

- [x] All Phase 4 validation checks pass
  - [x] GET inventory: tenant/subscription/group/UAMI, absent named apps/SPs, real Gate A and enabled Databricks scope
  - [x] Active supported Entra admin-consent role after user activation
  - [x] Native Graph extension compilation and ARM template validation
  - [x] Focused PowerShell approval/authority/Gate A/federation/consent/template-isolation tests and parser checks
  - [x] Static role/permission review; exact two delegated grants, no Entra/Azure role assignments
  - [x] Azure Policy/tenant policy review: no Azure data-plane resource change; read current authorization policy
  - [x] Node.js, Docker, app packaging and ARM what-if: not applicable to Graph-only identity configuration

References: [Graph Bicep resource types](https://learn.microsoft.com/en-us/graph/templates/bicep/reference/overview), [unsupported what-if](https://learn.microsoft.com/en-us/graph/templates/bicep/limitations), [UAMI federation](https://learn.microsoft.com/en-us/entra/workload-id/workload-identity-federation-config-app-trust-managed-identity), [delegated grants](https://learn.microsoft.com/en-us/graph/api/oauth2permissiongrant-post), [admin consent roles](https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/grant-admin-consent), [VS Code client ID](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-mcp-server-vscode).

### Phase 3 Gate A result

User A completed the isolated browser sign-in. Both original workspace MCP endpoints accepted the actual Azure Databricks Entra user token and passed initialize, tools/list and tools/call with protocol `2025-11-25`. The functions schema-only route worked unchanged and exposed both expected functions; `sales_summary('West')` returned 12,500 rows and revenue 3,305,949.12. No PAT, alternate token family, function-suffix fallback or gateway was used.

Genie initially returned `PENDING_WAREHOUSE`. Its advertised poll tool subsequently returned `COMPLETED`, with SQL `SUCCEEDED` and a single West result totaling 3,305,949.12. The generated SQL grouped visible regions without a West-specific predicate, demonstrating A's live row filtering. User B runtime/negative-access checks remain separate later tests, not inferred from A.

Ignored state is now `phase3-complete`. Sanitized protocol and completed-query evidence persists in `gate-a-result.json`; no token is written. Cached isolated token acquisition and the unchanged shared/default Azure CLI context were verified. Phase 3 safety tests, all four SDK fixtures and the completion wrapper's PowerShell parser check pass. Phase 4 Entra registrations and Phase 5 APIM remain unstarted and require their own phase approval.

### Phase 3 Apply result

Warehouse `3db7736e8cb7e84c`, catalog `adv_mcp_demo` and Genie `01f1ef68f3b6170aadf8374f146628ac` now exist. All fourteen SQL statements and twelve scoped grants succeeded after the storage repair. Live checks verified 50,000 sales rows (12,500 per region), 40 stores, 20 brands, 20 finance rows, installed row-filter DDL and both functions as the operator. Both analysts are active non-admin users with workspace/SQL entitlements, warehouse CAN USE, Genie CAN RUN, sales SELECT and function EXECUTE. Catalog/schema usage grants were also checked; A has finance SELECT, B does not, and neither has effective security-table SELECT.

Genie initially rejected its serialized payload with HTTP 400 `INVALID_PARAMETER_VALUE`: `data_sources.tables must be sorted by identifier`. Sorted only those identifiers, added a focused regression, and reran Phase 3 safety/parse checks successfully. Surgical recovery created only the missing Genie and patched/read back the two approved CAN RUN grants; no SQL replay, duplicated users/warehouse or broader permission change. The wrapper now saves a SQL-complete checkpoint before Genie creation.

Content was saved as `content-created-gate-a-pending` before the separate user-A interactive login and direct MCP test. Operator SQL and effective grants alone are not proof of analyst runtime isolation or Entra-user MCP acceptance. No Phase 4/5, APIM, auth/route fallback or lockdown is approved by the content checks.

Gate A retry history: the prior login was interrupted before authentication. A cache-only client run recorded Azure CLI `Please run 'az login'` with zero MCP endpoints contacted. A browser retry using only process-scoped broker/login-UI settings and the same user-A directory/token resource subsequently succeeded when the user finished sign-in. The original local sign-in error was not a Databricks token or endpoint rejection.

### Phase 3 catalog storage recovery

The approved Apply created warehouse `3db7736e8cb7e84c` and both users, then the first SQL statement failed: `UC_METASTORE_STORAGE_ROOT_URL_NOT_FOUND_WITH_DEFAULT_STORAGE`. No demo catalog/data existed after failure.

The existing workspace external location `dbw_advmcp_demo` is writable and backed by the exact workspace-owned storage account in `rg-advmcp-dbx-managed`. Use its `/adv_mcp_demo` child path explicitly as the catalog `MANAGED LOCATION`, as documented for catalogs without metastore storage. No new Azure storage, metastore change, external-location/credential update, or grant is needed. The wrapper validates storage hostname/account ownership and workspace ID before rendering SQL.

The `-ResumeCatalogCreation` path requires the saved warehouse-created stage, exact warehouse ID/settings/tags, and continued absence of the demo catalog/Genie. It reuses already-created users/warehouse and cannot replay a partial existing catalog. Its GET-only recovery Plan and focused storage/SCIM/permission tests pass. Effective-permissions parsing now reads the documented `privileges[].privilege` objects so inherited finance access cannot be silently missed.

## Phase 3 implementation plan (2026-12-03)

The user confirmed **everything works in Databricks** and requested Phase 3. Record Phase 2 browser/preview availability as user-confirmed, not an assistant-observed toggle.

- Use the confirmed workspace, existing metastore and an isolated local Databricks CLI binary authenticated with the subscription-scoped Azure CLI user. No PAT, shared backend identity, Entra app, APIM, tenant-wide consent or ingress change.
- Create serverless SQL warehouse `advmcp-demo-sql`, Small, min/max one cluster, auto-stop 10 minutes. Compute/SQL/Genie execution is billable and requires a fresh go after a read-only inventory/change plan.
- Create only new `adv_mcp_demo` catalog content, with sales/finance/security schemas, 40 stores, 20 brands and exactly 50,000 deterministic sales rows across West/East/Central/South. No overwrite/drop/recreate of pre-existing catalog/data; stop for explicit recovery if a partial catalog already exists.
- Both real demo UPNs were supplied on 2026-12-03 and saved only in ignored local azd configuration. A is the West/finance analyst, B the East/no-finance analyst. Do not infer privileges from account names; the live plan must check actual active/non-admin status. Do not reuse the operator or grant to placeholders.
- West user A gets finance SELECT; East user B does not. A mapping-table row filter uses the querying session identity. The setup operator is explicitly mapped to all four regions for verification; there is no generic administrator/shared-identity bypass. Store security metadata separately and do not grant either demo user raw mapping-table access.
- Use SQL scalar functions returning JSON for `top_brands_by_region(region,n)` and `sales_summary(region)` so the official workspace MCP functions endpoint can expose them. Both explicitly enforce the session identity's allowed region even if function-owner rights differ from session rights.
- Create Genie "Retail Sales Assistant" through the documented serialized-space API over the sales tables and specified warehouse, without changing unrelated spaces or replacing ACLs. Grant both users only CAN USE on the warehouse and CAN RUN on Genie plus scoped UC permissions.
- Workspace user provisioning must honor identity federation/account management. Only add the supplied existing Entra demo users through documented Databricks user APIs; stop on permission/policy/account errors rather than grant admins or modify tenant objects.
- Gate A uses the official Python MCP SDK streamable HTTP client, a separate Azure CLI config directory and interactive user-A sign-in. Verify tenant/account identity before initialize, tools/list and one tools/call on functions and Genie. Probe the originally requested schema route and stop on incompatibility; do not silently swap to function-suffixed URLs or Unity Gateway.
- Keep tokens in memory, disable request/debug logging, record sanitized endpoint/status/error details, and treat failed initialization/discovery/tool results as failure. No caller assertion/token value is written to chat/files.
- Run focused local tests and a GET-only live inventory/change plan before fresh deployment go. Full SQL/runtime/security checks and Gate A cannot be called successful until Apply and real user sign-in have occurred.

Phase 3 validation recipe: PowerShell/Databricks GET-only inventory and explicit SQL/API change plan, not ARM what-if. The direct MCP client uses measured official SDK APIs and local protocol fixtures; those fixtures are not real Gate A proof.

- [x] All Phase 3 pre-apply checks pass
  - [x] PowerShell parse and safety tests (real/distinct principals, initial-create/grant/filter/API boundaries, SQL failure propagation)
  - [x] Python syntax, dependency consistency and official SDK initialize/list/call/HTTP rejection fixture tests
  - [x] Current warehouse/catalog/Genie state read independently using subscription-scoped Entra REST GETs only
  - [x] Real demo UPNs supplied in ignored configuration
  - [x] Isolated operator Azure CLI login verified for the Databricks CLI
  - [x] Live `Invoke-Phase3.ps1 -Mode Plan` succeeds and exact user/permission/SQL payloads are reviewed
  - [x] Node.js, Docker and ARM resource provisioning: not applicable

The missing-CLI failure was resolved with a checksum-verified local CLI `1.30.0`. The initial ARM Python environment could not build a dependency, so the existing x64 Python `3.14.3` now runs an ignored `.azure\gate-a-venv` with wheel-only MCP `1.30.0`, HTTPX `0.29.0` and JSONSchema `4.26.0`. No machine-wide interpreter install, shared Azure logout/default switch, PAT or live data mutation was performed.

References checked before implementation: [warehouse API](https://docs.databricks.com/api/warehouses/v1/warehouse), [SQL statement API](https://docs.databricks.com/api/statement-execution/v1/statement-execution), [Genie serialized-space API](https://docs.databricks.com/api/genie/v1/genie-space), [permission PATCH API](https://docs.databricks.com/api/access-management/v1/permission), [workspace users/identity federation](https://learn.microsoft.com/en-us/azure/databricks/admin/users-groups/users), [row filters](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/filters-and-masks/manually-apply), [session user versus SQL UDF owner](https://learn.microsoft.com/en-us/azure/databricks/sql/language-manual/sql-ref-authorized-user), [legacy UC function MCP route](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/uc-functions), and [MCP Python SDK](https://py.sdk.modelcontextprotocol.io/).

### Phase 2 endpoint concurrency repair

The initial approved deployment created the workspace/UI endpoint but the concurrently created browser-auth endpoint failed with `ConcurrentUpdateError`. Serialize endpoint creation with `@batchSize(1)`. A repair-only entry point targets the existing exact browser-auth endpoint and DNS group; it cannot reapply workspace/public-access settings, UI endpoint, NSGs or managed-group resources. Preserve the initial-create guard and validate the repair under the existing Phase 2 approval; this changes deployment ordering, not architecture.

- [x] Repair CLI/authentication, both Bicep builds and provider validation
- [x] Serial endpoint deployment regression and exact auth-only repair scope tests
- [x] Structured preview: one DNS zone-group create, auth endpoint configuration NoChange, no modifications/deletions or workspace writes
- [x] PowerShell parsing and unchanged group/endpoint targets
- [x] No new roles, secret reads, compute or architecture; Node.js/Docker/package checks not applicable

## Phase 2 implementation plan (2026-12-03)

The user confirmed **Bastion is working** and requested the next phase. Phase 1's browser-access gate is recorded as user-confirmed; Edge was not independently observed by the assistant.

- Use an incremental, resource-group-scoped Phase 2 entry point in the same subscription/East US. Never replay Phase 1, provision APIM, create data/warehouses/users, or perform Phase 6 lockdown.
- Create Premium `dbw-advmcp-demo`, VNet-injected into existing host/container subnets with secure cluster connectivity (`enableNoPublicIp: true`). Use service-created `rg-advmcp-dbx-managed`; do not pre-create or modify its provider-owned resources.
- Keep `publicNetworkAccess: Enabled` until Phase 6, but use `requiredNsgRules: NoAzureDatabricksRules` now: current guidance requires this for classic compute Private Link even when public workspace ingress is enabled.
- Create `pe-advmcp-dbx-ui` (`databricks_ui_api`) and `pe-advmcp-dbx-auth` (`browser_authentication`) in existing `snet-dbx-pe`, each with a DNS zone group in existing `privatelink.azuredatabricks.net`. Preserve the one-workspace simplified endpoint placement and both existing DNS links.
- Add required TCP 3306 to the existing customer-owned `AllowComputePrivateLink` rule, retaining source `10.41.0.0/23`, destination `10.41.2.0/24`, priority 120 and existing 443/6666/8443-8451 ports. Current Private Link guidance lists 3306 too. Update only that rule, never rewrite Databricks-managed NSG rules.
- Use pinned AVM workspace `0.12.1` (stable workspace API `2024-05-01`, supported by the live provider), private-endpoint `0.12.2` and existing DNS/subnets/NAT by reference. Latest ARM API `2026-01-01` was checked but is not needed to change the tested AVM contract.
- After deployment, verify endpoint approval and target/DNS/IP agreement, workspace configuration and jumpbox private DNS/HTTPS without logging bodies/tokens. Read the current Unity Catalog metastore assignment as the operator; stop if missing/unauthorized, do not create or assign a metastore automatically.
- Managed MCP workspace routes still require **Managed MCP Servers** under workspace **username > Previews**. Record this as a separate user/admin verification gate; do not claim readiness from Premium/ARM creation or silently switch to Unity Gateway. No unsupported API toggle or tenant/account change.
- Run builds, focused guard tests, provider validation and what-if before a fresh deployment go. Incremental storage/managed-resource and two Private Link endpoint/DNS costs apply after deployment; no compute is started in this phase.

Phase 2 recipe: resource-group-scoped Azure CLI + existing pinned AVM/Bicep, using the existing azd environment. No Phase 1 reprovision or implicit later-phase hook.

- [x] All Phase 2 validation checks pass
  - [x] CLI/authentication and Bicep compilation
  - [x] Phase 2 scope/workspace/endpoint/NSG and metastore failure tests; all PowerShell parses
  - [x] Group-scoped provider validation and structured what-if
  - [x] Policy and role review (no new customer RBAC role grant; service-managed workspace resources/NSG rules are expected)
  - [x] Node.js, Docker and application packaging: not applicable (infrastructure only)

References verified before generation:

- [Stable workspace API properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.databricks/2024-05-01/workspaces), [pinned AVM source](https://github.com/Azure/bicep-registry-modules/tree/avm/res/databricks/workspace/0.12.1/avm/res/databricks/workspace)
- [Private Link concepts, shared browser auth and NSG ports](https://learn.microsoft.com/en-us/azure/databricks/security/network/concepts/privatelink-concepts)
- [Classic Private Link configuration and NoAzureDatabricksRules](https://learn.microsoft.com/en-us/azure/databricks/security/network/classic/private-link-standard)
- [VNet delegation, managed NSG rules and explicit egress](https://learn.microsoft.com/en-us/azure/databricks/security/network/classic/vnet-inject)
- [Unity Catalog workspace enablement/admin steps](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/enable-workspaces), [assignment GET API](https://docs.databricks.com/api/uc-metastores/v1/get-current-metastore-assignment)
- [Managed MCP Servers workspace preview and legacy paths](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/built-in-mcp-services), [workspace Previews UI](https://learn.microsoft.com/en-us/azure/databricks/admin/workspace-settings/manage-previews)

### Targeted access repair

The approved access attempt created the VM and Bastion but the tools CSE failed on Windows CLI quoting of the `azure-cli` JMESPath key. Parse the CLI's JSON in PowerShell instead. The published AVM also only emits identity when `managedIdentities` is nonempty, despite its Entra-extension description; explicitly set `systemAssigned: true`.

Repair only these already-approved intentions: enable the existing VM system identity using an identity-only ARM operation, update the named tools extension, then create the two scoped roles and managed guest initialization command that were skipped. Do not replay VM creation, pass a password from the laptop, update OS profile, redeploy Bastion or alter the saved secret. Shared tools/access modules make both first deployment and password-free repair reproducible. A repair-specific what-if guard rejects VM/network/Bastion/credential writes. Validate the repair and proceed within the existing ten-create approval's unchanged resources/role intent.

- [x] Repair CLI/authentication, Bicep builds and provider validation
- [x] Repair template has no password parameter and no VM/NIC/disk/Bastion/vault resource write
- [x] Explicit VM identity, role scopes, guest bootstrap and existing entry-point tests
- [x] Structured repair preview: three creates (approved roles/guest command), one tools-extension modification, zero deletions
- [x] PowerShell parsing and Windows-safe Azure CLI JSON parsing
- [x] Node.js, Docker and application packaging: not applicable

## No-VPN access revision (preparation, 2026-12-02)

The user cannot use a VPN and asked to proceed with a browser-only path. Laptop private DNS is not a deployment prerequisite. Prepare and validate the following revised access scope; the design form was unanswered because the user was unavailable, so no cloud changes are inferred from it. Obtain a fresh go after its what-if, explicitly including the Entra browser RDP preview and scoped roles.

- Use the planned Windows jumpbox itself for in-VNet bootstrap; no extra runner, VPN, subnet or storage account.
- Create it with a fresh one-time bootstrap password in a secure ARM parameter, never stored locally or in outputs. The vault's saved password is not read from the laptop or replaced.
- Enable the VM system-assigned identity and AADLoginForWindows extension. Grant that identity Secrets User only on the existing `jumpbox-admin-password` secret, not the whole vault.
- A managed guest Run Command waits for tools and the role, verifies private DNS resolves to 10.41.2.4, retrieves that one saved password privately, and sets the new VM's local `advadmin` account to it. Tokens/passwords remain in guest memory and are never logged. Failure must fail deployment.
- Deploy Bastion Basic and grant the verified operator VM Administrator Login at this VM only. Browser RDP with Entra is **public preview**; user tenant membership, Conditional Access and device registration policy still apply. No tenant-wide consent or role is added.
- Keep CSE tool installation and the existing private NSG design. Retain the saved Key Vault secret, Disabled public access and existing network resources unchanged.
- Use an access-only entry point and explicit initial-create guard to avoid accidentally resetting an existing VM on retries. Verify guest command exit state, private secret access, local account setup and Entra join readiness via ARM/guest checks; a real browser sign-in remains a human gate.
- Costs: the already-planned Bastion Basic and allocated Windows VM/disk begin billing after deployment. No separate runner cost.

Access-only validation recipe: Azure CLI + Bicep; no local Key Vault data-plane call.

- [x] All no-VPN access checks pass
  - [x] Compile full, network and access-only templates; parse all PowerShell
  - [x] Guest bootstrap tests: DNS fail-closed, private saved-password use/redaction, bounded authorization retry/failure
  - [x] Wrapper/what-if tests: exclusive scope, initial-create guard, secure parameter, exact two role scopes and no vault writes
  - [x] Provider validation and structured resource-group what-if
  - [x] Node.js, Docker and application packaging: not applicable

References: [Bastion Entra browser authentication (RDP preview)](https://learn.microsoft.com/en-us/azure/bastion/bastion-entra-id-authentication), [Windows Entra sign-in prerequisites](https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-windows), [managed guest Run Command](https://learn.microsoft.com/en-us/azure/virtual-machines/windows/run-command-managed), [Run Command 2025-04-01 properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.compute/2025-04-01/virtualmachines/runcommands), [individual-secret RBAC scopes](https://learn.microsoft.com/en-us/azure/key-vault/general/rbac-guide). The Run Command resource has no matching AVM; it uses the documented native resource with `treatFailureAsDeploymentFailure: true`.

## Approved private vault design (2026-12-02)

The user requested implementation and selected Key Vault Private Link plus private DNS. This supersedes the earlier networking-only exclusion of a vault private endpoint, not the policy boundary.

- Add `pe-advmcp-kv` in existing `snet-dbx-pe`, targeting only the existing demo vault's `vault` group. Reuse the subnet NSG; no public IP, VPN, runner, new identity or broader access grant.
- Add `privatelink.vaultcore.azure.net` with registration-disabled links to both hub and spoke, plus a private endpoint DNS zone group. Preserve the existing Databricks private DNS zone and its planned links.
- Retain Disabled public access, RBAC and the existing password. Update the full-phase template so it no longer requests public access. Do not read/rotate the password while deploying network connectivity.
- Include these resources in the credential-free continuation, then validate/what-if and obtain a fresh go before deployment. Both existing NAT Gateways and spoke subnets remain references, not redeployments.
- Verify endpoint approval, exact vault/subnet target, DNS zone group/A-record/IP agreement, links and unchanged Disabled public access using ARM reads.
- The operator still needs authorized private routing and DNS to retrieve the saved password. Test for the actual endpoint IP and HTTPS path before a full-phase secret read. Do not infer guest/data-plane success from ARM readiness or bypass the policy through another channel.
- Keep Bastion/jumpbox and Phase 2+ deferred until their gates are satisfied. Private endpoint hourly/data-processing and DNS charges are additional to existing NAT charges.

Private Link validation recipe: Azure CLI + Bicep, credential-free resource-group continuation.

- [x] All Private Link validation checks pass
  - [x] CLI/authentication, both Bicep builds, group provider validation and structured what-if
  - [x] PowerShell parsing, secret-free continuation tests, exact-IP client DNS guard and private-only vault regression tests
  - [x] Static role/policy review: no new data roles or vault settings writes in the continuation
  - [x] Node.js, Docker and application packaging: not applicable (infrastructure only)

## Earlier networking-only scope (superseded by approved Private Link design above)

The user confirmed that policy blocks Key Vault access and requested a way to make progress while IT resolves approved connectivity. Prepare and validate a **networking-only** continuation; no new deployment is authorized until its what-if is reviewed and a fresh go is received.

- Reuse the network module for NSGs, hub subnets, peering and Databricks private DNS links. Reference existing spoke and NAT Gateways instead of reapplying provider-managed/default settings on their public IPs and compute subnets.
- Omit Bastion and the jumpbox. Preserve all deployed resources in incremental mode; do not delete any existing resource.
- Do not deploy, modify, read secrets from, or change permissions on Key Vault. Preserve its policy-enforced Disabled public access and saved password. Do not retry enabling public access.
- Use a separate resource-group-scoped entry point referencing the existing monitoring workspace, with no credential parameters. The full Phase 1 entry point remains gated.
- Validate both full and networking-only templates and add tests proving the networking path has no Key Vault/secret calls. Verify only the selected networking scope and report the remaining Phase 1 gates explicitly.
- A future IT-approved private endpoint with private DNS and authorized private connectivity is a possible design, not an approved fallback. Do not create it or proceed to Phase 2 as part of this continuation.

Continuation validation recipe: Azure CLI + existing Bicep modules; the full azd entry point is not used for this subset.

- [x] All networking-only validation checks pass
  - [x] Core validation: CLI, authentication, both Bicep builds, group-scoped provider validation and what-if
  - [x] Isolation regression tests: no secret calls, no vault/VM deployment, Bastion deferred, safe what-if scope
  - [x] Docker / Node.js runtime checks: not applicable (infrastructure only)
  - [x] Policy review: no modification to Key Vault or policy; provider preflight for selected network scope

## Target

- Subscription: `ME-MngEnvMCAP657782-devensmith-1` (`82c65f50-9b41-45fe-b9f5-7539278c0f28`)
- Tenant: `90c138d3-4b61-4f68-8edd-6af0424b2569`
- Region: East US (`eastus`)
- Prefix: `advmcp`
- Resource group: `rg-advmcp-demo`, plus the Databricks managed resource group
- Tags: retain the exact `demo` value used by the checked-in templates and lifecycle checks, and set `owner` to the supplied value on taggable resources. Do not retag an existing environment.
- Inputs: use the user-supplied publisher address and two demo UPNs at execution time; do not put them in committed parameters. Pin the subscription on ARM commands. Use an isolated, tenant-verified profile for directory commands that rely on the current account and a separate one for demo-user logins.

## Deployment recipe

This is a new, infrastructure-only azd project. Use `azure.yaml`, modular Bicep with `main.bicepparam`, and PowerShell 7 postprovision hooks scoped to the approved phase. Add the official MCP SDK Python test client and smoke tests as their phases start. Prefer Microsoft Graph Bicep for app objects if validation confirms support; otherwise use idempotent PowerShell 7/Azure CLI or Microsoft Graph. Neither `azd up` nor a hook should run later phases implicitly.

Planned workspace layout: `infra/` for Bicep, `policies/` for APIM XML, `scripts/` for PowerShell, `tests/` for demo verification, and `docs/` for the [spec](../docs/private-mcp-demo-copilot-prompt.md), audit trail, architecture and runbook. Generate phase artifacts only after plan approval; no provisioning commands are part of the Phase 0 scaffold.

## Phase 1 implementation

- Approval: Phase 1 preparation, both NAT Gateways and the revised Private Link scope were approved. Networking/Private Link is deployed; only password-dependent/guest work remains blocked as recorded below. Phase 2 is not approved.
- Infrastructure: subscription-scoped entry point creates only `rg-advmcp-demo`; resource modules run inside it. No Databricks workspace, APIM service, Entra app, or later-phase hooks.
- Address spaces: hub `10.40.0.0/16` (APIM `.0.0/24`, jumpbox `.1.0/24`, Bastion `.2.0/26`); spoke `10.41.0.0/16` (host `.0.0/24`, container `.1.0/24`, private endpoints `.2.0/24`). Bidirectional peering has no gateway transit or forwarded traffic.
- Jumpbox: `Standard_E2as_v4`, Windows Server 2022 Gen2 image `20348.5773.261025`, Standard SSD 128 GiB, private IP `10.40.1.4`. Bastion Basic is the sole inbound RDP source. Verify a real browser session manually after automated checks.
- Explicit egress: Standard NAT on the jumpbox subnet, separate Standard NAT shared by the delegated Databricks host/container subnets. No jumpbox public IP and no new public Databricks ingress.
- Databricks NSG: create and attach it now; service-owned rules are installed through subnet delegation when the workspace is deployed in Phase 2. Never edit those managed rules as customer rules.
- Key Vault: Standard, RBAC, seven-day soft-delete retention with purge protection, password only, Secrets User for the operator. Both policy and Bicep disable public access. Private Link and `privatelink.vaultcore.azure.net` links to hub/spoke are now the approved access design. The continuation creates network resources only; its verifier reads vault control-plane state but never a secret. Password is never an output or saved in local environment configuration.
- Monitoring: workspace-based App Insights, Log Analytics 30-day retention and 1 GB/day cap, Bastion audit and Key Vault audit/metrics, managed VM boot diagnostics.
- Gates: the wrapper defaults to what-if; deploy requires `-Mode Deploy -Approve`. azd preprovision rejects unapproved direct provisioning; postprovision verifies only Phase 1. Neither a hook nor `azd up` advances later phases.
- Validation: Bicep compile/type-check, PowerShell parse and guard tests, installer-command length check, target-scoped ARM provider validation and what-if. Capture sanitized results in the build log, not passwords or tokens.

### Module and documentation references

The official AVM pattern index had no matching single-workspace Databricks/Bastion foundation pattern. Use pinned [AVM resource modules](https://azure.github.io/Azure-Verified-Modules/indexes/bicep/bicep-resource-modules/): virtual-network `0.10.2`, network-security-group `0.5.3`, nat-gateway `2.1.1`, private-dns-zone `0.8.1`, bastion-host `0.8.2`, virtual-machine `0.23.0`, key-vault/vault `0.15.0`, user-assigned-identity `0.6.0`, operational-insights/workspace `0.16.2`, and insights/component `0.8.0`. NSG `0.5.3` uses the latest API supported by the installed Bicep type catalog; `0.5.4` needs newer types. AVM telemetry is disabled. A small native Key Vault secret resource keeps the password in a secure parameter instead of an ordinary array.

- [APIM classic VNet NSG requirements](https://learn.microsoft.com/en-us/azure/api-management/virtual-network-reference)
- [Bastion NSG requirements](https://learn.microsoft.com/en-us/azure/bastion/bastion-nsg)
- [Databricks VNet injection, delegation, egress and managed NSG rules](https://learn.microsoft.com/en-us/azure/databricks/security/network/classic/vnet-inject)
- [VNet/subnet API properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.network/2025-05-01/virtualnetworks/subnets)
- [VM API properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.compute/2025-04-01/virtualmachines)
- [Key Vault API properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.keyvault/vaults)
- [Key Vault Private Link prerequisites and approval](https://learn.microsoft.com/en-us/azure/key-vault/general/private-link-service)
- [Key Vault private client routing and DNS diagnostics](https://learn.microsoft.com/en-us/azure/key-vault/general/private-link-diagnostics)
- [Private endpoint API properties](https://learn.microsoft.com/en-us/azure/templates/microsoft.network/2025-05-01/privateendpoints); pinned AVM private-endpoint `0.12.2`
- [Windows Custom Script Extension](https://learn.microsoft.com/en-us/azure/virtual-machines/extensions/custom-script-windows)
- [azd environment handling](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/manage-environment-variables)

## Validation checklist

- [ ] All validation checks pass (initial preflight passed; live provisioning/access checks are now blocked)
  - [x] AZD installation
  - [x] Schema validation
  - [x] Environment setup
  - [x] Authentication check
  - [x] Subscription/location check
  - [x] Aspire pre-provisioning checks: not applicable (infrastructure only)
  - [x] Provision preview
  - [x] Build verification, including PowerShell and guard tests
  - [x] Docker build context validation: not applicable
  - [x] Package validation: not applicable (no application services)
  - [x] Azure Policy validation
  - [x] Aspire post-provisioning checks: not applicable
  - [x] Node.js runtime check: not applicable (no Node.js app or container)

## Role Assignment Verification

- Phase 7 preparation: no Azure/Entra role, app, consent or network change. Proposed Unity Catalog grants are only EXECUTE on the one new function for the two confirmed users, plus CAN_RUN on the one new Genie. No schema/table/finance/security-map grant is broadened. Privileged writes require the recorded setup operator and jumpbox/private DNS; the public client performs only known read-only tests. A/B finance denial is asserted from actual SQL permission state, not inferred from names or any generic failure.

- Phase 6: no new role/identity/consent or authorization entries. Workspace provider authorizations and all writable network/storage/encryption parameters/tags are preserved; the exact live what-if has only the PNA delta. Existing operator rights cover workspace update, tagged demo warehouse stop and existing-VM actions; user A needs only its existing Databricks access for the local guest proof. No laptop bearer is sent to ARM or the VM. Native managed-group resources are not declared.

- Phase 5: only the existing `id-advmcp-apim` UAMI is attached to the new service. No Azure/Entra role assignment, new identity or permission/consent change. Its federated assertion authenticates the gateway application; the Databricks token remains delegated to each caller. Existing App Insights local ingestion supports the referenced logger without a new monitoring role. The exact preview has no changes to identity, Graph, networking, DNS or Key Vault resources.

- Phase 4: verified the compiled Graph modules contain only the two app registrations, their service principals, the gateway's FIC and the two exact delegated consent grants. No Azure/Entra role assignment, application permission, secret or certificate is created. The UAMI is a federated credential, not a Databricks data principal; Unity Catalog continues to use the delegated user. Consent uses service-principal object IDs, not application/client IDs.

- Status: Verified in code.
- The operator receives Key Vault Secrets User only at the demo vault, for retrieving the jumpbox password. The verified operator has subscription control-plane permissions including role assignment and vault/secret resource writes.
- `id-advmcp-apim` is unused until later phases and intentionally receives no Key Vault or data-plane role. Its future federation is not an Azure RBAC grant.
- No shared backend identity, Entra app, or tenant-wide consent is created in Phase 1.
- Live no-VPN access roles verified: VM identity `f9af654b-781b-4d79-819d-c09b9aea5ba9` has Secrets User only on `jumpbox-admin-password`; the approved operator has Administrator Login at `vm-advmcp-jump`. Neither role grants tenant-wide privileges.

## 7. Validation Proof

### Phase 6 refreshed completion preflight (December 7)

- Requested after the Local fallback and Phase9 handoff. Current exact demo subscription/tenant/operator verified; workspace/endpoints/NSG/DNS control-plane checks pass. No non-demo compute is active. Actual expected user-A public SCIM Me baseline returns **HTTP200**, with the correct principal and no bearer export.
- Refreshed `Invoke-Phase6.ps1 -Mode Plan` passes native build/provider validation and strict structured what-if: **0 Create / 1 Modify / 0 Delete / 40 Ignore**, sole delta `properties.publicNetworkAccess: Enabled -> Disabled`; NSG mode remains NoAzureDatabricksRules. Snapshot digest remains `b7f71213ac6597f33ddf16a9f477b8f6f8c09ee47f987eae4b980e50f77a7350`.
- Required shared AZCLI helper reports **OVERALL PASS** for CLI/auth/build/validate/what-if. Its pretty counters include property lines; the strict structured resource preview is authoritative. Its generated `infra\phase6.json` was removed safely.
- Focused Phase6 plus dependent Phase2/5 guard suites pass. All changed Phase6 PowerShell parses; standalone compiled template writes only the one workspace, no role/identity/network/APIM objects. No Docker/Azure Node.js runtime/new resource capacity applies.
- The proven saved-null environment restoration fix was applied to the Phase6 compute wrapper, main wrapper and staged private-login script; unset variables are removed rather than restored empty. A running-original VM must now also pass actual power-state read-back before completion; no unchecked running fast path remains.
- Current preflight VM state is **PowerState/deallocated**; no VM start, compute stop, workspace mutation, guest token/profile transfer or browser action occurred during validation. No Phase6 state exists.
- The fresh approval form described the exact lockdown, demo-only compute stop, temporary existing jumpbox and required user-A private/browser proof. The user was unavailable to answer; no post-preview go is fabricated. Await that fresh go before Apply; expiry remains deferred and Phase8/native OAuth settings are unchanged. Static scope/test review completed at `2026-12-07T22:41:17.2119324Z`.

### Phase 8 client/discovery preparation (2026-12-07)

- Live Plan completed at `2026-12-07T17:07:00.0055747Z` using only the isolated existing operator profile. Subscription `82c65f50-9b41-45fe-b9f5-7539278c0f28`, tenant `90c138d3-4b61-4f68-8edd-6af0424b2569`, existing East US group. GETs confirm v2 gateway scope, all three original preauthorized clients, native public-client `http://localhost` redirect and workspace public access Enabled. No Entra write.
- `az bicep build --file .\infra\phase8.bicep --outfile .\.azure\advmcp\phase8-template.json --only-show-errors` passes. `Test-Phase8Local.ps1 -TemplatePath ...` and affected `Test-Phase5Local.ps1` pass. The latter preserves caller validation, per-user cache/lifetime, MI-backed OBO, backend TLS and streaming/privacy guards.
- `Invoke-Phase8.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` passes native provider validation and strict structured what-if: **5 Create, 1 Modify, 0 Delete, 41 Ignore**. Creates are metadata API, root/wildcard GET operations, static policy and zero-capture diagnostic. The sole Modify is existing `dbx-mcp/policies/policy`; normalized core comparison permits only the discovery variable and four WWW-Authenticate values.
- Provider XML export adds expression escaping and preserves encoded attribute newlines. Initial raw string comparison correctly stopped; a targeted comparison identified only those representation differences. New export normalization and its regression preserve exact expression text under XML attribute whitespace rules without changing OBO source. Protected baseline digest is `84880b0fd14193b556538bddfb61e8273c34e8acdf244852975c5f2ec9ef2e45`; reviewed source hash is `8527a99f892e513d45954fb67ae92e3fde4bd7ebdaacde6e06953e9b298228c6`.
- All **five** focused Python cases pass in the verified x64 environment: exact resource/issuer/scope/bearer method, per-endpoint challenge, public discovery/OIDC/negative paths, environment validation before any credential/network/report operation and stdin-only clipboard token handling with no token output. Both new Python files pass Pylance syntax. No full editor type-check success is claimed for its previously documented interpreter limitation.
- VS Code `1.149.0` ARM64, Node `26.13.0`, npm `11.15.0` measured. Public npm metadata confirms Inspector `2.17.0` engine `^22.23.4 || ^24.22.1 || >=26.12.1`. No Inspector package or other dependency was installed; no analyst gateway token was requested/exported/copied. Normal isolated operator CLI authentication supports the control-plane reads.
- No RBAC, Entra app/grant/redirect, network, Databricks/data, APIM service/SKU/backend or existing diagnostic change is in the template. Child API resources do not support resource tags; parent demo/owner tags are preserved by the no-service-write scope. Optional clients are excluded. Node.js Azure deployment/Docker/new VM quota checks are not applicable.
- Required AZCLI core helper ran against `phase8.bicep` and its explicit prefix parameter file: **OVERALL PASS** for CLI/auth/build/validate/what-if. Its pretty-text counters include property-diff lines; the strict structured resource preview above remains the authoritative **5 Create / 1 Modify / 0 Delete / 41 Ignore**. Its generated `infra\phase8.json` was safely removed.
- Azure MCP policy lookup used the explicit demo tenant/subscription/group and returned eight inherited baseline/governance/Defender assignments. Existing deny/audit/deploy assignments were not modified or exempted. Provider validation passed for this exact child-resource change; no broader claim about unrelated resource compliance is made. Static compiled resource types are only APIs/operations/policies/diagnostics; no role or identity resource is added.
- The azure-validate workflow completed through **UpdateStatus** at `2026-12-07T17:37:47.8525901Z`. All preparation checks pass; plan is **Validated (preparation only)**. No Phase 8 Apply, discovery HTTP success, VS Code native sign-in or Inspector login is claimed. Historical Phase 7 proofs are untouched; expiry and Phase 6 remain deferred. Await fresh live go after this exact preview.

### Phase 7 preparation and hybrid execution gates (2026-12-04)

- Timestamp `2026-12-04T21:56:33.5932605Z`. All **15** Python unit/SDK regressions pass, dependency consistency passes, and PowerShell approval/parser/SQL-scope checks pass. Four new Python files pass Pylance syntax; the selected old editor environment's unresolved imports remain documented, not a claimed full type-check pass.
- The live SDK discovers original SQL/functions/Genie contracts. A's read-only SQL aggregate matches West/12,500/3,305,949.12; finance count20 works; real denial shape SQLSTATE42501 inside MCP-success envelope is captured and tested.
- `test_config_once.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` passes against the current workspace: no matching function/space, exact initial-create/caller-safe source/narrow grants, and live APIM privacy/configuration fingerprint. `Stage-Phase7JumpboxTests.ps1 -Mode Plan` confirms the eleven-file allowlist/public configuration. No write/staging or user-profile/token copy was performed.
- MSAL `1.39.0` is pinned and installed only in the working x64 environment after a missing-dependency check. Actual device-code method signatures were measured. Legacy direct/gateway identity fixtures still pass after neutralizing the shared expected-user error wording.
- The initial live read-only A/B device-code test could not proceed: no user-A authorization completed. It returned `authorization_pending`, `passed=false`, users empty. This is a human-authentication gate, not evidence that the actual SQL/MCP path failed or passed for B. A fresh device-code prompt is needed when the user is available.
- Code requires all actual A/B, finance, async completion, genuine negative tokens, config-once final hash, private support boundary, telemetry and VM-restoration receipts before functional completion. Expiry is genuine/held in memory, not forged; deferral is explicit partial/exit2.
- No new function/Genie, broad grant, VM start/staging, APIM edit or Phase 6 change. Workspace public access remains Enabled as the user requested. No new Azure infrastructure/package runtime beyond isolated MSAL; existing SQL/Genie/VM usage is billable after execution approval.
- Approved continuation: fresh live config-once/staging Plans pass; nine focused Python tests and PowerShell approval/parser/SQL guards pass. The current nonce-bound public package is staged and file-based guest verification confirms exactly twelve files, private workspace DNS `10.41.2.5` and guest Python `3.14.3`. Original VM power is **running**, not the earlier deallocated state. No private support or new-content success is inferred before guest-local sign-ins and actual receipts. Expiry remains deferred.
- Final non-expiry execution proof (`2026-12-05T00:33:56.9750256Z`): actual guest receipts, both users' original/new MCP discovery/calls, finance asymmetry, store counts10 by caller region, same-user private support equality, no-token/wrong-audience 401/Bearer, final unchanged-APIM Verify, A22/B23 clean status/path traces and original-running VM restoration all pass. Config-once state is complete. Strict full aggregation rejects deferred expiry as intended; no full phase-completion artifact exists. Public access remains Enabled, Phase 6 untouched.

### Phase 6 preserved lockdown validation (2026-12-04)

- Timestamp `2026-12-04T19:33:03.9637591Z`. `.\scripts\Invoke-Phase6.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` passed full non-mutating preflight, actual user-A public HTTP 200 baseline, native Bicep compilation, live provider validation and structured what-if.
- Exact preview: **0 Create, 1 Modify, 0 Delete, 40 Ignore**. Only `properties.publicNetworkAccess: Enabled -> Disabled` on the existing workspace. `requiredNsgRules` remains unchanged; no endpoint/DNS/NSG/managed-group/APIM/identity/role/data write. Initial read-only `resourceTags` NoEffect noise was rejected and eliminated from PUT input rather than ignored.
- The fresh context matches existing completed Phase 5/OBO proof. Both private endpoints/connection groups, live DNS record/NIC agreement, hub/spoke zone links and NSG ports pass control-plane verification with no guest/VM action.
- The saved demo warehouse was observed RUNNING; no non-demo warehouses/classic clusters/pools were active. The plan explicitly proposes stopping only the saved/tagged demo warehouse under fresh approval, then verifying all compute stopped before the update. Plan did not stop/start any compute.
- `Test-Phase6Local.ps1` passed preservation/order-stable fingerprint/drift rejection, one-property preview, public/private mode gates, stale/wrong-principal proof rejection and no guest bearer argument. Directly affected `Test-Phase2Local.ps1` and `Test-Phase5Local.ps1` pass; all changed/new PowerShell files parse.
- Static identity/scope review passed: only one existing workspace resource in Bicep, no new grants/roles or network/resources. Both old public-enabled verification defaults remain guarded; explicit private flags are required after lockdown.
- The guest test intentionally requires local interactive user-A auth and records only nonce/principal digest/status/IP/method/path/time. Windows protected parameters were not selected because their argument materialization could expose a bearer to guest process telemetry. No token relay, private-key helper, secret file/store or new Run Command resource.
- Actual public denial, private authenticated 200, gateway after lockdown and browser UI are post-approval gates, **not yet passed/claimed**. No Phase 6 state exists and public access is still Enabled. The existing VM remains deallocated. No Node.js/Docker/package/runtime changes or new recurring resources.

### Phase 5 live provider validation and what-if (2026-12-04)

- Timestamp: `2026-12-04T17:46:12.5303049Z`. The actual publisher contact was supplied and saved only in the ignored `advmcp` azd environment; no contact value appears in tracked configuration or this log.
- `.\scripts\Invoke-Phase5.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` passed: fresh Phase 3/4 gates and Graph configuration, exact existing UAMI/group/subnet, APIM absence/global-name availability, warning-free build, live resource-group provider validation and structured what-if.
- Exact preview: **16 Create, 0 Modify, 0 Delete, 40 Ignore**, all creates at the approved `apim-advmcp-demo` service/child IDs. Classic Developer/capacity one, External, only the existing UAMI and exact existing subnet; no customer-owned public IP. Detailed preview and real parameters remain ignored under `.azure\advmcp`.
- `.\tests\Test-Phase5Local.ps1 -TemplatePath .\.azure\advmcp\phase5-template.json` and all **six** SDK/identity/result fixtures passed again after the real Plan. Existing parser/Pylance checks remain applicable; no code or dependency change was needed for this input.
- Static identity/permission review passed: no new role/consent/identity or network/Key Vault/Databricks resource changes. The template creates only the APIM service, six named values, pinned backend, one HTTPS HTTP API, three wildcard methods, streaming-safe policy, existing-resource logger and two zero-body/header diagnostics.
- APIM runtime policy execution, MI assertion/OBO, real user-A gateway MCP and live telemetry/streaming remain untested until provisioning. No deployment state exists and no APIM has been created. Await a fresh **Phase 5 go** after reviewing the incremental service cost/time.

### Phase 5 local validation and input gate (2026-12-04)

- `az bicep build --file .\infra\phase5.bicep --outfile .\.azure\advmcp\phase5-template.json --only-show-errors` passed without warnings. No publisher parameter value was invented for this compilation.
- `.\tests\Test-Phase5Local.ps1 -TemplatePath .\.azure\advmcp\phase5-template.json` passed: approval/publisher rejection, unbuffered/non-redirecting forwarding, no sensitive traces/MCP-body access, caller preservation before MI, per-user expiry-bounded cache, exact caller audiences and the sixteen-create boundary. All new PowerShell parses.
- Six existing/new official-SDK tests pass with the verified x64 Gate A environment. Pylance checks the generalized identity guard's six compatible callers and the new gateway client's syntax; direct Gate A remains strictly Databricks by default.
- Read-only Azure inventory confirms no APIM, exact unused/nondelegated subnet and NSG/Storage endpoint, existing monitoring, registered stable provider and available proposed global name. Existing App Insights local ingestion authentication is enabled and public ingestion Enabled, so the existing instrumentation-key logger contract requires no new role or monitoring change; no key value was logged.
- azure-validate workflow started after `Ready for Validation`, loaded the plan/checklist and reached `AddValidationSteps`. The actual `Invoke-Phase5.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` reverified all Phase 4 Graph settings and then **stopped with the expected missing-publisher input error**, before provider validation, what-if or deployment.
- **Not passed/not claimed:** live APIM provider/policy validation, structured what-if, deployment, actual network/MI/OBO/MCP/streaming or telemetry runtime. Do not mark Phase 5 Validated or invoke deployment until the actual contact is supplied and the remaining checks pass. No Phase 5 state exists.

### Phase 4 Graph preparation (2026-12-04)

- Timestamp: `2026-12-04T16:44:24.4755998Z`. `az bicep build --file .\infra\phase4.bicep --outfile .\.azure\advmcp\phase4-template.json --only-show-errors` passed using Bicep `0.46.1` and pinned native Graph extension `v1.0:1.0.0`, without code/type/linter warnings.
- `.\scripts\Invoke-Phase4.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` passed twice after the user's role activation. Each invocation performed GET-only Graph/ARM inventory, compilation and `az deployment group validate --validation-level Template`. Result **ReadyForApproval**, no blockers; ignored exact plan/parameters/template saved for review. Template validation is not a Graph permission/write simulation.
- The fresh directory-role response contains Global Administrator, so the supported consent-role check passes. The earlier Global Reader/Fabric/Purview-only response did not authorize Apply. Default-user app creation is allowed. No agent role assignment/PIM activation, added Graph permission to Azure CLI or alternate deployment identity was used.
- Both app display names, both immutable unique names and matching enterprise-app names are absent. Existing Databricks SP `631465fc-1257-498d-936a-66cb3378ccc4` exposes enabled `user_impersonation` scope ID `739272be-e143-11e8-9f32-f2801f1b9fd1`. Existing APIM UAMI principal/client IDs and exact tagged group/tenant match.
- `.\tests\Test-Phase4Local.ps1 -TemplatePath .\.azure\advmcp\phase4-template.json` passed: fresh approval, read-only Graph paths, pagination rejection, real Gate A, active-role rejection/acceptance, exact FIC principal/audience, v2/delegated-only app permissions, scoped consent and compiled-resource isolation. Every new PowerShell file parses.
- Static role review passed. The templates add no directory/Azure roles and no application permission; only the two specified delegated `AllPrincipals` grants. Graph API v1.0 resource/schema and Microsoft managed-identity federation/VS Code client documentation were checked before implementation.
- Azure policy assignment inventory at the target RG including inherited scopes returned zero visible assignments. Existing Key Vault policy behavior is not inferred away or changed. The tenant app-creation policy was read; no network/storage/data-plane Azure resource is created or modified.
- Graph Bicep explicitly does **not** support ARM what-if. The Graph-only recipe substitutes the explicit GET-only inventory/compiled change plan and Template-level validation rather than running the generic ARM helper's unsupported what-if step or treating an empty preview as approval evidence.
- Node.js runtime, Docker and application packaging are not applicable: only Bicep/PowerShell identity configuration is involved.
- No Phase 4 deployment state exists, no app/SP/FIC/consent has been created, and the shared/default Azure CLI tenant/subscription remains unchanged. Actual directory writes/read-back and APIM MI assertion/OBO runtime remain untested. Await a fresh **go** for Phase 4 only.

### Phase 3 operator login and live Plan (2026-12-03)

- The retried browser login completed successfully in ignored `.azure\operator-azure`, with the exact demo tenant/subscription selected there and user authentication confirmed. The shared/default CLI tenant/subscription is unchanged; neither analyst is substituted for the setup operator.
- The first authenticated Plan reached both SCIM user lookups, each returning `totalResults: 0` without a `Resources` property. The script previously accessed that optional property unconditionally. `Get-Phase3UserPlan` now accepts that verified empty shape while explicitly rejecting mismatched counts, unexpected principals, ambiguous responses, inactive users and admins.
- Focused regression tests cover missing `Resources` for zero matches, an existing active user with omitted groups, malformed one-result responses, mismatched principal and admin rejection. `Test-Phase3Local.ps1`, parsing of the changed scripts and whitespace checks pass.
- The actual `Invoke-Phase3.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` now succeeds through Databricks CLI Azure-user auth, workspace/metastore inventory, warehouse/catalog/Genie collision checks and both supplied user lookups. The full plan was saved to ignored `.azure\advmcp\phase3-plan.json` and reviewed without copying UPNs into committed files.
- Exact saved scope: one new `advmcp-demo-sql` warehouse, Small/serverless, min/max one cluster, 10-minute auto-stop; fourteen SQL statements generating 50,000 sales rows; twelve scoped grants; two workspace user additions; one Retail Sales Assistant Genie space over three sales tables. A maps to West/finance allowed; B maps to East/no finance. Setup operator remains distinct.
- A subsequent Databricks CLI GET confirms only the existing Serverless Starter Warehouse, still **STOPPED**. No Apply, SQL execution, user/grant mutation, warehouse start, Genie creation or Gate A request occurred.
- Plan success establishes CLI authentication and current inventory, not live SQL/runtime semantics or user-specific data isolation. Gate A still requires a separate interactive user-A profile and actual initialize/list/call after Apply. Apply requires a fresh post-plan go and incurs serverless charges.

### Phase 3 local preparation and blockers (2026-12-03)

- The user confirmed everything works in Databricks and requested Phase 3. Phase 2's browser/preview gate is accepted as user-reported.
- The two demo UPNs are absent from ignored azd configuration. The input form could not be answered because the user was unavailable; no identities or grants were invented. Running the real Plan wrapper fails explicitly with `Missing DEMO_USER_A_UPN ... No Phase 3 changes allowed`, before a Databricks mutation.
- Databricks CLI `1.30.0` local install was checksum verified after a real missing-command failure. Its Azure CLI auth attempted the wrong default user and failed with `AADSTS50020`; even explicit workspace/config isolation did not fix the tenant-selected default. Source/behavior confirmed that CLI Azure auth is not equivalent to our subscription-scoped token GETs. The wrapper now requires the correct user context in an isolated Azure profile and never switches/logout the shared one.
- An independent explicitly subscription-scoped Entra REST GET succeeded: only the existing **Serverless Starter Warehouse**, Small/serverless, auto-stop 10, state **STOPPED** was returned. Separate GET inventory established `adv_mcp_demo` catalog and Retail Sales Assistant Genie space are absent. No warehouse was started and these independent reads do not constitute a successful CLI-auth live Plan.
- The SQL file splits into **14** statements. The deterministic generator's region distribution was checked locally: **12,500 each**, total **50,000**. This checks generator math, not executed Databricks row counts or SQL runtime support.
- `Test-Phase3Local.ps1` passed. It covers distinct real UPN validation, Apply approval, API/initial-create boundaries, no B finance/security/write grants, filter-before-load, explicit session checks in both functions, INLINE results, and HTTP-200/SQL-FAILED rejection. Every PowerShell script parses.
- The default configured Python was ARM and its cryptography source build failed. Using the already-installed x64 interpreter and ignored Gate A venv resolved the dependency issue with binary wheels. SDK transport/session signatures were inspected before use; no Pylance-specific diagnostic or editor-interpreter claim is inferred.
- Four Python unittest cases pass using the real official SDK with `httpx.MockTransport`: identity/audience/tenant/expiry rejection, redaction, real initialize/initialized/list/call sequencing, and HTTP 401 evidence without alternative auth or token/user leakage. Python compilation and `pip check` pass. Tests are local fixtures, **not** Databricks handshake or real-user proof.
- The default Gate A route remains the specification's schema route. The documented suffix is available only through an explicit separately approved flag; no automatic auth/endpoint fallback is implemented.
- No Phase 3 SQL, catalog, user, grant, Genie, warehouse, metastore, preview, Azure policy or later-phase resource change has been applied. Do not mark the live Plan/Apply/Gate A validated until the actual inputs, isolated sign-in and post-plan go are obtained.

### Phase 2 endpoint repair (2026-12-03)

- Live workspace and UI/API endpoint Succeeded; browser-auth endpoint Failed with the exact concurrent-workspace-update error. All previous group deployments had reached terminal states before repair.
- Both main/repair Bicep entry points compile without code/type/linter warnings. Focused tests confirm compiled endpoint loop `copy.mode: serial`, `batchSize: 1`, retained endpoint families and auth-only repair module. The repair guard rejects workspace/NSG/UI-endpoint writes and wider/wrong endpoint targets.
- Shared Azure CLI core helper: **OVERALL: PASS** including group provider validation/what-if. Structured repair preview: **1 Create, 1 NoChange, 39 Ignore, 0 Modify, 0 Delete**. The failed endpoint's configuration is unchanged; retrying its declared resource retries provisioning, then adds its missing DNS zone group.
- No extra RBAC grants, workspace setting changes, policy exceptions, data, compute or later-phase resource is included. This targeted repair completes the already-approved Phase 2 resources and does not replay the workspace.

### Phase 2 preparation (2026-12-03)

- The user confirmed Bastion works; Phase 1's user access gate is accepted. Same enabled subscription and tenant confirmed; provider `Microsoft.Databricks` Registered with East US and stable API `2024-05-01` supported.
- Phase 2 Bicep compiles without code/type/linter warnings. All PowerShell scripts parse. Focused Phase 2 tests pass for Premium/SCC/staged public state, endpoint-family/target isolation, exact NSG scope/ports, out-of-group/modify/delete rejection, deployment approval, absent/wrong metastore assignment, scoped Entra-token GET and redacted HTTP denial. Guest DNS rejects public answers before HTTPS. Existing Phase 1 guard tests still pass.
- Azure CLI shared validation helper reports **OVERALL: PASS** including target authentication, group provider validation and what-if. Its human-readable line counts include nested properties; structured resource counts are authoritative.
- Structured `phase2-whatif.json`: **5 Create, 1 Modify, 0 Delete, 33 Ignore**. Creates: `dbw-advmcp-demo`, both `pe-advmcp-dbx-ui` / `pe-advmcp-dbx-auth`, and their `databricks` DNS zone groups. Only modification: add `3306` to `AllowComputePrivateLink.properties.destinationPortRanges`. The exact delta was inspected; source, destination, priority and all existing ports remain unchanged.
- The service-created managed group/storage and managed compute NSG rules are provider consequences not fully expanded by what-if. The designated managed group does not yet exist. No manual write to provider-managed resources is planned.
- Both existing compute subnets are private, delegated, NSG-associated and NAT-attached. Databricks private DNS A-record set is empty (no conflicting browser-authentication record); both links already exist. East US private endpoints 1/65,536, NICs 4/65,536; need two endpoints/NICs.
- Effective ARM permissions returned `actions: ["*"]`, `notActions: []`. The same three visible policy assignments were reviewed; selected-scope provider validation reported no policy denial. Policy may still affect service-created resources at runtime.
- No new customer RBAC role assignment, Key Vault call, secret/token parameter, dependency install, compute start or resource deployment is part of preparation. Phase 2 uses the official pinned workspace AVM rather than an untested latest-API rewrite.
- Metastore assignment, workspace Managed MCP Servers preview, actual private DNS/HTTPS, browser SSO and later Gate A bearer-token/tool compatibility **cannot be confirmed until the workspace exists**. Verification stops on missing/unauthorized metastore rather than auto-assigning one; preview/browser confirmation remains explicit.

```powershell
az bicep build --file .\infra\phase2.bicep --outfile .\.azure\phase2-template.json
pwsh -NoProfile -File .\tests\Test-Phase2Local.ps1 -TemplatePath .\.azure\phase2-template.json
.\scripts\Invoke-Phase2.ps1
```

Core helper also ran with `-Scope group -ResourceGroup rg-advmcp-demo -Template .\infra\phase2.bicep -Parameters .\infra\phase2.bicepparam -Subscription <target>`. No application/Node.js/Docker/package build applies to this infrastructure-only scope. A fresh post-what-if deployment go remains required.

The post-what-if approval form could not be answered because the user was unavailable; no approval was inferred and no Phase 2 resource was deployed. The designated managed group still does not exist. The shared Phase 1 network module also compiled successfully after its directly related 3306 rule update. Generated templates are disposable; the ignored `phase2-whatif.json` is retained as validation evidence, not permission to deploy.

### Targeted access repair validation (2026-12-03 UTC)

- Live checks found the initial VM and Bastion Succeeded, Entra extension Succeeded, and the tools extension Failed on the quoted `azure-cli` JMESPath key. The new roles/guest command were absent.
- Identity-only `az vm identity assign` enabled the already-approved system identity without any OS-profile/password patch; a fresh ARM read confirmed SystemAssigned persisted.
- The installer now obtains `az version --output json` and parses the key in PowerShell. The exact local Windows invocation passed, reporting CLI `2.94.0`.
- Initial and repair access templates plus full/network templates compile without code/type/linter warnings. New and existing focused tests pass. The updated CSE command upper bound is **7,440 < 8,191** characters.
- The explicit AVM identity input is regression-tested. Initial-create guards remain intact. Password-free repair tests reject VM/Bastion/network writes and restrict updates to the named tools extension / initialization command plus the same approved roles.
- Shared Azure CLI core helper: **OVERALL: PASS**. Structured repair what-if: **3 Create, 1 Modify, 0 Delete, 30 Ignore**; the sole modification is `install-jumpbox-tools`, and creates are the two scoped roles plus `initialize-saved-credential`. Text helper line counts include nested properties, not just resources.
- Verification now passes its non-secret guest script through a temporary file (`--scripts @file`) to avoid Windows command-line quote loss; the file is removed in `finally`.
- No new bootstrap password, local saved-secret read, VM recreation, Bastion reprovisioning or vault setting change is part of the repair.

### No-VPN access-only revision (2026-12-02)

- Full, network and access templates compile without code/type/linter warnings; all PowerShell parses pass. Existing local regressions and new `Test-NoVpnAccess.ps1` pass.
- Guest tests prove that public DNS stops before IMDS/secret requests, private retrieval sets the local account to the saved value without output/persistence, initial authorization retries are bounded, and continued denial fails without a success marker or local account change.
- Template tests confirm a secure bootstrap parameter, system identity/Entra login enabled, one exact-secret reader grant to the VM's principal output, and a synchronous/failure-propagating managed Run Command. No vault/secret resource is created or rewritten.
- Wrapper tests cover mutually exclusive scope flags, required deployment approval, refusal to bootstrap an existing VM, and restriction to operator VM-scoped Admin Login and VM single-secret Secrets User. What-if omits principalType and the unresolved new VM identity; these are asserted from compiled wiring and must be checked live after deployment. Known operator principal, role IDs and exact scopes are checked in the preview.
- The target tenant operator is discovered using the explicitly scoped ARM token; no directory default is switched. Role IDs were confirmed using subscription-scoped role-definition reads. Saved-secret ARM metadata exists/enabled; its value was not read.
- Private Link readiness was rechecked through ARM only. The wrapper does **not** run the laptop private-client check for access-only deployment. The existing vault/password/network remain untouched.
- Shared Azure CLI core validation reported `OVERALL: PASS`. Structured `phase1-access-whatif.json` is **10 Create, 0 Modify, 0 Delete, 24 Ignore**: Windows VM, NIC, AADLogin and tool extensions, managed credential-initialization command, two narrowly scoped role assignments, Bastion Basic, its Standard public IP and audit diagnostics. The managed OS disk is created as part of the VM.
- The one-time password is generated in process memory for validation, passed through a secure parameter, and redacted in saved what-if; it was not written to azd configuration. East US EASv4 quota remains available (2 needed; last read 0/50 family and 0/100 regional).
- Preview feature, tenant device-registration/Conditional Access, actual guest execution and real browser login are **not** validated by ARM preflight. The design/preview approval form was unanswered because the user was unavailable; preparation continued only. Deployment awaits a fresh go for the exact ten-create scope, preview and two role grants.
- The post-what-if deployment form was also unanswered; no access resources/roles were deployed. A final read-only `az network bastion list` probe hit a missing optional CLI extension/prompt EOF. Bastion verification now uses its documented ARM GET instead, avoiding an unnecessary CLI extension install. Generic ARM inventory confirms Bastion is absent; the code/template validation results are unaffected.

```powershell
az bicep build --file .\infra\phase1-access.bicep --outfile .\.azure\phase1-access-template.json
pwsh -NoProfile -File .\tests\Test-NoVpnAccess.ps1 -TemplatePath .\.azure\phase1-access-template.json
.\scripts\Invoke-Phase1.ps1 -AccessOnly
```

### Key Vault Private Link revision (2026-12-02)

- Both entry points compile with no code/type/linter warnings; all PowerShell scripts parse. Local tests pass for exact private-IP DNS enforcement (reject empty/public/wrong/mixed answers), secret-free continuation, private endpoint `vault` group/subnet/DNS wiring, and Disabled/default-deny/no-bypass full-phase vault settings. The existing extension-size and approval/scope regression checks still pass.
- Azure CLI validation helper reported `OVERALL: PASS`, including group provider validation and what-if. The resource-level JSON preview is authoritative: **15 Create, 0 Modify, 0 Delete, 10 Ignore, 4 NoChange**. Human-readable helper counts can also count nested property lines.
- The previous ten networking creates remain; five more are the vault DNS zone, two VNet links, private endpoint and DNS zone group. All are in `rg-advmcp-demo`. NIC and A-record provisioning are service-managed consequences of the endpoint/zone group.
- No vault configuration or secret resource write is present in the continuation, and no secret was read. The full template now explicitly keeps public access Disabled with `defaultAction: Deny`, `bypass: None`; it is not the selected deployment entry point.
- No new RBAC role is supplied. The operator's existing permissions support network deployment and private endpoint connection approval; service approval is verified after deployment, not assumed.
- East US private endpoints and NICs each show usage 0 / limit 65,536, with one endpoint/NIC planned. Existing resource group, workspace, spoke, NAT Gateways and vault are confirmed.
- Azure Policy assignment reads returned the same three visible assignments. The user's confirmed public-access policy remains honored, irrespective of whether the enforcing assignment is exposed by those reads.
- Validation uses the same two Bicep build commands and local test command listed below, plus `.\scripts\Invoke-Phase1.ps1 -NetworkingOnly` and the shared Azure CLI helper with `-Template .\infra\phase1-network.bicep -Parameters .\infra\phase1-network.bicepparam -Scope group -ResourceGroup rg-advmcp-demo -Subscription <target>`.
- Network/private-link deployment awaits a fresh go for this revised 15-create preview. Operator data-plane and guest/browser checks remain separate, not validated by these results.
- The post-what-if target/approval form could not be answered because the user was unavailable. No deployment approval was inferred; no new Azure resource or secret read was made. Implementation/validation are complete; the deployment todo remains explicitly blocked on that go.

### Networking-only continuation (2026-12-02)

- Target subscription, tenant, East US resource group and existing azd environment rechecked. Only the spoke VNet exists; no new resources were provisioned in this continuation.
- The user confirmed the vault is blocked by organizational policy. Networking-only execution neither calls Key Vault nor changes that policy, public access, permissions or the saved password. The full Phase 1 path remains blocked and must not be used to retry public access.
- Both Bicep entry points compile with no code/type/linter warnings. All PowerShell scripts parse. Local tests pass for networking-only execution without token inspection, password operations, secret reads or provisioning; credential rejection on the full path remains unchanged.
- Tests also cover rejection of vault/Bastion writes, unresolved writes, resource deletions and out-of-group writes. The networking-only entry point has no credential parameters or vault/VM resources and explicitly defers Bastion; the full entry point retains its original defaults.
- The Azure CLI validation helper reported `OVERALL: PASS`, including group provider validation and what-if. Its human-readable line counts include nested properties; authoritative **resource** counts below come from the wrapper's structured JSON, not those text counts.
- Final `phase1-network-whatif.json`: **10 Create, 0 Modify, 0 Delete, 10 Ignore, 4 NoChange**. Creates: APIM NSG, hub VNet and three subnets, both peering directions, Databricks private DNS zone and both VNet links. All writes are in the demo resource group.
- Existing spoke and NAT Gateways are references rather than redeployments. An earlier preview showed avoidable diffs in provider-managed NAT/PIP defaults and compute-subnet endpoint policy; the final template no longer reapplies those resources.
- Static RBAC review: no new role assignments are supplied. Existing identity/vault/workspace are not deployed by this subset. No Node.js, Docker, application service or package changes apply.
- A fresh control-plane read confirms the vault is still public-access Disabled with RBAC enabled. No data-plane secret read was attempted.
- Deployment is **not approved yet** for this revised subset. Obtain a fresh go after reviewing this preview. Phase 1 remains incomplete until IT-approved vault connectivity, jumpbox/Bastion, tools/outbound tests and interactive RDP are verified.

```powershell
az bicep build --file .\infra\main.bicep --outfile .\.azure\phase1-template.json
az bicep build --file .\infra\phase1-network.bicep --outfile .\.azure\phase1-network-template.json
pwsh -NoProfile -File .\tests\Test-Phase1Local.ps1 -TemplatePath .\.azure\phase1-template.json -NetworkTemplatePath .\.azure\phase1-network-template.json
.\scripts\Invoke-Phase1.ps1 -NetworkingOnly
```

### Historical full Phase 1 pre-deployment proof

- Azure context rechecked on 2026-12-02: enabled target subscription and tenant match; ARM permissions are `actions: ["*"]`, `notActions: []`. The default CLI account was not switched.
- Bicep build completed without code/type errors or linter warnings. The CLI's newer-version notice is informational.
- Every PowerShell script parsed; local tests passed for explicit subscription pinning, tenant/state/input rejection, provisioning approval gates, CLI failure propagation and generated-password requirements.
- The compiled Custom Script command has a conservative upper bound of **7,364 characters**, below the Windows **8,191-character** limit.
- Azure MCP validated `azure.yaml` against the stable schema. `azd package --no-prompt` succeeded with no application services; `azd provision --preview --no-prompt --environment advmcp` succeeded without invoking provisioning hooks.
- Scoped ARM what-if succeeded: **36 Create, 0 Modify, 0 Delete**, all beneath `rg-advmcp-demo`. The full local result is ignored; the build log records sanitized evidence. Three subscription policy assignments were reviewed, and provider preflight returned no policy denial.
- East US compute: regional cores 0/100, EASv4 family 0/50; one `Standard_E2as_v4` needs two cores and has no reported SKU restriction. The exact x64 Gen2 Windows image resolves.
- East US networking: VNets 0/1000 (need 2), Standard IPv4 public IPs 0/1000 (need 3), NSGs 0/5000 (need 5), NAT Gateways 0/500 (need 2). Quota is not a capacity reservation.
- Ignored azd configuration contains only non-secret inputs. The jumpbox password is not persisted locally, committed, or emitted as an output.
- No Node.js runtime, Dockerfile, application build, or Aspire project exists in this infrastructure-only phase.
- Initial pre-deployment proof: `az group exists --name rg-advmcp-demo --subscription <target>` was `false` before the approved first attempt. This is historical evidence, superseded by the partial deployment state below. Guest installers, live diagnostics and interactive Bastion RDP remain unverified.

Commands used:

```powershell
az bicep build --file .\infra\main.bicep --outfile .\.azure\phase1-template.json
pwsh -NoProfile -File .\tests\Test-Phase1Local.ps1 -TemplatePath .\.azure\phase1-template.json
.\scripts\Invoke-Phase1.ps1 -Mode WhatIf
azd provision --preview --no-prompt --environment advmcp
azd package --no-prompt
git -c core.whitespace=cr-at-eol diff --check
```

The azd preview was run with the same tenant-verified operator ID and a fresh, disposable password in process-only environment variables. No credential appears in the saved what-if. The generated template is a temporary validation artifact and can be rebuilt with the first command.

## Current deployment state

- **Phase 2 infrastructure is deployed and verified.** `dbw-advmcp-demo` is Premium/Succeeded, workspace ID `7405604969099787`, URL `https://adb-7405604969099787.7.azuredatabricks.net/`. SCC/no-public-compute-IP is true, VNet/subnet injection matches, workspace public access remains Enabled and required NSG rules are NoAzureDatabricksRules.
- Initial concurrent endpoint creation failed only for browser auth. The serialized repair `advmcp-phase2-endpoint-repair` is Succeeded, timestamp `2026-12-03T20:25:32.142706Z`, correlation ID `e1167d9a-5195-419a-a171-55850a773041`. No workspace setting, UI endpoint or NSG was reapplied by repair.
- Both endpoint connections are Approved/Succeeded. Workspace DNS resolves to **10.41.2.5**; `eastus.pl-auth` / `eastus-c3.pl-auth` resolve to **10.41.2.6** / **10.41.2.7**. Endpoint NIC/zone-group/live A-record agreement and jumpbox private DNS/HTTPS probes passed.
- The operator's read-only Unity Catalog assignment check succeeded for this workspace: metastore **28edc895-8d9a-4bdc-8e12-c84094199675**. No metastore was created/assigned manually, no new customer workspace RBAC role is present, and no compute was started.
- Service-created `rg-advmcp-dbx-managed` reports this exact workspace as `managedBy`. Key Vault remains public-access Disabled/RBAC true; no group deployment remains Running.
- **Phase 2 human/admin gates accepted:** the user confirmed everything works in Databricks and requested Phase 3 on 2026-12-03. Record browser/preview availability as user-confirmed. Actual Entra-user MCP handshake/tool acceptance remains Phase 3 Gate A, not proved by the metastore REST call.
- Phase 3's isolated operator login and live read-only Plan now pass; both supplied analyst UPNs are saved in ignored configuration and neither is in this workspace yet. The plan was reviewed and no Apply was run. The existing starter warehouse is still stopped; no Phase 3 data, grants, warehouse, compute, APIM, Entra app or Phase 6 lockdown was applied. A fresh go is required before billable Apply.

### Phase 1 foundation (retained)

- **Networking and Key Vault Private Link succeeded; full Phase 1 is not complete.** Approved deployment `advmcp-phase1-network-only` reports Succeeded, timestamp `2026-12-02T23:04:26.814793Z`, correlation ID `cd4a47f7-88f0-4e39-9aac-090d0135fac5`. Wrapper deployment plus verification elapsed **8m 03.55s**.
- The hub/subnets, APIM NSG DNS correction, both peering directions and Databricks private DNS links are now live. Automated checks passed for private subnets, Databricks delegation, NAT attachments, peering flags, DNS links and Bastion-only RDP NSG access.
- `pe-advmcp-kv` is Succeeded and Approved, targets the exact existing vault's `vault` group in `snet-dbx-pe`, and uses service-managed NIC `nic-advmcp-kv-pe` at **10.41.2.4**. Its `privatelink.vaultcore.azure.net` A record matches, the DNS zone group is ready, and both registration-disabled VNet links are complete.
- The vault remains `publicNetworkAccess: Disabled` with RBAC true. Existing Secrets User assignment at the vault is confirmed. No new role, vault-setting change, password read or password rotation was performed.
- `Test-KeyVaultPrivateLink.ps1 -CheckClientAccess` passed ARM checks but failed local DNS on this unconnected laptop. That failure is expected, **not a laptop prerequisite**. The access-only revision will perform private secret retrieval inside the new jumpbox instead; no VPN/separate runner is needed.
- **Bastion and jumpbox are now deployed and automated checks pass.** The initial access attempt required a tools/identity repair; `advmcp-phase1-access-repair-only` is Succeeded (ARM timestamp `2026-12-03T00:39:16.969583Z`, correlation ID `ec26e2bc-53c7-4df1-8e94-95bce27c4b1a`). No VM recreation, laptop secret read, vault-secret update or network exposure change was used.
- `vm-advmcp-jump` is Running at private IP `10.40.1.4` with no public IP, and `bas-advmcp-demo` is Basic/Succeeded. The system identity persists, AADLogin and tool extensions report Succeeded, and the managed initialization command reports Succeeded/exit 0 with redacted success output. The guest marker confirms private vault use without changing its saved secret.
- Guest checks confirm `AzureAdJoined: YES`, `DeviceAuthStatus: SUCCESS`, the target tenant, RDP listening, outbound Entra/ARM HTTPS, PowerShell `7.6.10`, Azure CLI `2.94.0`, Python `3.14.3`, Databricks CLI `1.29.0` and Edge `158.0.4370.45`. These are measured guest results, not just ARM readiness.
- The VM was found deallocated during a later verification attempt and was started for the final successful checks; no auto-shutdown schedule was found in the demo group. Its deallocation cause was not inferred. No group deployment remains Running.
- The VM-created OS disk's required tags were merged without replacing other tags. The subscription-policy-owned `MDE.Windows` extension is Succeeded; verification excludes only that exact extension from application-tag requirements and leaves its configuration untouched.
- **Phase 1 human access gate accepted:** on 2026-12-03 the user confirmed Bastion is working and requested Phase 2. This is user-reported browser access; Edge was not independently observed. Databricks is now deployed as recorded above; APIM is not.
- Existing NAT Gateways/public IPs and the newly deployed private endpoint/DNS incur charges. No teardown or unapproved connection path was attempted.
- Phases 1 and 2 deployment/automated checks and user access acceptance are complete. Preserve their creation guards; do not replay them while preparing content. Phase 3 needs its real inputs, successful CLI Plan and fresh Apply go; Gate A still requires a real user-A sign-in. See the [build log](../docs/BUILD_LOG.md) for resource IDs, portal links and sanitized output.

## Build and verification sequence

| Phase | Deliverable and exit evidence | Planning window |
| --- | --- | --- |
| 0 | Scope, RBAC, Entra readiness, tooling, region/SKU, costs, and provider registration disposition | No resource deployment |
| 1 | Hub and spoke, DNS, NSGs, identity, Key Vault, Bastion, Windows jumpbox and diagnostics. Verify private RDP, tool installation and outbound connectivity. | 15-35 min |
| 2 | Premium VNet-injected Databricks, private endpoints, public network access still enabled. Verify private DNS, metastore assignment and MCP preview. | 15-35 min |
| 3 | Serverless warehouse, synthetic data, Genie, row filter, UC functions and video-demo user grants. **Gate A:** live direct Entra-user MCP handshake, discovery and tool calls before APIM spend. | 20-45 min |
| 4 | Entra apps, delegated consent and managed identity federation. Validate signed caller claims and the OBO contract, with credentials redacted. | 5-15 min plus admin availability |
| 5 | Classic Developer APIM, external VNet mode, one wildcard HTTP API, private backend, unbuffered streaming and body-free diagnostics. Smoke-test OBO before lockdown. | 30-60 min; can take longer |
| 6 | Disable workspace public access and prove laptop direct access fails while jumpbox REST and browser SSO work. | 10-25 min |
| 7 | Prove two-user data isolation, configure-once, direct/gateway parity, correct 401 challenge, and body/token-free telemetry. | Test window after lockdown |
| 8 | VS Code and MCP Inspector; ask before optional integrations. | Client validation |
| 9 | Demo runbook, as-built diagram, cost-stop and confirmation-gated teardown scripts. | Documentation and rehearsal |

These are planning estimates, not measured durations or guarantees. Validate or run a targeted what-if for each deployment, review scope and costs, then wait for a fresh `go`. Record IDs, URLs, and sanitized results in the [build log](../docs/BUILD_LOG.md). Do not apply a fallback that changes the design without approval.

## Open decisions and stop conditions

- **Explicit outbound access (approved 2026-12-02):** Use a Standard NAT Gateway on the hub jumpbox subnet for installers and Entra, and a separate one on the Databricks spoke host/container subnets per VNet injection guidance. NAT is outbound only; the jumpbox gets no public IP, and the workspace ingress lockdown stays as specified. The two gateways add approximately $66/month before public IPs and data processing. No need to add a customer-owned APIM public IP unless validation shows a requirement.
- **Simplified Private Link:** Keep the requested topology for this one-workspace demo, subject to private UI/API and browser SSO verification. The browser authentication endpoint is limited to one per region per private DNS zone; the dedicated authentication workspace/transit pattern remains appropriate for production lifecycle isolation.
- **Workspace MCP versus Unity Gateway:** The specified workspace endpoints require the **Managed MCP Servers** preview and are distinct from the `/ai-gateway/mcp-services/...` routes. Microsoft Learn documents a function-name suffix for the UC endpoint, not the schema-only form in the spec. Probe the schema route during Gate A and propose full function paths if required. The wildcard gateway does not need new operations either way. The legacy workspace endpoints do not support the optional Unity Gateway rate limit; do not switch endpoint families without approval.
- **Token compatibility:** Direct Entra token acceptance for the requested workspace MCP routes is unproven. Do not equate Databricks CLI or generic REST authentication with a managed MCP tool test. If Gate A rejects the token, stop. A documented OAuth federation alternative would require a separately approved design; do not use PATs or a shared back-end service principal.
- **Consent:** Plan for an authorized Entra admin to grant the two narrowly scoped delegated permissions in Phase 4. Do not elevate tenant privileges or grant consent during Phase 0.
