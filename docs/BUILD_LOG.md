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
