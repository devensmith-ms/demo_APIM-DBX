# Private Databricks MCP build log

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

## 2026-12-03 - Phase 1 accepted; Phase 2 preparation

- The user confirmed **"bastion is working"** and requested the next phase. Record the browser access gate as user-confirmed, not an assistant-observed desktop/Edge session.
- Starting Phase 2 preparation only: Premium VNet-injected Databricks with the two specified workspace/browser-authentication private endpoints. Public workspace access remains Enabled until the explicitly planned Phase 6.
- Existing subscription, tenant, provider registration, delegated subnets/NAT and empty Databricks private DNS A-record set were rechecked. The managed resource group `rg-advmcp-dbx-managed` does not yet exist.
- Current Microsoft Learn guidance selects `NoAzureDatabricksRules` for classic compute Private Link even with public access Enabled. It also requires port 3306 in the private endpoint subnet NSG. The planned change is limited to adding 3306 to the existing customer-owned compute-to-private-endpoint rule.
- No Databricks workspace, endpoint, data, warehouse, metastore assignment, preview setting, user or later-phase resource has been created. A fresh go is required after Phase 2 what-if.

### Phase 2 implemented and validated (not deployed)

- Added `infra/phase2.bicep` and environment-backed parameters, using pinned AVM workspace `0.12.1` with stable workspace API `2024-05-01`, plus private-endpoint `0.12.2`. The live provider supports the chosen stable API; the latest `2026-01-01` schema was also inspected.
- Premium `dbw-advmcp-demo` uses the existing spoke host/container subnets, SCC/no public compute IPs, `publicNetworkAccess: Enabled` until Phase 6 and `requiredNsgRules: NoAzureDatabricksRules` for the specified classic Private Link path. Storage uses Standard LRS for this demo.
- Planned endpoints `pe-advmcp-dbx-ui` / `pe-advmcp-dbx-auth` target `databricks_ui_api` / `browser_authentication`, use existing `snet-dbx-pe`, and each gets a DNS zone group in existing `privatelink.azuredatabricks.net`.
- The wrapper refuses existing workspaces/orphaned managed groups or a pre-existing browser-auth DNS record instead of replaying public settings or replacing shared auth. It checks group/region/tags, provider and delegated subnet NSG/NAT/DNS prerequisites, then gates deployment on explicit approval.
- Added selected-scope post-deploy verification: workspace contract, endpoint approval and target/group/subnet, service-managed NIC addresses, all zone-group A records versus NIC/live zone, both links, exact NSG rule, private DNS/HTTPS from the existing jumpbox, and read-only operator metastore assignment via the documented Unity Catalog API. No guest token or response body is logged.
- A missing/wrong/unauthorized metastore stops verification with account-admin instructions; no metastore is created or assigned automatically. The Managed MCP Servers workspace toggle and jumpbox browser SSO are explicit post-deploy gates, not inferred from ARM success. No compute is started.

| Validation | Result |
| --- | --- |
| Bicep / script syntax | Phase 2 compiles without code/type/linter warnings. Every PowerShell script parses. |
| Focused tests | Workspace/SCC/public-state contract, exact NSG access, endpoint-family isolation, scope/deletion/modification/approval guards and metastore stop conditions passed. Entra token use is subscription-scoped; HTTP failures redact tokens/body. Guest DNS fails closed on public resolution. Existing Phase 1 guard tests passed. |
| Provider validation | Shared Azure CLI core helper: **OVERALL: PASS** (CLI/authentication/build/group validation/what-if). |
| Structured what-if | **5 Create, 1 Modify, 0 Delete, 33 Ignore**, all in `rg-advmcp-demo`. Exact ignored JSON: `.azure\advmcp\phase2-whatif.json`. Text helper line counts include nested properties, not just resources. |
| Exact modification | Only `nsg-advmcp-dbx-pe/securityRules/AllowComputePrivateLink` adds port **3306**. Source/destination, priority and existing ports unchanged; Databricks compute NSG is not redeployed. |
| Capacity / policy | Databricks Registered/East US supported. Private endpoints 1/65,536 and NICs 4/65,536 used; need two each. Effective ARM permissions are unrestricted; visible policy assignments unchanged and provider validation returned no denial. Service-created resources remain subject to runtime policy. |
| Preserved state | No Azure resource or metastore/preview/role/secret change; no local dependency install, PAT, shared service principal, compute start or Phase 1 reprovision. |

Five creates: the workspace, two endpoints and two DNS zone groups. `rg-advmcp-dbx-managed`, workspace storage and service-managed NSG rules are created by Databricks itself and are not fully expanded by what-if; do not modify those managed resources.

**Post-deployment admin steps:** If the metastore check fails, an account admin must assign the East US metastore at **Account Console > Catalog > metastore > Workspaces > Assign to workspace**. For the requested workspace MCP routes, a workspace admin must use **username (top bar) > Previews > Managed MCP Servers = On**. If the toggle is unavailable, stop and involve the admin/Databricks contact. Genie/SQL content is Phase 3. Do not silently substitute Enhanced Unity Gateway or its endpoint family. Full Entra-user MCP handshake/tool acceptance remains Gate A in Phase 3.

**Deployment gate:** Await a fresh go for Phase 2 only in the same subscription/East US. Expected provisioning remains approximately 15-35 minutes, not a guarantee. New managed storage and two private endpoints/DNS processing add costs; this phase creates no SQL warehouse, cluster, synthetic data, APIM or Entra application.

**Stopping at the explicit phase gate:** The post-what-if form presented the exact five-create/one-NSG-update scope, target, staged public-access setting and additional costs. The user was unavailable to answer; no deployment approval was inferred. Phase 2 remains implemented and validated only. A final check confirms `rg-advmcp-dbx-managed` still does not exist. Phase 1 is unchanged. Generated validation templates were removed; the ignored Phase 2 what-if remains available for review and must be refreshed before a later deployment.

### Phase 2 deployment go

- The user subsequently replied **go**, approving the presented Phase 2 scope.
- Rechecked the confirmed enabled subscription/tenant, East US resource group and azd environment. The existing jumpbox is Running for private-network verification.
- Reran Phase 2 what-if immediately before deployment: **5 Create, 1 Modify, 0 Delete, 33 Ignore**, matching the approved workspace/endpoints/DNS groups and single 3306 NSG addition.
- Starting only the incremental Phase 2 deployment. Public workspace access remains Enabled as planned; no warehouse, cluster, data, Entra app, APIM, Key Vault change or Phase 3+ action is included.

### Phase 2 endpoint concurrency failure

- Initial `advmcp-phase2` deployment failed with `ConcurrentUpdateError` in `pe-advmcp-dbx-auth`: **"Workspace update could not be completed because it has been updated by another process."** Correlation ID `6e0f7926-c0bc-48ff-bba4-3097d3bd35d4`.
- Workspace `dbw-advmcp-demo` is Succeeded at `https://adb-7405604969099787.7.azuredatabricks.net/`, public access Enabled. The UI/API endpoint is Succeeded; browser-auth endpoint is Failed (its connection metadata is Approved). No deployment is still Running.
- Root cause: both endpoint resources update the same workspace and were created in parallel. The shared Bicep endpoint module now uses `@batchSize(1)` so future initial deployments serialize them.
- Added a browser-auth-only repair entry point and explicit wrapper/what-if guard. Repair waits for the workspace/UI endpoint and validates the existing auth target, then updates only `pe-advmcp-dbx-auth` and its DNS group. It does not redeploy the workspace, UI endpoint, NSG rule or managed resource group and does not change public access or endpoint families.
- This is a targeted completion of the already-approved Phase 2 scope, not a new architecture or fallback. Validate repair before execution; do not delete/recreate the workspace.

### Browser-auth repair validated

- Both Phase 2 Bicep entry points compile; serial endpoint-deployment regression and auth-only scope tests pass. All PowerShell scripts parse.
- Provider validation helper: **OVERALL: PASS**. Structured repair preview: **1 Create, 1 NoChange, 39 Ignore, 0 Modify, 0 Delete**. The only create is the missing auth DNS zone group; the failed auth endpoint's desired configuration is unchanged and will be resubmitted for provisioning.
- UI endpoint/workspace are stable and jumpbox is Running. The repair wrapper confirms the existing workspace/configuration and exact endpoint groups/targets before applying. No workspace/NSG/UI-endpoint/managed-group write is in the repair template.

### Phase 2 deployed; network and Unity Catalog checks passed

The browser-auth-only repair completed successfully. ARM deployment `advmcp-phase2-endpoint-repair` is **Succeeded**, timestamp `2026-12-03T20:25:32.142706Z`, correlation ID `e1167d9a-5195-419a-a171-55850a773041`. The original `advmcp-phase2` remains a historical Failed deployment due to concurrent endpoint creation; it was not hidden, deleted or replayed.

[Repair deployment in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/deployments/advmcp-phase2-endpoint-repair/overview)

Resource ID base: `/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers`.

| Live item | Verified result |
| --- | --- |
| Workspace | `Microsoft.Databricks/workspaces/dbw-advmcp-demo`, Premium, East US, Succeeded |
| Workspace ID/URL | `7405604969099787`; [https://adb-7405604969099787.7.azuredatabricks.net/](https://adb-7405604969099787.7.azuredatabricks.net/) |
| VNet/SCC | Exact existing spoke/host/container parameters match; `enableNoPublicIp: true` |
| Staged ingress | `publicNetworkAccess: Enabled`, `requiredNsgRules: NoAzureDatabricksRules`; no Phase 6 lockdown |
| Managed group | `/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-dbx-managed`; `managedBy` is this exact workspace |
| UI/API endpoint | `Microsoft.Network/privateEndpoints/pe-advmcp-dbx-ui`, `databricks_ui_api`, Approved/Succeeded |
| Browser endpoint | `Microsoft.Network/privateEndpoints/pe-advmcp-dbx-auth`, `browser_authentication`, Approved/Succeeded |
| Private placement | Both use existing `snet-dbx-pe`; named service-managed NICs/addresses verified |
| Workspace DNS | `adb-7405604969099787.7` A record: **10.41.2.5** |
| Browser DNS | `eastus.pl-auth`: **10.41.2.6**; `eastus-c3.pl-auth`: **10.41.2.7** |
| Zone groups/links | Both endpoint `databricks` groups ready; all A-records match NICs/live zone; both existing VNet links complete with registration false |
| NSG | Exact compute-to-PE rule verified with 443, 3306, 6666, 8443-8451; no wider source/destination |
| Private guest probes | Jumpbox resolved all endpoint-derived hostnames privately and reached workspace HTTPS |
| Unity Catalog | Read-only Entra-operator GET returned this workspace's metastore assignment **28edc895-8d9a-4bdc-8e12-c84094199675** |
| Customer RBAC | Live workspace-scope query returns no new role assignment, matching the template's intent; no tenant/admin-consent change |
| Preserved boundary | Key Vault remains public-access Disabled/RBAC true |
| Operations | No resource-group deployments remain Running; no compute, data, warehouse, APIM or Entra application created |

Sanitized post-deployment verifier output:

```text
Databricks private DNS and HTTPS probes passed. No token, response body, SSO session or compute was used.
Unity Catalog assignment verified: 28edc895-8d9a-4bdc-8e12-c84094199675.
Workspace URL: https://adb-7405604969099787.7.azuredatabricks.net
WARNING: Phase 2 preview/browser gates remain: workspace admin > username > Previews > Managed MCP Servers = On; then verify the workspace UI in jumpbox Edge.
```

**Remaining user/admin checks:** Open the workspace URL in jumpbox Edge through Bastion and confirm browser SSO works. As workspace admin, click **username (top bar) > Previews**, enable **Managed MCP Servers**, and confirm Genie is available. If the toggle or Genie is unavailable, stop for workspace/account admin or Databricks assistance; do not switch endpoint families without approval.

The metastore REST read confirms assignment, **not** legacy MCP bearer-token compatibility or tool execution. Phase 3 Gate A is still mandatory before APIM spend. Phase 2 is not marked fully complete until the browser/preview checks are recorded.

**Cost state:** Managed workspace storage and two Databricks private endpoints/DNS processing now add costs to the existing foundation. No SQL warehouse or classic cluster was started; managed-group resources remain provider-owned and were not manually altered.

## 2026-12-03 - Phase 2 accepted; Phase 3 code prepared

The user confirmed **"Everything works in Databricks"** and requested Phase 3. Browser/preview availability is recorded as user-confirmed rather than assistant-observed. Phase 3 preparation is complete locally, but its real user inputs/live Plan are blocked as described below. No content/compute/grant change has been applied.

### Implemented scope

- `Invoke-Phase3.ps1` defaults to a GET-only Plan with workspace/metastore/user/content collision checks. Apply requires a fresh go and explicit flag, and refuses pre-existing demo warehouse/catalog/Genie objects rather than overwrite/drop or duplicate them.
- New Small serverless warehouse request has one cluster max/min and 10-minute auto-stop; it does not edit the existing starter warehouse.
- `sql/phase3-retail.sql` contains fourteen initial-create statements: catalog and three schemas, 40 stores, 20 brands, finance margin data, exactly 50,000 deterministic sales rows, mapping-table row filter applied before load, and the two JSON-returning SQL functions.
- Demo A maps only to West and gets finance SELECT; demo B maps only to East and has no finance grant. The setup operator has four explicit region mappings for count verification, not an administrator bypass. Both SQL functions repeat the `session_user()` region check because function-body authorization uses the owner. Demo users receive no mapping-table access, ownership or write privilege.
- Workspace/SQL entitlements, CAN USE and CAN RUN are scoped to the supplied users and new warehouse/Genie; ACL updates use PATCH rather than replace all ACLs. Existing/inherited finance access for B causes a stop rather than an unrelated revocation.
- Genie creation uses the documented serialized-space API and three sales tables. Non-secret state IDs/stages are saved in ignored local configuration for explicit partial-run recovery.
- `Invoke-GateA.ps1` and `tests/gate_a.py` use a separate user-A Azure profile and official MCP **1.30.0** streamable HTTP client. User/tenant/audience/expiry are checked before requests; initialize, tools/list and one known safe tools/call run for functions and Genie. HTTP status/challenge/body evidence is redacted, errors fail closed, and no PAT/operator/shared identity/auth fallback is used.
- The schema-only function route from the specification remains the default probe. Current docs show a function-name suffix; the client stops if the schema route fails and requires explicit separate approval before the suffix flag is used. It never silently switches to Unity Gateway.

### Observable validation and blockers

| Check | Result |
| --- | --- |
| Demo inputs | UPNs absent from ignored azd config. User unavailable to answer the form. No replacement/example identities were used for cloud operations. |
| Actual Plan gate | `Invoke-Phase3.ps1 -Mode Plan` stops at `Missing DEMO_USER_A_UPN ... No Phase 3 changes allowed.` It has not produced a complete live plan or authorization to Apply. |
| CLI setup | Local `databricks` command was missing. Installed official CLI **1.30.0** only under ignored `.azure\tools`, verified SHA-256 `c0f6611d641d794f5aa542f67f6058b3d77a45b187a63ba7e46100fe4c980938`. No PATH change or global skill installation. |
| CLI auth | Databricks `azure-cli` auth failed with **AADSTS50020**, using a default user not present in the demo tenant. Explicit workspace/config isolation did not cure the tenant-selected default. No logout/default switch or account invitation was attempted. Use an isolated operator Azure profile with the confirmed tenant/subscription. |
| Independent read-only inventory | Explicitly subscription-scoped Entra REST GETs succeeded: existing **Serverless Starter Warehouse**, Small/serverless, auto-stop **10**, **STOPPED**. Demo catalog `adv_mcp_demo` and Retail Sales Assistant Genie are absent. These GETs are not a successful Databricks CLI Plan or Gate A. |
| Python environment | Initial ARM environment lacked pip and could not build cryptography. The existing x64 Python **3.14.3** plus ignored `.azure\gate-a-venv` installed binary wheels successfully. No new machine-wide interpreter. MCP **1.30.0**, HTTPX **0.29.0**, JSONSchema **4.26.0**; `pip check` passes. |
| PowerShell / SQL guards | All scripts parse and `Test-Phase3Local.ps1` passes real/distinct principal, approval/API boundary, safe grants/filter ordering/session identity and failed-statement tests. SQL splits into **14** statements. |
| Generator math | Local deterministic check: **50,000** rows, **12,500** per West/East/Central/South. SQL has not run in Databricks; actual count/security verification is in Apply. |
| MCP protocol fixtures | Four tests pass with the real SDK/MockTransport, including initialize/notification/discovery/call sequencing, delegated identity guards and HTTP rejection/redaction. Python syntax checks pass. No real user token was sent to an MCP endpoint. |

### Required continuation

1. Supply real `DEMO_USER_A_UPN` / `DEMO_USER_B_UPN` through ignored azd environment values.
2. Sign in as the authorized setup operator using a separate `.azure\operator-azure` profile; do not logout/switch the shared default. The README contains exact isolated-login/Plan commands.
3. Run the full GET-only Plan, review its proposed SQL/user/warehouse/Genie changes, then give a fresh go before Apply. Serverless execution is billable.
4. After Apply and its count/grant checks, run `Invoke-GateA.ps1 -Login` and sign in interactively as **user A** in `.azure\advmcp\gate-a-user-a`. Real user functions **and** Genie initialize/list/call must pass before Phase 4/5 or APIM spend.

No Phase 3 warehouse, data, user/grant, Genie, Azure resource, ingress, preview or metastore modification was made. Existing foundation/Private Link costs continue; Phase 3 compute was not started. The observed unrelated `.vscode/settings.json` skill-location change was not edited or reverted.

### Phase 3 demo inputs received; operator sign-in still pending

- The user supplied both demo UPNs. Saved them using `azd env set` only in the ignored `advmcp` environment; do not copy their values into committed SQL, scripts or this log. A remains West/finance allowed; B remains East/no finance. Account names are not evidence of Databricks admin privileges.
- Rechecked the shared Azure CLI default and confirmed it still targets a different tenant/subscription. No logout or default-account switch was performed there.
- Opened a browser login with a separate `.azure\operator-azure` profile, scoped to the confirmed demo tenant and Azure Databricks resource. It did not complete while the user was unavailable; stopped only that waiting process. No authentication success was inferred or tokens copied from another profile.
- Both inputs are now available. The next prerequisite is the documented isolated operator sign-in, followed by the GET-only Phase 3 Plan and a fresh go before Apply. Gate A still requires a separate later sign-in as user A.
- No Databricks data, user/grant, warehouse, Genie, compute, Azure resource or ingress change was made.

### Retried operator login and live Phase 3 Plan succeeded

- At the user's request to try login again, reopened the separate `.azure\operator-azure` browser authentication. It completed with the confirmed demo tenant/subscription and user principal type. The normal shared/default CLI profile was not changed.
- The first authenticated read-only Plan exposed a valid SCIM empty-result shape: both analyst lookups returned zero matches with no `Resources` field. Corrected that strict-mode parsing bug and added focused tests; malformed counts/principals, inactive users and admins still fail explicitly.
- Reran `Invoke-Phase3.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` successfully. Actual CLI workspace/metastore/warehouse/catalog/Genie/user GET checks passed. Both supplied users will be added to this workspace; account names do not prove their tenant/account privileges.
- Reviewed the saved ignored `phase3-plan.json`: one new Small serverless warehouse with max/min one cluster and ten-minute auto-stop, fourteen SQL statements for 50,000 deterministic sales rows, twelve scoped grant statements, two analyst users, and Retail Sales Assistant Genie over three sales tables. A remains West/finance allowed and B East/no finance; the operator is distinct.
- Local Phase 3 tests and changed-script syntax checks passed. A post-plan warehouse GET confirms only the existing Serverless Starter Warehouse, still **STOPPED**.
- No Apply, SQL execution, user/grant change, warehouse start, Genie creation or live MCP call was performed. The successful Plan is not proof of SQL runtime execution or Gate A. A fresh post-plan go is required before serverless charges begin, and Gate A later requires a separate user-A interactive login.

### Phase 3 Apply go received

- The user replied **go** after the successful live Plan and billable serverless execution summary.
- Rechecked the isolated operator profile: confirmed demo tenant/subscription and user principal type; no prior `phase3-state.json` exists.
- Applying only the new demo warehouse/catalog/data/filter/functions, the two analyst users/scoped grants and Retail Sales Assistant Genie. Existing starter warehouse, Azure/Key Vault networking, APIM and Phase 4+ are outside scope.
- The wrapper refreshes its GET-only inventory before any write. Actual data counts/privileges and separate user-A Gate A remain required; no admin/REST result is treated as MCP evidence.

### Phase 3 initial catalog failure and storage recovery

- Created warehouse **3db7736e8cb7e84c** (`advmcp-demo-sql`, Small/serverless, auto-stop ten minutes) and both supplied workspace users. The first SQL statement failed, ID `01f1ef66-6bf5-13e0-bb89-d76a95f32e3c`, with `INVALID_STATE.UC_METASTORE_STORAGE_ROOT_URL_NOT_FOUND_WITH_DEFAULT_STORAGE`: no metastore storage root is configured. The catalog was not created.
- Current docs confirm classic workspaces need an explicit catalog managed location when no metastore root exists; serverless SQL does not turn the workspace into a serverless workspace. No undocumented Default Storage property or UI workaround was guessed.
- Read-only inventory found the existing workspace external location `dbw_advmcp_demo`: writable, matching workspace ID and backed by the exact storage account in the provider-owned managed group. [Managed storage guidance](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-storage/managed-storage) supports a catalog root inside an existing external location.
- SQL now sets the catalog location to a separate `/adv_mcp_demo` child of that validated location. No Azure resource or metastore/external-location/storage-credential change, new identity or broader grant is included.
- Added narrow `-ResumeCatalogCreation` recovery: require saved `warehouse-created` stage and exact warehouse ID/settings/tags; preserve already-added users; still reject existing demo catalog/Genie. Focused tests validate managed-group/workspace ownership and path safety. The real GET-only recovery Plan passed using the same existing warehouse.
- Corrected the directly related finance-check parser to read documented object-shaped effective privileges (`privileges[].privilege`), with a focused inherited-SELECT regression test. All changed PowerShell parses and Phase 3 safety tests pass.
- Continuing the approved content scope using existing workspace storage, without duplicating compute/users or weakening any policy. Warehouse execution is billable with ten-minute auto-stop while retained.

### Phase 3 content deployed; Gate A pending

- The approved storage recovery succeeded: catalog `adv_mcp_demo` uses the validated workspace external-location child path. All fourteen SQL statements and twelve grants completed; no existing data was dropped/replaced and no Azure storage/metastore/credential/policy change was needed.
- Genie creation then failed. An isolated operator REST retry confirmed HTTP **400**, `INVALID_PARAMETER_VALUE`, message **"Invalid export proto: data_sources.tables must be sorted by identifier"**, request ID `9892227a-2a0a-4b0d-bc09-4f9b5cdf484c`. No Genie existed after either rejected request.
- Reordered the serialized sales-table identifiers alphabetically and added a regression test. Focused Phase 3 safety tests and changed PowerShell parser checks passed. The wrapper now saves `sql-created-genie-pending` before trying Genie, so a later API failure does not appear to be a warehouse-only stage.
- Read-only recovery verification confirmed the catalog managed root, 40 stores, 20 brands, 20 finance rows, row-filter DDL and both SQL functions. Sales counts are exactly **50,000**, with **12,500** in each of Central/East/South/West. Operator `sales_summary('West')` returned 12,500 rows and revenue 3,305,949.12; the top-brands function returned three ranked brands.
- Both analysts are active non-admin workspace users with workspace/SQL entitlements and warehouse CAN USE. Effective sales SELECT, both function EXECUTE grants, catalog/sales-schema usage and A finance-schema usage were checked. A has finance SELECT; B has no effective SELECT/ALL_PRIVILEGES/OWN on finance; neither has these privileges on the security mapping table.
- Surgical continuation created only Genie **01f1ef68f3b6170aadf8374f146628ac**, title **Retail Sales Assistant**, with warehouse **3db7736e8cb7e84c** and exactly the three sales data sources. The live permission-level API confirms CAN RUN is supported. Patched only the two approved CAN RUN grants and independently read them back.
- Ignored runtime state is now `content-created-gate-a-pending`, with warehouse/Genie IDs and 50,000 rows. No warehouse/user/data/grant replay or modification of the starter warehouse was performed.
- Starting Gate A with interactive demo-user-A sign-in in its separate Azure CLI directory. **Not yet verified:** analyst runtime row isolation, Genie query execution or Entra-user MCP initialize/list/call. No Phase 4/5/APIM spend, auth/route substitution, Key Vault/network change or public-access lockdown.
- The isolated login is waiting for account selection/authentication; it has been left running for the user. No live MCP request or Gate A result exists yet. All four official-SDK fixture tests passed, and the shared/default Azure CLI tenant/subscription was independently confirmed unchanged. Related documentation passes the whitespace check with Windows CRLF recognized; no file line-ending conversion was needed.

### Gate A browser sign-in retry

- The user requested **continue trying**. The previous `phase3-gate-a-login` process had been stopped when its turn was aborted; no completed user-A authentication was cached.
- Running the Gate A client without another login produced a sanitized local Azure CLI `Please run 'az login'` error. The ignored result has `passed: false`, `endpoints: []` and `route_fallback: false`. This is not a Databricks rejection: no MCP endpoint was contacted.
- Retried `Invoke-GateA.ps1 -Login` in `phase3-gate-a-browser-retry`, with `AZURE_CORE_ENABLE_BROKER_ON_WINDOWS=false` and `AZURE_CORE_LOGIN_EXPERIENCE_V2=off` scoped only to that child PowerShell process. Azure CLI confirms the browser opened the target tenant's authorization page. The isolated user-A directory, Azure CLI client, Databricks Entra resource and guarded MCP routes are unchanged.
- Browser authentication still requires demo user A. The user was unavailable to acknowledge the sign-in form; credentials, MFA or identity substitutions were not attempted. The login is left running so it can continue once authentication completes. Verified content remains intact, and Phase 4/5 remains blocked on real functions and Genie Gate A.

### Phase 3 Gate A passed with actual user A

- The user confirmed **"I logged in"**. The browser retry completed successfully in the isolated user-A directory. The client's tenant, delegated-user identity, Azure Databricks audience and token-expiry guards passed; no token value was logged.
- Both original managed MCP routes completed `initialize`, `tools/list` and successful `tools/call` with protocol **2025-11-25**:
  - Functions: `https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/functions/adv_mcp_demo/sales`. The schema-only route worked unchanged and exposed `sales_summary` and `top_brands_by_region`. User A's `sales_summary('West')` returned **12,500** rows and revenue **3,305,949.12**.
  - Genie: `https://adb-7405604969099787.7.azuredatabricks.net/api/2.0/mcp/genie/01f1ef68f3b6170aadf8374f146628ac`. Both the query and poll tools were discovered. The first query call was accepted with `PENDING_WAREHOUSE`; this was not represented as a completed SQL result.
- Polled that same conversation/message using the advertised MCP poll tool and the same guarded Entra user identity. Final Genie status **COMPLETED**, SQL statement `01f1efff-800d-1f64-af87-9b60da770600` **SUCCEEDED**. The generated SQL grouped all visible regions with only a non-null-region predicate, not a West-specific restriction. It returned one row: **West, 3,305,949.12**, demonstrating A's live row filtering through Genie.
- Persisted sanitized endpoint/protocol/call evidence plus `genie_query_completion` in ignored `gate-a-result.json`. Verified that evidence before advancing ignored runtime state to **phase3-complete**. The wrapper now persists this completion stage after client success and accepts completed content for later Gate A reruns. The standard client tests protocol/tool acceptance; a future pending Genie query still requires polling before claiming SQL completion.
- Cached token acquisition also works under the normal wrapper environment; no repeat login was needed. Independently confirmed the shared/default Azure CLI tenant/subscription is unchanged.
- Validation passed: focused Phase 3 safety tests, all **four** official-SDK fixture tests and the completion wrapper's PowerShell parser check. No PAT, alternate token family, function-name suffix, Unity Gateway, shared backend identity or APIM was used.
- **Phase 3 and Gate A are complete.** This does not claim user B's runtime/negative-access tests. Phase 4 Entra registrations, Phase 5 APIM and Phase 6 public-access lockdown have not started; wait for the next phase's explicit go.

### Phase 4 prepared and validated; deployment awaiting go

- The user requested **Continue** after Phase 3, authorizing the next phase's preparation/validation, not bypassing its fresh deployment-go gate.
- Initial GET-only inventory found the setup operator's previous Global Reader/Fabric/Purview roles but no supported admin-consent role. No apps were created. After the user stated **"my setup account now has the active application-admin role"**, a fresh Graph check found a supported active role (**Global Administrator**) and the consent prerequisite passed. The agent did not activate PIM, assign roles or change consent policy.
- Implemented native Graph Bicep `v1.0:1.0.0` modules: first bootstrap the two apps/enterprise applications, then configure the gateway's app-ID URI/preauthorization, exact UAMI FIC and two delegated `AllPrincipals` grants. Separating these avoids gateway/client dependency cycles. No fallback to a secret or alternate identity.
- Existing APIM UAMI: principal ID **6d60f6be-623d-44f9-a0c8-4c12721c6bcc**, client ID **c353b3ef-84c8-4471-9129-85e76eb8fef6**. Federation uses the principal ID as subject, the demo tenant v2 issuer and `api://AzureADTokenExchange`. The identity is not attached to any new compute resource.
- Existing AzureDatabricks principal **631465fc-1257-498d-936a-66cb3378ccc4**, enabled delegated `user_impersonation` scope **739272be-e143-11e8-9f32-f2801f1b9fd1**, verified live. Gateway receives only that delegated API permission; the public client receives only gateway `mcp.access`. Both have single-tenant audience; gateway access tokens use Graph `api.requestedAccessTokenVersion: 2`.
- Confirmed current VS Code client ID **aebc6443-996d-45c2-90f0-388ff96faa56** in Microsoft's published MCP authentication guidance. Preauthorization covers only that ID, Azure CLI and the new demo client. No extra Microsoft first-party service principals are provisioned.
- At **2026-12-04T16:44:24.4755998Z**, warning-free compilation, all focused Phase 4 tests and parser checks passed. The live `Invoke-Phase4.ps1 -Mode Plan` passed twice with **ReadyForApproval** after role activation, including Graph/ARM GET inventories and ARM Template-level validation. Both app display names/unique names and matching enterprise applications remain absent.
- Microsoft documents Graph Bicep what-if as unsupported. The exact ignored JSON change plan, parameters and compiled template are used instead; no empty ARM preview or template-only validation is represented as proof of directory writes or a successful OBO exchange.
- Policy/role review: zero visible inherited Azure policy assignments at the RG; tenant app creation allowed; no Azure/Entra role assignments or application permissions in the generated templates. Key Vault policy behavior is unchanged. No Node.js, Docker or application runtime is involved.
- New wrapper defaults to Plan, requires explicit isolated operator context/Gate A/consent authority, gates Apply on a fresh `-Approve`, saves partial deployment state, and verifies apps, scopes, preauthorization, FIC, absence of secrets and both exact consent grants through Graph reads. It will not adopt existing app names or blindly replay a partial deployment.
- **Not deployed:** no Phase 4 app, enterprise application, FIC or organizational consent grant; no new APIM/Entra role/network/Databricks/Key Vault change. Shared/default Azure CLI context was independently confirmed unchanged. Await fresh Phase 4 go; actual MI assertion/OBO runtime remains Phase 5 work.
- The azure-validate workflow completed through `UpdateStatus`; plan status is **Validated**. The fresh Phase 4 approval form listed the exact app/FIC/delegated organizational grants and exclusions, but the user was unavailable to answer. No deployment approval was inferred; Apply remains blocked on that go.

### Phase 4 deployment go

- The user subsequently replied **go**, approving the validated Phase 4-only directory scope and its two organizational delegated consent grants.
- Confirmed the completed validation workflow, populated validation proof and ready plan with no blockers or existing Phase 4 deployment state. Reusing the previously confirmed demo subscription/tenant, East US group and isolated operator profile; no shared-default switch, new environment, role assignment or later-phase resource is included.
- Starting guarded Apply, which refreshes scope, collisions, active authority and template validation before the native Graph Bicep deployment, then verifies exact directory settings.

### Phase 4 federation resource-key repair

- Initial deployment `advmcp-phase4` failed in nested configuration validation, correlation ID `328f49df-f956-4a70-8794-ab0969ec63b7`. Bootstrap `advmcp-phase4-apps` succeeded and created the two exact apps/enterprise applications; no configuration deployment was created.
- The runtime rejected the nested Graph FIC `name`: **"must be a string of the form '{parent}/{child}'"**. The pinned Graph extension requires the parent application's `uniqueName` in that resource key even when declared inside its parent Bicep resource. The [official Graph Bicep sample](https://github.com/microsoftgraph/msgraph-bicep-types/blob/main/quickstart-templates/create-fic-for-github-actions/main.bicep) confirms the composite-name syntax.
- Fixed only the FIC resource key to `${gateway.uniqueName}/${prefix}-apim-managed-identity`; the actual credential's child name, principal/issuer/audience and approved trust are unchanged. Added a compiled-shape regression and strict read-only bootstrap verification that rejects preexisting configuration, credentials or grants.
- Independently read the successful bootstrap outputs and verified exact app/client/SP IDs, tagged ownership, single-tenant/public-client/v2 scope/delegated-permission settings, and absence of FIC/consent/configuration. Saved those non-secret IDs in ignored recovery state. No app, principal or grant was duplicated.
- Corrected full-template compilation, focused tests and PowerShell parsing pass. The configuration module alone also passed **Provider-level** validation using the saved exact IDs, stronger than the initial root Template-level validation. The ignored repair plan/parameters/template target only gateway configuration, the FIC and two approved consent grants; no app-bootstrap replay or new identity.
- Proceeding with this surgical configuration-only repair under the existing Phase 4 go, without broadening the delegated scopes or changing any other phase.

### Phase 4 deployed and verified

Bootstrap `advmcp-phase4-apps` succeeded. After correcting the Graph-only composite resource key, deployment **advmcp-phase4-configuration-repair** reports **Succeeded**, timestamp **2026-12-04T17:16:56.022704Z**, correlation **97873ccf-01b5-4054-b484-3644f0d55105**.

[Successful configuration deployment](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/deployments/advmcp-phase4-configuration-repair/overview)

| Object | Verified ID |
| --- | --- |
| Gateway application/client ID | `7cf24418-5c51-4056-9484-537cf3d1a01a` |
| Gateway app object ID | `aa956727-3d0f-4932-a3c3-cfa3fefe1e72` |
| Gateway enterprise application/SP | `c0cd4038-a493-4485-8456-58e0c0b291d7` |
| Demo application/client ID | `53edffaa-d522-476f-a5bb-0a50fab2f8e6` |
| Demo app object ID | `2121a795-74b9-4fc6-a0da-0644e22750f7` |
| Demo enterprise application/SP | `5ac433a6-f810-44de-bd91-e3cdad505763` |
| `mcp.access` scope ID | `d0df6b36-70d3-541f-8d25-ced3f625f412` |
| Gateway FIC | `3a1acfde-7969-4d91-be1a-5fd472bbb7f7` |

- Gateway scope is **api://7cf24418-5c51-4056-9484-537cf3d1a01a/mcp.access**. Verified single-tenant audience, v2 token configuration, only the one enabled admin scope, and only the three approved preauthorized client IDs.
- Demo client is single-tenant/public with only `http://localhost`, no implicit grants and only delegated gateway `mcp.access`.
- Actual FIC name is **advmcp-apim-managed-identity**, issuer **https://login.microsoftonline.com/90c138d3-4b61-4f68-8edd-6af0424b2569/v2.0**, subject **6d60f6be-623d-44f9-a0c8-4c12721c6bcc**, and sole audience **api://AzureADTokenExchange**. The parent/child composite name is a Graph deployment resource key, not an expansion of the credential trust.
- Independently read the exact two organizational delegated grants: gateway SP -> AzureDatabricks SP `631465fc-1257-498d-936a-66cb3378ccc4`, scope **user_impersonation**; demo client SP -> gateway SP, scope **mcp.access**. Both are `AllPrincipals`, with no extra scopes.
- Live verification confirmed expected app ownership/demo tags, enabled same-tenant service principals, no secrets/certificates/app roles, exactly one named app/SP per kind, and no duplicates from recovery.
- The repair itself succeeded on the first configuration-only deployment. Post-deployment verification then encountered a transient CLI `ConnectTimeout` to Graph while reading the gateway SP; runtime state was safely left at `deployed-verification-pending`. Rerunning **Verify only** passed all Graph checks and persisted **phase4-complete**. No second deployment or directory write was used to address that network timeout.
- Corrected full-template build, focused Phase 4 tests and changed PowerShell parser checks pass, including the composite-name and untouched-bootstrap regressions. Independently confirmed the shared/default Azure CLI tenant/subscription is unchanged.
- **Phase 4 complete.** The original failed parent deployment remains historical; the successful bootstrap/repair and current Graph state are the completion evidence. No APIM, managed-identity attachment, Key Vault, Databricks, network/policy or lockdown change was made. Runtime managed-identity assertion/OBO is not yet tested and belongs to the separately approved Phase 5.

### Phase 5 implementation; live validation blocked on publisher contact

- The user requested **Continue with Phase 5**. Prepared the existing architecture only; no APIM deployment go was inferred.
- Current official external-VNet guidance confirms classic Developer injection support and an optional customer-owned public IP. Use the platform-managed IP, avoiding an extra public-IP resource/cost. The existing `snet-apim` is unused, undelegated `10.40.0.0/24`, with the expected NSG and Storage service endpoint. No network edit is planned.
- The target provider is registered and supports stable API `2024-05-01`; proposed global name **apim-advmcp-demo** is available. Existing App Insights/Log Analytics are references, not redeployments. No APIM service exists in the demo group.
- Implemented native Bicep with exactly sixteen intended creates under the new APIM service: classic Developer/External/UAMI, named values, private backend, one subscription-free HTTPS HTTP API, three wildcard methods, policy, logger and zero-body/zero-header diagnostics at service and API scopes. No per-server MCP registration or AI gateway.
- Corrected the supplied policy's risks before generation: preserve the caller assertion before the MI policy, URL-encode both assertions, do not trace token-exchange bodies, validate delegated user/tenant/audience/expiry, and bound per-user cache TTL by 2,700 seconds and token lifetime minus sixty seconds. MCP responses are neither read, cached, buffered nor followed across redirects.
- Prepared Plan/Apply/Verify/Gate orchestration with persisted Phase 3/4/Graph checks, real publisher input, initial-create/partial-state guards, exact create-only what-if boundaries, jumpbox private-DNS reuse, explicit 401/Bearer checks and a separate official-SDK gateway gate. No credential or shared identity fallback.
- The SDK gate reuses the known isolated A profile, requests gateway `mcp.access`, validates the gateway audience, and checks the actual West 12,500-row/revenue result through APIM plus Genie tool acceptance. The shared identity guard gained an explicit keyword-only audience parameter; direct Gate A still defaults strictly to Databricks and rejects a gateway token unless separately opted in. Pylance confirms all six call sites remain compatible.
- Warning-free local Bicep build, policy XML checks, PowerShell parsing and focused streaming/privacy/caller-preservation/expiry/create-boundary tests pass. All **six** SDK/identity/result fixtures pass; Pylance reports no syntax errors in the new gateway client. These are **not** live APIM policy/OBO or stream tests.
- Public Azure Retail Prices API returned East US **Developer Unit**, USD **0.0658 per hour** (about **48.03 per 730-hour month**), excluding telemetry/transfer/taxes and existing resources. The zero-price Developer Workspace Pack was explicitly excluded. Developer is demo-only/no production SLA.
- **Input blocker:** no publisher/email key is configured in the ignored environment. The contact-email form could not be answered because the user was unavailable. Prior inputs/history did not yield a recoverable contact; no owner/operator address was substituted and no fictitious value was used for live validation. Local preparation proceeds, but provider validation, structured what-if, fresh go and Apply remain pending.
- No APIM, public IP, network/NSG, identity assignment, Entra grant, Databricks setting, Key Vault access or Phase 6 lockdown has been changed. Phase 4 remains complete. Next: save the actual publisher contact locally, run the real Plan/provider/what-if, review the exact preview and request fresh Phase 5 go.
- Handed preparation to the azure-validate workflow after setting `Ready for Validation`. The real Plan reverified all deployed Phase 4 Graph settings, then stopped at `Missing/invalid APIM_PUBLISHER_EMAIL` **before** provider validation/what-if. Plan status is now **Blocked**, not Validated. No Phase 5 deployment state exists.
- Additional GET-only monitoring review confirmed Application Insights local ingestion auth remains enabled and public ingestion Enabled; the existing instrumentation-key logger requires no new Azure role. The key itself was not printed. Verification checks the logger and all six named values against the verified identities, as well as policy/diagnostic/streaming settings.

### Phase 5 publisher input resolved; live validation passed

- The user supplied the publisher contact. Saved it only in the ignored azd environment; no contact value is repeated in tracked parameters, docs or output.
- The real `Invoke-Phase5.ps1 -Mode Plan -AzureConfigDirectory .\.azure\operator-azure` now passes through current Phase 4 Graph verification, exact existing UAMI/group/subnet checks, name availability, warning-free compilation, live provider validation and structured what-if.
- Preview at **2026-12-04T17:46:12.5303049Z**: **16 Create, 0 Modify, 0 Delete, 40 Ignore**. All creates are the approved classic Developer/capacity-one External APIM service and exact child IDs. The only assigned identity is the existing UAMI; the exact existing subnet is reused and no customer-owned public IP is added.
- Focused Phase 5 safety/template/preview tests and all **six** SDK/identity/result fixtures passed again. No code change or dependency install was required to resolve the input blocker.
- The publisher contact was not treated as a deployment go. **No APIM or Phase 5 deployment state exists yet.** The next approval covers the sixteen creates, public gateway endpoint and incremental Developer service cost (observed public retail about USD 48.03/month at 730 hours, plus telemetry/transfer) and expected 30-60-minute provisioning. Existing infrastructure costs continue.
- After provisioning, the remaining mandatory checks are actual APIM settings, jumpbox private DNS, 401/Bearer behavior and actual user-A gateway MI/OBO/MCP. No runtime policy, delegation or streaming success is claimed from the preview. No Phase 6 lockdown is included.
- The azure-validate workflow completed through `UpdateStatus`; plan status is **Validated**. The fresh Phase 5 approval form presented the exact creates, exclusions, cost and timing, but the user was unavailable to answer. No deployment approval was inferred from the publisher contact; APIM remains uncreated.

### Phase 5 deployment go

- The user subsequently replied **go**, approving the sixteen-create Phase 5 scope, public gateway endpoint and incremental Developer service cost/timing already presented.
- Confirmed completed validation/proof, the saved **16 Create / 40 Ignore** preview and absence of Phase 5 deployment state. Reusing the confirmed subscription, tenant, East US group and isolated operator profile; no shared-default switch.
- Starting guarded Apply, which refreshes the current preflight and what-if before provisioning, then runs configuration/private-DNS/unauthenticated checks and the separate real-user gateway gate. Phase 6 public-access lockdown remains unapproved.

### Phase 5 provisioning in progress

- The refreshed preflight/preview again passed with sixteen exact creates and no edits/deletes. `advmcp-phase5` is Running; the new service exists and reports **Activating**, classic **Developer**, **External**, at `2026-12-04T18:05:50.3191105Z`. No failure was reported at this checkpoint.
- While the service provisions, the existing isolated user-A session successfully acquired a delegated **v2 gateway mcp.access token**. Expected user/tenant/audience/expiry were checked without logging the token or sending a request to the not-yet-ready gateway. This establishes incoming-token readiness only, not a working managed-identity/OBO exchange.
- The approved Apply remains running and will proceed to child resources and live verification when APIM is ready. Do not start a parallel provisioning command, mark Phase 5 complete, or perform Phase 6 lockdown while activation is pending.

### Phase 5 deployed; verifier read-back contracts corrected

- Deployment **advmcp-phase5** reports **Succeeded**, timestamp **2026-12-04T18:22:56.574761Z**, correlation **269504eb-0176-4d9f-a448-eadd75e0c942**. Initial activation took about thirty-two minutes; no APIM redeployment was required.
- Service ID: `/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.ApiManagement/service/apim-advmcp-demo`, classic Developer/capacity one, External, platform `stv2.1`, existing UAMI and existing `snet-apim`.
- Read-back first stopped at three response-contract assumptions, not infrastructure errors: APIM returns location **East US**; default HTTP GETs can omit `apiType`/`type`; raw policy export returns non-XML-safe expression text/UTF-8 BOM rather than the JSON contract expected by `az rest`.
- Fixed only verification: accept canonical/display East US forms while rejecting other regions; explicitly reject non-HTTP/native MCP/agent markers while supporting the default HTTP GET shape; request `Accept: application/json` with escaped XML **format=xml** for policy read-back. Added focused observed-payload/negative regressions. Live settings and policy safety checks then passed without any service/policy/network write.
- Verified exact named values against Phase 4 IDs, TLS-validated workspace backend, only GET/POST/DELETE wildcard operations, existing App Insights logger, and service/API frontend/backend diagnostics with **zero body bytes and no headers**.
- The jumpbox was deallocated. Temporarily started that exact existing VM for the required guest probe; private DNS/HTTPS and Unity Catalog assignment checks passed. Anonymous APIM POST returned **401** with a Bearer challenge. Restored and independently verified the VM's original **deallocated** state afterward; no new VM or network resource.

### Phase 5 actual secretless OBO/MCP and telemetry passed

Gateway base: **https://apim-advmcp-demo.azure-api.net/dbx-mcp**

- Functions endpoint **https://apim-advmcp-demo.azure-api.net/dbx-mcp/functions/adv_mcp_demo/sales**: actual user A's v2 gateway `mcp.access` token passed the local identity/audience guard and the gateway. MCP protocol **2025-11-25**, initialize/discovery/call passed; both expected functions discovered. `sales_summary('West')` returned **12,500** rows and revenue **3,305,949.12**, matching the direct baseline.
- Genie endpoint **https://apim-advmcp-demo.azure-api.net/dbx-mcp/genie/01f1ef68f3b6170aadf8374f146628ac**: same user/gateway identity and protocol passed initialize/list/call. Initial `ASKING_AI` was treated as accepted work, not completed SQL. Polled that same conversation via the advertised tool **through APIM** to **COMPLETED**, SQL **SUCCEEDED**, returning **West only** and matching revenue **3,305,949.12**.
- No PAT, operator/shared backend identity, direct Databricks route, alternate token family or per-server gateway registration was used. Successful APIM calls demonstrate the deployed MI assertion/FIC/OBO path; the policy independently checks the returned delegated oid/tenant/audience/expiry before forwarding.
- The initial telemetry query returned zero during ingestion delay; this was not represented as a pass. A later bounded Entra-authenticated query confirmed ingestion. At **2026-12-04T18:42:48.0616893Z**, **12** completed traces all matched the expected user-A oid and contained path/status. Paths covered functions and Genie; statuses were **200/202**. Token/body-like context count was **0** in that window. Raw user oid/token/body values were not printed for the telemetry check.
- Sanitized protocol/completed-query evidence persists in ignored `gate5-result.json`; aggregate telemetry evidence in `phase5-telemetry-evidence.json`. Runtime state is **phase5-complete**. This bounded log check and zero-body/header configuration do not assert safety of every possible future log or long-duration SSE behavior.
- **Phase 5 complete.** Databricks public access is still Enabled intentionally. Phase 6 lockdown and full Phase 7 user-B/SQL/negative-permission tests remain unstarted and require their phase gates. APIM Developer is now retained/billable as approved; the jumpbox is back to deallocated.
- Final API inventory contains `dbx-mcp` plus Azure's automatically provisioned `echo` sample. The sample was not modified/deleted; the single Databricks API retains only the three wildcard operations, not per-server registration. All sixteen planned IaC creates succeeded; provider-created sample resources are not counted as additional requested deployment changes.

### Phase 6 prepared; exact lockdown preview passed

- The user requested **Continue with Phase 6**. Preparation/validation only; no ingress deployment go was inferred.
- Current `2024-05-01` PATCH is tags-only. Implemented an isolated native workspace PUT, preserving current writable parameter values, top-level tags and provider authorizations. A sorted digest checks preservation after Apply. It does not replay the Phase 2 stack or declare anything in the managed resource group.
- The initial preview correctly rejected an additional `NoEffect` entry for server-generated `parameters.resourceTags`. Excluded that read-only field/type metadata from writable input, retaining real tags; the final preview contains exactly the PNA change, not a suppressed extra delta.
- At **2026-12-04T19:33:03.9637591Z**, full live Plan/provider validation passed with **0 Create, 1 Modify, 0 Delete, 40 Ignore**, sole delta **properties.publicNetworkAccess: Enabled -> Disabled**. Existing **NoAzureDatabricksRules** is unchanged. Current public access remains Enabled; no Phase 6 deployment state.
- Read-only endpoint/NSG/DNS/NIC/zone-link checks pass. The actual user-A public `GET /api/2.0/preview/scim/v2/Me` baseline returns **HTTP 200** with the correct principal. No bearer/body was printed or saved in custom proof.
- Only the saved demo warehouse **3db7736e8cb7e84c** was observed active; the starter is stopped, with no classic clusters/pools. Plan does not stop compute. Fresh Phase 6 go must explicitly include stopping only the tagged demo warehouse if needed before updating; no unrelated workload shutdown.
- The private proof design was tightened after documentation research: Windows turns protected Run Command inputs into script arguments. No bearer is therefore forwarded through ARM, source, parameters or files. Static code/non-secret nonce/principal-digest configuration is staged through the existing VM action; A signs in locally inside Bastion using an isolated guest CLI profile. The returned proof is allowlisted and bound to nonce, exact principal/request/private IP and post-lockdown time.
- Guest authentication and actual workspace UI are explicit human gates; TLS/REST/configuration do not substitute for browser success. The existing VM is kept ready for these tests after approved Apply, with its original power state recorded and restored only after the final user confirmation.
- Added private-aware verification flags without weakening initial/public defaults. Phase 6 tests cover approval/snapshot/one-field/safe-stop/proof/token-argument boundaries. A helper-placement/here-string parser error was caught and fixed before cloud mutation. Focused Phase 6 and directly affected Phase 2/5 suites all pass; every changed/new PowerShell file parses.
- **Not applied:** no workspace PNA, VM power, data/compute, APIM, role/consent, Key Vault or network change. No new recurring resource cost; temporary existing VM/demo-SQL usage remains billable after approval. Await fresh Phase 6 go, then actual denial/private/gateway proof and human browser confirmation; no Phase 7 yet.
- The azure-validate workflow completed through `UpdateStatus`; plan status is **Validated**. The fresh approval form described the sole PNA change, demo-only compute stop, existing-VM runtime and required local user-A/Bastion browser tests. The user was unavailable to answer; no deployment approval was inferred. Public access remains Enabled and no Phase 6 state exists.

### Phase 7 moved ahead of lockdown at the user's request

- The user asked to keep public access enabled and validate functionality first, then requested **continue with Phase 7**. Phase 6 Apply is explicitly deferred; no prior ready plan is treated as ingress approval.
- Original gateway SQL MCP initialize/list succeeded, protocol **2025-11-25**. It advertises `execute_sql`, **execute_sql_read_only(query)** and `poll_sql_result(statement_id)`. Tests select only the explicitly read-only tool, never the broad writer or SQL REST fallback.
- Actual safe A aggregate via SQL MCP returned **West, 12,500, 3,305,949.12** in `PROTOBUF_ARRAY/data_typed_array/values[].str`. A's finance count returned **20**. A denied security-schema probe demonstrated a critical real contract: MCP `isError=false` with SQL **FAILED**, `BAD_REQUEST`, SQLSTATE **42501**. The test helpers detect that failure explicitly and do not pass arbitrary errors as expected finance denial.
- Added the official-SDK A/B device-code matrix, async SQL/Genie polling/complete-result normalization, caller-specific totals/cross-region checks, finance asymmetry, true auth negatives and aggregate telemetry checks. East's deterministic reference revenue is **3,304,187.14**. Full phase results require real evidence, not fixtures.
- Added initial-create-only config-once operator Plan/Apply/Verify, new session-mapped zero-argument store-count function and one row-filtered fact-only Genie. Scope is one function, two EXECUTE grants, one Genie and two CAN_RUN grants; no table/data/filter/old-space or APIM edit. Writes require exact jumpbox IMDS identity/private DNS; the laptop can do read-only planning.
- APIM privacy and configuration are checked/fingerprinted before/after new content and after real A/B new-tool calls. The staged public configuration carries a host-plan nonce/hash; receipts are allowlisted and bound to that nonce. Partial state/collisions cannot be silently overwritten/adopted.
- Added existing-VM public-code staging/receipt collection/power restoration, local guest operator/analyst sign-ins and private direct-versus-gateway normalized comparison. No token/cache is bundled or relayed through ARM; the allowlist contains static source/manifests and non-secret configuration only.
- Added **msal 1.39.0** after confirming it absent and changing the pinned manifest. Installed only into the verified x64 Gate A test environment; pip consistency passes. Runtime signatures for device-code APIs were checked. No global interpreter/dependency install.
- At **2026-12-04T21:51:12.9292027Z**, all **15** Python fixtures/regressions and new PowerShell approval/shape/parser checks passed. Live read-only config-once and staging plans pass, including current API privacy/config digest and absence of the new objects. Pylance syntax passes; full type diagnostics remain limited by its selected old `.venv` missing dependencies despite a tool update attempt. Actual tests use the known working x64 environment.
- Started a preliminary existing-path **--defer-expired** read-only matrix. User A's device authorization was not completed; MSAL ended with **authorization_pending / AADSTS70016**, correlation `29f885a2-99a2-4883-80a4-00bd66bf4d24`. Report has **passed=false**, zero users and no negative passes. This is not a Databricks token or SQL rejection; no retry/fallback identity was used.
- Genuine expiry is not forged: a full run must hold the original signed A token in memory through actual expiry plus a ten-minute skew margin (two-hour bound). Explicit deferral returns partial/exit2 and cannot complete the phase. No bearer files, changed token-lifetime policy or fake expired signatures.
- **Still unproven:** actual A/B device-code matrix, B finance denial, new-tool/Genie creation and calls, private support comparison, real expired-token 401/Bearer and A/B telemetry. No new function/Genie, VM staging/power, APIM, Entra or PNA change has occurred. New content/staging/full billable testing still require the next fresh go; Phase 7 is not complete.
- Final preparation rerun at **2026-12-04T21:56:33.5932605Z**: fifteen fixtures, pip consistency, all new PowerShell parser/approval checks and live read-only content/privacy/fingerprint/staging plans pass. No actor authorization or data-object creation occurred during this rerun. The full completion checker additionally requires restoring recorded VM power after guest work.
- The preparation validation workflow completed through `UpdateStatus`; plan status is **Validated (preparation only)**. The fresh approval/sign-in availability form listed the exact new function/Genie/grants, guest staging and genuine-expiry duration; the user was unavailable for both fields. No approval or availability was inferred. Phase 7 live execution remains blocked; public access and all cloud objects are unchanged.

### Phase 7 existing-path user A passed; user B sign-in pending

- Following the user's **okay proceed**, restarted the existing-path read-only matrix with fresh, separate A/B device-code flows and `--defer-expired`. This does not apply the deferred Phase 6 lockdown or create the planned function/Genie.
- Actual user A authorization and all existing-path assertions passed from **2026-12-04T22:16:53.268299Z** to **2026-12-04T22:17:56.545482Z**. Functions, completed Genie SQL and read-only SQL MCP each returned **West only, 12,500 rows, revenue 3,305,949.12**. Other-region function results were empty, top brands returned three rows and finance SELECT returned **20**.
- The running test reached the separate user-B device authorization prompt. B has not authorized as of this entry; no East/finance-denial, negative-auth or full-phase success is inferred. The sign-in confirmation form was unavailable. The ignored gateway result persists A's real evidence with overall **passed=false** and no negative passes.
- Independent workspace ARM read-back still reports **publicNetworkAccess=Enabled**. No new function/Genie, grants, VM staging/power, APIM, Entra or network configuration changes were made. User B sign-in is the immediate gate; genuine expiry, new-content/config-once, private support and telemetry remain pending.
- The authorization window subsequently ended without user B completing sign-in. The process exited **1** with `authorization_pending / AADSTS70016` at **2026-12-04T22:32:54Z**, correlation `cdea8831-9127-4bb4-b614-71ea2b9313a0`. A's passed evidence is retained; B and negative-auth checks did not run. The old device code must not be reused, and no unattended fresh authorization loop was started. This is an incomplete sign-in, not evidence of a gateway, Databricks or B finance-permission failure. Phase 7 remains blocked on fresh interactive authorization and its remaining gates.

### Phase 7 existing-path A/B and telemetry passed; genuine expiry waiting

- The user explicitly offered to sign in as B. Ran a B-only continuation using the existing `device_token`, `user_matrix` and negative-auth helpers; retained A's actual earlier proof and original timestamps rather than inventing a second A login. B's validated principal digest differs from A's.
- Real user B assertions completed from **2026-12-04T22:51:44.270021Z** to **2026-12-04T22:53:01.465001Z**. Functions, completed Genie SQL and read-only SQL MCP each returned **East only, 12,500 rows, revenue 3,304,187.14**. Other-region function results were empty and top brands returned three rows. Finance SELECT produced a verified SQL permission denial, not an arbitrary tool/transport failure.
- Side-by-side actual results are now **A: West/12,500/finance allowed (20 rows)** and **B: East/12,500/finance denied**. No-token and a valid wrong-audience Databricks user token both returned actual **401 with Bearer challenges**.
- The live telemetry script passed for both original per-user time windows: **16 completed traces each**, all containing status and covering functions, Genie and SQL, with **zero token/body-like trace contexts**. Independent current service/API diagnostic reads confirmed frontend/backend request/response **body bytes=0 and headers empty**.
- The genuine-expired-token negative is still running. Because the earlier A process ended, the B-only continuation holds the genuinely signed **B** token in process memory until its actual expiry plus ten minutes, within the two-hour bound. The scheduled check is **2026-12-05T00:24:43Z / December 4, 4:24:43 PM Pacific**. No token files, forged signatures, lifetime-policy changes or extra sign-in. The gateway report remains **passed=false** until that actual request passes.
- Independent current workspace read-back remains **publicNetworkAccess=Enabled**. No new function/Genie, grants, VM staging/power, APIM, Entra or network configuration changes were made. The scoped new-content/jumpbox approval form was unavailable; no approval was inferred. Config-once, private support-boundary proof and VM restoration remain unperformed, so **Phase 7 is not complete**.
- The user subsequently said **don't worry about the expiry check for now**. Stopped the B-token waiting process before its scheduled request and marked the saved expiry result **deferred / passed=false**. A/B functional, no-token, wrong-audience and telemetry passes are retained; no expired-token 401/Bearer is claimed. No configuration change or approval for new-content/jumpbox work is inferred from this deferral.

### Phase 7 approved guest package staged; local sign-ins required

- The user said **Continue** after the remaining-work proposal: existing jumpbox, one new store-count function and one Store Performance Genie, both users' new-tool calls, private same-user support comparison and original power restoration. This is the fresh scoped go; no Phase 6 or expiry-test restart. The supplemental context/new-grant confirmation form was unavailable; no form answer was fabricated. Writes remain guarded by the original operator identity, exact jumpbox/private DNS and explicit local `Apply -Approve`.
- Fresh read-only config-once Plan passes: new function and matching Genie are absent, source/permission scope is unchanged and live APIM privacy/configuration fingerprint is recorded. Nine focused Python tests and PowerShell staging/approval/parser/caller-safe SQL checks pass. The staging Plan validates the eleven-file allowlist.
- Confirmed the same existing subscription/resource group in **East US** using only the isolated operator profile. The VM was already **PowerState/running** at this preflight, unlike its earlier recorded deallocated state. Saved that current original state and do not deallocate it as an assumed cost cleanup.
- Successfully staged **eleven allowlisted code/manifest files plus public configuration** in the deployment-specific guest directory for `Phase7-556da171dbdb436380a365e846c6ef43`. Host jumpbox state records `staged`, original running power, this nonce and the exact path. No auth cache or bearer was copied; do not regenerate the host plan nonce after staging.
- A supplemental inline readiness probe did not return its expected marker. Repeating the checks through a file-based Run Command succeeded: exactly **12 files**, matching nonce, workspace DNS exactly **10.41.2.5**, Python **3.14.3** at `C:\Program Files\Python314\python.exe`. No data/identity/configuration change or credential fallback was used to resolve the probe.
- Next requires the user in Bastion: copy the public package into their own LOCALAPPDATA, install the pinned environment there, sign in as the original setup operator for Plan/approved Apply, then as analyst A for the private same-user comparison. Host collection, fresh A/B new-tool calls with `--defer-expired`, final unchanged-APIM/telemetry checks and recorded-power restoration follow. No new function/Genie/grants yet; existing results remain intact, public access stays Enabled and expiry stays deferred.

### Phase 7 guest login environment restoration repaired

- The user supplied the underlying Azure CLI `get-access-token` traceback: `knack.config.getboolean` raised **ValueError: Not a boolean** before the wrapper's generic failure. No Databricks permission rejection was inferred from that traceback.
- Reproduced on PowerShell **7.6.10**: a saved null passed to `[Environment]::SetEnvironmentVariable` is restored as an empty, present process variable. Setting `AZURE_CORE_ENABLE_BROKER_ON_WINDOWS` empty reproduced the same real Azure CLI token-retrieval failure without printing any token. This explains the login helper leaving invalid empty overrides after restoring originally unset values.
- Fixed only `Invoke-Phase7Login`'s shared environment restoration: remove originally absent variables explicitly, otherwise restore the saved value. Added focused success/failure tests for both originally unset and preexisting settings across all three environment variables. The new regression failed against the original helper and passes with the fix; existing Phase 7 approval/parser/SQL guards also pass.
- Real Azure CLI token retrieval succeeds after removing only empty broker/login overrides; the validation uses the isolated operator profile and `--output none`, so no bearer was printed or exported.
- Applied a source-only, old/new-hash-guarded repair to both the public staged helper and the user's private working copy. Both now match SHA256 **13FDF3BE634E2F85C36C9A6767ACFFE789ADD1383D8EF672B84C87A88C5A7B57**. Package nonce/public configuration are unchanged; no profiles, caches, operation state or Databricks objects were changed by the repair.
- Both published and per-user config-once creation-state files are **absent**. Independent read-only Databricks inventory finds no new function or Store Performance space, and current APIM fingerprint still matches the existing staged plan. No Apply replay or partial-state deletion was performed.
- The already-open guest PowerShell process still needs its previous empty overrides cleared once, then a read-only Plan retry before the approved creation/support steps. Computer Use is off and cannot be enabled unattended; no alternate user-context/token transport was attempted. Guest-local execution remains the next gate, with public access Enabled and expiry deferred.

### Phase 7 approved non-expiry execution verified

- The user completed guest-local creation and support steps after the environment-helper repair. Collected both actual nonce-bound public receipts without reading or transporting authentication caches. Run remains **556da171dbdb436380a365e846c6ef43**.
- Created caller-safe function **adv_mcp_demo.sales.store_count_by_region** with exactly two EXECUTE grants and **Store Performance** Genie **01f1f0407eaa150d9f4e21c5c28c5641** with the two CAN_RUN grants. Its only source is row-filtered sales_daily. No original data/function/space or unrelated grants were replaced.
- Actual same-user A support comparison passed at **2026-12-04T16:13:32.151924-08:00**: direct/private and gateway results are identical **West, 12,500 rows, revenue3,305,949.12**, with matching analyst identity and workspace DNS **10.41.2.5**.
- Fresh actual A/B matrix through the original wildcard APIM route used **--config-once --defer-expired**. A ran **2026-12-05T00:18:47.508324Z--00:19:47.462407Z**; B ran **00:30:06.004860Z--00:31:32.940612Z**. Both expected distinct principals passed SDK initialize/list/call and completed original functions, Genie SQL and read-only SQL: **A West/12,500/revenue3,305,949.12/finance20 allowed**, **B East/12,500/revenue3,304,187.14/actual finance permission denial**. Other-region function rows are empty; each top-brands call returned three.
- Both newly discovered endpoints passed for both callers: store-count function and Store Performance Genie each returned **A West/10 stores**, **B East/10 stores**. No new APIM operation/backend/policy was added.
- Final operator Verify ran **after** both users' actual calls. Exact new-object metadata and fact-only Genie source pass; APIM before/after/final hash remains **de80e31bd1038fd3d812090da041845c8801546c8c6f5a4048b696f4b989abb3**. Host state is **config-once-complete** with `a_b_mcp_verified=true`.
- No-token and a valid wrong-audience user token both returned actual **401/Bearer**. Genuine expiry stayed deferred: the run exited expected **2**, with overall **passed=false** and explicit deferred expiry, not a fabricated complete-suite pass.
- Fresh per-user telemetry passes with **22 A traces and 23 B traces**. Every trace has status; paths include functions, SQL, original Genie and new Genie. Token/body-like context count is **zero**; current APIM diagnostics/policy privacy are also included in the unchanged configuration fingerprint.
- Collected guest receipts before recording **power-restored**. The VM was already running before this phase; independently confirmed it remains **PowerState/running**, rather than deallocating a VM started outside this operation. Objects, code and normal isolated profiles were not deleted.
- Final control-plane/deferred-safety checks passed at **2026-12-04T16:33:56.9750256-08:00**: workspace **publicNetworkAccess=Enabled**, original VM power preserved, and the strict full checker correctly refuses deferred expiry and writes **no phase7-state.json**. All approved non-expiry work is verified; full-phase expiry proof and separately approved Phase 6 lockdown remain outstanding by user choice. No credentials, PATs, alternate backend identities or bearer relay were introduced.

### Phase 8 client experiences prepared and validated; live go pending

- The user requested **Continue with Phase 8**, leaving Phase 6/public lockdown and expiry deferred. Started a new preparation section in the existing deployment plan; no optional Copilot Studio, Unity Gateway rate limit or claude.ai work.
- Current official MCP/RFC9728 guidance requires metadata `resource` to exactly match the protected endpoint. Prepared public root and dynamically generated per-path metadata; no per-function/Genie MCP registration. One metadata-only HTTP API at `.well-known` has no Databricks backend, while the existing `dbx-mcp` forwarding API remains wildcard.
- Added URL-only `.vscode/mcp.json` for functions and Retail Genie, an explicitly separate masked bearer example, safe clipboard helper and `docs/CLIENTS.md`. Current VS Code **1.149.0 ARM64** can forward eligible editor-managed definitions to Copilot, but prompted inputs cannot be forwarded to the SDK harness. That fallback limitation is documented rather than hidden.
- Live read-only Entra checks confirm v2 gateway scope and the existing VS Code/demo/Azure CLI preauthorizations. The existing public client has only the native **http://localhost** redirect. Inspector instructions use its matching root localhost CLI callback, not an unregistered web `/oauth/callback`; no app/grant/redirect change is proposed.
- Public package metadata confirms Inspector **2.17.0** requires Node `^22.23.4 || ^24.22.1 || >=26.12.1`; measured Node **26.13.0**, npm **11.15.0** satisfy it. No Inspector package or other dependency was installed. Instructions require memory-only Inspector secrets and forbid credential-bearing header files/arguments.
- Added a standalone Phase 8 Bicep subset and guarded Plan/Apply/Verify scripts. The only permitted original-policy changes are one public discovery-URI variable and four 401 challenge values. Existing JWT validation, captured caller assertion, MI/FIC OBO, per-user cache/expiry, TLS/private backend, cookies, diagnostics and streaming remain protected.
- A live preflight comparison stopped on APIM XML export differences. Targeted inspection showed extra escaping in expression text/attributes and encoded attribute newlines, not an intended OBO change. Export normalization and regressions now compare the exact protected expressions under XML whitespace rules. No live policy was changed to resolve that read-back issue.
- Native Bicep build/provider validation and strict structured what-if pass: **5 Create, 1 Modify, 0 Delete, 41 Ignore**. Creates are metadata API **dbx-mcp-oauth-metadata**, its root/wildcard GET operations, response policy and zero-capture diagnostic. Only **dbx-mcp/policies/policy** is modified. No APIM service/SKU/backend, Graph/RBAC/identity, Databricks/data, network or managed-RG resource write.
- The required AZCLI core helper reports **OVERALL PASS**. Its pretty-text counters include property lines; the structured resource counts above are authoritative. Eight inherited policy assignments were retrieved through Azure MCP in the explicit demo scope; no policy edits/exemptions, and provider validation reports no denial for this exact subset.
- New and affected PowerShell approval/scope/export/streaming/privacy/template guards pass; **five** Python discovery, issuer/scope/resource, malformed/no-token challenge, environment safety and stdin-only secret-transport fixtures pass. Both new Python files pass Pylance syntax; the previously documented editor interpreter limitation is not represented as a full type-check pass. No analyst gateway token was requested/exported/copied by the preparation commands.
- Azure validation workflow completed through **UpdateStatus** at **2026-12-07T17:37:47.8525901Z**. Protected configuration digest is **84880b0fd14193b556538bddfb61e8273c34e8acdf244852975c5f2ec9ef2e45**; reviewed source hash is **8527a99f892e513d45954fb67ae92e3fde4bd7ebdaacde6e06953e9b298228c6**. Generated source-adjacent build scratch was removed; ignored preview/plan evidence remains.
- **Not deployed:** no Phase 8 state or live client-auth success is claimed. Public workspace access remains Enabled, historical Phase 7 receipts are preserved, and native VS Code/Inspector sign-in still requires actual post-update verification. Await a fresh live-update go after the reviewed preview; no approval is inferred from an unavailable form.

### Phase 8 discovery deployed; actual native sign-in mismatch identified

- The user gave **go** after the exact5Create/1Modify preview. Guarded Apply refreshed provider validation/what-if and preserved source/baseline checks, then deployed only the approved subset. **advmcp-phase8 Succeeded** at **2026-12-07T18:08:16.435255Z**, correlation **08384f06-d76d-4859-98b2-cb5a98305644**.
- Live root metadata at **https://apim-advmcp-demo.azure-api.net/.well-known/oauth-protected-resource** and all endpoint/dynamic metadata GETs return200 with exact resource URLs, confirmed tenant, existing gateway scope and header-only bearer method. The MCP API retains the original three wildcard operations; no per-function/Genie registration or alternative backend.
- Initial verification detected POST on metadata returned **502 metadata_policy_failed**, although only GET operations exist. Official APIM docs identify unmatched operations as `configuration/OperationNotFound`; the new metadata catch-all had masked that as a policy failure. Corrected only the metadata on-error branch to404 for that exact reason/source and retained502 otherwise.
- Targeted repair validated exact previous metadata source and unchanged protected MCP digest, used the resource ETag in a conditional PUT, and verified exact updated source read-back. No whole-stack/create replay, unconditional overwrite, rollback or state deletion. New focused policy regression and affected Phase5 guards pass; all five Python checks pass.
- Final read-only Phase8 Verify succeeds: six root/base/functions/Genie/SQL/dynamic metadata cases; exact per-endpoint401 resource_metadata/scope for no/malformed tokens; unrelated path404, metadata POST404 and matching Entra OIDC issuer. Ignored **phase8-discovery-result.json** explicitly retains `actual_client_sign_in_proven=false`.
- Protected MCP configuration digest remains **84880b0fd14193b556538bddfb61e8273c34e8acdf244852975c5f2ec9ef2e45**. Final source hash after the metadata-only repair is **ae4148f29a7dec6177852694eed70db1665d1857d72ca59d59fa052e2101e138**, with previous hash/reason/time saved in Phase8 state. Existing APIM service/SKU/identity, backend TLS, JWT/OBO/cache, streaming and original diagnostics are unchanged.
- Post-change actual user-A SDK proof completed **2026-12-07T18:42:18.485142Z--18:42:51.760063Z**. Functions return **West/12,500/revenue3,305,949.12**, zero other-region rows/top brands3; Genie was polled to **completed SQL** with matching results. Expected analyst/gateway token verified; no PAT/shared identity/route fallback. Dedicated ignored **phase8-runtime-result.json** persists the proof, clearly not a native-client pass.
- The user reported native login was blocked. Read-only inspection of the actual VS Code notification found **invalid_target / AADSTS9010010** at **2026-12-07T18:29:32Z**: the resource parameter does not match the requested scopes. Correlation **1f9edd08-e767-42bd-a72c-5977451b682d**, trace **99b695fb-1d22-4067-a5d8-1787d4670902**. The MCP endpoint URL resource indicator conflicts with the demo's `api://<gatewayApp>/mcp.access` scope, matching open [VS Code issue321249](https://github.com/microsoft/vscode/issues/321249).
- **No native login pass claimed.** Changing passwords/repeating sign-in is not a remedy. Did not falsify metadata resource, alter Entra identifiers/scopes/grants, weaken token validation, add an OAuth proxy, change backend identity or silently substitute a token. The editor/Local-only prompted fallback cannot forward to this Copilot SDK harness; its choice versus native redesign remains an explicit user decision. Inspector OAuth is also unverified and may hit the same mismatch despite the matching localhost callback.
- Live service-scoped UAMI role query returns no new role assignments, expected for existing MI/FIC federation; actual OBO passes. Public workspace access remains **Enabled**, expiry and Phase6 stay deferred, and old Phase7 unchanged-configuration proof remains historical. Current state is **configuration-verified-client-proof-pending**, not phase-complete.

### Phase 8 fastest-route fallback selected; masked input handoff

- The user explicitly selected the fastest editor/Local prompted-token route. Updated active `.vscode/mcp.json` to match the password-masked bearer example, preserving the original native URL-only configuration as inactive `.vscode/mcp.oauth.example.json`. Neither configuration contains a token, secret default or token-file reference.
- Updated the configuration regression to check that the active file uses only the approved masked placeholder and exact endpoints. New/affected PowerShell guards pass, as do all **five** Python discovery and credential-transport regressions. No cloud validation/deployment replay is required for this local-only client selection.
- First exact-user-A device authorization returned another principal; the helper rejected it with **The token is not the expected demo user; no MCP request sent**. No clipboard export or token-family/identity fallback was used for that attempt. A fresh user-A flow subsequently validated successfully and copied the gateway token through Windows `clip.exe` stdin, never output/source/custom token file/process arguments.
- UI investigation confirmed that **MCP: List Servers** in the current SDK session omits these input-based definitions. Opened a separate **New Chat Editor**, selected the available **Local** harness and used the functions **Start** CodeLens. Actual VS Code now presents the intended masked **Gateway access token** input instead of the blocked native OAuth flow.
- Human handoff: paste/confirm only in that masked input, then clear the clipboard. The completion form was unavailable; no saved-credential permission, token paste, initialized editor connection or completed tool-call result is inferred. No token was read back from the clipboard or entered by the assistant. Existing SDK-session/global settings, APIM/Entra/network and prior proofs remain unchanged.
- Continue with actual Local functions calls (sales summary West/12,500/revenue3,305,949.12 and store-count West/10), then Retail Genie completed SQL. Native OAuth and Inspector OAuth remain unverified; public access Enabled and expiry/Phase6 deferrals are unchanged.
- Subsequent editor logs verify **Retail Genie discovered2 tools at2026-12-07T11:50:37.500-08:00**. Functions' initial attempt still encountered401/nativeAADSTS9010010; restarting only that editor connection succeeded, with **discovered3 tools at2026-12-07T11:52:13.483-08:00**. Both connections now show Running. No cloud configuration, role, session-global setting or backend auth change resolved this; the explicit editor fallback is active.
- Recorded only safe startup/tool-count evidence in ignored **phase8-editor-result.json**, stage **editor-connected-tool-calls-pending**. Completed Local-chat data calls are not yet proven. The approval form for sending the exact read-only Local test prompt was unavailable; no user message, credential-paste or secure-storage action was submitted by the assistant. The user can run the documented prompt in the separate Local chat and clear their clipboard; native SDK login remains independently blocked.

### Phase 8 unavailable-tool report traced to the chat harness

- The user supplied a test response saying both servers were configured but not exposed to that session, with no tool/data results. Rechecked the active masked-input configuration and targeted editor logs; previous discovery remains three functions and two Genie tools. No failed data call or fresh 401 is inferred from a missing-tool report.
- Actual VS Code UI identifies the failed **Regional sales results** and **Retail sales results** conversations as **Copilot sessions**. Selected the separate center-editor **Chat** tab and confirmed its harness is **Local**. Its **Configure Tools** picker lists both **DatabricksMCPServer, advmcpFunctions** and **DatabricksMCPServer, advmcpRetailGenie** checked **on**.
- This distinguishes the successful editor connections from the SDK/Copilot conversations that cannot receive input-based definitions. No tool checkbox was toggled or global tool selection applied; closed the inspection picker and left the Local editor tab selected. Added explicit center-editor-versus-right-pane instructions to the client guide.
- The form for sending the bounded read-only test in that Local tab was unavailable. No message was sent on the user's behalf and no actual data result is claimed. No cloud/authentication configuration change, token refresh, credential read or clipboard access was needed. Safe diagnostic metadata is saved alongside the editor discovery receipt; stage remains **editor-connected-tool-calls-pending**.

### Phase 8 Local fallback accepted by the user

- After the harness mismatch was identified, the user replied **this was successful** at **2026-12-07T12:52:34.317-08:00** following the Local functions sales-summary/store-count test instructions.
- The next instruction explicitly tested Retail Genie visible sales by region, polling to completed SQL. The user replied **complete** at **2026-12-07T12:53:42.443-08:00**.
- Recorded both tests as **user-confirmed success** for the approved editor-managed Local prompted-token fallback. No raw Local-chat tool-result payload was independently captured, and no new exact output measurements are inferred. Existing direct SDK/runtime and editor discovery proofs remain distinct.
- Safe runtime state is now **phase8-fallback-user-confirmed**, with the editor receipt recording the confirmation source/times. Native OAuth remains blocked by AADSTS9010010; SDK forwarding of prompted inputs and Inspector OAuth are not marked verified. No APIM, Entra, token, network or VM change was made to record acceptance. Public access remains Enabled; Phase6 and expiry remain deferred.

### Phase 9 create-only demo runbook, architecture and lifecycle scripts

- The user requested **Proceed to phase 9**. Created the requested handoff files without applying Phase6, restarting expiry, stopping compute or deleting services.
- **docs/DEMO.md** provides a fifteen-minute script (0-3 private-backend/current caveat, 3-8 caller identity, 8-12 configure-once, 12-15 support/privacy), exact fresh-PowerShell commands, separate pre-warm/sign-in/telemetry time, expected A/B results and the Local center-editor versus Copilot/SDK distinction. It labels cached/historical evidence and user confirmations correctly, and forbids replaying already-created content or its obsolete pre-Phase8 whole-APIM fingerprint check.
- **docs/ARCHITECTURE.md** includes an as-built Mermaid diagram, actual resource names/endpoints/public identifiers, private API/vault/browser-auth IPs, subnet/DNS/peering, MI/FIC user-preserving OBO, observability and support boundaries. Workspace public access **Enabled** and deferred lockdown remain visible. Serverless SQL is not drawn as customer-subnet compute; the native client limitation is not hidden.
- **scripts/stop-costs.ps1** defaults to read-only Plan. Apply requires explicit approval/ShouldProcess, exact tagged demo warehouse/VM context, warehouse STOPPED verification and VM deallocation verification. It never stops unrelated warehouses/clusters/services; APIM, Bastion, NAT, Private Link, disks/storage and telemetry charges are explicitly not eliminated. Warehouse and Jumpbox target options support private-guest then laptop shutdown after future lockdown.
- **scripts/teardown.ps1** defaults to read-only Plan, validates the exact saved application object/client IDs and complete existing app/tag contract, prints full group inventory, and requires Apply/Approve/ShouldProcess plus exact typed phrase **DELETE rg-advmcp-demo AND BOTH DEMO APPS**. It checkpoints before deletion, verifies group absence, then deletes/rechecks only the two demo registrations. No direct Databricks managed-RG deletion, shared first-party principal deletion, lock removal, purge or policy exemption.
- Shared **Phase9.Common.ps1** reuses existing Azure/Graph identity guards, isolates the operator profile, uses only explicit azure-cli Databricks auth and restores caller environment even under WhatIf. An initial mock fixture-scope issue was fixed in tests; the tests also caught WhatIf suppressing environment cleanup, which was corrected for process-local environment operations only.
- **tests/Test-Phase9Local.ps1** passes mocked Plan/WhatIf no-write, approval/typed-confirmation, wrong context/VM/app/warehouse rejection, exact mock deallocate/delete scope/order, post-action verification, partial-checkpoint refusal and auth-environment restoration. External Azure/Databricks commands are mocked for every tested mutation; no actual destructive path was run.
- Both real scripts passed only their **read-only Plan** modes against the existing isolated operator profile. Inventory observed the demo warehouse **STOPPED** and VM **PowerState/deallocated** already; this phase did not perform those actions. The resource group and both exact demo apps were present and ownership checks passed.
- All new scripts parse; all relative links and PowerShell code blocks in the new docs validate; whitespace checks pass. Mermaid is included as source, with no external rendering/data transmission. No claim is made that shutdown/deletion was live-tested or that the remaining global private-only/expiry/native-OAuth gates are complete.

### Consolidated requirements and validation table

- Created [VALIDATION.md](VALIDATION.md) at the user's request, reconciling all phase requirements, the three primary objectives, client/lifecycle boundaries, optional scope and original definition of done against saved live results, configuration checks, local tests and explicit user confirmations.
- Contains **103 unique requirement/check rows**: **83 PASS,1 FAIL,9 DEFERRED,4 UNTESTED,1 UNSUPPORTED,5 N/A**. Counts include overlapping summaries and different evidence types, not103 independent live tests or a production pass percentage.
- Primary per-user and configure-once objectives pass. Private-only ingress remains deferred with PNA Enabled; genuine expiry is deferred; native VS Code OAuth retains its observed AADSTS9010010 failure. Local functions/Genie results are accepted as user-confirmed without fabricating raw payload capture. Inspector/long-stream/Vector Search/rehearsal gaps remain explicit.
- Verified all23 evidence references exist and all103 row IDs/statuses are consistent, including checks against the saved live matrix, configure-once hash equality, telemetry privacy, native failure and Local-user acceptance. Reporting did not rerun cloud tests, refresh credentials, apply lockdown, stop compute or delete resources.

### Phase 6 completion requested; refreshed lockdown checks pass

- The user requested **complete phase 6** on December 7, superseding the earlier desire to postpone lockdown. Genuine expiry and native OAuth remain separate limitations.
- Fresh guarded Plan verifies the exact current demo subscription/tenant/operator, workspace tags/writable state, approved endpoints, DNS/NSGs and no active unrelated compute. The expected user-A authenticated public SCIM Me baseline returns **HTTP200** without logging/exporting its token.
- Provider validation and structured what-if pass: **0 Create / 1 Modify / 0 Delete / 40 Ignore**, sole delta `properties.publicNetworkAccess: Enabled -> Disabled`. `requiredNsgRules` remains **NoAzureDatabricksRules** and preserved writable-state digest remains **b7f71213ac6597f33ddf16a9f477b8f6f8c09ee47f987eae4b980e50f77a7350**. No APIM/Entra/network change is included.
- Required shared AZCLI preflight reports **OVERALL PASS**; pretty-text counts include property lines, while the strict JSON resource/delta guard is authoritative. Focused Phase6 plus dependent Phase2/5 suites, changed-script parsing and final whitespace checks pass. Generated source-adjacent build scratch was removed.
- Applied the previously proven saved-null cleanup correction to Phase6 compute/main/private-login wrappers so originally absent environment settings are removed, not recreated empty. Original-running VM restoration now verifies the actual power state; a new regression covers both correct and mismatched running-original states without a real power action.
- Azure validation workflow completed through **UpdateStatus** at **2026-12-07T22:42:28.4431811Z**. The current original VM state was read as **PowerState/deallocated**; no VM start, warehouse stop or workspace update was performed during this refresh.
- The post-preview approval form for the sole PNA change, demo-only warehouse stop if needed and temporary jumpbox verification was unavailable. No fresh go was fabricated. Public access remains **Enabled**, no Phase6 state exists and public-denial/private API/browser/gateway post-lockdown evidence remains pending. Ready for the fresh execution go; no claim that Phase6 is complete.

### Phase 6 lockdown deployed; public denial and completed gateway SQL pass

- The user supplied the fresh **go** at **14:49 Pacific on December 7**. The pre-deploy read-back confirmed isolated subscription82c65f50-9b41-45fe-b9f5-7539278c0f28/tenant90c138d3-4b61-4f68-8edd-6af0424b2569, existing tagged East US group and completed Azure validation proof. No default-profile switch or new environment.
- Guarded Apply regenerated the same **0 Create / 1 Modify / 0 Delete / 40 Ignore** preview and verified tagged demo warehouse3db7736e8cb7e84c STOPPED with no other compute active. The stop helper permits only that warehouse if a stop is needed; no unrelated workload was stopped. Deployment **advmcp-phase6 Succeeded**, timestamp **2026-12-07T22:56:06.559199Z**, correlation **1f3c3519-b790-4de5-9913-74f87f342217**. Actual PNA is **Disabled**, NSG mode unchanged and preserved writable-state digest remains **b7f71213ac6597f33ddf16a9f477b8f6f8c09ee47f987eae4b980e50f77a7350**.
- The first post-write strict verifier stopped on provider-added **privateLinkAssets: []**. Exact provider GET proved it was an empty array, absent from the reviewed pre-write snapshot. A focused regression failed before the fix and passed afterward; only this empty array is ignored, while populated assets/unknown properties still fail closed. Recovery checked the exact succeeded deployment, Disabled live workspace and original digest before advancing the local partial checkpoint. **No second workspace PUT**, state deletion or automatic public rollback.
- The first authenticated public probes at **22:58:19Z** still returned200 on SCIM Me and clusters/list, even with proxies disabled and public DNS52.234.168.243. They were recorded as observations, not isolation passes. A bounded propagation recheck obtained explicit authenticated network403 at **23:02:15Z**. Final **no-proxy** checks of both exact APIs at **23:06:26Z** again returned network403. Safe receipts: ignored `phase6-public-observation.json`, `phase6-public-rechecks.json`, `phase6-public-result.json`.
- Actual gateway initialize/list/call worked after the ARM update. Because the older Phase5 gate can accept pending Genie work, an additional bounded official-SDK test required terminal SQL success. After public denial was effective, the final user-A run at **23:05:35Z--23:06:10Z** passed functions and **completed Genie SQL**, each West/12,500/revenue3,305,949.12; zero other-region function rows and top brands3. Ignored `phase6-runtime-result.json` is the authoritative completed-query proof, not a pending-only tool result.
- Phase8 protected APIM digest/source still match; no APIM/Entra/network deployment was performed. Graph read-back remains correct and secretless; live APIM UAMI service-scope role inventory remains empty, expected for MI/FIC federation with no new Azure RBAC. Post-lockdown endpoint/DNS/NSG control-plane checks and focused Phase6 parser/guard tests pass.
- Original jumpbox state was read and saved as **PowerState/deallocated** immediately before the approved temporary start. Actual running state and static guest-probe staging were verified. The package carries only code and public nonce/principal-digest/time configuration; no bearer/cache relay. Public access stays Disabled.
- The stale Bastion browser tab failed reconnect after the VM power cycle. A fresh Bastion connection, guest-local user-A probe and actual workspace UI check remain human gates. The handoff form returned unavailable; no sign-in, private HTTP200, browser acceptance or power restoration is fabricated. Current state: **lockdown-applied-private-browser-pending**; VM **running/billable**, pending restoration to deallocated after acceptance. No ConfirmBrowser call and no phase6-complete claim.
- Updated current README/runbook/client/Mermaid/matrix status; PNG explicitly marked historical pre-lockdown rather than silently presented as current. Matrix now has **103 rows:87PASS,1FAIL,3DEFERRED,6UNTESTED,1UNSUPPORTED,5N/A**. R1/P6-02/P6-03/P6-06 have live evidence; P6-04/P6-05 remain UNTESTED. Expiry remains deferred; native OAuth remains the observed unresolved failure.
- Final consistency checks confirm103 unique matrix IDs, exact status totals and all26 evidence targets. Focused Phase6 tests pass,36 PowerShell examples parse and whitespace checks pass. Five unchanged historical README example blocks contain angle-bracket placeholders; their exact content matches HEAD and was excluded rather than changed or represented as parseable. Final read-back retains Disabled PNA/unchanged writable digest, running/originally-deallocated VM and Phase8 fallback acceptance. No private/browser/completion receipt was invented.

### Phase 6 acceptance complete; original VM power restored

- The user explicitly reported **workspace ui passed** at **December7 16:09:51 Pacific / 2026-12-08T00:09:51.690Z**. This is actual user confirmation, recorded as **user-confirmed**, not independently captured browser output.
- Guarded Verify collected the guest-local private receipt: expected user A, matching current nonce/principal digest, exact GET `/api/2.0/preview/scim/v2/Me`, HTTP200 through **10.41.2.5**, verified at **2026-12-08T00:09:29.1123256Z**. No bearer/caches or browser credentials transported.
- The first host comparison incorrectly rejected the valid receipt as stale. PowerShell deserialized the lockdown's Z timestamp as UTC DateTime and the receipt's offset timestamp as Local DateTime. Calling DateTimeOffset.Parse on those objects converted them through culture-formatted strings, discarding kind and fractional seconds; the lockdown was wrongly interpreted eight hours later. Direct DateTimeOffset casts now preserve the actual instant and subsecond precision in the collector/comparison. Focused regression **failed before/passed after**; a receipt100ns before lockdown still fails, so the stale-proof gate was not relaxed.
- Fresh guarded Verify passed the unchanged workspace digest, Disabled-PNA endpoint/DNS/NSG control plane, same-principal authenticated public network403, validated private200 and actual user-A gateway functions/Genie call. The older Phase5 gate still reports initially pending Genie work; the separately captured **completed Genie SQL** proof from23:05:35Z--23:06:10Z remains authoritative and was explicitly checked before completion. No new query acceptance is mislabeled terminal SQL success.
- With all machine proofs and the explicit browser confirmation present, ConfirmBrowser restored and verified the recorded original **PowerState/deallocated**, then wrote **phase6-complete** at **2026-12-08T00:20:15.868035Z**. Independent final read-back confirms workspace **Disabled/Succeeded**, public403, private200, browser evidence type user-confirmed and VM deallocated matching its original state.
- Updated current README/runbook/Mermaid/client guide/plan and validation matrix. All six Phase6 rows now PASS; totals **103 rows:89PASS,1FAIL,3DEFERRED,4UNTESTED,1UNSUPPORTED,5N/A**. The pre-lockdown PNG remains explicitly historical. Genuine expiry stays deferred, native OAuth remains blocked, and independent full rehearsal remains untested; Phase6 completion does not assert the original all-tests definition of done.
- Final validation passes the focused Phase6 suite including UTC/local JSON-date and100ns stale-proof cases, all six Phase6 PASS rows,103 unique IDs/exact totals,26 existing evidence references,36 parseable PowerShell examples and whitespace checks. Five unchanged historical README placeholder blocks remain excluded, not silently fixed or claimed parseable.
