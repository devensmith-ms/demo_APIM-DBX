# Deployed private Databricks MCP architecture

[Download the updated architecture overview (PNG, version 2)](architecture-overview-v2.png) or its [editable Excalidraw source](architecture-overview-v2.excalidraw). Version 2 reflects completed private-only lockdown, per-user validation and the remaining client OAuth/production caveats. The [original PNG](architecture-overview.png) is preserved as an earlier logical overview; use version 2 for the current customer handoff. The Mermaid diagram and technical details below remain the precise reference.

**As built, December 7, 2026 Pacific:** workspace public access is **Disabled**. Authenticated laptop requests receive network403 while APIM functions/completed Genie SQL pass over the private backend. Phase 6 is complete: guest-local user-A HTTP200 receipt verified, actual workspace UI user-confirmed and jumpbox restored to deallocated. Genuine expiry remains deferred. VS Code's editor-managed **Local** prompted-token fallback is user-confirmed; native OAuth/SDK forwarding is not working.

## Runtime and management boundaries

```mermaid
flowchart LR
    Analyst["Analyst A / B<br/>VS Code Local prompted gateway token"]
    SDK["Official SDK A/B tests<br/>device-code delegated gateway token"]
    Admin["Operator / analyst browser<br/>no laptop VPN"]
    Entra["Microsoft Entra ID<br/>gateway app + public client<br/>MI-backed federated credential"]

    subgraph RG["rg-advmcp-demo - East US"]
        subgraph Hub["Hub: vnet-advmcp-hub 10.40.0.0/16"]
            APIM["APIM classic Developer / External<br/>snet-apim 10.40.0.0/24<br/>one dbx-mcp wildcard HTTP API"]
            Metadata["Metadata-only HTTP API<br/>.well-known GET root + wildcard<br/>no Databricks forwarding"]
            MI["id-advmcp-apim<br/>user-assigned managed identity"]
            Bastion["bas-advmcp-demo - Basic<br/>AzureBastionSubnet 10.40.2.0/26"]
            VM["vm-advmcp-jump - Windows<br/>10.40.1.4, no public IP<br/>snet-jumpbox 10.40.1.0/24"]
            HubNAT["Hub NAT + public IP<br/>outbound only"]
        end
        subgraph Spoke["Peered spoke: vnet-advmcp-dbx 10.41.0.0/16"]
            Compute["Delegated host/container subnets<br/>10.41.0.0/24 and 10.41.1.0/24<br/>SCC / no public compute IPs"]
            APIPE["snet-dbx-pe 10.41.2.0/24<br/>databricks_ui_api PE 10.41.2.5"]
            AuthPE["browser_authentication PE<br/>10.41.2.6 / 10.41.2.7"]
            KVPE["Key Vault PE 10.41.2.4"]
            DBXNAT["Spoke NAT + public IP<br/>compute egress"]
        end
        DNS["Private DNS linked to hub + spoke<br/>privatelink.azuredatabricks.net<br/>privatelink.vaultcore.azure.net"]
        KV["kv-advmcp-hkdmtj6s<br/>RBAC / public Disabled<br/>jumpbox password only"]
        Logs["appi-advmcp-demo + log-advmcp-demo<br/>caller oid / MCP path / status<br/>0 body bytes, no captured headers"]
        Workspace["dbw-advmcp-demo - Premium<br/>workspace 7405604969099787<br/>public access DISABLED"]
    end

    Managed["rg-advmcp-dbx-managed<br/>provider-owned workspace/storage resources<br/>never directly edited or deleted by our scripts"]
    Catalog["Existing Unity Catalog metastore<br/>adv_mcp_demo: sales / finance / security<br/>caller grants + user-region map"]
    MCP["Databricks managed MCP<br/>functions / Genie / read-only SQL"]
    SQL["Demo serverless SQL warehouse<br/>3db7736e8cb7e84c"]

    Analyst -->|"1. Delegated gateway scope"| Entra
    Analyst -->|"2. Public HTTPS + gateway bearer"| APIM
    SDK --> APIM
    Analyst -.->|"Public OAuth discovery only<br/>native resource/scope mismatch remains"| Metadata
    APIM -->|"3. Validate caller before cache<br/>per-tenant/app/oid token cache"| MI
    MI -->|"4. AzureADTokenExchange assertion"| Entra
    APIM -->|"5. OBO for same user, no client secret"| Entra
    APIM -->|"6. Forward with user Databricks bearer<br/>streaming, no response buffering"| APIPE
    APIPE --> MCP
    MCP --> Workspace
    MCP --> Catalog
    MCP --> SQL
    Workspace --- Compute
    Workspace --- Managed
    Admin -->|"Public browser HTTPS"| Bastion
    Bastion -->|"Private RDP / Entra browser login"| VM
    VM -->|"Same-user direct MCP / UI proof"| APIPE
    VM -->|"Browser SSO"| AuthPE
    VM --> HubNAT
    Compute --> DBXNAT
    VM --> KVPE
    KVPE --> KV
    DNS -.-> APIM
    DNS -.-> VM
    APIPE --- Workspace
    AuthPE --- Workspace
    APIM -->|"Sanitized traces only"| Logs
    Admin -.->|"Direct public request blocked<br/>authenticated network HTTP 403"| Workspace
```

The two metadata GET operations are **discovery**, not MCP-server registrations. Azure also created a default Echo sample API; it remains untouched. `dbx-mcp` is still the sole Databricks MCP forwarding API.

The diagram shows the VNet-injected workspace host/container subnets separately from the **serverless** SQL warehouse. It does not imply serverless warehouse nodes run in those customer-delegated subnets.

## Exact deployed endpoints

| Purpose | URL |
|---|---|
| Gateway base | `https://apim-advmcp-demo.azure-api.net/dbx-mcp` |
| Functions schema | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales` |
| Retail Genie | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1ef68f3b6170aadf8374f146628ac` |
| Store Performance Genie | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1f0407eaa150d9f4e21c5c28c5641` |
| SQL MCP | `https://apim-advmcp-demo.azure-api.net/dbx-mcp/sql` |
| Public metadata root | `https://apim-advmcp-demo.azure-api.net/.well-known/oauth-protected-resource` |
| Private workspace hostname | `https://adb-7405604969099787.7.azuredatabricks.net` |

MCP forwarding has exactly **GET, POST, DELETE `/*`**. The private backend is the workspace host plus `/api/2.0/mcp`. Neither native APIM MCP exposure nor the AI Gateway preview resource is used.

RFC9728 metadata is also served dynamically at `/.well-known/oauth-protected-resource/dbx-mcp/<path>` and identifies the exact protected URL. It advertises tenant v2 authority and the existing scope; it does not translate incompatible OAuth resource indicators.

## Identity and authorization

| Component | Public identifier |
|---|---|
| Tenant | `90c138d3-4b61-4f68-8edd-6af0424b2569` |
| Subscription | `82c65f50-9b41-45fe-b9f5-7539278c0f28` |
| Gateway API / OBO app | `7cf24418-5c51-4056-9484-537cf3d1a01a` |
| Demo public client | `53edffaa-d522-476f-a5bb-0a50fab2f8e6` |
| Gateway delegated scope | `api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access` |
| APIM UAMI principal | `6d60f6be-623d-44f9-a0c8-4c12721c6bcc` |
| APIM UAMI client | `c353b3ef-84c8-4471-9129-85e76eb8fef6` |
| Databricks resource audience | `2ff814a6-3304-4ab8-85cb-cd0e6f879c1d` |

These are identifiers, not credentials. The federation trusts the **managed-identity principal**, tenant v2 issuer and `api://AzureADTokenExchange` audience. The UAMI is the assertion source, not a shared Databricks user.

APIM checks the incoming delegated v2 token's tenant, audience, allowed client, scope and user `oid` before reading its per-user cache. It captures the caller assertion before managed-identity authentication can replace Authorization, URI-encodes assertions, requests OBO and verifies the returned user's tenant/audience/expiry. Cache duration is at most 2,700 seconds and at least sixty seconds shorter than backend token expiry. Bearer tokens exist only in ordinary auth caches/process memory or the explicit client secure-input/clipboard handoff; Key Vault is **not** a token relay.

A sees West and finance; B sees East and finance permission denial. Both see 10 stores in their region and 12,500 of 50,000 synthetic sales rows. Owner-authorized SQL functions explicitly map `session_user()` through the security user-region table instead of assuming row filters automatically apply under function-owner authorization. Both Genie spaces use row-filtered fact data; the second does not infer store visibility from an unfiltered dimension.

## What is and is not proven

| Evidence | Status |
|---|---|
| Private APIM backend route, DNS, jumpbox same-user direct versus gateway equality | Verified; see timestamped build log/receipts |
| Real SDK A/B isolation, finance asymmetry, original and new tools | Verified |
| New content without MCP gateway edits at creation time | Verified historical configure-once proof; Phase 8 added discovery later |
| VS Code Local prompted-token functions and Genie tests | User-confirmed December 7; raw Local result payloads not independently captured |
| Metadata, exact 401 challenges, preserved OBO/streaming/privacy after Phase 8 | Verified |
| Native OAuth in VS Code / Inspector | Blocked or unverified due AADSTS9010010 resource/scope mismatch |
| Disabled public access, authenticated public network denial and post-lockdown gateway functions/completed Genie SQL | Verified December 7; preserved writable workspace/APIM configuration |
| Guest-local user-A private API/browser proof and original VM power restoration | **Phase 6 complete**; nonce/principal/time-bound private HTTP200 verified, UI user-confirmed, original deallocated VM state restored/read back |
| Genuine expired-token rejection | **Deferred**, not counted as passed |
| Copilot Studio, claude.ai, Vector Search, QPM limits, long-duration SSE reliability | Not deployed/tested as client or workload demonstrations |

## Support and production boundary

Microsoft supports APIM, Entra ID and Azure networking/Private Link. Databricks supports its managed MCP endpoint and SQL/Genie/Unity Catalog behavior. The [same-user support comparison](DEMO.md#1200-1500----support-boundary-and-privacy) establishes a reproducible boundary; it is not an unlimited guarantee of vendor ownership for any symptom.

This is a **classic Developer / External** APIM demo with no production SLA. Production should use supported Premium/Premium v2 capabilities, the customer's transit-VNet pattern, and an appropriately reviewed internal/WAF design such as Application Gateway WAF. No customer-owned APIM public IP was required; APIM uses its platform-managed address. Those production changes are not silently included here.

Sources of truth: [deployed Bicep](../infra/phase5.bicep), [Phase 8 subset](../infra/phase8.bicep), [gateway policy](../policies/dbx-mcp.xml), [build evidence](BUILD_LOG.md), [client limitations](CLIENTS.md), and [demo commands](DEMO.md).
