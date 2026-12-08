# Build: Private Databricks MCP behind Azure API Management

You are my Azure build partner in VS Code agent mode, connected to my Azure subscription. Build, deploy and test a complete, working demo environment for the architecture below, end to end: infrastructure as code, Entra ID app registrations, Databricks configuration, the API Management gateway policy, test clients and a demo runbook. I will show this to a customer, so it must actually work, not just deploy.

## 0. My inputs (ask me for any placeholder before you start)

| Name | Value |
|---|---|
| SUBSCRIPTION_ID | `<subscription-guid>` |
| TENANT_ID | `<tenant-guid>` (a demo tenant where I can create app registrations and grant admin consent) |
| LOCATION | `eastus` |
| PREFIX | `advmcp` |
| APIM_PUBLISHER_EMAIL | `<email>` |
| DEMO_USER_A_UPN | `<upn>` ("West analyst", can see finance data) |
| DEMO_USER_B_UPN | `<upn>` ("East analyst", no finance access) |
| OWNER_TAG | `<alias>` |

## 1. What the demo must prove

MCP clients (GitHub Copilot in VS Code, Copilot Studio, Foundry agents, later claude.ai) use Azure Databricks managed MCP servers while:
1. **Databricks stays private.** Workspace public network access is Disabled. The only way in is Private Link.
2. **Each user's own access is preserved.** Databricks sees the real user, so Unity Catalog grants and row filters apply per user. No PATs, no shared service principal.
3. **Configure once.** One gateway route covers every managed MCP server (Genie spaces, UC functions, SQL, Vector Search). New Genie spaces, functions or tools added in Databricks work through the gateway with zero gateway changes.

## 2. Target architecture (don't change these decisions without asking me)

Request flow:
1. The client signs the user in to Entra ID and gets a token for the gateway API (scope `api://<gatewayAppId>/mcp.access`).
2. The client calls `https://<apim>.azure-api.net/dbx-mcp/<mcp-path>`.
3. APIM validates the token (`validate-azure-ad-token`).
4. APIM does an Entra on-behalf-of (OBO) exchange for an Azure Databricks token for the same user (resource `2ff814a6-3304-4ab8-85cb-cd0e6f879c1d`). The gateway app's credential is a federated identity credential backed by APIM's user-assigned managed identity, so there is no client secret. The Databricks token is cached per user `oid` for 45 minutes.
5. APIM replaces the Authorization header and forwards to `https://<workspace-host>/api/2.0/mcp/<mcp-path>` over the workspace's private endpoint, streaming the response (`buffer-response="false"`).
6. Databricks managed MCP runs the tool, and Unity Catalog enforces that user's permissions.

Components:
- **Hub VNet:** `snet-apim` (APIM), `snet-jumpbox`, `AzureBastionSubnet`.
- **Spoke VNet (Databricks):** host and container subnets delegated to `Microsoft.Databricks/workspaces`, plus `snet-dbx-pe` for private endpoints. Peered to the hub.
- **Azure Databricks:** Premium, VNet-injected, secure cluster connectivity (no public IP), Unity Catalog enabled. Private Link with a `databricks_ui_api` private endpoint and a `browser_authentication` private endpoint. Use the simplified deployment pattern (one `databricks_ui_api` endpoint in the workspace VNet serving front-end and back-end). The customer uses the standard transit-VNet pattern in production; tell me if you think the demo needs it too.
- **Private DNS:** `privatelink.azuredatabricks.net`, linked to both hub and spoke, so APIM and the jumpbox resolve the workspace URL to the private IP.
- **API Management:** Developer tier (classic), VNet-injected in **external** mode in `snet-apim`. The gateway endpoint is public so I can demo from my laptop and Copilot Studio; backend calls go through the VNet. Add a Standard SKU public IP with a DNS label if required. Attach the user-assigned managed identity and an App Insights logger. Note in the README that production would use Premium or Premium v2, with internal mode plus Application Gateway WAF if needed.
- **Do not use** the Azure AI Gateway preview resource (`Microsoft.ApiManagement/aigateways`) or APIM's per-endpoint "Expose an existing MCP server" feature. AI Gateway can't do per-user OBO to backends today, and per-endpoint registration breaks requirement 3. Use a wildcard HTTP API instead.
- **Entra ID:** a gateway app registration (the API and the OBO confidential client), a demo public client app, and a federated identity credential to APIM's managed identity.
- **Jumpbox:** a Windows VM in the hub with Edge, Azure CLI, Databricks CLI and Python 3.11+, reached through Azure Bastion (Basic). It's used to manage Databricks after lockdown and to run the direct-vs-gateway support test. Generate the admin password and store it in Key Vault.
- **Observability:** Log Analytics and Application Insights. APIM diagnostics log 0 bytes of request and response body, because body logging breaks streaming and could capture data. Log the caller's `oid`, MCP path and status code. Never log tokens.
- **Key Vault** (RBAC mode), for the jumpbox password only.

## 3. How to work

- Use your Azure tools (GitHub Copilot for Azure / Azure MCP) for best practices, schema lookups and deployment. Before writing each module, confirm current API versions and property names on Microsoft Learn. Don't rely on memory for these in particular:
  - `Microsoft.Databricks/workspaces`: `publicNetworkAccess`, `requiredNsgRules`, custom VNet parameters
  - APIM VNet injection subnet and NSG requirements
  - `validate-azure-ad-token` and `authentication-managed-identity`
  - the Databricks managed MCP URL paths
- **Infrastructure as code:** Bicep modules plus `main.bicepparam`, wrapped as an `azd` project (`azure.yaml`) with postprovision hooks. Create Entra objects with the Microsoft Graph Bicep extension if it works in my environment; otherwise use idempotent Azure CLI scripts.
- **Scripts:** PowerShell 7 (I'm on Windows). Write the MCP test client in Python with the official MCP SDK (streamable HTTP client).
- **Work phase by phase.** For each phase:
  1. Explain what you'll create.
  2. Run `what-if` or validation, then wait for my "go".
  3. Deploy and verify.
  4. Append the results to `docs/BUILD_LOG.md`: resource names, IDs, URLs and test output.
- If you lose context, re-read this prompt and the build log.
- Put everything in one resource group, `rg-<PREFIX>-demo`, plus the Databricks managed RG. Tag every resource with the exact `demo` value used by the checked-in templates and lifecycle checks, and `owner=<OWNER_TAG>`. Do not retag an existing environment. Never touch anything outside these.
- Keep secrets out of the repo and out of chat output. Add the azd environment folder to `.gitignore`.
- If a step fails, show the error, diagnose it from the docs and propose a fix. Don't silently change the architecture.

## 4. Phases

### Phase 0: Preflight (no deployments)
- Confirm the `az` login, subscription and tenant.
- Confirm my Azure RBAC: Owner, or Contributor plus User Access Administrator.
- Confirm my Entra rights to create app registrations and federated credentials and to grant admin consent.
- Register these resource providers:
  - Microsoft.Databricks
  - Microsoft.ApiManagement
  - Microsoft.Network
  - Microsoft.Compute
  - Microsoft.KeyVault
  - Microsoft.Insights
  - Microsoft.OperationalInsights
  - Microsoft.ManagedIdentity
- In LOCATION, check that Databricks serverless SQL, Genie, managed MCP and APIM Developer tier are available, and that there's VM quota for the jumpbox.
- Make sure the Azure Databricks first-party service principal exists in the tenant: run `az ad sp show --id 2ff814a6-3304-4ab8-85cb-cd0e6f879c1d` and create it if it's missing.
- Check that these tools are installed: azd, Bicep, Databricks CLI, Python, PowerShell 7.
- Output:
  - the repo scaffold and a plan
  - expected deployment times (APIM Developer with VNet injection can take 30 to 60 minutes)
  - the main cost drivers
  - any blockers

### Phase 1: Foundation
Create:
- the resource group, Log Analytics, App Insights and Key Vault
- the user-assigned managed identity `id-<PREFIX>-apim`
- the hub and spoke VNets, their subnets and VNet peering
- NSGs: APIM rules per the official APIM VNet requirements, and Databricks subnet rules per the Databricks requirements
- the `privatelink.azuredatabricks.net` private DNS zone, linked to both VNets
- Bastion, and the jumpbox with its tools installed through the Custom Script Extension

### Phase 2: Databricks workspace
- Create a Premium workspace, VNet-injected into the spoke with no public IP.
- Set `publicNetworkAccess = Enabled` for now; we lock it down in Phase 6 after the content is configured. Set `requiredNsgRules` to whatever that state needs.
- Create the `databricks_ui_api` and `browser_authentication` private endpoints with DNS zone groups.
- Confirm Unity Catalog is enabled and a metastore is assigned. If not, stop and tell me what an account admin needs to do.
- Check whether managed MCP servers or Genie need a workspace preview turned on. If it's a UI-only toggle, give me the exact steps.

### Phase 3: Databricks content and users
Run these from my machine with the Databricks CLI, using Azure CLI auth.
- **SQL warehouse:** serverless, small, auto-stop after 10 minutes.
- **Catalog and data:** catalog `adv_mcp_demo` with schemas `sales`, `finance` and `security`. Generate about 50k rows of synthetic retail data in SQL:
  - `sales.stores`
  - `sales.brands`
  - `sales.sales_daily` (regions West, East, Central and South)
  - `finance.brand_margin`
- **Row filter:** on `sales.sales_daily`, driven by the mapping table `adv_mcp_demo.security.user_region (user_email, region)`. User A maps to West and user B to East.
- **UC functions** in `adv_mcp_demo.sales`: `top_brands_by_region(region STRING, n INT)` and `sales_summary(region STRING)`.
- **Genie space:** "Retail Sales Assistant" over the sales tables, using the warehouse. Use the API if one is available; otherwise give me the UI steps. Record the space ID.
- **Users and grants:** add both demo users to the workspace and give them:
  - workspace access
  - CAN USE on the warehouse
  - CAN RUN on the Genie space
  - USE CATALOG, USE SCHEMA and SELECT on `sales`
  - EXECUTE on the functions

  User A also gets SELECT on `finance`; user B does not.
- **Gate A (day-1 test; the whole design depends on it):** sign in as user A using a separate `AZURE_CONFIG_DIR` so my own login isn't affected. Get an Entra token for Azure Databricks with `az account get-access-token --resource 2ff814a6-3304-4ab8-85cb-cd0e6f879c1d`. Call the managed MCP endpoints directly for both the functions server and the Genie space: `initialize`, `tools/list`, and one `tools/call`. If Databricks rejects Entra user tokens on managed MCP, STOP and report exactly what came back.

### Phase 4: Entra ID
- **App `<PREFIX>-dbx-mcp-gateway`:**
  - identifier URI `api://<appId>`, delegated scope `mcp.access`, `accessTokenAcceptedVersion` = 2
  - delegated permission to AzureDatabricks `user_impersonation`, with admin consent
  - federated identity credential: issuer `https://login.microsoftonline.com/<TENANT_ID>/v2.0`, subject = principal ID of `id-<PREFIX>-apim`, audience `api://AzureADTokenExchange`
  - pre-authorized clients: Azure CLI (`04b07795-8ddb-461a-bbee-02f9e1bf7b46`), the demo client app, and VS Code (look up its current client ID)
- **App `<PREFIX>-dbx-mcp-client`:** a public client (device code plus an `http://localhost` redirect) with delegated `mcp.access`, admin-consented.

### Phase 5: API Management
- Developer tier in external VNet mode in `snet-apim`, with the user-assigned identity, an App Insights logger and diagnostics set to 0 body bytes.
- Named values: `tenant-id`, `gateway-app-id`, `demo-client-app-id`, `vscode-client-app-id`, `obo-mi-client-id`, `dbx-resource-id`.
- Backend `dbx-mcp-private`: `https://<workspace-host>/api/2.0/mcp`.
- API `dbx-mcp`: path `dbx-mcp`, HTTPS, no subscription required, with wildcard operations `GET /*`, `POST /*` and `DELETE /*`.
- Apply the API policy below. Check it against the current docs and fix anything that has changed. Two hard rules: never read `context.Response.Body` (it breaks streaming), and never log tokens.
- From the jumpbox, verify that the workspace host resolves to the private IP inside the hub VNet.

```xml
<policies>
  <inbound>
    <base />
    <!-- 1. Validate the caller's Entra ID token for the gateway API -->
    <validate-azure-ad-token tenant-id="{{tenant-id}}" header-name="Authorization"
        failed-validation-httpcode="401" failed-validation-error-message="Unauthorized"
        output-token-variable-name="callerJwt">
      <client-application-ids>
        <!-- One entry per allowed client app -->
        <application-id>{{demo-client-app-id}}</application-id>
        <application-id>{{vscode-client-app-id}}</application-id>
        <application-id>04b07795-8ddb-461a-bbee-02f9e1bf7b46</application-id>
      </client-application-ids>
      <audiences>
        <audience>{{gateway-app-id}}</audience>
        <audience>api://{{gateway-app-id}}</audience>
      </audiences>
      <required-claims>
        <claim name="scp" match="any" separator=" ">
          <value>mcp.access</value>
        </claim>
      </required-claims>
    </validate-azure-ad-token>

    <!-- 2. Per-user Databricks token: cache first, then on-behalf-of exchange -->
    <set-variable name="userOid" value="@(((Jwt)context.Variables["callerJwt"]).Claims.GetValueOrDefault("oid", ""))" />
    <cache-lookup-value key="@("dbx-obo-" + (string)context.Variables["userOid"])" variable-name="dbxToken" />
    <choose>
      <when condition="@(!context.Variables.ContainsKey("dbxToken"))">
        <!-- APIM's managed identity signs the gateway app in (federated credential, no secret) -->
        <authentication-managed-identity resource="api://AzureADTokenExchange"
            client-id="{{obo-mi-client-id}}" output-token-variable-name="ficAssertion" />
        <send-request mode="new" response-variable-name="oboResponse" timeout="20" ignore-error="false">
          <set-url>https://login.microsoftonline.com/{{tenant-id}}/oauth2/v2.0/token</set-url>
          <set-method>POST</set-method>
          <set-header name="Content-Type" exists-action="override">
            <value>application/x-www-form-urlencoded</value>
          </set-header>
          <set-body>@{
            var userToken = context.Request.Headers.GetValueOrDefault("Authorization", "").Substring("Bearer ".Length);
            return "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer"
              + "&requested_token_use=on_behalf_of"
              + "&client_id={{gateway-app-id}}"
              + "&client_assertion_type=urn%3Aietf%3Aparams%3Aoauth%3Aclient-assertion-type%3Ajwt-bearer"
              + "&client_assertion=" + (string)context.Variables["ficAssertion"]
              + "&assertion=" + userToken
              + "&scope={{dbx-resource-id}}%2F.default";
          }</set-body>
        </send-request>
        <choose>
          <when condition="@(((IResponse)context.Variables["oboResponse"]).StatusCode != 200)">
            <trace source="dbx-mcp" severity="error">
              <message>@("OBO failed: " + ((IResponse)context.Variables["oboResponse"]).Body.As<string>(preserveContent: true))</message>
            </trace>
            <return-response>
              <set-status code="401" reason="Unauthorized" />
              <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
              </set-header>
              <set-body>{"error":"token_exchange_failed"}</set-body>
            </return-response>
          </when>
        </choose>
        <set-variable name="dbxToken" value="@((string)((IResponse)context.Variables["oboResponse"]).Body.As<JObject>()["access_token"])" />
        <cache-store-value key="@("dbx-obo-" + (string)context.Variables["userOid"])"
            value="@((string)context.Variables["dbxToken"])" duration="2700" />
      </when>
    </choose>

    <!-- 3. Swap credentials and route privately -->
    <set-header name="Authorization" exists-action="override">
      <value>@("Bearer " + (string)context.Variables["dbxToken"])</value>
    </set-header>
    <set-header name="Cookie" exists-action="delete" />
    <set-backend-service backend-id="dbx-mcp-private" />
    <trace source="dbx-mcp" severity="information">
      <message>@("MCP " + context.Request.Method + " " + context.Request.Url.Path)</message>
      <metadata name="userOid" value="@((string)context.Variables["userOid"])" />
    </trace>
  </inbound>
  <backend>
    <!-- Stream responses (SSE). Never buffer or read the body. -->
    <forward-request timeout="240" buffer-response="false" />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
```

### Phase 6: Lock down Databricks
- Set `publicNetworkAccess = Disabled` and `requiredNsgRules = NoAzureDatabricksRules`.
- Prove the lockdown:
  - a direct call from my laptop to the workspace now fails
  - the same call from the jumpbox succeeds
  - the Databricks UI works from the jumpbox browser over Private Link

### Phase 7: End-to-end tests (save as scripts in `tests/`)
- **`test_gateway.py` (requirement 2):** sign in with device code as user A, then as user B. Through APIM, call `initialize`, `tools/list` and `tools/call` on:
  - `/dbx-mcp/functions/adv_mcp_demo/sales`
  - `/dbx-mcp/genie/<space_id>`
  - `/dbx-mcp/sql`

  Print the results side by side. User A sees only West and user B only East. User B is denied on `finance.brand_margin`; user A is allowed.
- **`test_config_once.ps1` (requirement 3):** from the jumpbox, add a new UC function `store_count_by_region()` and create a second Genie space, "Store Performance". Then, with no APIM change, show that both appear and work through the gateway.
- **`test_support_boundary.ps1`:** make the same MCP call as the same user, once directly from the jumpbox and once through APIM, and show the results are identical. This is how Databricks support can reproduce any issue without the gateway.
- **Negative tests:** each of these returns 401 with a `WWW-Authenticate` header:
  - no token
  - a token with the wrong audience
  - an expired token
- Check that App Insights shows per-user calls with no bodies and no tokens.

### Phase 8: Client experiences
- **VS Code:** create a `.vscode/mcp.json` that connects GitHub Copilot in VS Code to the gateway's Genie and functions endpoints.
  - Preferred: Entra sign-in driven by MCP OAuth protected resource metadata. Serve `/.well-known/oauth-protected-resource` from APIM, per MCP authorization spec 2025-06-18 or later. Point it at `https://login.microsoftonline.com/<TENANT_ID>/v2.0` with scope `api://<appId>/mcp.access`. On 401, return `WWW-Authenticate: Bearer resource_metadata="..."`.
  - Fallback: a prompted bearer-token header.
- **MCP Inspector:** write instructions for connecting it to the gateway.
- **Optional (ask me first):**
  - a Copilot Studio agent that uses the gateway as an MCP tool with Entra OAuth
  - a Databricks Unity Gateway QPM rate limit on the MCP service, to show layered governance
  - a claude.ai custom connector (stretch goal; Entra sign-in through the gateway is unverified)

### Phase 9: Demo runbook and teardown
- **`docs/DEMO.md`:** a 15-minute demo script with the exact commands and what to say, organized by the three requirements. Include a slide-ready section on support ownership:
  - Microsoft supports APIM, Entra ID and Private Link.
  - Databricks supports the managed MCP endpoint.
  - The support-boundary test proves the split.
- **`docs/ARCHITECTURE.md`:** a Mermaid diagram of what was actually deployed.
- **`scripts/stop-costs.ps1`:** stops the jumpbox and the warehouse.  Create the script but do not stop any services.
- **`scripts/teardown.ps1`:** deletes the resource group and both app registrations, after asking for confirmation. Create the script but do not delete any services.

## 5. Definition of done
- All Phase 7 tests pass.
- Their output is saved in `docs/BUILD_LOG.md`.
- I can run the whole demo from `docs/DEMO.md` in a fresh terminal.

Start with Phase 0.
