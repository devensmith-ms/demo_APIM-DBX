# Phase 8: VS Code and MCP Inspector

The approved Phase 8 gateway update is deployed and public discovery checks pass. **Native VS Code sign-in is currently blocked by AADSTS9010010**, described below; metadata success is not a real client sign-in pass. Phase 6 is complete: Disabled Databricks public access, authenticated public denial, same-user private HTTP200, user-confirmed workspace UI, gateway functions/completed Genie SQL and restored deallocated VM. Genuine expiry stays deferred.

**Approved fallback accepted:** the user confirmed successful functions testing in the Local chat at **12:52 PM Pacific on December 7**, then confirmed the Genie test complete at **12:53 PM**. These are user-confirmed results; raw Local-chat tool outputs were not independently captured. This acceptance does not verify native OAuth, SDK forwarding or Inspector OAuth.

## Current native sign-in blocker

Observed in VS Code on December 7, 2026:

`invalid_target / AADSTS9010010: The resource parameter provided in the request doesn't match with the requested scopes.`

MCP clients send the endpoint URL as the OAuth `resource` indicator, while this demo's existing Entra permission is `api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access`. Entra rejects that resource/scope combination before a gateway token is issued. This matches the open [VS Code issue #321249](https://github.com/microsoft/vscode/issues/321249); repeating login or changing passwords does not resolve it.

Do not change the metadata `resource` to the app ID: RFC9728 requires the exact protected endpoint URL. Do not change app identifiers, grant broader permissions, remove resource indicators through an unreviewed proxy, disable validation or add a shared backend identity to hide the failure.

Public metadata/challenges, unchanged protected MCP settings and actual delegated SDK user-A functions/completed Genie SQL all pass after deployment. **Native VS Code tool use and Inspector OAuth remain unverified.** The user explicitly selected the fastest route: [the active workspace configuration](../.vscode/mcp.json) now uses the masked prompted-bearer fallback for editor-managed/Local connections. It is not available in this Copilot SDK harness. This does not fix native OAuth or authorize an Entra redesign.

## What changes

- The existing `dbx-mcp` HTTP API keeps its three wildcard operations, caller validation, secretless OBO, private backend and streaming settings.
- One additional **metadata-only HTTP API** serves public OAuth discovery. It never forwards to Databricks and is not a per-function/Genie MCP registration.
- Four existing 401 challenges advertise endpoint-specific metadata and the gateway scope. A public discovery variable is available before inherited policies can fail.
- The new API uses the existing logger with zero captured body bytes and headers. No Entra apps, grants, redirects, secrets, networking or service tier changes are needed.

Root metadata is at:

`https://apim-advmcp-demo.azure-api.net/.well-known/oauth-protected-resource`

For example, the functions challenge points to:

`https://apim-advmcp-demo.azure-api.net/.well-known/oauth-protected-resource/dbx-mcp/functions/adv_mcp_demo/sales`

Its JSON `resource` must be the exact functions URL, not merely the gateway host or `/dbx-mcp`. Per-path metadata is generated dynamically, so adding another Genie/function does not require another gateway operation.

## Prepare, review and deploy

The initial deployment has already completed. Do not replay Plan/Apply for this existing run. Its original workflow was:

```powershell
.\scripts\Invoke-Phase8.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure
# Only after Azure validation, reviewing the exact five-Create/one-Modify preview and a fresh go:
.\scripts\Invoke-Phase8.ps1 -Mode Apply -Approve -AzureConfigDirectory .\.azure\operator-azure
.\scripts\Invoke-Phase8.ps1 -Mode Verify -AzureConfigDirectory .\.azure\operator-azure
```

Apply is initial-create-only and refuses existing/partial state. Plan/Apply compare the protected MCP configuration and allow only the public discovery variable and Bearer challenge changes in its policy. Do not replay the Phase 5 service template or overwrite/delete state to bypass a failed check.

The verifier checks public metadata, exact resources, tenant/scope, missing/malformed-token challenges and the Entra OIDC issuer. Its result explicitly says actual client sign-in is **not** proven.

The Phase 6 lockdown is now applied. Any future Phase 8 configuration check must use `-Mode Verify -PrivateWorkspace` to expect Disabled public access. It never changes that setting; initial-create Plan/Apply still require Enabled and must not be replayed. Keep the saved Local-fallback acceptance separate from configuration-only checks.

Phase 7's unchanged-APIM hash remains valid historical configure-once evidence. Phase 8 intentionally changes discovery headers after that test; do not overwrite Phase 7 receipts or expect its old whole-APIM fingerprint to equal the post-Phase-8 configuration.

## VS Code endpoint checks

[The workspace configuration](../.vscode/mcp.json) defines:

| Server | Endpoint |
|---|---|
| `advmcpFunctions` | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales` |
| `advmcpRetailGenie` | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1ef68f3b6170aadf8374f146628ac` |

1. Use the approved editor-managed prompted-token workflow below. Do not retry the currently blocked native flow or approve a guessed gateway `/authorize` URL.
2. The tenant is `90c138d3-4b61-4f68-8edd-6af0424b2569`; the required scope is `api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access`. Complete the helper's device-code sign-in as the intended demo analyst, not the setup operator.
3. Use **MCP: List Servers** for the editor-managed connection, not a server action in this SDK session. The input-based configuration is intentionally not forwarded to this session.
4. Inspect the actual tool call/result, not just a Connected label. For functions, call `adv_mcp_demo__sales__sales_summary` with region West for A or East for B. Expect 12,500 rows and revenue 3,305,949.12 / 3,304,187.14 respectively.
5. Call `adv_mcp_demo__sales__store_count_by_region` with `{}`. Expect A West/10 or B East/10. A request for another region must not expose that region's sales.
6. Ask the Retail Genie for visible sales by region. Poll its response to **completed SQL**; accepting a conversation alone is not a pass.
7. When switching users, use the relevant server/account controls and verify the returned region. Do not sign out the shared Azure CLI or reset unrelated accounts.

The already-preauthorized Microsoft VS Code client ID is `aebc6443-996d-45c2-90f0-388ff96faa56`. Do not add a client secret or dynamically register another client to work around an authentication error.

### Current Copilot harness compatibility

Checked against VS Code **1.149.0** and the December 2026 documentation:

- The current Copilot/SDK harness reads portable `.mcp.json`/Copilot user configuration directly; it does not directly read `.vscode/mcp.json`.
- The editor can **forward eligible URL-only workspace definitions**, such as [the inactive native OAuth example](../.vscode/mcp.oauth.example.json). Authentication is coordinated through the editor, but the current native flow is blocked as described above.
- `${input:...}` and `${command:...}` definitions are rejected for forwarding before resolving their values. Cached input does not make them eligible.
- Do not duplicate these definitions into global settings or add a competing workspace-root file merely to hide a forwarding/authentication problem.

### Active prompted-token fallback: editor/Local only

[The active configuration](../.vscode/mcp.json) now matches [the fallback example](../.vscode/mcp.bearer.example.json). Both contain only a masked password prompt and placeholders, never a token. The original URL-only configuration is preserved in [the inactive OAuth example](../.vscode/mcp.oauth.example.json). This fallback **cannot** be forwarded to the SDK harness.

Acquire the correct gateway token without printing it:

```powershell
& '.\.azure\gate-a-venv\Scripts\python.exe' .\tests\phase8_clients.py --copy-token --user A
# Use --user B for the other analyst.
```

Complete the device-code sign-in as that analyst. The helper validates the configured identity, v2 gateway audience and scope, and sends the token to Windows `clip.exe` through **stdin**, not process arguments, files or console output. Paste the raw token only into the intended client password input; do not include a second `Bearer` prefix. Clear the clipboard after pasting. VS Code's normal secure input storage may retain it; re-enter it when expired or switching users and verify the returned region.

After the helper reports that it copied the token:

1. Open a separate **New Chat Editor** from the Chat menu. In its harness selector, choose **Local**, not Copilot. This leaves an existing SDK conversation intact. Local was observed available in this VS Code build.
2. Open the active workspace MCP configuration and use the **Start** CodeLens above `advmcpFunctions`. Alternatively, run **MCP: List Servers** in the Local session's context and select that server. The current SDK session's list intentionally excludes input-based definitions.
3. Paste into the masked **Gateway access token** prompt and press Enter. Do not paste into the browser's native OAuth flow.
4. Start `advmcpRetailGenie`; the same input is shared by the two servers. Inspect each intended server's output to confirm discovery, then perform the endpoint checks above in the Local chat.
5. If Local sessions are unavailable in another VS Code build, report that client limitation; do not claim tool-call success from startup or switch this SDK session to a credential-bearing configuration.

Observed editor-managed connection evidence on December 7: Retail Genie discovered **2 tools at 11:50:37 Pacific**; functions discovered **3 tools at 11:52:13 Pacific** after restarting its earlier failed connection. Both showed Running. The user subsequently confirmed the functions and Genie Local-chat tests succeeded; the actual result payloads were not independently captured. These observations and user confirmations do not fix native OAuth or enable SDK forwarding.

#### If chat says the servers are not exposed

Check the harness of the conversation that received the prompt, not just the running server status. The failed **Regional sales results** and **Retail sales results** test conversations were identified in VS Code as **Copilot sessions**. The separate center-editor **Chat** tab was **Local**. In that Local tab's **Configure Tools**, both `advmcpFunctions` and `advmcpRetailGenie` were present and already checked; no tool-enablement or global settings change was needed.

Select the center-editor **Chat** tab and verify **Local** beneath its own input. Enter the test there, not in this SDK conversation's right-hand chat pane or a new Copilot session. Before sending, open that input's **Configure Tools** and search `advmcp`; both entries should be checked. If they are absent, stop and recheck the selected harness rather than changing gateway authentication.

This distinction explains unavailable tools; it is not itself a completed tool call. If the correct Local connection instead returns 401, the short-lived token may need renewal through the helper and the masked input. Do not retry native OAuth or copy a token into chat.

For user A, a focused Local-chat test prompt is:

> Use only advmcpFunctions. Call adv_mcp_demo__sales__sales_summary with region West and adv_mcp_demo__sales__store_count_by_region with no arguments. Show the actual tool results. Do not modify data or configuration.

Then test `advmcpRetailGenie` separately for visible sales by region, polling its response to completed SQL. Expect West/12,500/revenue3,305,949.12 and store count10. Keep normal tool approvals enabled. Sign-in, server startup, tool discovery and completed tool results are separate gates.

Do not paste tokens into chat, terminal history, JSON, environment files, Inspector exports or screenshots. Do not substitute a Databricks/PAT/operator token. This fallback was explicitly selected; native OAuth remains blocked.

## MCP Inspector

Package/runtime checked during preparation: **Inspector 2.17.0**, requiring Node `^22.23.4 || ^24.22.1 || >=26.12.1`; this laptop has Node **26.13.0**. Preparation does not install or start Inspector.

### Native OAuth CLI with the existing public client

The existing demo public client is `53edffaa-d522-476f-a5bb-0a50fab2f8e6`, with registered native redirect `http://localhost`. Entra ignores the port when matching localhost but requires the path to match. Use a **root** callback, not Inspector's default `/oauth/callback`:

```powershell
$env:MCP_INSPECTOR_SECRET_STORE = 'memory'
$env:MCP_INSPECTOR_PERSIST_TOKENS = 'none'
npx @modelcontextprotocol/inspector@2.17.0 --cli `
  'https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales' `
  --transport http --protocol-era legacy `
  --client-id '53edffaa-d522-476f-a5bb-0a50fab2f8e6' `
  --callback-url 'http://localhost:6276/' --method tools/list
```

Review the package-install prompt if it is not cached. Complete sign-in as the analyst. No client secret is needed. The legacy protocol era matches the managed MCP contract measured in this demo. Repeat with the Retail Genie URL to discover its query/poll tools. Inspect actual tool results using the schemas returned by the server; a successful OAuth redirect alone is not a data proof.

This is the documented static-client flow, **not an already-measured Inspector login**. A matching localhost callback avoids a redirect error but does not solve Entra's separate resource/scope mismatch: Inspector may encounter the same AADSTS9010010 because MCP requires the resource indicator. If callback, resource, scope or issuer is rejected, retain the exact sanitized error; do not change app registrations, allow other client IDs, disable local authentication or switch to another Databricks endpoint.

### Browser UI and fallback boundary

To open Inspector's graphical UI against the functions endpoint:

```powershell
$env:MCP_INSPECTOR_SECRET_STORE = 'memory'
$env:MCP_INSPECTOR_PERSIST_TOKENS = 'none'
npx @modelcontextprotocol/inspector@2.17.0 `
  --server-url 'https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales' `
  --transport http --protocol-era legacy
```

Keep its default loopback binding and local API authentication. Its per-launch browser URL contains a local API token: do not record, publish or paste that URL into chat/logs. Stop the local process after testing.

The browser OAuth callback is `<Inspector origin>/oauth/callback`, which is **not registered** on the current demo client. This phase does not add redirects. Use the CLI root-callback flow above, or explicitly use the validated gateway bearer in the UI for a temporary test. If using a header input, it is `Authorization: Bearer <token>`; **never save/export it**. Inspector documents that HTTP headers are saved as written, unlike acquired OAuth tokens, so do not save a credential-bearing catalog/config entry.

Do not use `--header "Authorization: Bearer ..."`: that puts the token in process arguments. No token files, pasted-token CLI commands, `DANGEROUSLY_OMIT_AUTH`, wildcard network binding, new tenant registrations or backend auth substitutions are part of this demo.

## References and evidence

- [MCP authorization, 2025-11-25](https://modelcontextprotocol.io/specification/2025-11-25/basic/authorization)
- [RFC9728 exact resource validation](https://www.rfc-editor.org/rfc/rfc9728.html#section-3.3)
- [Microsoft: native Entra MCP sign-in from VS Code](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-mcp-server-vscode) (App Service instructions are not deployed here)
- [VS Code formats, forwarding and input limitations](https://code.visualstudio.com/docs/agents/reference/mcp-configuration)
- [Inspector authorization](https://modelcontextprotocol.io/docs/2026-07-28/tools/inspector/authorization)
- [Inspector flags and memory-only secret store](https://modelcontextprotocol.io/docs/2026-07-28/tools/inspector/configuration)
- [Entra redirect matching](https://learn.microsoft.com/en-us/entra/identity-platform/reply-url)

Live deployment/client evidence belongs in [BUILD_LOG.md](BUILD_LOG.md). Configuration/discovery, SDK success, actual VS Code calls and actual Inspector login are distinct proofs; do not report one as another.
