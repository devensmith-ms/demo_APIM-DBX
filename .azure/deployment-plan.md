# Advantage MCP demo deployment plan

Status: Blocked - Phase 1 partially provisioned; Key Vault public access remains Disabled after approved restore attempts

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

## Phase 1 implementation

- Approval: Phase 1 preparation and both Standard NAT Gateways approved on 2026-12-02. A fresh deployment go, exact target confirmation, and a subsequent vault-recovery approval were received. Provisioning is now blocked as recorded below; Phase 2 is not approved.
- Infrastructure: subscription-scoped entry point creates only `rg-advmcp-demo`; resource modules run inside it. No Databricks workspace, APIM service, Entra app, or later-phase hooks.
- Address spaces: hub `10.40.0.0/16` (APIM `.0.0/24`, jumpbox `.1.0/24`, Bastion `.2.0/26`); spoke `10.41.0.0/16` (host `.0.0/24`, container `.1.0/24`, private endpoints `.2.0/24`). Bidirectional peering has no gateway transit or forwarded traffic.
- Jumpbox: `Standard_E2as_v4`, Windows Server 2022 Gen2 image `20348.5773.261025`, Standard SSD 128 GiB, private IP `10.40.1.4`. Bastion Basic is the sole inbound RDP source. Verify a real browser session manually after automated checks.
- Explicit egress: Standard NAT on the jumpbox subnet, separate Standard NAT shared by the delegated Databricks host/container subnets. No jumpbox public IP and no new public Databricks ingress.
- Databricks NSG: create and attach it now; service-owned rules are installed through subnet delegation when the workspace is deployed in Phase 2. Never edit those managed rules as customer rules.
- Key Vault: Standard, RBAC, seven-day soft-delete retention with purge protection, password only, Secrets User for the operator. Public data-plane endpoint remains enabled for operator retrieval; no unapproved Key Vault private endpoint. Password is never an output or saved in local environment configuration.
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

- Status: Verified in code.
- The operator receives Key Vault Secrets User only at the demo vault, for retrieving the jumpbox password. The verified operator has subscription control-plane permissions including role assignment and vault/secret resource writes.
- `id-advmcp-apim` is unused until later phases and intentionally receives no Key Vault or data-plane role. Its future federation is not an Azure RBAC grant.
- No shared backend identity, Entra app, or tenant-wide consent is created in Phase 1.

## 7. Validation Proof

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

- **Blocked, not complete.** The first approved deployment `advmcp-1796238786` created the group, monitoring, managed identity, vault/password, four NSGs, both NAT Gateways/public IPs, and spoke/subnets. Application Insights also generated a Failure Anomalies alert in the same group.
- The APIM NSG failed because the platform DNS override tag accepts only Deny. The code now allows DNS to resolver IP `168.63.129.16`, and a regression test prevents Allow rules using deny-only platform override tags. Bicep, script parsing and local tests pass.
- The live vault remains `publicNetworkAccess: Disabled` with RBAC true, contrary to its explicit deployed parameters. User-approved CLI update and correctly formed ARM PATCH did not persist Enabled. No matching policy-state explanation was returned. The cause remains unresolved.
- The saved password is preserved and cannot be read from this machine. Both what-if and deployment stop explicitly instead of replacing it. The saved what-if JSON is the **initial pre-deployment** preview, not a successful recovery preview.
- Live RBAC verification confirmed Key Vault Secrets User at the vault for a User principal. No group deployments remain Running. There is no VM, Bastion, hub VNet, private DNS zone, APIM NSG, Databricks workspace, or APIM service.
- Both NAT Gateways/public IPs incur charges while retained. No teardown or unapproved private-access fallback was attempted.
- Investigate the persisted vault networking state with the Azure administrator/service team, then rerun what-if and obtain approval before resuming Phase 1. See the [build log](../docs/BUILD_LOG.md) for precise errors and portal links.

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
