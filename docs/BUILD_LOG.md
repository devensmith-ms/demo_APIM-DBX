# Advantage MCP build log

## 2026-12-01 - Phase 0: read-only preflight

**Initial status:** Read-only checks recorded before the approved registration below. No Azure resources were deployed, no directory objects were changed, and the Azure CLI default account was not switched.

**Target:** East US (`eastus`), `rg-advmcp-demo`, prefix `advmcp`, subscription `82c65f50-9b41-45fe-b9f5-7539278c0f28`, Entra tenant `90c138d3-4b61-4f68-8edd-6af0424b2569`. The group does not yet exist. Publisher, the two distinct demo UPNs, and owner tag were received; their values are not copied into this log.

| Check | Result and disposition |
| --- | --- |
| Azure CLI authentication | `az account show --subscription` returned enabled subscription `ME-MngEnvMCAP657782-devensmith-1` and the confirmed demo tenant. ARM and demo-tenant Graph reads succeeded. The CLI default is a different tenant/subscription. |
| Azure RBAC | **Owner**, inherited from the tenant root management group with no assignment condition; ARM permissions returned `actions: ["*"]`, `notActions: []`. |
| Entra app/FIC | Signed-in user is a tenant member; `allowedToCreateApps = true`. [An application owner can add a federated identity credential](https://learn.microsoft.com/en-us/entra/workload-id/workload-identity-federation-config-app-trust-managed-identity). This is a read-only entitlement check; actual app and FIC writes were not tested. |
| Entra admin consent | **Not available under the active roles found.** Active directory memberships reported Global Reader, Fabric Administrator and Purview Workload Content Administrator. Arrange an [authorized Entra approver](https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/grant-admin-consent) (e.g. Cloud Application Administrator) or activate an eligible role in PIM before Phase 4. Azure Owner alone does not grant consent. |
| AzureDatabricks first-party principal | Exists and is enabled: app ID `2ff814a6-3304-4ab8-85cb-cd0e6f879c1d`, tenant service principal object ID `631465fc-1257-498d-936a-66cb3378ccc4`, enabled delegated scope `user_impersonation`. `az ad sp show` would use the wrong default tenant and does not accept `--subscription`; verified the equivalent Graph lookup using an explicitly scoped, tenant-checked token. No creation required. |
| Resource provider registration | `Microsoft.Databricks`, `Microsoft.Network`, `Microsoft.Compute`, `Microsoft.KeyVault`, `Microsoft.Insights`, `Microsoft.OperationalInsights`, and `Microsoft.ManagedIdentity` are `Registered`. `Microsoft.ApiManagement` is `NotRegistered`; register only that provider in the target subscription after approval. |
| East US service availability | [Databricks serverless SQL](https://learn.microsoft.com/en-us/azure/databricks/resources/feature-region-support#serverless-availability) is listed in East US. [Genie Agent MCP](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/genie-agent), [UC functions MCP](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/uc-functions) and workspace SQL MCP are documented, with managed MCP availability to verify on the new workspace (preview + Unity Catalog). ARM lists the APIM service in East US; East US has a Developer Unit retail meter and [Developer supports external VNet injection](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-vnet). Subscription-level APIM validation remains pending registration and Phase 5 what-if. |
| Jumpbox quota and VM SKU | East US regional vCPUs `0/100` used; `Standard_D2s_v5` returned `NotAvailableForSubscription` despite its open quota. Proposed `Standard_E2as_v4` (2 vCPU/16 GiB) has no reported SKU restriction and family vCPUs `0/50` used. ARM resolved Windows Server `2022-datacenter-g2` to x64 Gen2 image `20348.5773.261025`. Recheck during Phase 1 what-if; quota does not reserve capacity. |
| Local tooling | Azure CLI `2.94.0`, azd `1.40.0`, Azure CLI Bicep `0.46.1`, PowerShell `7.6.10`, Python `3.14.3`. Databricks CLI is not on `PATH`; install before Phase 3 using [the Windows instructions](https://learn.microsoft.com/en-us/azure/databricks/dev-tools/cli/install) (WinGet is available). No machine-wide install was made. |

### Cost and elapsed time

Indicative USD retail rates, not a billing quote: APIM Developer `$0.0658/hour` (~`$48/month`) and Bastion Basic `$0.19/hour` (~`$139/month`), at 730 hours. The candidate Windows jumpbox is `$0.218/hour` while allocated; disk costs continue after VM deallocation. If approved, two [Standard NAT Gateways](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) add about `$66/month` before per-GB charges and public IPs. Databricks serverless SQL/Genie and UC function compute, storage, private endpoints/DNS, public IPs, and log ingestion are additional. Deallocating the VM and stopping the warehouse does not stop the fixed networking and APIM costs.

Allow **30-60 minutes** for APIM Developer with VNet injection, **15-35 minutes each** for the foundation and workspace, plus content, consent, and validation time. Full phase breakdown and gates are in the [deployment plan](../.azure/deployment-plan.md).

### Next gates

1. Phase 0: subscription-scoped `Microsoft.ApiManagement` registration completed; see below.
2. Before Phase 1: approve or specify explicit outbound networking. [Azure private subnets](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/default-outbound-access) need explicit egress for the jumpbox, and [Databricks VNet injection](https://learn.microsoft.com/en-us/azure/databricks/security/network/classic/vnet-inject) also requires explicit egress. The proposal keeps inbound access private and adds one outbound-only NAT Gateway per VNet.
3. Before Phase 3/4: install the Databricks CLI, validate the workspace preview, and arrange the Entra approver. Keep Gate A as an actual Entra user test: the published UC function MCP endpoint includes `{function_name}` and does not establish support for the schema-only route or the requested bearer token.

### 2026-12-01 - Phase 0: approved provider registration

- After the user's `go`, rechecked the enabled subscription `82c65f50-9b41-45fe-b9f5-7539278c0f28` and tenant `90c138d3-4b61-4f68-8edd-6af0424b2569`. Registered only `Microsoft.ApiManagement` in that subscription with Azure CLI. The Azure ARM MCP tool could not authenticate, so the scoped CLI was used.
- Azure reported `Microsoft.ApiManagement: Registered`; all eight requested providers are now `Registered`.
- Azure reported `az group exists --name rg-advmcp-demo`: `false`. No APIM instance or other demo resources were deployed. There are no deployment IDs or URLs to record for this step.
- Phase 1 remains gated on the explicit outbound networking decision, then what-if and a separate deployment `go`.

## 2026-12-02 - Phase 1: prepared and validated, not provisioned

**Approval and scope:** The user approved preparation of Phase 1 and the two proposed Standard NAT Gateways (one for the jumpbox, one for the Databricks host/container subnets). Both are outbound only. A separate deployment `go` is still required. The owner value was re-supplied and saved only in ignored local azd configuration.

**Artifacts:** Added the infrastructure-only azd project, modular Bicep and environment-backed Bicep parameters, phase-scoped PowerShell provisioning/verification hooks, guest tool installation, and local guard tests. The wrapper defaults to what-if, pins every ARM command to the configured target subscription, checks the tenant, and rejects unapproved provisioning. It refuses to reapply the Phase 1-only template if later-phase resources already exist.

### Validation results

| Check | Result |
| --- | --- |
| Subscription/tenant | Rechecked the confirmed target; enabled, correct tenant, effective ARM permissions `actions: ["*"]`, `notActions: []`. CLI default account was not changed. |
| Networking decision | Two Standard NAT Gateways approved. Approximately $66/month combined before public IPs and data processing, in addition to the Phase 0 cost drivers. The jumpbox has no public IP. |
| Quota | East US regional vCPUs 0/100; EASv4 family 0/50, need 2. VNets 0/1000, need 2; Standard IPv4 public IPs 0/1000, need 3; NSGs 0/5000, need 5; NAT Gateways 0/500, need 2. No quota was increased. |
| VM SKU/image | `Standard_E2as_v4` has no reported restriction. Windows Server `2022-datacenter-g2:20348.5773.261025` resolves to x64 Gen2. Capacity is not reserved. |
| Bicep and schema | Build/type-check passed. Azure MCP validated `azure.yaml` against the stable schema. Pinned AVM module contracts were checked against their published source; NSG `0.5.3` avoids an API type absent from the installed CLI Bicep catalog. |
| PowerShell | All scripts parsed; local tests passed for subscription pinning, tenant/state/input checks, missing approval/password rejection, explicit CLI errors and generated-password requirements. |
| Extension command | Conservative compiled command upper bound 7,364 characters, below the Windows 8,191-character command-line limit. |
| ARM what-if | **Succeeded: 36 Create, 0 Modify, 0 Delete.** Every change is in `rg-advmcp-demo`, in the confirmed subscription. No APIM service, Databricks workspace, Entra objects or later-phase hooks are included. |
| azd preview/package | `azd provision --preview --no-prompt --environment advmcp` and `azd package --no-prompt` succeeded. Preview made no resource changes and did not invoke provisioning hooks. azd updated its own Bicep tool during preview. |
| Policy/RBAC | Reviewed the three target-subscription policy assignments; provider preflight returned no policy denial. The sole data role is Secrets User for the operator at the demo vault. APIM's future identity receives no secret access. |
| Secret handling | Password generation and retrieval are in process memory, passed as secure ARM parameters, and never output. Only non-secret keys exist in the local azd environment; the what-if and generated template are ignored. |

During implementation, provider validation rejected wildcard `*` in the plural NSG `destinationPortRanges` property (`SecurityRuleParameterContainsInvalidPortRanges`). Single/wildcard ports now use `destinationPortRange`; multi-port rules use the plural property. The subsequent full what-if succeeded. No resources were deployed during diagnosis.

### Planned resource names (not live resource IDs or URLs)

Resource ID base: `/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo`.

| Component | Planned name |
| --- | --- |
| Monitoring | `log-advmcp-demo`, `appi-advmcp-demo` |
| Key Vault / password entry | `kv-advmcp-hkdmtj6s` / `jumpbox-admin-password` (name only, no value) |
| Future APIM identity | `id-advmcp-apim` |
| VNets | `vnet-advmcp-hub`, `vnet-advmcp-dbx` |
| Hub subnets | `snet-apim`, `snet-jumpbox`, `AzureBastionSubnet` |
| Spoke subnets | `snet-dbx-host`, `snet-dbx-container`, `snet-dbx-pe` |
| NSGs | `nsg-advmcp-apim`, `nsg-advmcp-jumpbox`, `nsg-advmcp-bastion`, `nsg-advmcp-dbx`, `nsg-advmcp-dbx-pe` |
| Egress / public IPs | `nat-advmcp-hub`, `nat-advmcp-dbx`; `pip-advmcp-nat-hub`, `pip-advmcp-nat-dbx` |
| Private DNS | `privatelink.azuredatabricks.net`; links `link-advmcp-hub`, `link-advmcp-dbx` |
| Bastion / public IP | `bas-advmcp-demo`, `pip-advmcp-bastion` |
| Jumpbox | `vm-advmcp-jump`, `nic-advmcp-jump`, `osdisk-advmcp-jump`; private IP `10.40.1.4` |

**Remaining gate:** Wait for a fresh deployment `go`, provision Phase 1 only, then run guest/network/diagnostic verification. Finally open a real browser RDP session through Bastion and verify Edge before calling Phase 1 complete. The Databricks managed NSG rules arrive in Phase 2 through delegation; they are not manually created or owned by this phase.

**No Azure deployment yet:** The resource group still does not exist (`az group exists`: `false`). There are no live resource IDs, deployment IDs, or service URLs to record for Phase 1.

### Phase 1 deployment approval

- After reviewing the successful validation, the user gave a fresh **go to deploy Phase 1 only**, then explicitly reconfirmed subscription `82c65f50-9b41-45fe-b9f5-7539278c0f28` and East US.
- Immediately before provisioning, the target tenant and enabled subscription matched, the principal type was `user`, the azd environment matched, and `rg-advmcp-demo` still did not exist.
- Starting the guarded infrastructure-only wrapper. No later phase is approved. Deployment and verification outcomes follow below when available.

### First provisioning attempt: DNS NSG rule rejected

- Subscription deployment `advmcp-1796238786` stopped in `advmcp-nsg-apim` with `SecurityRuleInvalidAccessType`: `Value provided: Allow Allowed values: Deny.`
- The cause is the special `AzurePlatformDNS` tag, which is used to deny Azure platform DNS, not to create an allow rule. The correction retains DNS port 53 access and uses Azure's resolver address `168.63.129.16`; see [Azure platform IP documentation](https://learn.microsoft.com/en-us/azure/virtual-network/what-is-ip-address-168-63-129-16). This does not change the topology or egress design.
- The group, monitoring, vault/password, managed identity, four NSGs, both NAT Gateways/public IPs, and spoke/subnets were created. Hub, Bastion, DNS links and jumpbox had not yet been created. The existing network resources incur charges while the partial deployment is retained; nothing was deleted.
- The wrapper now retrieves the saved password for both what-if and deployment, so retry previews use the same credentials as the actual retry. The saved value is never printed.

### Recovery blocked: Key Vault networking does not match the template

**What's happening:** The saved-password read returned `ForbiddenByConnection`: public network access is disabled and the request is not from a trusted service or approved private link. ARM GET independently confirmed `publicNetworkAccess: Disabled`, `networkAcls: null`, and RBAC enabled.

**Why it is blocked:** The `advmcp-vault` deployment parameters explicitly contain `publicNetworkAccess: Enabled` and `networkAcls.defaultAction: Allow`. Exporting the deployed AVM template confirmed it uses those parameters. No matching Key Vault policy-state record was returned, and the three visible subscription policy assignments do not explain this state. The cause of the mismatch is **unresolved**; do not label it an established policy or AVM defect.

**Approved repair attempted:** The user explicitly authorized restoring the planned RBAC-protected public endpoint, revalidating and resuming Phase 1.

1. `az keyvault update` explicitly requested public access Enabled, RBAC true and default action Allow. It returned success but the response still reported Disabled and null ACLs.
2. An initial inline ARM PATCH payload was rejected because Windows command-line quoting damaged the JSON (`InvalidRequestContent`); that request did not apply.
3. Retried with a file-backed, correctly formed JSON PATCH using API `2026-02-01`. ARM again returned Disabled/null ACLs with RBAC true. A fresh GET remained Disabled.
4. No replacement password was deployed, no secret value was logged, no private endpoint or unapproved role was added, and no resources were deleted. The wrapper now stops explicitly on this vault state rather than attempting an inaccessible secret read.

**Current outcome:** Phase 1 is **not complete**. There is no jumpbox, Bastion, hub VNet, private DNS zone or APIM NSG yet; guest tools, browser RDP and their outbound path cannot be tested. The corrected DNS NSG rule compiles and is covered by a local regression check, but full recovery what-if is blocked by inaccessible saved credentials.

**Charges:** Both NAT Gateways and their public IPs are deployed and incur charges even while recovery is blocked. Log ingestion, if any, may also be billable. No VM, Bastion, Databricks or APIM instance is running.

**Next step:** Investigate the vault's persisted networking state with the Azure administrator/service team, using failed subscription deployment `advmcp-1796238786`, failed child deployment `advmcp-nsg-apim`, and the scoped vault activity history. After a durable, approved repair, rerun what-if and obtain deployment approval for the remaining Phase 1 resources. Do not advance to Phase 2, disable RBAC, rotate the saved password implicitly, or introduce a private-access fallback without approval.

Live resource group: [rg-advmcp-demo](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/overview).
Live vault: [kv-advmcp-hkdmtj6s](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.KeyVault/vaults/kv-advmcp-hkdmtj6s/overview).

**Final checks before stopping:** Bicep build, all PowerShell parse checks, local approval/context/password tests, the 7,364-character extension limit check, and the deny-only platform-tag regression test passed. Live role verification confirmed Key Vault Secrets User at the vault for a User principal. No resource-group deployments remain Running. A fresh vault read still reports Disabled with RBAC true. Application Insights generated `Failure Anomalies - appi-advmcp-demo` in the same group. Temporary compiled-template and repair-request files were removed. The saved what-if is historical pre-deployment evidence, not a passed recovery preview.

## 2026-12-02 - Policy confirmed; networking-only continuation prepared

**New information:** The user confirmed Key Vault is blocked by policy and requested progress while working with IT on allowed connectivity. This resolves the prior uncertainty about the access restriction; the enforcing assignment was not independently identified by the earlier CLI queries. Do not attempt to enable the public endpoint again or bypass the policy.

**Chosen safe scope:** Prepare and validate the remaining networking independently, deferring Bastion and the jumpbox. The user was unavailable to answer the scope-selection form, so no fresh deployment approval was inferred. No Azure resource writes were performed.

### Changes

- Added the resource-group-scoped `infra/phase1-network.bicep` and environment-only parameters, reusing the existing network module. Bastion remains on by default for the full Phase 1 entry point but is explicitly omitted by this subset.
- Existing spoke and both NAT Gateways are referenced without reapplying their subnets/public IPs. The continuation will add only the planned hub/peering, missing APIM NSG and Databricks private DNS links.
- Added `-NetworkingOnly` to the guarded wrapper. It requires the existing tagged demo group, workspace, spoke and both NAT Gateways; it never enters the token-inspection/password/Key Vault path.
- Networking-only what-if and deployment use incremental resource-group scope. The pre-deployment JSON guard rejects resource deletions, out-of-group writes, non-network writes and unresolved writes. Key Vault, VM, Bastion, role-assignment and later-phase writes are excluded.
- Added selected-scope verification without a Key Vault call. The verifier checks the APIM DNS rule, private subnets, delegated compute, NAT attachments, bidirectional peering and DNS links, then explicitly reports the remaining Phase 1 gates instead of success for the whole phase.

### Verification

| Check | Result |
| --- | --- |
| Bicep builds | Full Phase 1 and networking-only entry points compile without code/type/linter warnings. Only the CLI upgrade notice remains. |
| Script checks | All PowerShell parses passed. Existing guard/password tests and new networking-only mock integration tests passed without secret calls or provisioning. The full entry point's 7,364-character extension command-size check still passes. |
| Exclusion tests | Credential-free network entry point, deferred Bastion, no vault/VM resources, and rejection of vault/Bastion writes, unresolved writes, deletions and out-of-scope writes passed. |
| Provider validation | Azure CLI shared validation helper: `OVERALL: PASS`, including current subscription authentication, group-scoped validation and what-if. |
| Final structured what-if | **10 Create, 0 Modify, 0 Delete, 10 Ignore, 4 NoChange**, all within `rg-advmcp-demo`. Exact JSON is ignored at `.azure\advmcp\phase1-network-whatif.json`. The helper's text-line counts include properties and are not the resource counts. |
| Live state | Vault still Disabled with RBAC true. Only `vnet-advmcp-dbx` exists. No new Azure resources, secret reads, policy/permission changes or replacement password. |

The ten creates are `nsg-advmcp-apim`; `vnet-advmcp-hub`; its `snet-apim`, `snet-jumpbox` and `AzureBastionSubnet`; `hub-to-dbx` and `dbx-to-hub` peerings; `privatelink.azuredatabricks.net`; and `link-advmcp-hub` / `link-advmcp-dbx`.

An intermediate what-if proposed reapplying provider-managed/default settings on the existing NAT/PIP and spoke subnets. The narrowed implementation references those resources instead; the final preview has **no modifications**.

### Next gates and IT alternative

- Obtain a fresh networking-only `go` before running `.\scripts\Invoke-Phase1.ps1 -NetworkingOnly -Mode Deploy -Approve`. Preparation/validation does not authorize deployment.
- The full Phase 1 path is still blocked. Bastion and the jumpbox remain deferred, with no additional idle Bastion charges. Existing NAT Gateways/public IPs continue their previously recorded charges.
- An IT-approved [Key Vault Private Link](https://learn.microsoft.com/en-us/azure/key-vault/general/private-link-service) design could preserve Disabled public access: a vault private endpoint, `privatelink.vaultcore.azure.net` DNS, and authorized private connectivity from the operator/deployment runner. A private endpoint alone does not provide laptop connectivity or bootstrap the jumpbox password. That design requires separate approval and is **not** created by this continuation.
- No Databricks workspace, APIM service, Entra app or other Phase 2+ change is included. Phase 1 must not be marked complete until vault access and all guest/browser checks are resolved.

## 2026-12-02 - Key Vault Private Link selected and implemented

**Design approval:** The user requested implementation and selected Private Link plus private DNS. The revised scope includes the previously prepared network continuation and private vault connectivity. No public-access restore, password replacement, VPN, runner or new data role is authorized or attempted.

### Implementation and validation

- Added a reusable Private Link Bicep module, used by both the full Phase 1 template and the credential-free continuation. AVM private-endpoint `0.12.2` uses Network API `2025-05-01`; private-dns-zone remains pinned to `0.8.1`.
- The existing vault is targeted by `pe-advmcp-kv`, group `vault`, in `snet-dbx-pe`. `privatelink.vaultcore.azure.net` is linked to both VNets with registration Disabled; the DNS zone group manages its A record.
- The continuation discovers the single vault name using scoped resource inventory. It neither reads secrets nor deploys vault/secret resources. Azure will create connection metadata on the vault when the private endpoint is approved.
- Updated full-phase Bicep to keep public access Disabled, RBAC true and default-deny network ACLs with no trusted-services bypass. Full-phase secret reads now require verified private DNS/IP and HTTPS access first; Disabled public access is no longer treated as a reason to block a correctly connected private client.
- Added a verifier for exact endpoint target/subnet/group/approval, NIC/private A-record agreement, zone group, both DNS links, and Disabled/RBAC vault state. Optional client checks require DNS to resolve exclusively to that endpoint IP and an unauthenticated HTTPS 401 challenge; they do not retrieve a secret.
- Both Bicep builds and all script parse checks pass. Focused tests pass, including wrong/public/mixed/empty DNS rejection, credential-free continuation, endpoint/DNS wiring and private-only full template settings. The extension-size guard remains 7,364 < 8,191 characters.
- Shared Azure CLI provider validation reported **OVERALL: PASS**. Structured what-if: **15 Create, 0 Modify, 0 Delete, 10 Ignore, 4 NoChange**, all within the target demo group. Its resource count is authoritative, rather than the helper's text-line count.
- East US private endpoint and NIC quotas each show 0 / 65,536 used; need one of each. No quota increase.

**Deployment gate:** Review the revised 15-create what-if and obtain a fresh go for the confirmed subscription/East US before applying. Private endpoint hourly/data-processing and private DNS charges are additional to existing NAT charges.

**Remaining client boundary:** This laptop still needs an IT-approved private route and DNS forwarding (or a connected deployment runner). A private endpoint and VNet DNS links alone do not provide that connectivity. Bastion/jumpbox and all Phase 2+ resources remain deferred. Deployment/ARM readiness must not be reported as a successful authenticated private secret read or browser RDP test.

**Stopping at the required approval gate:** The post-what-if form presented the exact subscription/East US target, 15-create scope and additional private endpoint/DNS charges. The user was unavailable to answer; no deployment approval was inferred. The implementation and validation remain complete, but no Private Link, DNS, hub or other new resource was deployed in this turn. No secret value was read, no password changed and public access remains Disabled. The endpoint's service-managed NIC is verified by its exact resource ID/association rather than independent tags.

### Networking and Private Link deployment go

- The user subsequently replied **proceed**, approving the previously presented fifteen-create scope.
- Rechecked the confirmed enabled subscription, tenant, East US resource group and azd environment without switching the default Azure CLI account.
- Immediately before deployment, reran the scoped what-if: **15 Create, 0 Modify, 0 Delete, 10 Ignore, 4 NoChange**. This matches the approved preview exactly.
- Applying only the incremental networking/Private Link entry point. No vault settings/secret write, password read, new role, VPN, runner, Bastion, VM or Phase 2+ resource is included.

### Networking and Private Link deployed and verified

**Result:** `.\scripts\Invoke-Phase1.ps1 -NetworkingOnly -Mode Deploy -Approve` completed successfully, including its selected-scope verifier. Deployment plus verification elapsed **00:08:03.5512276**. ARM reports Succeeded at `2026-12-02T23:04:26.814793Z`, correlation ID `cd4a47f7-88f0-4e39-9aac-090d0135fac5`.

Deployment ID:
`/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Resources/deployments/advmcp-phase1-network-only`

[Deployment in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/deployments/advmcp-phase1-network-only/overview)

All resource IDs below use base `/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers`.

| Live resource | ID suffix / result |
| --- | --- |
| Hub VNet | `Microsoft.Network/virtualNetworks/vnet-advmcp-hub`; all three planned subnets ready |
| Spoke VNet | `Microsoft.Network/virtualNetworks/vnet-advmcp-dbx`; existing subnets/egress preserved |
| Peering | `hub-to-dbx` / `dbx-to-hub`: Connected, VNet access true, forwarded traffic/gateway transit/remote gateway false |
| APIM NSG | `Microsoft.Network/networkSecurityGroups/nsg-advmcp-apim`; DNS Allow targets `168.63.129.16`, port 53 |
| Databricks DNS | `Microsoft.Network/privateDnsZones/privatelink.azuredatabricks.net`; both VNet links completed, registration false |
| Vault DNS | `Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net`; `link-advmcp-kv-hub` / `link-advmcp-kv-dbx` completed, registration false |
| Vault private endpoint | `Microsoft.Network/privateEndpoints/pe-advmcp-kv`: Succeeded; exact vault target, group `vault`, connection Approved |
| Endpoint subnet | `Microsoft.Network/virtualNetworks/vnet-advmcp-dbx/subnets/snet-dbx-pe` |
| Endpoint NIC/IP | `Microsoft.Network/networkInterfaces/nic-advmcp-kv-pe`: **10.41.2.4** |
| Endpoint DNS zone group | `Microsoft.Network/privateEndpoints/pe-advmcp-kv/privateDnsZoneGroups/vault`: Succeeded; exact vault DNS zone |
| Vault A record | `kv-advmcp-hkdmtj6s` in `privatelink.vaultcore.azure.net`: **10.41.2.4**, matching NIC |
| Existing vault boundary | `publicNetworkAccess: Disabled`, `enableRbacAuthorization: true`; unchanged |
| Live RBAC | Existing Key Vault Secrets User for a User principal at this vault; no new roles added |

Sanitized verifier output:

```text
Key Vault Private Link control-plane checks passed: 10.41.2.4. Client access has not been tested.
Networking/Private Link checks passed: private subnets, delegated compute, NAT Gateways, peering, DNS links, vault endpoint and RDP NSG.
WARNING: Phase 1 is NOT complete. Operator private routing/DNS, authenticated Key Vault access, Bastion, jumpbox, tools and interactive RDP remain deferred.
```

### Private operator connection check

After deployment, explicitly ran `Test-KeyVaultPrivateLink.ps1 -VaultName kv-advmcp-hkdmtj6s -CheckClientAccess` using the confirmed, non-secret environment inputs. ARM endpoint/DNS checks passed again. The local client check stopped with:

```text
Client DNS does not resolve exclusively to the approved private endpoint 10.41.2.4.
Use an IT-approved private runner or VPN with the linked private DNS; no secret read was attempted.
```

This is a remaining **client connectivity prerequisite**, not a failed ARM deployment or proof of a private data-plane connection. No vault secret value was read, no password changed and no public-access exception was attempted.

Vault URL (private access required): [https://kv-advmcp-hkdmtj6s.vault.azure.net/](https://kv-advmcp-hkdmtj6s.vault.azure.net/).
[Private endpoint in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Network/privateEndpoints/pe-advmcp-kv/overview)

**Next gate:** IT must provide an authorized private-connected operator/runner with DNS resolution for the linked vault zone and TCP 443 allowed to 10.41.2.4. Existing private endpoint subnet NSG rules allow the planned jumpbox subnet; another source requires an explicitly approved routing/DNS/NSG design. Do not create a VPN/runner, broaden those rules, use a public-access exception or generate a replacement password without approval. Once the client check succeeds, review/approve a fresh full-phase what-if for Bastion and the jumpbox. Phase 1 remains incomplete until the guest and real browser RDP gates pass; Phase 2+ is not deployed.

**Cost state:** Both NAT Gateways/public IPs remain billable. Private endpoint hourly/data-processing and private DNS charges now also apply. Bastion and VM charges have not started.

## 2026-12-02 - Corrected no-VPN access bootstrap prepared

**Correction:** The user cannot use a VPN. The laptop's private DNS failure is expected and should never have been presented as a prerequisite for browser-based Bastion access. The network/Private Link deployment remains correct; the bootstrap workflow is revised so the planned jumpbox itself is the private client.

**Design and approval boundary:** The user asked to proceed. A form explained the new transient bootstrap password, single-secret VM identity grant, VM-scoped operator login and Entra browser RDP preview. The user was unavailable to answer; preparation/validation proceeded, but no new role, VM, Bastion or guest command has been deployed. A fresh go is required after the new what-if.

### Implemented approach

- Added access-only resource-group Bicep and a wrapper flag, with no laptop Key Vault data-plane call, extra runner, VPN, subnet or storage account.
- The new VM receives a generated temporary password only as a secure ARM parameter. It is not saved locally or to Key Vault. Existing jumpbox detection stops before deployment, preventing implicit credential resets on a partial retry.
- Enabled its system identity and AADLoginForWindows through the existing pinned AVM. The VM's identity is granted Key Vault Secrets User only at the existing `jumpbox-admin-password` secret, not the vault.
- A managed guest Run Command runs only after tools and the read role are ready. It requires DNS to resolve to the existing endpoint IP, uses IMDS for a vault token, GETs that exact secret privately, and sets the new VM's `advadmin` account to the saved password. The vault value never changes and no token/password is emitted or persisted to guest metadata.
- Secret authorization/service retries are bounded; the command is synchronous and `treatFailureAsDeploymentFailure` is true. Failed guest initialization cannot look like successful provisioning.
- Bastion Basic is factored into a shared module. The operator gets Virtual Machine Administrator Login at this VM only, enabling **VM > Connect > Bastion > Microsoft Entra ID (Preview)** without retrieving a local password. Tenant/device registration/Conditional Access still apply; Windows browser RDP Entra authentication is preview.
- Access verification checks the guest command exit state, exact role scopes, Entra extension/join, tool versions, private credential initialization marker and network invariants through ARM/guest commands. It explicitly retains a real browser login/Edge check as the final human gate.

### Verification

| Check | Result |
| --- | --- |
| Bicep / script syntax | Full, network and access templates compile without code/type/linter warnings. All PowerShell scripts parse. |
| Guest bootstrap tests | Public DNS stops before token/secret use; private retrieval preserves the saved value; transient authorization retries work; repeated denial fails closed after ten attempts; no password is output or saved in metadata. |
| Scope / credential tests | Secure ARM bootstrap parameter; VM identity output wired to a single-secret reader role; failure-propagating Run Command; no vault/secret writes; initial-create and approval guards pass. |
| Existing behavior | Previous phase scope/context/password tests, private endpoint wiring and 7,364-character extension-command bound pass. The original full-phase Entra flag remains off by default. |
| Provider validation | Shared Azure CLI helper: **OVERALL: PASS**, including group validation and what-if. |
| Exact resource preview | **10 Create, 0 Modify, 0 Delete, 24 Ignore** in `rg-advmcp-demo`. Saved JSON is ignored at `.azure\advmcp\phase1-access-whatif.json`; the temporary password is redacted. |
| Role / quota metadata | Confirmed VM Administrator Login and Secrets User role IDs. Existing password metadata is enabled; its value was not read. `Standard_E2as_v4` has no reported restriction, with available family/regional quota. |

The ten creates are `vm-advmcp-jump`, `nic-advmcp-jump`, `AADLogin`, `install-jumpbox-tools`, managed Run Command `initialize-saved-credential`, operator VM-login role, VM single-secret reader role, `bas-advmcp-demo`, `pip-advmcp-bastion`, and Bastion audit diagnostics. The OS disk is a VM-managed creation. No existing network, vault, secret, policy, identity or later-phase resource is modified.

ARM what-if normalizes away `principalType` and cannot resolve the principal ID of the new VM identity. The JSON guard therefore verifies known operator identity, exact role IDs and scopes; compiled-template tests verify the new identity wiring, and live role checks remain mandatory after deployment.

**Remaining gate:** Fresh go for these ten creates, the Entra browser RDP preview and two scoped role grants. Then deploy, verify guest bootstrap/Entra readiness, and have the user open a real Bastion browser session. Bastion/Windows VM/disk billing starts only once this deployment runs. No VPN or private connection from the laptop is required.

**Final status for this turn:** The post-what-if deployment form could not be answered because the user was unavailable. No deployment approval was inferred and no access resources/roles were created. A read-only Bastion CLI listing hit the missing optional `bastion` extension and failed on its installation prompt (`EOF when reading a line`); no extension was installed. Verification was changed to the documented ARM GET so this new path does not depend on that extension. Generic ARM inventory is used to confirm absence. The access-only code/tests/provider validation pass; deployment and real browser sign-in remain pending.

### No-VPN access deployment go

- After the deployment/preview/roles summary, the user replied **continue**, approving the validated ten-create access scope.
- Rechecked the confirmed enabled subscription, tenant, East US resource group and azd environment; no jumpbox exists. The default CLI context was not switched.
- Immediately before applying, the access-only what-if again returned **10 Create, 0 Modify, 0 Delete, 24 Ignore**, matching the approved scope.
- Starting only the access-only deployment. The existing vault password is not read from this laptop or rewritten; guest initialization will use Private Link. Phase 2+ remains unapproved.

### Access attempt: targeted repair required

- Deployment `advmcp-phase1-access-only` failed in `install-jumpbox-tools`, correlation ID `f0c0fdf0-2430-42a9-a411-7ce901659465`. VM and Bastion Basic exist; Bastion reports Succeeded and the Entra extension reports Succeeded.
- CSE stderr identified the root cause: `argument --query: invalid jmespath_type value: 'azure-cli'`. Windows stripped the embedded JMESPath key quotes. The installer now reads `az version --output json` and parses it in PowerShell.
- A live ARM read also showed the VM identity was null. The pinned AVM's `var identity` is conditional on a nonempty `managedIdentities` input; relying on its Entra-extension description was insufficient. The module now supplies explicit system-assigned identity configuration.
- The new scoped roles and guest credential initialization were not created, so the existing vault password has not yet been read by this VM.
- Repair plan: identity-only enablement on the existing VM, targeted CSE update, then the already-approved scoped roles/guest command. No VM recreation, OS-profile/password reset, new bootstrap password, Bastion reprovisioning or vault-secret write. Shared modules and a separate password-free repair entry point preserve the initial-create safety guard.

### Targeted repair validated

- Enabled the VM's already-approved SystemAssigned identity with the identity-only CLI operation. A fresh ARM read confirmed it persisted; no OS profile/password was patched.
- Fixed the installer to parse Azure CLI JSON in PowerShell and verified the exact invocation locally (`2.94.0`). The CSE command upper bound is now **7,440 characters**, still below **8,191**.
- Factored the tools extension and scoped access configuration into shared modules. The new repair entry point has **no password parameter** and no VM, NIC, disk, Bastion or vault resource write. The initial-create guard remains in place.
- Both access templates and full/network templates compile; guest credential tests, explicit identity regression, exact role scopes and password-free repair guard tests pass. All scripts parse.
- Provider validation helper reported **OVERALL: PASS**. Structured repair preview: **3 Create, 1 Modify, 0 Delete, 30 Ignore**. It modifies only the tools CSE and creates only the two previously approved scoped roles and managed initialization command. The helper's text-line counts include nested property changes and are not resource counts.
- Guest verification uses `--scripts @file` with temporary-file cleanup, avoiding further inline Windows quote parsing problems. No packages/extensions were installed on the laptop.
- Proceeding with this surgical repair under the existing access-scope approval; no architecture, role scope, network exposure or saved-password change is added.

### No-VPN access deployed; automated verification passed

**Deployment outcome:** The initial access deployment created the private VM, disk/NIC, Bastion Basic and public IP, audit diagnostics and Entra login extension. Targeted repair `advmcp-phase1-access-repair-only` subsequently reports **Succeeded**, timestamp `2026-12-03T00:39:16.969583Z`, correlation ID `ec26e2bc-53c7-4df1-8e94-95bce27c4b1a`. These are Azure-reported UTC timestamps.

Deployment ID:
`/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Resources/deployments/advmcp-phase1-access-repair-only`

[Repair deployment in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/deployments/advmcp-phase1-access-repair-only/overview)

The repair updated only the tools extension and created the two approved scoped roles plus the managed initialization command. No VM recreation, provisioning-password reset, laptop Key Vault secret read, vault-secret write, Bastion reprovisioning or extra runner/VPN was performed. System identity was enabled with an identity-only operation before the repair.

#### Live results

| Check | Verified result |
| --- | --- |
| VM | `vm-advmcp-jump`, private IP **10.40.1.4**, no public IP, final state Running |
| Bastion | `bas-advmcp-demo`, Basic, Succeeded; Standard public IP `pip-advmcp-bastion` |
| System identity | SystemAssigned, principal `f9af654b-781b-4d79-819d-c09b9aea5ba9` |
| Entra extension/device | `AADLogin`: Succeeded; guest `AzureAdJoined: YES`, `DeviceAuthStatus: SUCCESS`, target tenant matches |
| Tool extension | `install-jumpbox-tools`: Succeeded after corrected JSON version parsing |
| Private initialization | Managed `initialize-saved-credential`: Succeeded, exit **0**, no error; output only confirms saved private password use |
| Guest marker | `initialized: true`, `secretChanged: false`, private endpoint **10.41.2.4**, exact demo vault |
| Live roles | Operator VM Administrator Login at this VM; VM identity Secrets User only on this vault's `jumpbox-admin-password` secret |
| Network | Private subnets/NSGs, NAT attachments, Databricks delegation, both peerings and private DNS links passed |
| Guest tools | PowerShell **7.6.10**, Azure CLI **2.94.0**, Python **3.14.3**, Databricks CLI **1.29.0**, Edge **158.0.4370.45** |
| Guest egress / RDP | Entra discovery and ARM metadata HTTPS passed; RDP listener present |
| Vault | Public access **Disabled**, RBAC true, saved secret value unchanged and never returned to laptop/chat |
| Operations | No resource-group deployments remain Running |

During final verification, the VM was found **deallocated** and the managed command instance view temporarily showed Pending. No auto-shutdown schedule was present in the demo group; the cause was not inferred. Starting this approved demo VM allowed the guest/command verification to complete. Its final managed-command state is Succeeded/0, and a separate guest read confirmed initialization, Entra join and tool results.

Two verification-only issues were resolved without changing guest credentials: the managed-command `$expand` query is now passed through `--url-parameters` rather than an inline ampersand in a Windows command line; the VM-created OS disk receives required tags via a scoped **Merge**, preserving existing tags. A focused test rejects unexpected disks before any tag write. The policy-owned `MDE.Windows` extension reports Succeeded and is excluded only from application-tag checks; its configuration was not changed.

Sanitized final verifier output:

```text
Key Vault Private Link control-plane checks passed: 10.41.2.4. Client access has not been tested.
{"python":"3.14.3","edge":"158.0.4370.45","outboundHttps":"Passed: Entra discovery and ARM metadata","powerShell":"7.6.10","rdpListener":"Listening; Bastion browser sign-in still requires a human check","azureCli":"2.94.0","databricks":"Databricks CLI v1.29.0"}
Guest Entra join and private credential initialization verified.
No-VPN ARM/guest checks passed. REQUIRED MANUAL GATE: VM > Connect > Bastion > Microsoft Entra ID (Preview), then verify Edge.
```

Final local validation: all four Bicep entry points compile; both focused PowerShell test scripts pass, including the password-free repair and OS-disk merge safety. All scripts parse. CSE command upper bound remains **7,440 < 8,191** characters. The Azure CLI upgrade notice is informational.

#### User handoff: only remaining Phase 1 gate

1. Open [vm-advmcp-jump in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump/overview).
2. Select **Connect > Bastion**, then **Microsoft Entra ID (Preview)**. Sign in with the approved operator account in the demo tenant; MFA/Conditional Access still apply. Allow portal/Bastion pop-ups if prompted.
3. Confirm the Windows desktop and Edge open, then report that result. No VPN, local VM password or laptop Key Vault access is required.

**Phase 1 is not yet marked complete:** an actual browser sign-in is user-dependent and has not been performed by the assistant. Do not advance to Phase 2 until that gate is recorded. Bastion, the allocated VM/disk, NAT Gateways/public IPs, Private Link and DNS are now billable while retained; deallocating the VM does not stop Bastion/network/disk costs.
