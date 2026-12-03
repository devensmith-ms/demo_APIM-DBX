# Advantage MCP demo deployment plan

Status: Phase 1 infrastructure and automated access verification passed - awaiting real Bastion browser sign-in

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
- Tags: `demo=advantage-mcp` and `owner` set to the supplied value on taggable resources.
- Inputs: use the user-supplied publisher address and two demo UPNs at execution time; do not put them in committed parameters. Pin the subscription on ARM commands. Use an isolated, tenant-verified profile for directory commands that rely on the current account and a separate one for demo-user logins.

## Deployment recipe

This is a new, infrastructure-only azd project. Use `azure.yaml`, modular Bicep with `main.bicepparam`, and PowerShell 7 postprovision hooks scoped to the approved phase. Add the official MCP SDK Python test client and smoke tests as their phases start. Prefer Microsoft Graph Bicep for app objects if validation confirms support; otherwise use idempotent PowerShell 7/Azure CLI or Microsoft Graph. Neither `azd up` nor a hook should run later phases implicitly.

Planned workspace layout: `infra/` for Bicep, `policies/` for APIM XML, `scripts/` for PowerShell, `tests/` for demo verification, and `docs/` for the [spec](../docs/advantage-mcp-demo-copilot-prompt.md), audit trail, architecture and runbook. Generate phase artifacts only after plan approval; no provisioning commands are part of the Phase 0 scaffold.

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

- Status: Verified in code.
- The operator receives Key Vault Secrets User only at the demo vault, for retrieving the jumpbox password. The verified operator has subscription control-plane permissions including role assignment and vault/secret resource writes.
- `id-advmcp-apim` is unused until later phases and intentionally receives no Key Vault or data-plane role. Its future federation is not an Azure RBAC grant.
- No shared backend identity, Entra app, or tenant-wide consent is created in Phase 1.
- Live no-VPN access roles verified: VM identity `f9af654b-781b-4d79-819d-c09b9aea5ba9` has Secrets User only on `jumpbox-admin-password`; the approved operator has Administrator Login at `vm-advmcp-jump`. Neither role grants tenant-wide privileges.

## 7. Validation Proof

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
- **Human gate still pending:** open the VM in Azure portal, **Connect > Bastion > Microsoft Entra ID (Preview)**, sign in with the approved demo-tenant operator, and verify desktop/Edge. This is not a VPN, local-password or Key Vault retrieval step. Do not mark Phase 1 complete until recorded. No Databricks workspace, APIM service or Phase 2+ change was deployed.
- Existing NAT Gateways/public IPs and the newly deployed private endpoint/DNS incur charges. No teardown or unapproved connection path was attempted.
- The access go, initial deployment, scoped repair and automated verification are complete. Preserve the initial-create guard; do not replay VM creation or reset credentials. The only remaining Phase 1 gate is real browser sign-in/Edge verification. See the [build log](../docs/BUILD_LOG.md) for resource IDs, portal links and sanitized output.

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
