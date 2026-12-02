# Advantage MCP demo deployment plan

Status: Draft - Phase 0 checks recorded; approvals pending

## Target

- Subscription: `ME-MngEnvMCAP657782-devensmith-1` (`82c65f50-9b41-45fe-b9f5-7539278c0f28`)
- Tenant: `90c138d3-4b61-4f68-8edd-6af0424b2569`
- Region: East US (`eastus`)
- Prefix: `advmcp`
- Resource group: `rg-advmcp-demo`, plus the Databricks managed resource group
- Tags: `demo=advantage-mcp` and `owner` set to the supplied value on taggable resources.
- Inputs: use the user-supplied publisher address and two demo UPNs at execution time; do not put them in committed parameters. Pin the subscription on ARM commands. Use an isolated, tenant-verified profile for directory commands that rely on the current account and a separate one for demo-user logins.

## Deployment recipe

This is a new, infrastructure-only azd project. Use `azure.yaml`, modular Bicep with `main.bicepparam`, and PowerShell 7 postprovision hooks scoped to the approved phase. Add the official MCP SDK Python test client and smoke tests as their phases start. Prefer Microsoft Graph Bicep for app objects if validation confirms support; otherwise use idempotent PowerShell 7/Azure CLI or Microsoft Graph. Neither `azd up` nor a hook should run later phases implicitly.

Planned workspace layout: `infra/` for Bicep, `policies/` for APIM XML, `scripts/` for PowerShell, `tests/` for demo verification, and `docs/` for the [spec](../docs/advantage-mcp-demo-copilot-prompt.md), audit trail, architecture and runbook. Generate phase artifacts only after plan approval; no provisioning commands are part of the Phase 0 scaffold.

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

- **Explicit outbound access:** New private Azure subnets do not provide default outbound access. Propose Standard NAT Gateway on the hub jumpbox subnet for installers and Entra, and a separate one on the Databricks spoke host/container subnets per VNet injection guidance. NAT is outbound only; the jumpbox gets no public IP, and the workspace ingress lockdown stays as specified. Confirm this addition before Phase 1. No need to add a customer-owned APIM public IP unless validation shows a requirement.
- **Simplified Private Link:** Keep the requested topology for this one-workspace demo, subject to private UI/API and browser SSO verification. The browser authentication endpoint is limited to one per region per private DNS zone; the dedicated authentication workspace/transit pattern remains appropriate for production lifecycle isolation.
- **Workspace MCP versus Unity Gateway:** The specified workspace endpoints require the **Managed MCP Servers** preview and are distinct from the `/ai-gateway/mcp-services/...` routes. Microsoft Learn documents a function-name suffix for the UC endpoint, not the schema-only form in the spec. Probe the schema route during Gate A and propose full function paths if required. The wildcard gateway does not need new operations either way. The legacy workspace endpoints do not support the optional Unity Gateway rate limit; do not switch endpoint families without approval.
- **Token compatibility:** Direct Entra token acceptance for the requested workspace MCP routes is unproven. Do not equate Databricks CLI or generic REST authentication with a managed MCP tool test. If Gate A rejects the token, stop. A documented OAuth federation alternative would require a separately approved design; do not use PATs or a shared back-end service principal.
- **Consent:** Plan for an authorized Entra admin to grant the two narrowly scoped delegated permissions in Phase 4. Do not elevate tenant privileges or grant consent during Phase 0.
